# 17 — Settings & Storage (Proposed)

## Current state (SOURCE_VERIFIED)
- Dart `AppSettings` manual immutable model in `lib/app/app_models.dart` (includes `companionSettings` JSON string as of current HEAD).
- `SettingsController` loads/saves full map through `com.a.musicplayer/settings` method channel (`lib/app/settings_controller.dart`).
- Android persists in SharedPreferences `a_settings` with manual key mapping in `MainActivity.kt` (`getSettings`/`setSettings`).
- Desktop bridge handles settings/welcome keys in `lib/desktop/desktop_settings.dart`.
- Legacy welcome flag: `welcome_seen` bool (Android SharedPreferences) + desktop `welcomeSeen`.

## Proposed schema (conceptual)
Namespace/key: `nexusAwakening` (versioned JSON string/map) — recommended to avoid top-level key sprawl.

```json
{
  "schemaVersion": 1,
  "enabled": true,
  "frequencyMode": "ONCE_PER_DAY",
  "firstInstallCompleted": false,
  "lastWelcomeAtUtc": null,
  "lastWelcomeLocalDate": null,
  "displayName": "",
  "displayNameEnabled": false,
  "speakDisplayName": false,
  "speechEnabled": false,
  "selectedPersonality": "NEXUS_NEUTRAL",
  "maxEnabled": true,
  "jarvisEnabled": false,
  "selectedVoiceId": null,
  "selectedVoiceProfile": "NEUTRAL",
  "speechRate": 1.0,
  "speechPitch": 1.0,
  "animationMode": "FADE",
  "reducedMotionOverride": null,
  "contextualGreetingEnabled": false,
  "recentTemplateIds": [],
  "legacyMigration": {"welcomeSeenMigrated": false}
}
```

## Storage options
| Option | Pros | Cons | Recommendation |
|---|---|---|---|
| Nested versioned payload (`nexusAwakening`) | bounded schema evolution, one migration point | requires JSON parse/validate; bridge support check | **Recommended** |
| Many top-level keys | simple primitive writes | sprawl, migration drift, Kotlin/Dart/Desktop mapping duplication | not recommended |
| Dedicated storage abstraction/file | clean separation | bigger refactor, new persistence path | later maybe |

## Migration/default rules
- Missing payload + legacy `welcome_seen=true` => migrated completed.
- Missing payload + no legacy flag => defaults (first install candidate).
- Corrupted JSON/invalid field => ignore invalid fields, keep safe defaults, do not crash.
- Unknown future fields => preserve on round-trip where possible.
- Schema version > supported => read known-safe subset, disable unsupported features.

## Parity requirements
- Android MainActivity settings snapshot/persist must include new payload when implemented.
- Desktop `desktop_settings.dart` must mirror key behavior.
- Widget/desktop tests that mock settings channels must be updated in implementation phase.

## Status
`PROPOSED`. No production settings/storage code changed.
