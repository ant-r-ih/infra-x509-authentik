"""End-to-end check: a brand-new user enrolls with a certificate and logs in over RADIUS.

Works against any deployment you can reach with kubectl (kind or EKS) and needs no
local state file. It talks to authentik-server through a private port-forward with
a synthetic certificate header, so it tests the flow and policies, not nginx/mTLS
(kind_integration.py covers that). RADIUS is checked from inside the ssh-demo Pod,
so no RADIUS port has to be public. Temporary users are deleted at the end.

    .venv/bin/python tests/e2e_onboarding.py --kubeconfig ~/.kube/x509-authentik-eks
    .venv/bin/python tests/e2e_onboarding.py --kubeconfig <kind kubeconfig> --context kind-authentik-dev

Run it after every authentik upgrade and every blueprint change.
"""
import argparse
import base64
import hashlib
import hmac
import json
import secrets
import struct
import subprocess
import sys
import time
from pathlib import Path
from urllib.parse import parse_qs, urlparse

import requests

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_certificate_policy import certificate  # noqa: E402

EXECUTOR = '/api/v3/flows/executor/cert-onboarding/'
RADIUS_IN_POD = r'''
import json, os, sys
sys.path.insert(0, "/app")
from radius_client import access_request
d = json.load(sys.stdin)
print(access_request(os.environ["RADIUS_HOST"], int(os.environ.get("RADIUS_PORT", "1812")),
                     os.environ["RADIUS_SECRET"], d["u"], d["p"])[0])
'''


