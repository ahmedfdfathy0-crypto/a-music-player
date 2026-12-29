# UI/UX Roadmap

## Status Legend
NOT STARTED / IN PROGRESS / IMPLEMENTED (source) / TESTING PENDING / VERIFIED / BLOCKED.

## Phases

| # | Phase | Objective | Key User-facing improvements | Dependencies | Acceptance criteria | Tests | Status |
|---|---|---|---|---|---|---|---|
| 1 | Now Playing improvements | Premium, clear playback screen | Responsive art, hierarchy, queue/lyrics access, controls | Existing playback state | No control loss, responsive, RTL, font-scale safe | Widget/manual | IMPLEMENTED (source), TESTING PENDING |
| 2 | Lock Screen 2.0 | Premium lock experience + Android integration | 2 visual modes, haptics, seek quality, correct MediaSession metadata | Media3 session, settings | Mode persists, controls work, no duplicate session | Unit/widget/manual device | IMPLEMENTED (source), TESTING PENDING |
| 3 | Mini Player improvements | Fast glance/control | Clear metadata, play/next, open Now Playing, touch feedback | Player state | No overlap, accessible targets | Widget/manual | NOT STARTED |
| 4 | Music Island 2.0 | Compact expandable playback | Compact/expanded states, real state, smooth motion | Player state, animation mode | No duplicate controller, reduced motion | Widget/manual | NOT STARTED |
| 5 | Library redesign | Fast navigation | Songs/Albums/Artists/Playlists/Favorites/Recent, search/sort/filter | MediaStore/data model | Large-library smoothness, empty states | Widget/perf | NOT STARTED |
| 6 | Online Music improvements | Reliable search/lyrics | Stale-response protection, errors/retry, metadata matching | Network/provider policy | No stale overwrite, clear errors | Unit/integration | IN PROGRESS (lyrics hardening only) |
| 7 | Themes and customization | Personal but readable | Accent/custom colors, dark/pure black, animated theme option | Theme tokens | Contrast preserved, persisted | Widget | NOT STARTED |
| 8 | Unified animation/interaction | Consistent feel | Central motion tokens, touch feedback, reduced motion | animationMode | No jank, respects reduced motion | Widget/manual | IN PROGRESS (prefs/partial) |
| 9 | Lyrics finalization | Reliable or cleanly limited | Provider matching, sync/plain, cache/errors | Provider decision | Honest states, no wrong silent match | Unit | PARTIAL |
| 10 | Full UI/UX review | Consistency pass | Spacing/type/icons/RTL/accessibility | Prior phases | No regressions, checklist pass | Manual | NOT STARTED |
| 11 | Performance/stability verification | Release readiness | Startup/scroll/playback/memory/battery checks | All phases | Measured criteria met | Perf/manual/CI | NOT STARTED |

## Evidence Notes
- Phase 1: commit `15a9e15` (reported) / `e6c9188` docs; source-implemented, runtime pending.
- Phase 2: commits `9685b8b` and this mission; in-app modes + settings persisted; Android system lock screen limited by OS/Media3.
