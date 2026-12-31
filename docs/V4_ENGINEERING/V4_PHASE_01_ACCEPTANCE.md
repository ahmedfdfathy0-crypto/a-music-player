# V4 Phase 01 Acceptance (Core Player Foundation & Critical UX)

Scope source: `docs/PROJECT_MASTER_PLAN/V4_MASTER_ROADMAP.md`, `V4_CORE_PLAYER_AUDIT.md`, `V4_PHASE_01_STATUS.md`.

| # | Requirement (source) | Source implementation | Existing test | Evidence | Remaining work |
|---|---|---|---|---|---|
| 1 | Auto Next must not be broken by transition gain reset / silent auto-next | `lib/player/player_home_state.dart` transition reset + `scripts/check_playback_guards.sh` (transitionGain reset, fade-in suppression for transitioned item, sleep pause-at-end sync) | static guard script | PASS (local) | none (guarded) |
| 2 | Crossfade / gapless settings behavior preserved | existing crossfade code paths, settings keys unchanged | static guard script | PASS (local) | runtime/device QA pending |
| 3 | Sleep timer vs auto-next/pause-at-end interaction preserved | existing sleep timer code + guard assertions | static guard script | PASS (local) | device QA pending |
| 4 | Song menu bottom-sheet clipping fixed | bounded-height scrollable bottom sheet in player state UI | widget tests (tap flows) | PASS in V4 Verification run 52911722948 | manual scroll QA pending |
| 5 | MediaStore delete flow hardened for API 30+ system delete result | delete result handling in player state + `scripts/check_delete_guards.sh` | delete guard script + widget delete test | PASS (local + CI) | device QA pending |
| 6 | Player state consistency: index guard in `_play()` (track not in visible queue => no `playQueue` call) | `lib/player/player_home_state.dart` `_play()` (`index < 0` return) | new focused unit test (search refactor session) | PASS in V4 Verification run 52911722948 (63 tests) | device QA pending |
| 7 | Playback restoration must not restore a track missing from the library | `_refreshState()` missing-track check (keeps current track, does not reset index) | none (device-dependent) | NOT EXECUTED | runtime/device QA pending |
| 8 | `PLAYER_NOT_READY` startup retry behavior (max 5 attempts, backoff) | `_play()` retry loop (400ms * (attempt+1)) | none (channel-mock dependent) | NOT EXECUTED locally | device QA pending |
| 9 | Library refresh failure preserves existing content; error state offers Retry | `_loadLibrary()` PlatformException/MissingPluginException handling + localized Retry | widget/library tests | PASS in V4 Verification run 52911722948 | device QA pending |
| 10 | Search query normalization contract (lowercase/trim/collapse-whitespace, Arabic diacritic strip, letter-variant fold) | extracted top-level `normalizeSearchQuery` in `lib/player/player_home_state.dart`; `_normSearch` delegates to it | new `test/player/normalize_search_query_test.dart` (5 tests) | PASS in V4 Verification run 52911722948 (63 tests) | — |
| 11 | No version/signing/appId/DSP changes; V3.3.5 frozen | verified baseline docs | static guard scripts | PASS | — |
| 12 | CI executes widget tests (blocking, no continue-on-error) | `.github/workflows/v4-verification.yml` (analyze + guards + flutter test) | full suite | PASS (run 52911722948) | — |

## Phase 01 status summary
- Source fixes present: auto-next/transition gain, menu clipping, delete API 30+ handling, library retry, `_play()` index guard, restoration missing-track check, search normalization extraction.
- Executed evidence: static guards PASS; V4 Verification run 52911722948 SUCCESS (analyzer "No issues found!", 63/63 Flutter tests passed).
- NOT EXECUTED (honest limits): runtime/device QA for playback behaviors (auto-next timing, crossfade audibility, sleep timer, delete on device, restoration, retry), independent device validation.
