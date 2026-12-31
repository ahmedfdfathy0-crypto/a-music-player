# 27 — Test Strategy (Future, Not Executed Now)

## Status
No production tests modified. No Flutter tests executed in this mission. (`TEST_NOT_EXECUTED`, `CI_NOT_EXECUTED`)

## Unit tests (future)
- Policy: first install, legacy migration, once-per-day, after absence, every cold launch, disabled, session dedupe, timezone/clock backward.
- Greeting composer: language selection, name interpolation/omission, template fallback, repeat avoidance, no memory claim.
- State machine: allowed/invalid transitions, cancellation idempotency, dispose idempotency, failure fallback.
- Settings: schema defaults, migration, corruption tolerance, unknown fields, round-trip.
- Voice resolver: capability fallback, unavailable voice/language/engine.

## Widget tests (future)
- First install welcome shown once.
- Returning welcome suppressed/shown by policy.
- Skip/continue.
- Reduced motion/static mode.
- RTL Arabic.
- Large font.
- Accessibility semantics.
- Duplicate prevention on rebuild.
- Existing widget tests updated for new welcome seam (welcome-seen mocks currently used; `SOURCE_VERIFIED` historical fix).

## Integration tests (future)
- Android SharedPreferences migration (`welcome_seen` -> new schema).
- Desktop parity (`desktop_settings.dart` path).
- Lifecycle: background/foreground, recreation, permission return.
- Settings changes apply.
- Existing welcome replaced without duplicate.

## Voice tests (future, fake provider)
- Unsupported language/voice.
- Init timeout.
- Cancellation.
- Backgrounding stops speech.
- Text fallback.

## Playback safety tests (future)
- Existing playback unaffected when disabled/text-only.
- Manual pause not resumed.
- Track/session change prevents resume.
- Focus loss prevents resume.
- Bluetooth/headset/call interruption (device/manual).

## Regression tests
- Existing player startup.
- Existing widget tests.
- Companion tests.
- DSP/playback controls.
- V4 verification workflow (`v4-verification.yml`) remains green.

## Evidence rule
Mark each case `TEST_NOT_EXECUTED` / `TEST_VERIFIED` / `DEVICE_NOT_EXECUTED` / `CI_VERIFIED` only with actual evidence.

## W-04 Actual (this mission)
- Authored: `test/nexus/awakening/domain/welcome_policy_test.dart` (disabled/first-install/cold-launch/once-per-day/after-absence/smart/invariants/boundaries).
- Executed: **NO** (`flutter`/`dart` unavailable in environment). Static checks: no Flutter/platform imports in domain; `git diff --check` passed.

## W-04.1 Verification Pass (2026-12-31)
- Revalidated W-04 domain (9 files) and tests (2 files after hardening) statically.
- Static checks: no forbidden imports (`flutter/material/widgets/cupertino`, `dart:io/ui`, http/audio/playback/TTS) in `lib/nexus/awakening/domain` or `test/nexus/awakening/domain`; `git diff --check` PASS; no `DateTime.now()` in domain.
- Added `welcome_policy_hardening_test.dart` for matrix gaps (disabled across all modes, smart cooldown expired, future-interaction negative-duration guard).
- Tests executed: **NO** (Flutter/Dart SDK unavailable). Result status remains `IMPLEMENTED_TESTS_NOT_EXECUTED`.
