# V3 Release Baseline — v3.3.5

## Publication (verified)
- Version: `3.3.5+72` (`pubspec.yaml`)
- Release tag: `v3.3.5` (annotated, remote)
- Release tag target (commit): `6ab52c16fc53a4fce86c7cdd798ee513846c02be`
- Engineering branch: `dsp-verification` (HEAD/remote same at release time)
- Main status: `origin/main` = `d62ac51381b21e6f9524eb7ccda073845f23fa64` (stale/diverged; NOT merged/modified)
- GitHub Release: `https://github.com/ahmedfdfathy0-crypto/a-music-player/releases/tag/v3.3.5`
- Release name: `v3.3.5`
- Published: `2026-12-31T05:34:21Z` (not draft, not prerelease)
- Release workflow run (success): `https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52907894768` (build-apk.yml, push tag v3.3.5)

## APK assets (GitHub release, verified present)
| Asset | Size (bytes) | SHA-256 (GitHub asset digest) |
|---|---:|---|
| `app-arm64-v8a-release.apk` | 30722794 | `63d9898acbfa477ed41c626a892e7a1b39dbc12c87ce376c42bc8e25214048cf` |
| `app-armeabi-v7a-release.apk` | 28015158 | `847c7470967a066d2b117cc24a10ef5b951eb9fb671a7106b6dde9598f699de0` |
| `app-release.apk` | 72050780 | `77ecb819bc3474f038da5a6ac3f8756f5f2b436e7154ecc801e343c957a1e972` |
| `app-x86_64-release.apk` | 31958542 | `8c07abd94cbb0a8e0b6a8ad7bc2834c054ea332caac1f8bca538e0c23a254e88` |

## Signing / identity
- ApplicationId/namespace: unchanged (`com.a.musicplayer` / existing Android config). No identity change.
- Signing: release workflow uses existing configured secret-based signing (`KEYSTORE_BASE64` / key alias/password secrets) when present; same workflow used for published v3.3.4. No keys generated/replaced/printed. Local apksigner verification: NOT EXECUTED (Android build-tools not installed in this environment). Build+publish workflow completed successfully.
- DSP/playback engine: unchanged (no DSP algorithm changes, no ExoPlayer replacement, no second playback engine).

## Verification evidence
- DSP Verification CI: PASS on fix commits (`52907860021` for `6ab52c1`, `52906917967` for `90bd2b2`).
- Build APK release workflow: PASS `52907894768` for tag `v3.3.5` / commit `6ab52c1`.
- Widget/Flutter tests: executed in CI (build-apk workflow); previous failing run `52906959254` showed 52 passed / 3 failed before welcome-dialog mock fix; final release run succeeded (all configured gates passed).
- Blocker fixes included: mock `isWelcomeSeen=true` in widget test to avoid modal welcome barrier blocking taps; stable NavigationRail icon taps + vertical scrollable selector; install `libmpv-dev` in CI for desktop player tests.
- Local Flutter/Dart/Android SDK: unavailable in this environment.
- Physical device verification: NOT EXECUTED.

## Known limitations
- `main` branch remains stale/diverged from dsp-verification release line (reconciliation pending; no blind merge).
- Physical-device playback/audio/Bluetooth/lockscreen verification not executed in this environment.
- V4 work (Companion, Pulse Island, Phase 01+ remaining) not part of this V3 release; recovered V4 source preserved on `v4-preservation` branch.
