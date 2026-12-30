# V4 Companion Integration Plan (Phase 00)

## Spec status
- Authoritative spec provided by owner: `A_MUSIC_COMPANION_SPEC_v1.1.md` (source copy in workspace uploads).
- Copied into repo for planning reference: `docs/PROJECT_MASTER_PLAN/A_MUSIC_COMPANION_SPEC.md` (**copied as-is, not rewritten**).
- Implementation status: **NOT STARTED** (no companion feature code added in this phase).

## Product boundary (must hold)
- Companion is optional, disabled by default, removable/disableable, offline-first for core functions.
- No paid content/subscriptions/coins/ads. No unnecessary permissions. No mic/camera/location/contacts.
- Music playback must never depend on Companion. No DSP/audio pipeline access. No second player/service/MediaSession.
- Character packs are data/assets only; no executable code/scripts.

## Existing integration points (verified)
- Playback state/events: Flutter receives state via `playerChannel.getState()` and native player state; `PlaybackService` owns Media3 session.
- Settings persistence: `AppSettings` + `settingsChannel` (`getSettings/setSettings`).
- Overlay precedent: `overlayPermission` field exists; `MusicIslandService.kt` already uses overlay/system-window behavior (needs careful coexistence audit).
- Navigation/UI: `main.dart` / `player_home_state.dart` host major screens/settings.

## Proposed architecture (plan only, no code)

### Flutter/Dart (feature-isolated)
- `lib/companion/domain/` — entities: `CompanionCharacter`, `CompanionPack`, `CompanionSettings`, `CompanionMood/Event`, capability/validation results.
- `lib/companion/data/` — local repositories: settings store adapter, pack index/installer, file storage, JSON manifest parser/validator.
- `lib/companion/application/` — `CompanionController` (state machine), `CompanionReactionPolicy` (playback event -> animation), `CompanionPerformancePolicy` (mode/fps/idle), cooldown/priority.
- `lib/companion/presentation/` — Companion Home, My Companions, Customize, Behavior/Energy, Store (feature-flagged/phase-gated), preview widgets.
- `lib/companion/assets/` (or app assets) — bundled default safe character(s) only.

Suggested controllers/services (names flexible): `CompanionController`, `CompanionSettingsRepository`, `CompanionPackRepository`, `CompanionPackValidator`, `CompanionAnimationController`, `CompanionInteractionController`, `CompanionPerformancePolicy`.

### Native Android (only where required)
- Reuse existing overlay permission flow; do not duplicate permission concepts.
- `FloatingCompanionService` (separate optional service) only for outside-app overlay phase; in-app companion renders in Flutter overlay/widget.
- No playback logic in companion services.

### State flow
1. Playback state changes (existing player state) -> CompanionController maps to high-level events (`playing/paused/next/trackChanged/idle`).
2. Controller applies priority/cooldown/performance policy -> selects animation.
3. UI renders animation asset; no reverse dependency to playback.
4. Settings persisted via dedicated companion settings key/namespace (additive, backward-compatible).

## Asset/pack strategy
- Default bundled character ships in app assets (offline). Store/catalog can be remote metadata later, but core works without network.
- Pack format: manifest + image/frame assets (JSON/PNG/WebP/SVG/static) only; no Dart/Kotlin/JS/script.
- Validator checks: schema version, required fields, allowed file types, size limits, path traversal, checksum/signature (when store enabled), no executable extensions.
- Install to app-private storage; delete removes only pack-owned files.

## Floating companion (deferred subphase)
- Separate from in-app companion. Disabled by default.
- Requires explicit user action + Android overlay permission explanation.
- Must provide immediate hide/disable, size/opacity/position controls, no app monitoring, no deceptive overlays.
- Needs lifecycle/battery/notification/service-type compliance audit before implementation.

## Performance and safety rules
- Modes: Power Saving / Balanced / Active / Motion Disabled.
- Frame rate/animation throttling by mode and app state (foreground/background).
- Pause animations when disabled/hidden/background as policy requires.
- No memory leaks: dispose controllers/timers/listeners; cap cached assets.
- No impact on playback start/seek/notification actions (acceptance test required).

## Accessibility/localization
- AR/EN labels for all controls; RTL/LTR layout.
- Reduce motion disables non-essential animation.
- Touch targets >= 48dp equivalent; semantics labels for companion controls; font scaling safe.

## Integration risks
- Overlay conflict with existing Music Island overlay/service.
- Large `main.dart`/`PlayerHomeState` makes unsafe insertion easy; isolate feature.
- Asset/memory pressure on low-end devices.
- Gesture conflicts (drag/tap) with player controls.
- Android background/overlay policy differences by OEM/version.

## Acceptance criteria (planning)
- Spec mapped to phases with dependencies.
- No implementation started.
- Playback/DSP/library untouched.
- Future implementation phases include tests for "playback unaffected when companion enabled/disabled/crashes".
