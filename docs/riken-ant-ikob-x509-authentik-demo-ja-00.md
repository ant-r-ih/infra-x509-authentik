---
marp: true
theme: custom-x509-demo
paginate: true
header: RIKEN-ANT
footer: Copyright 2026 Katsushi Kobayashi. All rights reserved.
title: "WIDE 証明書で Passkey・OTP を簡単発行、ルータにもログイン"
author: Katsushi Kobayashi (ikob)
date: December 1, 2026
ai_note:
  - "Claude Opus 5.5 (Japanese translation of riken-ant-ikob-x509-authentik-demo-00.md; screenshots reused in English)"
---

<style scoped>h1 { font-size: 2.2em; margin-bottom: 0.2em; } h2 { color: #555; margin-top: 0; }</style>

# WIDE 証明書で Passkey・OTP を簡単発行、<br>ルータにもログイン

## 手持ちの証明書でオンボーディング、Web もネットワーク機器も同じアカウントで

<br>

Katsushi Kobayashi (ikob@riken.jp)
December 1, 2026

試してみる: WIDE moCA 証明書の入ったブラウザで <https://auth.shikob.net>

---

# 1. このデモで見せること

Passkey と OTP によるサインインは、大がかりな導入作業なしに数分で使えます。

<div class="flex fw">
<div style="--fw: 1;">

### 証明書でオンボーディング

- **WIDE moCA クライアント証明書**でアカウントを作成
- IdP は既製品の **Authentik**
- 申込フォームも管理者の承認も不要

</div>
<div style="--fw: 1;">

### Passkey と OTP が標準で使える

- パスワードを設定し、**Passkey** か**認証アプリ（TOTP）**を登録
- Authentik の標準機能で、独自開発なし

</div>
<div style="--fw: 1;">

### 応用: ルータにログイン

- 同じアカウントで**ネットワーク機器に SSH ログイン**
- 機器は **RADIUS** で認証を確認

</div>
</div>

**証明書 → アカウントとパスワード → Passkey か OTP → ネットワーク機器へ SSH ログイン**

---

# 2. 事前に用意するもの

<div class="flex fw">
<div style="--fw: 1;">

### 必要なもの

- ブラウザに入った **WIDE moCA クライアント証明書**
  - macOS はログインキーチェーン、Firefox は独自の証明書ストア
- ブラウザ: Safari、Chrome、Edge、Firefox
- **SSH クライアント**（`ssh` コマンド）
- 任意: Passkey 対応の端末、または認証アプリ

</div>
<div style="--fw: 1.2;">

### 証明書がそのまま ID になる

| 証明書の項目 | 例 | 何になるか |
|---|---|---|
| CN | `1234 Alice Example 01` | ユーザー名 `1234`、氏名 Alice Example |
| emailAddress | `alice@example.org` | メールアドレス（任意） |

</div>
</div>

---

# 3. 証明書でサイトを開く

<div class="flex fw">
<div style="--fw: 1;">

1. <https://auth.shikob.net/> を開く
2. サインインフォームの下、**First time here, or forgot your password?** の **Continue with your client certificate.** をクリック
   - `/if/flow/cert-onboarding/` を直接開いてもよい
3. ブラウザに聞かれたら **WIDE moCA 証明書**を選ぶ

<small>ほかのページでも証明書を聞かれることがあります。同じ証明書を選ぶか、キャンセルしてください。</small>

</div>
<div style="--fw: 1;">

![h:470](./x509-demo-login.png)

</div>
</div>

---

# 4. パスワードを設定する

<div class="flex fw">
<div style="--fw: 1;">

1. 画面に **Please set a password (required).** と表示される
2. **New password** と **Confirm new password** に入力
3. **Continue** をクリック

### パスワードについて

- **証明書なしでのサインイン**と、**ルータ（SSH）へのログイン**に使う
- **8 文字以上**。**`;` は使えない**（RADIUS で TOTP コードの区切りに使うため）。入れると画面で拒否される
- すでにパスワードがある人にはこの画面は出ず、今のパスワードがそのまま残る

</div>
<div style="--fw: 1;">

![h:490](./x509-demo-password.png)

</div>
</div>

---

# 5. Passkey か OTP を登録する（任意）

<div class="flex fw">
<div style="--fw: 1;">

- **Register a passkey**（既定）: Touch ID、Windows Hello、スマートフォン、セキュリティキー
- **Register an authenticator app (TOTP)**: QR コードを読み取り、6 桁のコードを入力
- **Skip for now**: あとから **Settings → Credentials** で登録できる

ここまで終わるとサインインした状態になります。

<small>TOTP を登録すると、Web のサインインでコードを聞かれます。RADIUS（SSH）ではパスワードの後ろにコードを付けます（8 を参照）。</small>

</div>
<div style="--fw: 1;">

![h:370](./x509-demo-mfa-choice.png)

</div>
</div>

---

# 6. 次回からのサインイン

<div class="flex fw">
<div style="--fw: 1;">

- ユーザー名 = CN の先頭の番号（`1234`）
- Web アプリ（OIDC、SAML）と機器（RADIUS、LDAP）で同じアカウントを使える
- 証明書はどのページでも任意。証明書なしでも常にサインインできる

</div>
<div style="--fw: 1.6;">

| 方法 | 操作 | 2 要素目 |
|---|---|---|
| Passkey | ユーザー名欄をクリックし、Passkey を選ぶ | なし（Passkey 自体が要素） |
| ユーザー名かメール＋パスワード | サインインフォームに両方を入力 | TOTP 登録済みなら聞かれる |
| クライアント証明書 | 証明書のリンク（3）から入り、**Skip for now** | なし（証明書自体が要素） |

</div>
</div>

---

<style scoped>pre { font-size: 0.62em; }</style>

# 7. SSH でルータにログイン（RADIUS）

<div class="flex fw">
<div style="--fw: 0.8;">

1. ユーザー名かメールアドレスを指定して `ssh` を実行
   - `ssh -o PubkeyAuthentication=no -l alice@example.org auth.shikob.net`
2. 初回はホスト鍵を確認して `yes`
3. 4 で設定したパスワードを入力（TOTP 登録済みなら 8 を参照）
4. `show users`、`show aaa servers`、`?` を試し、`exit` で終了

<small>TCP 22 で動く模擬ネットワーク機器です。Authentik に RADIUS で問い合わせ、`radius-users` のメンバー（オンボーディングで自動追加）だけを受け付けます。シェルは出ません。3 回間違えると切断されます。</small>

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

# 8. TOTP を登録したときの RADIUS パスワード

<div class="flex fw">
<div style="--fw: 1;">

パスワード、`;`、今の 6 桁コードを**続けて 1 つの文字列**で入力します。

| 設定 | パスワード入力欄 |
|---|---|
| TOTP なし | `MyPassw0rd` |
| TOTP 登録済み | `MyPassw0rd;123456` |

- TOTP 登録後は、パスワードだけでは拒否される
- コードは 1 回しか使えない。失敗したら新しいコードを待つ
- Passkey を登録してもこの形式は変わらない。変わるのは TOTP だけ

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

# 9. ヒント: 1Password CLI で password;code を作る

<div class="flex fw">
<div style="--fw: 1;">

1Password では、パスワードと今のコードをつなげたフィールドは作れません。RADIUS のパスワードはその場で組み立てます。

- `op read` でパスワードを取り出す
- `op item get --otp` で今のコードを取り出す
- SSH のパスワード入力欄に貼り付ける。値はどこにも保存されず、コマンドライン引数にも出ない

### エージェントごとに OTP を分ける

- 人、端末、エージェントごとに、**Settings → Credentials** で TOTP を別々に登録できる。どのコードでも通る
- 1 つを外すと、そのエージェントだけが使えなくなる

<small>保管庫名とアイテム名は例です。コードを間違えたら、次のコードまで（約 30 秒）待ってください。</small>

</div>
<div style="--fw: 1.2;">

```sh
# その場で 1 回
printf '%s;%s' \
  "$(op read 'op://Private/auth.shikob.net/password')" \
  "$(op item get 'auth.shikob.net' --otp)" | pbcopy
ssh -o PubkeyAuthentication=no 1234@auth.shikob.net

# 繰り返し使う（~/.zshrc）
radpw() {
  printf '%s;%s' "$(op read "op://Private/$1/password")" \
    "$(op item get "$1" --otp)"
}
radpw auth.shikob.net | pbcopy
```

</div>
</div>

---

# 10. パスワードを忘れたら、証明書で再設定

<div class="flex fw">
<div style="--fw: 1;">

1. サインイン画面の **Continue with your client certificate.** をクリックし、証明書を選ぶ
2. **Skip for now** を選ぶと、パスワードも TOTP コードも聞かれずにサインインできる
3. **Settings**（右上の歯車）→ **Change your password** → **Change password**
4. **Password** と **Password (repeat)** に新しいパスワードを入力。古いパスワードは聞かれない

<small>TOTP や Passkey を登録していても使えます。新しいパスワードは Web と RADIUS（SSH）に即座に反映され、TOTP と Passkey は登録されたまま残ります。</small>

</div>
<div style="--fw: 1.1;">

![w:560](./x509-demo-settings.png)

</div>
</div>

---

# 11. うまくいかないとき

| 症状 | 対処 |
|---|---|
| ブラウザが証明書を聞いてこない | ブラウザが使う証明書ストアに証明書が入っているか確認し、ブラウザを終了して開き直す |
| 証明書が拒否される | 受け付けるのは WIDE moCA 証明書だけ。その証明書を選ぶ |
| SSH で `Permission denied` | ユーザー名（CN の番号）かメールアドレスを確認。TOTP 登録済みなら `パスワード;コード` を新しいコードで |
| パスワードを聞かれる前に SSH が切れる | `-o PubkeyAuthentication=no` を付けて、手元の SSH 鍵が先に試されないようにする |
| Passkey の登録が cancelled / timed out になる | 以前のデモで作った `auth.shikob.net` の Passkey を端末やパスワードマネージャーから消して、やり直す |