class E2E:
    def __init__(self, args):
        self.kube = ['kubectl', '--kubeconfig', str(Path(args.kubeconfig).expanduser())]
        if args.context:
            self.kube += ['--context', args.context]
        self.kube += ['-n', args.namespace]
        self.port = args.port
        self.base = f'http://127.0.0.1:{args.port}'
        self.failures = 0
        self.users = []

    def check(self, label, ok, detail=''):
        print(('PASS' if ok else 'FAIL') + f': {label}' + (f' ({detail})' if detail and not ok else ''))
        self.failures += not ok

    def ak(self, code, stdin=None):
        """Run Python in authentik's shell; return the last line starting with 'E2E '."""
        r = subprocess.run(self.kube + ['exec', '-i', 'deploy/authentik-worker', '--', 'ak', 'shell', '-c', code],
                           input=stdin, capture_output=True, text=True)
        if r.returncode:
            raise RuntimeError(r.stderr.strip().splitlines()[-1] if r.stderr.strip() else 'ak shell failed')
        lines = [line[4:] for line in r.stdout.splitlines() if line.startswith('E2E ')]
        return json.loads(lines[-1]) if lines else None

    def radius(self, user, password):
        r = subprocess.run(self.kube + ['exec', '-i', 'deploy/ssh-demo', '-c', 'ssh', '--', 'python', '-c', RADIUS_IN_POD],
                           input=json.dumps({'u': user, 'p': password}), capture_output=True, text=True)
        return {'2': 'Accept', '3': 'Reject'}.get(r.stdout.strip(), r.stdout.strip() or r.stderr.strip()[-200:])

    def session(self, leaf):
        s = requests.Session()
        s.trust_env = False
        s.headers.update({'Host': self.host, 'Accept-Language': 'en', 'X-Amzn-Mtls-Clientcert-Leaf': leaf})
        s.get(self.base + '/if/flow/cert-onboarding/', timeout=20).raise_for_status()
        r = s.get(self.base + EXECUTOR, timeout=20)
        r.raise_for_status()
        return s, r.json()

    def post(self, s, data):
        r = s.post(self.base + EXECUTOR, json=data, timeout=20, headers={
            'X-Authentik-CSRF': s.cookies.get('authentik_csrf', ''), 'Referer': f'http://{self.host}/'})
        r.raise_for_status()
        return r.json()

    def me(self, s):
        r = s.get(self.base + '/api/v3/core/users/me/', timeout=20)
        return r.json()['user']['username'] if r.status_code == 200 else None

    @staticmethod
    def fields(challenge):
        return {f['field_key'] for f in challenge.get('fields', [])} - {'password_notice'}

    @staticmethod
    def totp(key, step=0):
        digest = hmac.new(key, struct.pack('>Q', int(time.time()) // 30 + step), hashlib.sha1).digest()
        o = digest[-1] & 15
        return str((struct.unpack('>I', digest[o:o + 4])[0] & 0x7fffffff) % 1000000).zfill(6)

    def enroll(self, factor):
        username = '8' + str(secrets.randbelow(10**9)).zfill(9)
        self.users.append(username)
        leaf = certificate(f'{username} E2E Onboarding 01')
        password = 'E2e-' + secrets.token_urlsafe(16).replace(';', 'x')
        tag = f'[{factor}]'

        s, c = self.session(leaf)
        notice = next((f for f in c.get('fields', []) if f['field_key'] == 'password_notice'), None)
        self.check(f'{tag} new user gets the password page', self.fields(c) == {'password', 'password_repeat'},
                   f"{c.get('component')} {sorted(self.fields(c))}")
        self.check(f'{tag} password notice mentions ";"', bool(notice) and "';'" in (notice.get('initial_value') or ''))
        for bad, why in (('semi;colon-Passw0rd-2026', "';'"), ('short', 'too short')):
            c = self.post(s, {'component': 'ak-stage-prompt', 'password': bad, 'password_repeat': bad})
            self.check(f'{tag} password with {why} rejected', bool(c.get('response_errors')))
        self.check(f'{tag} no session before the password is saved', self.me(s) is None)

        c = self.post(s, {'component': 'ak-stage-prompt', 'password': password, 'password_repeat': password})
        self.check(f'{tag} passkey/OTP choice follows', self.fields(c) == {'onboarding_authenticator'},
                   f"{c.get('component')} {sorted(self.fields(c))}")
        c = self.post(s, {'component': 'ak-stage-prompt', 'onboarding_authenticator': factor})
        key = None
        if factor == 'totp':
            self.check(f'{tag} TOTP setup page', c.get('component') == 'ak-stage-authenticator-totp', c.get('component'))
            key = base64.b32decode(parse_qs(urlparse(c['config_url']).query)['secret'][0])
            c = self.post(s, {'component': 'ak-stage-authenticator-totp', 'code': self.totp(key)})
        self.check(f'{tag} signed in as the CN number', self.me(s) == username, str(self.me(s)))

        db = self.ak(f"""import json, sys
from authentik.core.models import User
u = User.objects.get(username={username!r})
print('E2E ' + json.dumps({{'usable': u.has_usable_password(), 'check': u.check_password(sys.stdin.read()),
    'groups': sorted(g.name for g in u.groups.all()), 'source': u.attributes.get('enrollment_source'),
    'admin_ro': u.has_perm('authentik_rbac.access_admin_interface') and not u.is_superuser,
    'can_write': u.has_perm('authentik_core.change_user')}}))""", password)
        self.check(f'{tag} account has the password, x509 source and groups',
                   db and db['usable'] and db['check'] and db['source'] == 'x509'
                   and {'cert-users', 'radius-users'} <= set(db['groups']), str(db))
        self.check(f'{tag} read-only admin interface, no write permission',
                   db and db['admin_ro'] and not db['can_write'], str(db))

        if not self.has_radius:
            print(f'SKIP: {tag} RADIUS checks (no ssh-demo Deployment)')
        elif factor == 'skip':
            self.check(f'{tag} RADIUS accepts the password', self.radius(username, password) == 'Accept')
            self.check(f'{tag} RADIUS rejects a wrong password', self.radius(username, password + 'x') == 'Reject')
        else:
            self.check(f'{tag} RADIUS rejects the password without a code', self.radius(username, password) == 'Reject')
            time.sleep(31)  # a code is single-use, and a failure throttles briefly
            self.check(f'{tag} RADIUS accepts password;code', self.radius(username, f'{password};{self.totp(key)}') == 'Accept')

        s, c = self.session(leaf)
        self.check(f'{tag} returning user skips the password page', self.fields(c) == {'onboarding_authenticator'},
                   f"{c.get('component')} {sorted(self.fields(c))}")
        self.post(s, {'component': 'ak-stage-prompt', 'onboarding_authenticator': 'skip'})
        self.check(f'{tag} returning user signed in by certificate', self.me(s) == username)
        db = self.ak(f"""import json, sys
from authentik.core.models import User
print('E2E ' + json.dumps(User.objects.get(username={username!r}).check_password(sys.stdin.read())))""", password)
        self.check(f'{tag} existing password kept', db is True)

    def run(self):
        version = self.ak("""import json
import authentik
from authentik.brands.models import Brand
b = Brand.objects.filter(default=True).first()
print('E2E ' + json.dumps({'version': authentik.VERSION, 'domain': b.domain if b else ''}))""")
        self.host = version['domain'] or 'localhost'
        self.has_radius = subprocess.run(self.kube + ['get', 'deploy/ssh-demo'],
                                         capture_output=True).returncode == 0
        print(f"authentik {version['version']}, brand domain {self.host}")
        forward = subprocess.Popen(self.kube + ['port-forward', 'service/authentik-server', f'{self.port}:80'],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            for _ in range(60):
                try:
                    requests.get(self.base + '/-/health/live/', timeout=2)
                    break
                except requests.RequestException:
                    if forward.poll() is not None:
                        raise RuntimeError('port-forward exited')
                    time.sleep(0.5)
            for factor in ('skip', 'totp'):
                self.enroll(factor)
        finally:
            forward.terminate()
            if self.users:
                self.ak(f"""import json
from authentik.core.models import User
print('E2E ' + json.dumps(User.objects.filter(username__in={self.users!r}).delete()[0]))""")
                print(f'cleanup: removed {len(self.users)} temporary users')
        print('OK' if not self.failures else f'{self.failures} FAILED')
        return 1 if self.failures else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--kubeconfig', required=True)
    parser.add_argument('--context')
    parser.add_argument('--namespace', default='authentik')
    parser.add_argument('--port', type=int, default=19010)
    sys.exit(E2E(parser.parse_args()).run())


if __name__ == '__main__':
    main()
