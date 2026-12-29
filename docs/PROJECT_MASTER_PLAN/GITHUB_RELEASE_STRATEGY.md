# GitHub Release Strategy (Future)

## Preconditions (all required before any release)
- Roadmap/quality verification complete for target scope.
- Explicit owner approval for release execution.
- Signing/release config verified unchanged and authorized.
- No secrets in repo/artifacts/logs.

## Release Prep Checklist
- Repository cleanup (no temp/debug artifacts).
- README update, screenshots, feature overview, compatibility, download instructions.
- Changelog/release notes prepared from evidence.
- Version/tag/SHA confirmed.
- Artifacts built and verified (only supported variants).
- SHA-256 checksums generated.

## Required Per Release
- Version number and Git tag.
- Source commit SHA.
- Release notes (features/fixes/known issues/compatibility/verification).
- Verified artifacts only.
- SHA-256 checksums.
- Build provenance/reference.

## Immutability Rules
- Never delete historical releases.
- Never silently replace old artifacts.
- Corrections: publish a new release/note; keep old record.

## Not Authorized Now
No APK/AAB build, no release publication/tagging for production, no deployment.
