# 16 — Existing Welcome Migration (Proposed)

## Existing implementation (SOURCE_VERIFIED)
| Component | Evidence |
|---|---|
| Trigger | `lib/player/player_home_state.dart` L284: post-frame callback `_maybeShowWelcome()` |
| Guard | `_welcomeShown` bool + `isWelcomeSeen` method-channel call |
| UI | `showGeneralDialog` barrierDismissible false, black barrier, 450ms transition, `_WelcomeOverlay` |
| Overlay | `lib/main.dart` L3342-3495 static English welcome card with accent glow/floating notes |
| Completion | after dialog pop calls `setWelcomeSeen` (try/catch) |
| Android persistence | `MainActivity.kt` L476-480 SharedPreferences `a_settings` key `welcome_seen` bool |
| Desktop persistence | `lib/desktop/desktop_settings.dart` L133-139 `welcomeSeen` |
| Test coupling | v3.3.5 fix commit mentions widget tests mocked welcome-seen to prevent startup dialog blocking (`git history`) |

## Migration goals
- No two independent welcome dialogs.
- Preserve existing-user completion (legacy `welcome_seen=true` means first install completed).
- Avoid upgraded users seeing first-install onboarding again.
- Avoid duplicate greetings on rebuild/recreation.
- Keep startup non-blocking and player accessible.

## Proposed mapping
| Legacy | New meaning |
|---|---|
| `welcome_seen=true` | `firstInstallCompleted=true`, `migrationSource=legacy_welcome_seen` |
| `welcome_seen=false/missing` | evaluate as first install candidate unless new schema says completed |
| new schema present | new schema authoritative; ignore legacy except one-time migration |

## Completion semantics (decision required)
| Event | Proposed default |
|---|---|
| first-install UI shown and user taps continue | mark completed |
| user taps skip | mark completed/skipped (do not re-show first install repeatedly) |
| dialog interrupted by crash/process death before user action | do not mark completed (show again once) |
| presentation failed before render | do not mark completed; do not block app |

`OWNER_DECISION_PENDING`: exact skip semantics.

## Migration sequence (future implementation)
1. Add adapter that reads legacy + new schema.
2. If legacy seen and no new schema, write migrated schema once.
3. Route `_maybeShowWelcome()` through policy/controller.
4. Replace old overlay with new presenter behind feature/config.
5. Update widget tests to mock new store/policy seam.
6. Keep desktop parity.

## Risks
- Writing completion too early causes missed onboarding on failure.
- Writing too late causes duplicate onboarding.
- Desktop/Android key mismatch.
- Widget tests break due to old text/flow assumptions.
