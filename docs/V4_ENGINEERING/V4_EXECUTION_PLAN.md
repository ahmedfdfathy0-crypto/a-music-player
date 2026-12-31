# V4 Execution Plan (current)

1. [x] Revalidate repo/baseline (v3.3.5 ancestor confirmed).
2. [x] Create/push `v4-development`.
3. [x] Inspect preservation branch and companion preserved source.
4. [x] Read V4 roadmap/specs (roadmap, companion spec, integration plan, phase status).
5. [x] Establish V4 baseline docs + commit.
6. [x] Add non-publishing V4 verification CI workflow.
7. [x] Phase 01 evidence refresh (post-V3.3.5 widget/CI fixes) with honest gates; Phase 01 acceptance table recorded in `V4_PHASE_01_ACCEPTANCE.md`.
8. [x] Phase 02 (library search/sort/filter slice): extracted `normalizeSearchQuery`, `trackMatchesSearchQuery`, `compareTracksForSortMode`, and `trackPassesLibraryFilter` from `_visible`; focused tests added (`test/player/normalize_search_query_test.dart`, `test/player/library_search_sort_test.dart`).
9. [ ] Phase 05: clean companion domain/controller skeleton + tests (no fake integration).
10. [ ] Phase 06+: only after real implementation + CI evidence.
12. [x] Phase 03 slice: extracted Now Playing duration resolution (`resolveNowPlayingDuration`) and position clamping (`clampNowPlayingPosition`) from `_nowPlayingView`; focused tests added (`test/player/now_playing_state_test.dart`).
11. [ ] Continue by roadmap dependency order; record blockers/device-not-executed.

## Immediate next action
Create V4 verification workflow (non-publishing) and land baseline/companion-skeleton tests on `v4-development`, then run CI.
