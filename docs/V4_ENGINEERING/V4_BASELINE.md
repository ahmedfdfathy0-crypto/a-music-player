# V4 Baseline

## Frozen V3 baseline (verified)
- Published V3 release: `v3.3.5+72` (GitHub release published 2026-12-31)
- V3 tag: `v3.3.5` -> `6ab52c16fc53a4fce86c7cdd798ee513846c02be`
- V3 release CI: build-apk run `52907894768` SUCCESS; DSP verification `52907860021` SUCCESS
- V3 tag ancestry in development line: YES (`git merge-base --is-ancestor 6ab52c1 origin/dsp-verification`)

## V4 development baseline
- Development branch: `v4-development` (created from `dsp-verification` at `b36babcb681d577ea471a6d8f58068fa4492a9b1`)
- Starting V4 SHA: `b36babcb681d577ea471a6d8f58068fa4492a9b1`
- Preservation branch: `origin/v4-preservation` -> `87bfdf351b6ea2422f9dd4119a7b28f34e29158e`
- `main`: `d62ac51381b21e6f9524eb7ccda073845f23fa64` (stale/diverged, untouched)

## Frozen / protected
- ApplicationId/namespace: `com.a.musicplayer` unchanged
- Signing identity/config: unchanged (no key changes)
- DSP algorithms/native DSP core: unchanged
- Playback engine: Media3/ExoPlayer (no replacement, no second engine)
- V3.3.5 tag/release: unchanged

## Known environment (this session)
- Flutter/Dart/Android SDK/Gradle/apksigner/adb: NOT AVAILABLE locally
- Java/python3/rg/jq/gh/git: available
- CI (GitHub Actions): available
- Physical device: NOT AVAILABLE

## Known verification limits
- Independent APK signature fingerprint extraction: NOT EXECUTED
- Physical Android runtime/device verification: NOT EXECUTED
- Local Flutter analyze/tests: NOT EXECUTED
