# Play Console — App access (FitFlow)

Preencha o formulário **App access** em inglês. Credenciais em `.env.local` (`PLAYSTORE_REVIEW_*`).

## Name (up to 60 characters)

```
Gym manager admin - JOHN TOP TEAM demo
```

## Email and password

| Field | Value |
|-------|-------|
| Email | `gabrielsantosoficial77+playstore@gmail.com` |
| Password | `PLAYSTORE_REVIEW_PASSWORD` in `.env.local` (local only, do not commit) |

## Other information (up to 500 characters)

```
How to sign in:
1. Open the FitFlow app.
2. Tap "I already have an account".
3. Enter the email and password above.
4. The app automatically links to the demo gym "JOHN TOP TEAM".

No 2FA, QR codes, location lock, or paid subscription required. Google Sign-In is disabled—use email and password only. Biometric login is optional and can be skipped.

After login, reviewers have full manager access: dashboard, members, classes, finance, store, and marketing.
```

## Checkbox

Check: **"The login details in this declaration provide full access to all app features..."** — the review account is **admin** on the demo Unidade.

## Related URLs (other Play Console fields)

| Field | URL |
|-------|-----|
| Privacy policy | `https://www.fightflowtm.com.br/privacidade` |
| Account deletion | `https://www.fightflowtm.com.br/privacidade#exclusao` |

## Local commands

```bash
# Provision review admin on dev Convex (ctjhowntopteam)
pnpm playstore:review:setup

# Verify email/password login (same backend as internal test AAB)
pnpm playstore:review:test-login
```

**Note:** The current internal-test AAB points to dev Convex (`brave-tiger-480`). When you ship production builds, recreate the review account on production and update Play Console credentials.
