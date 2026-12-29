# Build & CI/CD Pipeline (Future Design)

## Status
Design only. **Not activated/implemented as release workflow in this mission.**

## Proposed Stages
1. Trigger (authorized branch/tag/manual dispatch).
2. Checkout exact source commit; record SHA.
3. Validate repo state (no secrets, clean expected inputs).
4. Format/static analysis.
5. Automated tests (unit/widget/integration/native as available).
6. Build supported ABI variants (matrix).
7. Monitor jobs; capture logs on failure.
8. Verify APKs (existence, signature metadata where appropriate, size sanity).
9. Generate SHA-256 checksums.
10. Upload artifacts for review.
11. **Manual approval gate** before publication.
12. Publish release only after approval.

## Failure Handling
- Failed variant != success; no partial "complete" release.
- Retry only after root-cause review.
- Preserve logs/artifacts for diagnosis.

## Security
- Use GitHub secrets/secure env for signing; never print secrets.
- No keystore in repo.
- Pin/verify critical actions where practical.

## Non-Goals Now
No workflow activation, no release build, no publication.
