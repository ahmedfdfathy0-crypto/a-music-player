# V4 Acceptance Matrix (initial)

| Phase | Requirement (source) | Status | Evidence | Notes |
|---|---|---|---|---|
| 00 | Audit & roadmap/docs exist | SOURCE_ONLY/PARTIAL | `docs/PROJECT_MASTER_PLAN/V4_*` present | roadmap/specs exist; not a runtime acceptance |
| 01 | Core player foundation / critical UX | PARTIAL | `docs/PROJECT_MASTER_PLAN/V4_PHASE_01_STATUS.md`, V3.3.5 fixes, CI green for v3.3.5 | device/runtime validation NOT EXECUTED; stale env notes updated in practice by v3.3.5 release |
| 02 | Local library improvements | NOT_STARTED (V4-specific) | none | depends on Phase 01 acceptance/evidence |
| 03 | Now Playing & playback experience | PARTIAL (existing UI exists) | source exists | needs V4 acceptance evidence |
| 04 | Advanced player features | PARTIAL | existing sleep timer/crossfade/speed code paths exist | runtime/device verification pending |
| 05 | Companion architecture & asset foundation | NOT_STARTED (scaffold preserved only) | preserved files on `origin/v4-preservation` | scaffold not integrated/tested |
| 06 | In-app companion | NOT_STARTED | no integrated feature | |
| 07 | Companion customization/interactions | NOT_STARTED | | |
| 08 | Character library & free store | NOT_STARTED | | |
| 09 | Companion music reactions & performance | NOT_STARTED | | |
| 10 | Optional floating companion | DEFERRED_BY_SPEC (permission/policy risk) | roadmap states deferred/last | explicit permission needed before overlay work |
| 11 | Accessibility/security/localization | PARTIAL | some localization/a11y exists | needs full pass |
| 12 | Full integration/regression/V4 stabilization | NOT_STARTED | | no V4 release authorized |
