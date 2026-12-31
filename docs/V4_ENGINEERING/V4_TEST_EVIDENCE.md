# V4 Test Evidence

## Baseline (V3.3.5)
- Build APKs (release workflow) run 52907894768, commit `6ab52c16fc53a4fce86c7cdd798ee513846c02be`, tag `v3.3.5`: SUCCESS. https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52907894768
- DSP Verification run 52907860021, same commit: SUCCESS. https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/runs/52907860021
- Failed pre-fix run 52906959254 (90bd2b2): FAILURE, 52 passed / 3 failed (widget tests blocked by welcome dialog modal barrier; root cause fixed in 6ab52c1).
- Failed pre-fix run 52873653576 (5e9fd89): FAILURE, 51 passed / 4 failed.

## V4 runs
- None yet (this document will be updated with actual run IDs).

## V4 verification (v4-development)
- V4 Verification run 52911510697, commit `2b27079ad7b5cf3f5d1435f8f8ef2aa7dfae2f02` (v4-development): FAILURE (flutter analyze) — `dangling_library_doc_comments` in `lib/companion/domain/entities.dart:1`. Fixed in `9f4dffd`.
- V4 Verification run 52911722948, commit `9f4dffdd0a5b273afd765f7b587aa9d83eeffb1c`, v4-development: SUCCESS. `flutter analyze --no-pub`: "No issues found! (ran in 12.8s)". Playback regression guards: PASS. Delete regression guards: PASS. Release rules guard: PASS. Flutter tests: `+63: All tests passed!` (63 passed, 0 failed, 0 skipped) across 16 test files (`companion`, `cue`, `desktop_audio_filters`, `desktop_dsp`, `desktop_library`, `desktop_player`, `desktop_settings`, `desktop_track_table`, `desktop_updater`, `widget`, `online/jamendo_provider`, plus new `test/companion/companion_controller_test.dart`).
- V4 Verification run 52938715106, commit `ec612ae`, v4-development: SUCCESS. Analyzer clean; guards PASS; Flutter tests `+63: All tests passed!` (63 passed; new search normalization tests included).
- V4 Verification run 52939056701, commit `17ef54a`, v4-development: FAILURE. Flutter tests: `+79 -1: Some tests failed`. Failing test: `test/player/library_search_sort_test.dart: trackMatchesSearchQuery Arabic normalization applies to query and track fields`. Root cause: the test passed a raw Arabic query while the extracted predicate assumed a pre-normalized query. Fixed in `7324cc3` (query normalization moved inside the predicate).
- V4 Verification run 52939836431, commit `7324cc3`, v4-development: SUCCESS. Analyzer clean ("No issues found! (ran in 8.9s)"); guards PASS; Flutter tests `+84: All tests passed!` (84 passed, 0 failed, 0 skipped).
- V4 Verification run 52940313589, commit `e250c57`, v4-development: SUCCESS. Analyzer clean ("No issues found! (ran in 10.2s)"); guards PASS; Flutter tests `+88: All tests passed!` (88 passed, 0 failed, 0 skipped).
- V4 Verification runs 52940710303 (commit `81f1020`) and 52940987159 (commit `c1a3791`), v4-development: SUCCESS (docs-only follow-ups; analyzer clean, 88 tests passed, 0 failed).
- V4 Verification run 52947447139, commit `325a1f7`, v4-development: SUCCESS. Analyzer clean ("No issues found! (ran in 11.0s)"); guards PASS; Flutter tests `+94: All tests passed!` (94 passed, 0 failed, 0 skipped).
- V4 Verification run 52975960627, commit `f254f22`, v4-development: SUCCESS. Analyzer clean ("No issues found! (ran in 13.1s)"); guards PASS; Flutter tests `+96: All tests passed!` (96 passed, 0 failed, 0 skipped).
- V4 Verification run 52976254492, commit `c185fa7`, v4-development: SUCCESS. Analyzer clean ("No issues found! (ran in 8.9s)"); guards PASS; Flutter tests `+100: All tests passed!` (100 passed, 0 failed, 0 skipped).
- V4 Verification run 52976360435, commit `2d8d5e8`, v4-development: SUCCESS. Analyzer clean ("No issues found! (ran in 11.1s)"); guards PASS; Flutter tests `+105: All tests passed!` (105 passed, 0 failed, 0 skipped).
- V4 Verification run 52976645792, commit `e3cac49`, v4-development: SUCCESS. Analyzer clean ("No issues found! (ran in 10.4s)"); guards PASS; Flutter tests `+105: All tests passed!` (105 passed, 0 failed, 0 skipped).
- V4 Verification run 53009314865, commit `997bfb2`, v4-development: SUCCESS. Analyzer clean ("No issues found! (ran in 9.4s)"); guards PASS; Flutter tests `+110: All tests passed!` (110 passed, 0 failed, 0 skipped). Confirms MusicIsland widget + mounted Now Playing widget test slice.
