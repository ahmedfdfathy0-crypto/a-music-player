# 32 — Phase Handoffs (Proposed)

## Global preconditions for any implementation phase
- Explicit owner authorization for that phase.
- Branch/HEAD verified; clean or intentionally scoped working tree.
- Allowed/protected file list agreed.
- No signing/appId/release/tag/push actions.
- Evidence recorded (tests/CI/device as applicable).

## W-04 — Welcome Policy (first implementation candidate)
- **Objective:** pure Dart policy decision engine + migration-aware eligibility logic.
- **Entry criteria:** W-02/W-03 docs reviewed; decisions D-002/D-003/D-014 at least provisionally approved.
- **Authorized files (proposed):** `lib/nexus/awakening/domain/*`, `lib/nexus/awakening/application/policy*`, `lib/nexus/awakening/data/*store*` (adapter interface), `test/nexus/awakening/*policy*`.
- **Protected files:** `PlaybackService*`, DSP, AndroidManifest, Gradle, signing, CI workflows, existing welcome UI (unless separately authorized), player UI except minimal seam.
- **Dependencies:** none new; no TTS; no network.
- **Required tests:** unit tests for policy matrix and migration mapping.
- **Acceptance:** deterministic decisions; no UI changes; no playback impact; tests pass.
- **Rollback:** revert W-04 commit(s) only.
- **Stop condition:** policy + tests landed; no UI/voice/memory.

## W-05 — Greeting Engine
- Objective: bounded greeting catalog/composer.
- Authorized: `lib/nexus/awakening/domain/*greeting*`, `application/*composer*`, localization catalog data, unit tests.
- Must not include: LLM, memory DB, UI redesign, TTS.
- Tests: en/ar selection, fallback, no-repeat, no memory claim.

## W-06 — Presentation Integration
- Objective: replace/adapter-wrap existing welcome trigger/UI.
- Authorized: player_home_state seam, welcome presenter/widgets, main overlay extraction, widget tests.
- Protected: playback/DSP/service code.
- Tests: first-run, returning, skip, reduced motion, RTL, duplicate prevention, existing tests updated.

## W-07 — Display Name
- Objective: local optional name edit/delete.
- Authorized: settings model/controller/UI, schema, tests.
- Privacy: no external send, no logs.

## W-08/W-09 — Settings/Storage Migration
- Objective: versioned schema + Android/desktop parity + legacy migration.
- Authorized: AppSettings, settings_controller, MainActivity settings mapping, desktop_settings, tests.
- Risk focus: migration corruption, parity.

## W-10/W-11 — Voice Abstraction/Android TTS
- Objective: provider abstraction then Android adapter.
- Authorized: nexus/voice, Android Kotlin TTS adapter, settings UI preview controls.
- Blockers: D-015 approved, audio safety reviewed.
- Tests: fake provider + device manual matrix.

## W-12 — Audio Safety
- Objective: playback-safe speech coordination.
- Entry: audit complete.
- Authorized: coordinator adapter, PlaybackService integration points only if approved.
- Must not: change DSP/equalizer/volume semantics.
- Validation: real device matrix mandatory.

## W-13+ — Localization/Assistant profiles/Memory/Performance
See roadmap; each requires separate auth and evidence.

## W-04 Actual Outcome
- Implemented pure domain (`lib/nexus/awakening/domain/*`) and tests (`test/nexus/awakening/domain/welcome_policy_test.dart`).
- Not wired into startup/UI/storage. No W-05/W-06 work started.
- Remaining verification: run `flutter test --no-pub test/nexus/awakening/domain` and `flutter analyze --no-pub` in CI/SDK environment.
