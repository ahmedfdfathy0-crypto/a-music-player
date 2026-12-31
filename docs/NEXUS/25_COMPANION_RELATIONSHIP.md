# 25 — Companion Relationship

## Existing Companion (SOURCE_VERIFIED)
- Code: `lib/companion/domain/entities.dart`, `lib/companion/application/controller.dart`.
- Scope: Phase 05 skeleton. `CompanionEvent` (idle/playing/paused/trackChanged/error), `CompanionSettings` (enabled/showOnLockScreen/showArtwork/opacity/sizeRatio/animateWhenActive/animationCooldownMs/reduceMotion), `CompanionCooldown`, `CompanionController` evaluating playback snapshots.
- Properties: pure/local-only, no playback control, no platform channels, no UI, no network/AI.
- Persistence: `AppSettings.companionSettings` JSON string exists (current HEAD) (`SOURCE_VERIFIED`).
- Tests: companion controller/settings tests exist (`test/companion/*`, `companion_settings_persistence_test.dart`).

## Relationship to NEXUS
| Topic | Companion | NEXUS AWAKENING |
|---|---|---|
| Purpose | playback-reactive companion avatar/state | welcome/personalization/greeting foundation |
| User-facing persona | companion visual behavior (future) | MAX/JARVIS/neutral greeting identities |
| Data | playback snapshot events | settings/policy/greeting context |
| Voice | none | optional TTS later |
| Memory | none | adapter boundary later |
| Current maturity | small scaffold | documentation only |

## Decision
- Keep separate initially. (`PROPOSED`)
- Do not rename/merge/rewrite/remove Companion in NEXUS AWAKENING phases.
- Possible future integration: NEXUS may orchestrate when companion appears; companion may react to assistant states; but only via explicit contracts and separate authorization.

## Risks of merging now
- Scope creep into Phase 05.
- Confusing playback-reactive avatar with assistant personality.
- Regressing existing companion tests/settings.
