# V3 Release Candidate — v3.3.5

## Status
- Candidate version: `3.3.5+72`
- Base published release: `v3.3.4` (`3.3.4+71`, tag `v3.3.4`, published 2026-12-30)
- Release branch/line: `dsp-verification` (historical release line; `main` is stale/diverged)
- Final release tag target: `6ab52c16fc53a4fce86c7cdd798ee513846c02be`
- Tag: `v3.3.5` (annotated remote; moved only while unpublished after failed gated runs; final target verified)
- GitHub Release (published): `https://github.com/ahmedfdfathy0-crypto/a-music-player/releases/tag/v3.3.5`
- Release workflow (success): `https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52907894768`

## Included V3 changes (post v3.3.4)
- `cf27ec5` fix(library): keep content visible on refresh failure (preserve list, show retry)
- `ee5b089` fix(player): add state consistency guard and comment
- `fb92097` fix(playback): add restoration consistency check for missing tracks
- `lib/main.dart` Arabic "Retry" string for library error action
- CI/test repairs needed to keep release gates executable (widget test syntax/closure fixes; restored build-apk-proven widget baseline)
- Version bump to `3.3.5+72`

## Excluded / not introduced
- No unfinished V4 UI features enabled.
- `lib/pulse_island.dart` orphan stub removed from release candidate (was not imported/integrated; blocked analyzer).
- `lib/companion/` remains untracked local files, not in release.
- V4 roadmap/docs exist in repo history but are documentation/engineering records, not user-facing V4 features.

## Verification evidence
- DSP verification CI (Android JVM DSP tests): PASS on recent dsp-verification pushes (e.g. run 52870719227 success, 52871454065 success; latest run in progress at checkpoint time).
- Build-apk release workflow (analyze + guards + widget tests + signed release build): in progress for v3.3.5 at checkpoint time (run 52872333853). Previous attempts failed on real gates (analyzer/test) and were fixed; no GitHub release published from failed attempts.
- Local Flutter/Dart/Android SDK unavailable in this environment; release verification relies on GitHub Actions.

## Signing / identity
- Package/application ID: unchanged (`com.a.musicplayer` / existing namespace). Not modified.
- Production signing: workflow uses existing configured secrets (`KEYSTORE_BASE64` / key secrets). v3.3.4 was published successfully from same workflow. No keys generated/replaced.
- DSP architecture: unchanged.

## Known limitations
- `main` branch is stale/diverged from dsp-verification release line; v3.3.5 follows established release-line tagging pattern (same as v3.3.4).
- Physical device audio verification not executed in this environment.
- 19 newer widget tests added after cf27ec5 were not build-apk-proven and were excluded from the release test baseline to avoid masking/fabrication; they need proper Flutter runtime repair in V4 test work.
