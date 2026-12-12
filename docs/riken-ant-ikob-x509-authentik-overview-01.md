---
marp: true
theme: custom
paginate: true
header: RIKEN-ANT
footer: Copyright 2026 Katsushi Kobayashi. All rights reserved.
title: "WIDE Certificate Unlocks Passkey, OTP and Router Login in Minutes"
author: Katsushi Kobayashi (ikob)
date: December 1, 2026
ai_note:
  - "Claude Opus 5.5 (slide draft from author's outline; direction and judgment by ikob)"
  - "Claude Opus 5.5 (version 01: title, subtitle, the ';' password note and removing Kerberos, which Authentik offers only as a source, not a provider; minor)"
---

<style scoped>section { font-size: 16px; } h3 { margin: 0.4em 0 0.2em; } .flex { gap: 2.5em; } h1 { margin-bottom: 0; } h2 { font-size: 1.3em; color: #555; margin-top: 0.2em; } pre { font-size: 0.8em; }</style>

# WIDE Certificate Unlocks Passkey, OTP<br>and Router Login in Minutes
## x509-authentik: Authentik onboarding with your WIDE moCA certificate
<div style="position:absolute; top:90px; right:70px; text-align:right; color:#555;">Katsushi Kobayashi (ikob@riken.jp)<br>December 1, 2026</div>

This demo shows how little it takes: an off-the-shelf IdP (Authentik), your existing moCA certificate for onboarding, and passkey and OTP out of the box.

<div class="flex sb fw">
<div>

### Onboard with your certificate
- Holders of a WIDE moCA (members oriented CA) client certificate can **onboard to Authentik themselves**
- **Try it:** open <https://auth.shikob.net> in a browser that has your certificate

### Steps
1. **Certificate check (mTLS):** the server checks the certificate during the TLS handshake
2. **Account creation:** CN `1234 Alice Example 01` gives username `1234` and name Alice Example; emailAddress gives the email
3. **Password:** set a password; existing ones are kept
4. **Passkey or OTP:** add a passkey (default) or a TOTP app, or skip

</div>
<div>

### After onboarding: an IdP for your apps
- Each member gets **one IdP account with passkey and OTP**
- Apps can use it for sign-in
- Sign in without the certificate: password or passkey, with OTP as a second factor

### Many protocols
- Authentik supports not only **OIDC and SAML** but also **RADIUS and LDAP**
- Web apps, network devices, and directory clients can use the same account

</div>
<div>

### Demo: SSH over RADIUS
- A simulated network device checks SSH logins through **RADIUS**
- Sign in with your username or email and your password:

```sh
ssh -o PubkeyAuthentication=no 1234@auth.shikob.net
ssh -o PubkeyAuthentication=no \
    -l alice@example.org auth.shikob.net
```

- **If you set up OTP**, add the code after your password: `password;123456`
- Passwords cannot contain `;`; it separates the OTP code
- Only members of `radius-users` are accepted; onboarding adds new members

</div>
</div>
