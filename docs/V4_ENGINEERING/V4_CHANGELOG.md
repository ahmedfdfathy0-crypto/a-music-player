# V4 Changelog (development)

## Unreleased (v4-development)
- Established V4 engineering baseline docs and branch from frozen V3.3.5 baseline.
- Preserved/reviewed companion scaffold source (no fake integration).
- Added non-publishing `V4 Verification` workflow (analyze + guards + flutter tests) for `v4-development`.
- Added Phase 05 Companion domain/controller skeleton + unit tests (no app integration, no playback impact).
- Fixed analyzer lint in companion domain doc comment.
- Recorded real V4 Verification run 52911722948 (SUCCESS; analyzer clean; 63 tests passed).
- Phase 02 slice: extracted `normalizeSearchQuery`, `trackMatchesSearchQuery`, `compareTracksForSortMode`, and `trackPassesLibraryFilter` from `_visible`/`_normSearch`; focused tests added (`test/player/normalize_search_query_test.dart`, `test/player/library_search_sort_test.dart`).
- Added V4 Pulse Island integration plan (historical orphan inspected, not restored; existing in-app island settings/studio reused as integration base).
- Acceptance matrix updated (Phase 02 partial, island surface row 10b).
- Phase 05 slice: settings schema tests extended (toMap/fromMap round trip, corrupted/missing data via `fromMap(null)`, unknown key tolerance, copyWith immutability).
- Phase 01 acceptance audit expanded to a full criterion-by-criterion table with statuses (source/automated coverage/CI/device evidence).
- Phase 03 slice: extracted Now Playing duration resolution (`resolveNowPlayingDuration`) and position clamping (`clampNowPlayingPosition`) from `_nowPlayingView`; added focused tests.

- Phase 03 slice: localized hard-coded Now Playing empty-state message (AR/EN key) and unified slider max via `nowPlayingSliderMax()` used by production view and clamp; tests extended.
- Phase 05 slice: added `companionSettings` JSON field to `AppSettings` (default '{}', backward-compatible fromMap/toMap/copyWith) and persistence round-trip/default/corrupted-payload tests.
- Phase 02 slice: added AppSettings favorites/playlists/namedQueues persistence round-trip tests (safe defaults/corrupted payload handling).

- Phase 10b: mounted MusicIsland in Now Playing (gated by island enabled+visibility!=3), uses authoritative playback state/commands; added MusicIsland widget tests and IslandSettings persistence tests.
