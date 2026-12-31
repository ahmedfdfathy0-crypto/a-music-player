# V4 Phase 01 Acceptance (Core Player Foundation & Critical UX)

Scope source: `docs/PROJECT_MASTER_PLAN/V4_MASTER_ROADMAP.md`, `V4_CORE_PLAYER_AUDIT.md`, `V4_PHASE_01_STATUS.md`, actual source under `lib/`.

Status vocabulary: SOURCE_INSPECTED, SOURCE_IMPLEMENTED, TEST_WRITTEN, TEST_EXECUTED, CI_VERIFIED, DEVICE_VALIDATED, DEVICE_VALIDATION_PENDING, NOT_APPLICABLE.

## Criterion audit table

| # | Criterion (source) | Source implementation | Automated coverage | CI evidence | Device requirement | Status |
|---|---|---|---|---|---|---|
| 1 | Auto Next must not be broken by transition gain reset / silent auto-next | `lib/player/player_home_state.dart` transition reset + `scripts/check_playback_guards.sh` (transitionGain reset, fade-in suppression for transitioned item, sleep pause-at-end sync) | static guard assertions | local: PASS; CI step "Playback regression guards" PASS | audible timing on device | SOURCE_INSPECTED / CI_VERIFIED / DEVICE_VALIDATION_PENDING |
| 2 | Crossfade / gapless settings behavior preserved | existing crossfade code paths, settings keys unchanged | static guard assertions | local: PASS; CI PASS | audible behavior on device | SOURCE_INSPECTED / CI_VERIFIED / DEVICE_VALIDATION_PENDING |
| 3 | Sleep timer vs auto-next / pause-at-end interaction preserved | existing sleep timer code + guard assertions | static guard assertions | local: PASS; CI PASS | device QA | SOURCE_INSPECTED / CI_VERIFIED / DEVICE_VALIDATION_PENDING |
| 4 | Song actions bottom-sheet clipping fixed | bounded-height scrollable bottom sheet in player state UI | widget tests (tap flows) | CI Flutter tests PASS | manual scroll/large-text QA on device | SOURCE_IMPLEMENTED / CI_VERIFIED / DEVICE_VALIDATION_PENDING |
| 5 | MediaStore delete flow hardened for API 30+ system delete result | delete result handling in player state + `scripts/check_delete_guards.sh` | delete guard assertions + widget delete test | local: PASS; CI: Delete regression guards PASS | delete behavior on device | SOURCE_INSPECTED / CI_VERIFIED / DEVICE_VALIDATION_PENDING |
| 6 | `_play()` index guard: track not in visible queue => no `playQueue` call | `lib/player/player_home_state.dart` `_play()`: `final index = queue.indexOf(track); if (index < 0) return;` | none (channel-mock dependent) | NOT EXECUTED | — | SOURCE_IMPLEMENTED / TEST_WRITTEN_NOT_EXECUTED |
| 7 | Playback restoration must not restore a track missing from the library | `_refreshState()` missing-track check (keeps current track; does not force index reset) | none (device/state dependent) | NOT EXECUTED | runtime/device QA | SOURCE_IMPLEMENTED / TEST_WRITTEN_NOT_EXECUTED |
| 8 | `PLAYER_NOT_READY` startup retry (max 5 attempts, backoff 400ms*(attempt+1)) | `_play()` retry loop | none (channel-mock dependent) | NOT EXECUTED | — | SOURCE_IMPLEMENTED / TEST_WRITTEN_NOT_EXECUTED |
| 9 | Library refresh failure preserves existing content; error state offers Retry | `_loadLibrary()` PlatformException/MissingPluginException handling (keeps content visible); error UI has Retry button calling `_loadLibrary(force: true)`; empty state has "Rescan library" action | existing library/widget tests | CI Flutter tests PASS | device QA | SOURCE_IMPLEMENTED / CI_VERIFIED / DEVICE_VALIDATION_PENDING |
| 10 | Search query normalization contract (lowercase/trim/collapse-whitespace, Arabic diacritic strip, letter-variant fold) | extracted top-level `normalizeSearchQuery` in `lib/player/player_home_state.dart`; `_normSearch` delegates to it | `test/player/normalize_search_query_test.dart` (5 tests) | CI (runs 52938715106, 52939836431: +63/+84 all passed) | — | SOURCE_IMPLEMENTED / CI_VERIFIED |
| 11 | No version/signing/appId/DSP changes; V3.3.5 frozen | verified baseline docs | static guard scripts | local PASS; CI PASS | — | SOURCE_INSPECTED / CI_VERIFIED |
| 12 | CI executes widget tests (blocking, no continue-on-error) | `.github/workflows/v4-verification.yml` (analyze + guards + flutter test) | full suite via CI | CI SUCCESS (63→84→88 tests) | — | SOURCE_IMPLEMENTED / CI_VERIFIED |
| 13 | Initial loading state | `_loading` flag + `_librarySkeleton()` in library UI | none specific | NOT EXECUTED | — | SOURCE_IMPLEMENTED / TEST_WRITTEN_NOT_EXECUTED |
| 14 | Empty library state (message + Rescan action) | `_empty(...)` with "No music found on this device..." and Rescan button | existing widget tests | CI PASS | — | SOURCE_IMPLEMENTED / CI_VERIFIED |
| 15 | Queue/index consistency after removal (removal before current shifts index) | existing behavior validated by `test/desktop_player_test.dart` ("removing an entry before the current one shifts the index with it") | that test | CI PASS | — | SOURCE_IMPLEMENTED / CI_VERIFIED |
| 16 | Track deleted while selected stops playback and refreshes library | `_deleteTrack()`: toggles play off if current track deleted; `deleteTrack` native call; `_loadLibrary(force: true)` refresh | none specific (channel-mock dependent) | NOT EXECUTED | device QA | SOURCE_IMPLEMENTED / TEST_WRITTEN_NOT_EXECUTED |
| 17 | Disposal cleanup (timers, observers) | `dispose()` cancels `_ticker`, `_updateTimer`, `_updatePoll`, `_updateInterval`, `_lyricsTimer`, `_desktopSaveTimer`; removes settings listener and binding observer | none specific | NOT EXECUTED | — | SOURCE_IMPLEMENTED / TEST_WRITTEN_NOT_EXECUTED |
| 18 | Repeated initialization / repeated refresh does not duplicate library entries | `_loadLibrary` guard `if (_tracks.isEmpty) setState(() => _loading = true)`; native scan dedup | none specific | NOT EXECUTED | — | SOURCE_INSPECTED / TEST_WRITTEN_NOT_EXECUTED |

## Phase 01 status summary

- Source fixes present: auto-next/transition gain, menu clipping, delete API 30+ handling, library retry, `_play()` index guard, restoration missing-track check, search normalization extraction, loading skeleton, error/empty states with actions.
- Executed evidence: static guards PASS; V4 Verification run 52911722948 SUCCESS (analyzer "No issues found!", 63/63 tests); run 52938715106 SUCCESS (63 tests); run 52939836431 SUCCESS (84 tests).
- NOT EXECUTED (honest limits): runtime/device QA for playback behaviors (auto-next timing, crossfade audibility, sleep timer, delete on device, restoration, retry, index guard via channel, disposal), widget tests specifically for loading/error states, track-deleted-while-selected.
- Phase 01 overall: PARTIAL — code improvements valid and advanced acceptance criteria; runtime/device validation pending.
