# V4 Blockers

| Blocker | Affected phase | Evidence | Dependency | Safe workaround | User action required | Status |
|---|---|---|---|---|---|---|
| No local Flutter/Dart/Android SDK | all runtime verification | `flutter`/`dart`/`gradle`/`adb` missing | toolchain | use GitHub Actions CI for analyze/tests/build | no (unless local SDK desired) | OPEN |
| No physical Android device | Phase 01/12 device acceptance | no adb/device | hardware | keep device checklist/manual validation pending | yes for real device validation | OPEN |
| `main` diverged/stale | release-line reconciliation | `main` vs `dsp-verification` diverged | git history | do not merge blindly; keep V4 on `v4-development` | decision/review later | OPEN |
| Independent signature fingerprint not extracted | V3 follow-up / release confidence | no apksigner/build-tools locally | Android build-tools | run read-only apksigner check when available | no | OPEN |
| Companion spec is broad; preserved source is scaffold only | Phase 05-10 | preserved 3 files only | product/implementation | implement incrementally by roadmap, no fake completion | no | OPEN |
