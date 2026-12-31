# V4 Pulse Island / Music Island Integration Plan

Scope source: `docs/PROJECT_MASTER_PLAN/MUSIC_ISLAND_2.0.md`, `docs/PROJECT_MASTER_PLAN/V4_MASTER_ROADMAP.md` (Dynamic Island position after Phase 04), existing `IslandSettings` and island studio code.

## Historical source inspection (do not blindly restore)
- `git log --all --oneline -- lib/pulse_island.dart`:
  - `87f206a` feat: add A Music Pulse Island compact capsule widget (117 lines, orphan).
  - `8dd93fd` fix: repair pulse island stub and widget test syntax for analyzer (attempt to repair).
  - `3c49798` fix: remove orphan pulse island stub blocking analyzer (file removed).
- The orphan file (`lib/pulse_island.dart`) was non-functional: hard-coded English strings, no state wiring to the authoritative playback state, `isPlaying`/`currentTrack` hard-coded, invalid Dart (`return _PulseCapsule collapsed: true;`), never referenced by any import or test. It was removed from the V3 candidate because it blocked analysis.
- Do NOT restore the file as-is. It is not integrated with any real state.

## Actual existing in-app island implementation (reuse, do not duplicate)
- `lib/app/app_models.dart`: `IslandSettings` (enabled, visibility, mode 0/1/2 = minimal/compact/expanded, color, width, radius, opacity, artSize, textSize, border, shadow, glow, position, offsetX/offsetY, animation toggles, detail toggles, barCount, compactControls, beatPulse, cardStyle, themes).
- `lib/main.dart`: `_IslandStudio` stateful widget + built-in themes + island detail toggles (strings present in localization tables).
- `lib/player/player_home_state.dart`: island state fields (`_islandSettings`, `_islandStudioOpen`, `_islandPressed`, `_islandExpanded`), `_loadIsland()` / `_saveIsland()` via settings channel (`getIslandSettings` / `setIslandSettings`), island studio request handling, island enable gating (permission message for "Display over other apps").
- Existing playback state remains the single source of truth (player channel `getState` / queue); island must consume it, not create a second player, queue, MediaSession, or audio engine.

## Integration plan (requirements for the real implementation)
1. Consume authoritative playback state (isPlaying, trackId/title/artist/artwork, position, queue) via existing channels; no new engine.
2. States per spec: minimal / compact / expanded; empty/loading/error fallback states.
3. Collapsed vs expanded presentation; collapse control; RTL (Arabic/English) and large-text support; semantic labels; 48dp touch targets; reduced motion (animationMode/reduceMotion) respected.
4. No orphan widgets; no hard-coded English strings (use localization keys); no duplicate listeners/timers.
5. Visibility modes: enabled flag; permission requirement for overlay ("Display over other apps") only if an OS overlay is ever used — the in-app island does not need it.
6. Performance: artwork via existing cache; no continuous off-screen animation.

## Status
- Historical stub: inspected, not restored (broken/orphan).
- Real integrated island surface: existing in-app island settings/studio only; playback-driven island rendering: NOT IMPLEMENTED.
- Tests: none specific to island rendering yet (device/runtime verification pending).
