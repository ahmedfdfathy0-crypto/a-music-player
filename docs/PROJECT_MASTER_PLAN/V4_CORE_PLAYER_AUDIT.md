# V4 Core Player Audit (Phase 00)

## Scope
Audit-only. No source changes. Evidence is static (code/docs/CI) unless marked runtime-verified.

## A. Main Application Experience

| Feature | Classification | Evidence | Notes |
|---|---|---|---|
| Home/main shell | existing | `lib/main.dart`, `lib/player/player_home_state.dart` | Large stateful shell; refactor risk high. |
| Navigation/tabs | existing (needs RTL audit) | `_tab` and tab UI in `player_home_state.dart` | Needs UX audit for clarity/RTL. |
| Theme/accent/pure black | existing | `AppSettings` theme fields, settings UI | Visual consistency audit needed. |
| Responsive/tablet mode | partial | `deviceLayout` setting + desktop/tablet code paths | Real device QA needed. |
| Settings access/persistence | existing | `SettingsController`, `settingsChannel`, `AppSettings` | Native bridge dependency. |
| Loading/empty/error states | partial | online/library/playlists have some states | Needs consistent audit across all screens. |
| Startup/state restoration | needs-verification | settings restore, playback state refresh | Device/runtime proof pending. |

## B. Music Player

| Feature | Classification | Evidence | Notes |
|---|---|---|---|
| Play/pause/next/previous/seek | existing | `playQueue`, control commands in player state/native | Core path; protect. |
| Queue/now-playing state | existing | queue methods, `getQueue`, state refresh | Needs regression tests. |
| Repeat/shuffle | existing | playback controls/settings/state | Verify UI/state sync. |
| Mini player | existing (needs runtime QA) | player_home_state mini player section | Source-polished; QA pending. |
| Full Now Playing | existing (needs runtime QA) | now playing UI/lyrics/island integration | Source-polished; QA pending. |
| Background playback/notification/lock screen | existing (needs device QA) | `PlaybackService.kt`, `AMusicNotification.kt`, lock settings | OEM/device QA required. |
| Audio focus/headset/bluetooth | needs-verification | service/audio focus handling in native code (names present) | Runtime device proof required. |
| Sleep timer | existing (needs UX validation) | `_sleepTimerPanel`, timer controls | UX/edge-case verification needed. |
| Crossfade/gapless | partial (needs device QA) | `crossfadeMs`, `gapless` settings | Real playback behavior needs device QA. |
| Speed/pitch | needs-verification | `speed`, preserve pitch keys | Device QA needed. |
| Queue persistence/named queues | existing (needs regression tests) | `namedQueues`, queue restore paths | Migration/edge cases need tests. |

## C. Local Music Library

| Feature | Classification | Evidence | Notes |
|---|---|---|---|
| MediaStore scan/permissions | existing | MainActivity/native scan paths, Android permissions | Runtime permission flow QA needed. |
| Search/filter/sort | existing (tests needed) | `_normSearch`, advanced filters, sort modes | Recently normalized; add tests. |
| Songs/albums/artists/genres/folders | existing (partial UI) | library tabs/collections in player state | UI consistency still partial. |
| Playlists/favorites | existing (fixed order) | `playlists`, `favorites` in settings; playlist UI | Recently fixed playlist track order. |
| Recently played/most played/forgotten/long tracks | existing (needs UX validation) | smart playlists/stats (`_smartPlaylists`, play counts) | Needs UX validation. |
| Duplicates/missing metadata | partial (needs deeper QA) | duplicate detection, metadata fields | Needs deeper QA. |
| Library refresh | existing (performance unknown) | load library/refresh calls | Large-library performance unknown. |

## D. Music Information

| Feature | Classification | Evidence | Notes |
|---|---|---|---|
| Title/artist/album/artwork/duration | existing | track model/maps/UI | Core fields. |
| File info/metadata edit | partial (needs scope confirmation) | tag overrides/cue/metadata code paths | Confirm scope per screen. |
| Lyrics display/fetch/offset/auto-download | partial/needs-verification | lyrics methods/settings (`autoLyrics`, `lyricsOffsetMs`) | Provider/runtime reliability unproven. |
| Lyrics sync | partial/needs-verification | lyrics screen/offset support exists | No runtime proof. |

## E. Settings & Personalization

| Feature | Classification | Evidence | Notes |
|---|---|---|---|
| Language (AR/EN) | existing | `language` setting, localized strings in UI | Coverage audit needed. |
| Theme/accent/font scale | existing (needs contrast/RTL QA) | `AppSettings` + UI | Contrast/RTL/font QA pending. |
| Playback/settings categories | existing (large surface) | DSP/playback/library/update settings | Large surface; simplify carefully. |
| Privacy/safety | partial (local-first design) | local-first design; online gated | Companion/floating future needs explicit controls. |

## F. Stability & Performance (static)

| Area | Classification | Evidence | Risk |
|---|---|---|---|
| Large UI/state files | confirmed risk | `main.dart` ~166k, `player_home_state.dart` large | Regression/maintainability risk. |
| Native bridge complexity | confirmed risk | `MainActivity.kt` ~96k, `PlaybackService.kt` ~70k | Change risk; keep minimal. |
| Timer/listener lifecycle | needs-verification | progress/lyrics/update timers in state | Leak/perf checks needed. |
| Image/artwork loading | needs-verification | artwork/cache logic present | Memory/jank risk on low-end devices. |
| CI widget tests | known issue | `cnativeapi` GTK/X11/Xi hook in Linux CI; `continue-on-error` | Masks real widget failures. |

## Priority core opportunities (for V4) with P0–P4 Mapping

| Priority | Area | Classification | Objective |
|---|---|---|---|
| P0 | protect playback/library/persistence; add regression coverage around queue/playlists/state restore | existing + needs-verification | No DSP/playback/local library regressions; tests added for queue/playlists/state restore. |
| P1 | Now Playing/mini-player polish consistency, library/playlist UX completion, settings IA cleanup | partial | Now Playing/mini-player polished; library/playlist UX complete; settings IA cleaned up. |
| P1 | Lyrics reliability/clear states (without new provider assumptions) | partial/needs-verification | Lyrics states clear; provider assumptions not added; reliability improved. |
| P2 | queue/history/last-position/sleep-timer UX consolidation and accessibility pass | partial | Queue/history last-position consolidated; sleep-timer UX improved; accessibility pass. |
| P3 | deeper personalization and advanced features only after stability and tests | needs-verification | Personalization features added only after P0/P1 stability confirmed; advanced features deferred. |
