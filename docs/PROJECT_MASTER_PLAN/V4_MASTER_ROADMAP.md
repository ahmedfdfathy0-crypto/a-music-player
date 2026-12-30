# V4 Master Roadmap (Phase 00)

## Goal
Deliver A Music Generation 4 as a stable, polished Android music player with a fully integrated optional Companion, without regressing playback/DSP/local library.

## Baseline
- Published: `v3.3.2` (`3.3.2+69`), tag `v3.3.2`, commit `9cd994aea1e6de5780add4077023ffcbc324d52e`.
- Branch: `dsp-verification`. Latest docs HEAD at plan start: `9487f999ad41e4a277d33e745e38fbe554004d06`.
- Frozen: DSP, signing/app identity, Online Music feature expansion.

## Prioritization
- **P0** Critical foundation/stability/protection
- **P1** Core user experience
- **P2** Major V4 features
- **P3** Advanced enhancements
- **P4** Deferred/optional

## Phase map

| Phase | Priority | Objective | Key dependencies | Exit criteria / acceptance |
|---|---:|---|---|---|
| 00 Audit & Master Roadmap | P0 | Inspect code/docs/CI and produce evidence-based roadmap | none | Docs created, repo state verified, no source/version/release changes. |
| 01 Core Player Foundation & Critical UX | P0/P1 | Fix confirmed player/library UX defects, stabilize state flows, unify loading/empty/error states | Phase 00 | Targeted fixes + tests; no playback/DSP regressions; docs updated. |
| 02 Local Library Improvements | P1 | Improve scan/search/filter/sort/playlists/favorites/metadata flows with regression tests | 01 | Library behaviors verified by tests/static checks; no ID/persistence migration breakage. |
| 03 Now Playing & Playback Experience | P1 | Polish Now Playing/mini-player/queue/controls consistency and accessibility | 01-02 | No queue/state desync; RTL/font/accessibility pass; playback tests pass. |
| 04 Advanced Player Features | P2 | Consolidate sleep timer/crossfade/speed/queue persistence/history/bookmarks where safe | 01-03 | Feature flags/settings consistent; device QA checklist completed. |
| 05 Companion Architecture & Asset Foundation | P0/P2 | Add isolated companion domain/data/controller skeleton + bundled default asset + settings schema | 00, 01 settings patterns | Feature disabled by default; no playback impact; unit tests for state/validation. |
| 06 In-App Companion | P2 | Render companion in-app with idle/welcome/tap/long-press/drag basics | 05 | Enable/disable works; no jank/crash; playback unaffected. |
| 07 Companion Customization & Interactions | P2 | Name/color palettes/size/opacity/motion/preview/reset/context actions | 06 | Settings persist; preview/live apply; RTL/accessibility pass. |
| 08 Character Library & Free Store | P3 | Local character management + safe pack install/update/remove; store only if safe source approved | 05-07 | Pack validation blocks unsafe files/code; no paid UI; offline default works. |
| 09 Companion Music Reactions & Performance | P2 | Playback-event reactions, cooldown/priority, power modes, perf instrumentation | 03, 06 | No audio interruption; low-end mode throttles animations; tests pass. |
| 10 Optional Floating Companion | P4 | Overlay companion outside app (explicit permission) | 06,09, Android overlay audit | Disabled by default; permission-gated; immediate hide; no overlays abuse. |
| 11 Accessibility, Security & Localization | P1/P2 | AR/EN, screen reader, touch targets, font scale, privacy/security hardening | all feature phases | Accessibility checklist pass; no secrets/unsafe pack execution. |
| 12 Full Integration, Regression & V4 Stabilization | P0 | End-to-end QA, regression fixes, release readiness docs (no release unless authorized) | all | Test matrix completed; blocking defects closed/documented; owner go/no-go package. |

## P0–P4 Phased Roadmap with Classifications

| Phase | Priority | Classification | Objective | Exit Criteria |
|---|---:|---|---|---|
| 00 | P0 | existing | Audit & roadmap production with evidence-based classifications | Docs created, repo verified, no source/version changes; all six Phase 00 docs complete. |
| 01 | P0/P1 | partial | Core player foundation & critical UX fixes | Targeted fixes; no playback/DSP regressions; docs updated with classifications; git diff --check PASS. |
| 02 | P1 | partial | Local library improvements | Library behaviors verified; no ID/persistence breakage; tests added for touched flows. |
| 03 | P1 | partial | Now Playing & playback experience polish | No queue/state desync; RTL/font/accessibility pass; playback tests pass. |
| 04 | P2 | needs-verification | Advanced player features | Feature flags consistent; device QA checklist completed; runtime validation. |
| 05 | P0/P2 | needs-verification | Companion architecture skeleton | Feature disabled by default; no playback impact; unit tests for state/validation. |
| 06-12 | P2/P3/P4 | defective (planned, not started) | In-app/floating companion, accessibility | Companion on/off works; no jank/crash; accessibility checklist; companion tests NOT EXECUTED. |

## Recommended sequence (actual)
1. Phase 01 (P0/P1) before Companion code.
2. Phase 02/03 in parallel only where files do not conflict.
3. Phase 05 before any Companion UI.
4. Phase 06 -> 07 -> 09 for in-app Companion MVP.
5. Phase 08 only with approved safe catalog/source.
6. Phase 10 last (highest Android policy/runtime risk).
7. Phase 11 continuous, final gate at 12.

Rationale: current core player has large monolith/risk areas; Companion must not destabilize playback. Overlay/floating has highest permission/background risk.

## Deferred (explicit)
- Online Music Phase 04+ (Jamendo playback enablement, Internet Archive, providers, downloads/offline caching) — deferred until post-V4 core stabilization and owner approval.
- V4 release build/publish tasks — only by explicit owner authorization per release.

## Owner decisions needed before implementation
1. Approve Phase 01 scope from this roadmap.
2. Confirm Companion MVP scope (in-app only first; floating deferred?).
3. Provide/confirm authoritative Companion spec file location in repo (copied now; confirm acceptance).
4. Confirm character asset source/license and whether store is local-only or remote catalog.
5. Confirm whether V4 versioning remains unchanged during development (recommended) until release authorization.

## Phase acceptance criteria (global)
- No DSP/playback architecture/local library regressions.
- No version/signing/appId/release-config changes without authorization.
- Tests added/updated for touched behavior; unrun tests marked NOT EXECUTED.
- Docs/IMPLEMENTATION_STATUS updated per phase with evidence.
