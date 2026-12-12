---
marp: true
theme: custom-x509-demo
paginate: true
header: RIKEN-ANT
footer: Copyright 2026 Katsushi Kobayashi. All rights reserved.
title: "WIDE Certificate Unlocks Passkey, OTP and Router Login in Minutes"
author: Katsushi Kobayashi (ikob)
date: December 1, 2026
ai_note:
  - "Claude Opus 5.5 (whiteboarded draft from the author's user guide, ~0.33x, productivity factor log10(P), P = 11 slides x 1 h standard / 1.5 h dialogue = 7.3: AI-written sections 11/11 x 0.33 x 0.86 = about 28%; includes screenshots x509-demo-*.png captured from the kind test deployment)"
---

<style scoped>h1 { font-size: 2.2em; margin-bottom: 0.2em; } h2 { color: #555; margin-top: 0; }</style>

# WIDE Certificate Unlocks Passkey, OTP<br>and Router Login in Minutes

## Onboard with the certificate you already have; one account for the web and network devices

<br>

Katsushi Kobayashi (ikob@riken.jp)
December 1, 2026

Try it: <https://auth.shikob.net> in a browser that has your WIDE moCA certificate

---

# 1. What this demo shows

Passkey and OTP sign-in can take minutes, not a project.

<div class="flex fw">
<div style="--fw: 1;">

### Onboard with your certificate

- Your **WIDE moCA client certificate** creates your account
- Off-the-shelf IdP: **Authentik**
- No sign-up form, no admin approval

</div>
<div style="--fw: 1;">

### Passkey and OTP, out of the box

- Set a password, then add a **passkey** or an **authenticator app (TOTP)**
- Built into Authentik; nothing custom

</div>
<div style="--fw: 1;">

### Use it: log in to a router

- The same account logs in to a **network device over SSH**
- The device checks you through **RADIUS**

</div>
</div>

**Certificate → account and password → passkey or OTP → SSH login to a network device**

---

# 2. Before you start

<div class="flex fw">
<div style="--fw: 1;">

### You need

- A **WIDE moCA client certificate** in your browser
  - macOS: login keychain; Firefox: its own store
- A browser: Safari, Chrome, Edge or Firefox
- An **SSH client** (`ssh`)
- Optional: a passkey-capable device or an authenticator app

</div>
<div style="--fw: 1.2;">

### Your certificate is your identity

| Certificate field | Example | Becomes |
|---|---|---|
| CN | `1234 Alice Example 01` | Username `1234`, name Alice Example |
| emailAddress | `alice@example.org` | Your email (optional) |

</div>
</div>

---

# 3. Open the site with your certificate

<div class="flex fw">
<div style="--fw: 1;">

1. Open <https://auth.shikob.net/>
2. Under the sign-in form, at **First time here, or forgot your password?**, click **Continue with your client certificate.**
   - Or go to `/if/flow/cert-onboarding/`
3. When the browser asks, choose your **WIDE moCA certificate**

<small>The browser may ask on other pages too; choose the same certificate or cancel.</small>

</div>
<div style="--fw: 1;">

![h:470](./x509-demo-login.png)

</div>
</div>

---

# 4. Set your password

<div class="flex fw">
<div style="--fw: 1;">

1. The page says **Please set a password (required).**
2. Enter it in **New password** and **Confirm new password**
3. Click **Continue**

### About the password

- Used to sign in **without your certificate** and to log in to the **router (SSH)**
- At least **8 characters**; **`;` is not allowed** (RADIUS uses it to separate a TOTP code), and the page rejects it
- Already have a password? This page is skipped and kept

</div>
<div style="--fw: 1;">

![h:490](./x509-demo-password.png)

</div>
</div>

---

# 5. Add a passkey or OTP (optional)

<div class="flex fw">
<div style="--fw: 1;">

- **Register a passkey** (default): Touch ID, Windows Hello, a phone or a security key
- **Register an authenticator app (TOTP)**: scan the QR code, enter the 6-digit code
- **Skip for now**: add one later in **Settings → Credentials**

After this step you are signed in.

<small>With TOTP, web sign-in asks for the code, and RADIUS (SSH) needs it appended to your password (see 8).</small>

</div>
<div style="--fw: 1;">

![h:370](./x509-demo-mfa-choice.png)

</div>
</div>

---

# 6. Sign in later

<div class="flex fw">
<div style="--fw: 1;">

- Username = the number at the start of your CN (`1234`)
- One account for web apps (OIDC, SAML) and for devices (RADIUS, LDAP)
- Your certificate is optional on every page; you can always sign in without it

</div>
<div style="--fw: 1.6;">

| How | What you do | Second factor? |
|---|---|---|
| Passkey | Click the username field, pick your passkey | No (the passkey is the factor) |
| Username or email + password | Enter both on the sign-in form | Yes, if you set up TOTP |
| Client certificate | Certificate link (3), then **Skip for now** | No (the certificate is the factor) |

</div>
</div>

---

<style scoped>pre { font-size: 0.62em; }</style>

# 7. Log in to the router over SSH (RADIUS)

<div class="flex fw">
<div style="--fw: 0.8;">

1. Run `ssh` with your username or email
   - `ssh -o PubkeyAuthentication=no -l alice@example.org auth.shikob.net`
2. First connection: check the host key, answer `yes`
3. Enter your password from 4 (with TOTP: see 8)
4. Try `show users`, `show aaa servers`, `?`; leave with `exit`

<small>A simulated device on TCP 22: it asks Authentik over RADIUS; only `radius-users` members (added at onboarding) are accepted; never a shell; three wrong passwords end the connection.</small>

</div>
<div style="--fw: 1.2;">

```text
$ ssh -o PubkeyAuthentication=no 1234@auth.shikob.net
edge-sw01: authorized access only.
Log in with your Authentik username or email and password.
1234@auth.shikob.net's password:

% Authenticated by RADIUS server
  authentik-radius.authentik.svc.cluster.local:1812 (Access-Accept)

edge-sw01>show users
    Line       User       Host(s)     Idle       Location
*  2 vty 0     1234       idle        00:00:00   10:57:51 UTC Tue Dec 01 2026
edge-sw01>show aaa servers
RADIUS: id 1, priority 1,
  host authentik-radius.authentik.svc.cluster.local, auth-port 1812
     State: current UP, last result Access-Accept
edge-sw01>exit
```

</div>
</div>

---

<style scoped>pre { font-size: 0.7em; }</style>

# 8. RADIUS password when you use TOTP

<div class="flex fw">
<div style="--fw: 1;">

Type password, `;` and the current 6-digit code as **one string**:

| Your setup | At the password prompt |
|---|---|
| No TOTP | `MyPassw0rd` |
| TOTP registered | `MyPassw0rd;123456` |

- With TOTP, the password alone is rejected
- Each code works once; after a failure, wait for a new code
- A passkey does not change this; only TOTP does

</div>
<div style="--fw: 1;">

```text
$ ssh -o PubkeyAuthentication=no 1234@auth.shikob.net
edge-sw01: authorized access only.
Log in with your Authentik username or email and password.
1234@auth.shikob.net's password:   <- MyPassw0rd;123456

% Authenticated by RADIUS server ... (Access-Accept)

edge-sw01>
```

</div>
</div>

---

<style scoped>pre { font-size: 0.66em; }</style>

# 9. Tip: password;code from the 1Password CLI

<div class="flex fw">
<div style="--fw: 1;">

1Password cannot combine the password and the current code in one field, so build the RADIUS password inline:

- `op read` gives the password
- `op item get --otp` gives the current code
- Paste it at the SSH password prompt; nothing is stored, and no value appears as a command-line argument

### One OTP per agent

- Register a separate TOTP for each person, device or agent in **Settings → Credentials**; any of them works
- Removing one revokes only that agent

<small>Vault and item names are examples. After a failed code, wait for a new one (about 30 s).</small>

</div>
<div style="--fw: 1.2;">

```sh
# one-off
printf '%s;%s' \
  "$(op read 'op://Private/auth.shikob.net/password')" \
  "$(op item get 'auth.shikob.net' --otp)" | pbcopy
ssh -o PubkeyAuthentication=no 1234@auth.shikob.net

# reusable, in ~/.zshrc
radpw() {
  printf '%s;%s' "$(op read "op://Private/$1/password")" \
    "$(op item get "$1" --otp)"
}
radpw auth.shikob.net | pbcopy
```

</div>
</div>

---

# 10. Forgot your password? Reset it with your certificate

<div class="flex fw">
<div style="--fw: 1;">

1. On the sign-in page, click **Continue with your client certificate.** and choose your certificate
2. **Skip for now**: you are signed in, no password or TOTP code asked
3. **Settings** (gear icon, top right) → **Change your password** → **Change password**
4. Enter **Password** and **Password (repeat)**; the old one is not asked

<small>Works even with TOTP or a passkey. The new password applies at once to web and RADIUS (SSH); TOTP and passkeys stay registered.</small>

</div>
<div style="--fw: 1.1;">

![w:560](./x509-demo-settings.png)

</div>
</div>

---

# 11. Troubleshooting

| Problem | What to do |
|---|---|
| The browser never asks for a certificate | Check the certificate is in the store your browser uses; quit and reopen the browser |
| The certificate is rejected | Only WIDE moCA certificates are accepted; pick that one |
| SSH says `Permission denied` | Check username (CN number) or email; with TOTP use `password;code` and a fresh code |
| SSH disconnects before asking for a password | Add `-o PubkeyAuthentication=no` so your SSH keys are not tried first |
| Passkey registration cancelled or timed out | Delete an old `auth.shikob.net` passkey from an earlier demo, then retry |
