# V4 Changelog (development)

## Unreleased (v4-development)
- Established V4 engineering baseline docs and branch from frozen V3.3.5 baseline.
- Preserved/reviewed companion scaffold source (no fake integration).
- Added non-publishing `V4 Verification` workflow (analyze + guards + flutter tests) for `v4-development`.
- Added Phase 05 Companion domain/controller skeleton + unit tests (no app integration, no playback impact).
- Fixed analyzer lint in companion domain doc comment.
- Recorded real V4 Verification run 52911722948 (SUCCESS; analyzer clean; 63 tests passed).
- Phase 02 slice: extracted library search predicate and sort comparators into testable top-level functions (`trackMatchesSearchQuery`, `compareTracksForSortMode`); added focused unit tests.
- Phase 02 slice: also extracted `trackPassesLibraryFilter` (favorites/recent/played filters) with focused tests.
