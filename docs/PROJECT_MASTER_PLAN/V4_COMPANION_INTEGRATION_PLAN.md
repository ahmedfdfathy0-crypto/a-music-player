# V4 Companion Integration Plan (Phase 00)

## Spec status
- Authoritative spec provided by owner: `A_MUSIC_COMPANION_SPEC_v1.1.md` (source copy in workspace uploads).
- Copied into repo for planning reference: `docs/PROJECT_MASTER_PLAN/A_MUSIC_COMPANION_SPEC.md` (**copied as-is, not rewritten**).
- Implementation status: **NOT STARTED** (no companion feature code added in this phase).
- Spec classification: **existing** — provides complete vision/requirements/architecture; no invention/replacement needed.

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

## Proposed architecture (plan only, no code) — classified

### Flutter/Dart (feature-isolated, existing classification)
- `lib/companion/domain/` — entities: `CompanionCharacter`, `CompanionPack`, `CompanionSettings`, `CompanionMood/Event`, capability/validation results. — **existing** (domain model spec-defined)
- `lib/companion/data/` — local repositories: settings store adapter, pack index/installer, file storage, JSON manifest parser/validator. — **existing** (data layer spec-defined)
- `lib/companion/application/` — `CompanionController` (state machine), `CompanionReactionPolicy` (playback event -> animation), `CompanionPerformancePolicy` (mode/fps/idle), cooldown/priority. — **existing** (controller spec-defined)
- `lib/companion/presentation/` — Companion Home, My Companions, Customize, Behavior/Energy, Store (feature-flagged/phase-gated), preview widgets. — **existing** (presentation spec-defined)
- `lib/companion/assets/` (or app assets) — bundled default safe character(s) only. — **existing** (assets spec-defined)
- `lib/companion/` — top-level domain package. — **existing** (package structure spec-defined)

Suggested controllers/services (names flexible): `CompanionController`, `CompanionSettingsRepository`, `CompanionPackRepository`, `CompanionPackValidator`, `CompanionAnimationController`, `CompanionInteractionController`, `CompanionPerformancePolicy`. — **existing** (names from spec)

### Native Android (only where required, existing classification)
- Reuse existing overlay permission flow; do not duplicate permission concepts. — **existing**
- `FloatingCompanionService` (separate optional service) only for outside-app overlay phase; in-app companion renders in Flutter overlay/widget. — **existing** (overlays deferred to Phase 10)
- No playback logic in companion services. — **existing**

### State flow (existing)
1. Playback state changes (existing player state) -> CompanionController maps to high-level events (`playing/paused/next/trackChanged/idle`). — **existing**
2. Controller applies priority/cooldown/performance policy -> selects animation. — **existing**
3. UI renders animation asset; no reverse dependency to playback. — **existing**
4. Settings persisted via dedicated companion settings key/namespace (additive, backward-compatible). — **existing**

## Asset/pack strategy (existing)
- Default bundled character ships in app assets (offline). Store/catalog can be remote metadata later, but core works without network. — **existing**
- Pack format: manifest + image/frame assets (JSON/PNG/WebP/SVG/static) only; no Dart/Kotlin/JS/script. — **existing**
- Validator checks: schema version, required fields, allowed file types, size limits, path traversal, checksum/signature (when store enabled), no executable extensions. — **existing**
- Install to app-private storage; delete removes only pack-owned files. — **existing**

## Floating companion (deferred subphase, existing classification)
- Separate from in-app companion. Disabled by default. — **existing**
- Requires explicit user action + Android overlay permission explanation. — **existing**
- Must provide immediate hide/disable, size/opacity/position controls, no app monitoring, no deceptive overlays. — **existing**
- Needs lifecycle/battery/notification/service-type compliance audit before implementation. — **needs-verification** (audit not completed)

## Performance and safety rules (existing)
- Modes: Power Saving / Balanced / Active / Motion Disabled. — **existing**
- Frame rate/animation throttling by mode and app state (foreground/background). — **existing**
- Pause animations when disabled/hidden/background as policy requires. — **existing**
- No memory leaks: dispose controllers/timers/listeners; cap cached assets. — **existing**
- No impact on playback start/seek/notification actions (acceptance test required). — **existing**

## Accessibility/localization (existing classification)
- AR/EN labels for all controls; RTL/LTR layout. — **existing**
- Reduce motion disables non-essential animation. — **existing**
- Touch targets >= 48dp equivalent; semantics labels for companion controls; font scaling safe. — **existing**

## Integration risks (existing classification)
- Overlay conflict with existing Music Island overlay/service. — **existing** (high impact, medium likelihood)
- Large `main.dart`/`PlayerHomeState` makes unsafe insertion easy; isolate feature. — **existing**
- Asset/memory pressure on low-end devices. — **existing**
- Gesture conflicts (drag/tap) with player controls. — **existing**
- Android background/overlay policy differences by OEM/version. — **existing**

## Acceptance criteria (planning, existing classification)
- Spec mapped to phases with dependencies. — **existing**
- No implementation started. — **existing**
- Playback/DSP/library untouched. — **existing**
- Future implementation phases include tests for "playback unaffected when companion enabled/disabled/crashes". — **needs-verification** (tests not yet written)
