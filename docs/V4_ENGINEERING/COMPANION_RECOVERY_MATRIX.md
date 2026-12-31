# Companion Recovery Matrix

## Preserved source (origin/v4-preservation @ 87bfdf3)
| File | Purpose | Completeness | Issues | Decision |
|---|---|---|---|---|
| `lib/companion/domain/entities.dart` | Domain entities (character/mood/settings/event/cooldown) | Scaffold | minimal; no JSON/persistence; cooldown uses DateTime.now() directly (ok) | Recover/adapt as Phase 05 base |
| `lib/companion/application/controller.dart` | Playback->event mapping + cooldown | Scaffold | imports `main.dart` unnecessarily; dynamic state; logic too coarse (trackChanged whenever playing+trackId); no idle/error handling; no tests | Refactor to pure testable logic before integration |
| `lib/companion/presentation/companion_widget.dart` | In-app widget placeholder | Placeholder | hardcoded disabled; hardcoded English strings; no real state wiring; no accessibility/localization; no integration | Do not integrate as-is; replace with spec-aligned Phase 06 widget |

## Spec coverage (high level)
Spec requires (Phase 05-10 roadmap + A_MUSIC_COMPANION_SPEC): settings schema, character library/store, customization (name/color/size/opacity/motion), reactions to playback, performance modes, floating overlay (deferred/permission-gated), AR/EN, accessibility, privacy/safety. Preserved source covers only a tiny skeleton.
