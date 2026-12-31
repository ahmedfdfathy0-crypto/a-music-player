# V4 Acceptance Matrix (initial)

| Phase | Requirement (source) | Status | Evidence | Notes |
|---|---|---|---|---|
| 00 | Audit & roadmap/docs exist | SOURCE_ONLY/PARTIAL | `docs/PROJECT_MASTER_PLAN/V4_*` present | roadmap/specs exist; not a runtime acceptance |
| 01 | Core player foundation & critical UX | PARTIAL | `docs/PROJECT_MASTER_PLAN/V4_PHASE_01_STATUS.md`, V3.3.5 fixes, CI green for v3.3.5 | device/runtime validation NOT EXECUTED; acceptance table in `V4_PHASE_01_ACCEPTANCE.md` |
| 02 | Local library improvements | PARTIAL (search/sort/filter slice extracted + tested; scan/refresh/delete covered by existing desktop_library tests; favorites/playlists dedicated tests still pending) | `test/player/normalize_search_query_test.dart`, `test/player/library_search_sort_test.dart`, `test/desktop_library_test.dart` | scan/refresh/delete/missing-file behavior covered by existing tests; favorites/playlists dedicated tests pending |
| 03 | Now Playing & playback experience | PARTIAL (duration/position/slider max helpers used by production; empty-state localized; full metadata/artwork/seek/transport/widget integration pending) | `test/player/now_playing_state_test.dart`, `lib/player/player_home_state.dart` | needs broader widget/integration/device evidence |
| 04 | Advanced player features | PARTIAL | existing sleep timer/crossfade/speed code paths exist | runtime/device verification pending |
| 05 | Companion architecture & asset foundation | PARTIAL (domain/controller skeleton + AppSettings persistence field + tests; no UI/assets/live adapter) | `lib/companion/*`, `test/companion/*`, `lib/app/app_models.dart` | persistence wired into AppSettings schema; no production UI/asset/live playback adapter |
| 06 | In-app Companion | NOT_STARTED | no integrated feature | |
| 07 | Companion customization & interactions | NOT_STARTED | | |
| 08 | Character Library & Free Store | NOT_STARTED | | |
| 09 | Companion Music Reactions & Performance | NOT_STARTED | | |
| 10 | Optional floating companion | DEFERRED_BY_SPEC (permission/policy risk) | roadmap states deferred/last | explicit permission needed before overlay work |
| 10b | In-app Music Island 2.0 (pulse/island surface) | PARTIAL (settings/studio exist; playback-driven rendering NOT implemented) | `docs/V4_ENGINEERING/V4_PULSE_ISLAND_PLAN.md` | spec: docs/PROJECT_MASTER_PLAN/MUSIC_ISLAND_2.0.md |
| 11 | Accessibility/security/localization | PARTIAL | some localization/a11y exists | needs full pass |
| 12 | Full integration/regression/V4 stabilization | NOT_STARTED | | no V4 release authorized |
