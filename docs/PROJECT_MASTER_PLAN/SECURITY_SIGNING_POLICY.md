# Security & Signing Policy

## Absolute Rules
- Never publish keystore files, signing passwords, private keys, tokens, API secrets, credentials, or private env files.
- Never print secrets in logs, CI output, docs, release notes, or commits.
- Existing signing identity must remain stable.
- Never regenerate/replace signing key without explicit owner authorization.
- Never change application ID.

## Pre-Release Secret Scan (future)
- Scan working tree and staged diff for keystore/key/token patterns.
- Verify `.gitignore` covers sensitive files.
- Confirm no secrets in workflow logs/artifacts.

## CI Secrets
- Store in GitHub encrypted secrets / protected environments.
- Least privilege; rotate on suspicion.
- No secrets in fork PR contexts.

## Incident Response
If secret exposure suspected: stop release, rotate/revoke credential, assess impact, document, get owner authorization before key-related actions.
