# 02 — Baseline & Evidence

## Repository state (revalidated)
| Item | Value | Evidence |
|---|---|---|
| Repository | `ahmedfdfathy0-crypto/a-music-player` (local workspace) | `git remote -v` (`SOURCE_VERIFIED`) |
| Branch | `v4-development` | `git branch --show-current` (`SOURCE_VERIFIED`) |
| Upstream | `origin/v4-development` | `git rev-parse --abbrev-ref --symbolic-full-name @{u}` (`SOURCE_VERIFIED`) |
| HEAD (starting for this mission) | `b73c4ab90966e353be167bbba28c75b783e98b81` (`docs(v4): record latest verification run evidence`) | `git rev-parse HEAD` (`SOURCE_VERIFIED`) |
| Remote SHA | `b73c4ab90966e353be167bbba28c75b783e98b81` (same as HEAD) | `git rev-parse origin/v4-development` (`SOURCE_VERIFIED`) |
| Ahead/behind | `0 0` | `git rev-list --left-right --count origin/v4-development...HEAD` (`SOURCE_VERIFIED`) |
| Working tree | clean before docs creation | `git status --short` empty (`SOURCE_VERIFIED`) |
| Frozen baseline tag | `v3.3.5` tag `b2e6eb13a690af07a8ec32eef20a01da841ab075` -> commit `6ab52c16fc53a4fce86c7cdd798ee513846c02be` | `git rev-parse v3.3.5^{commit}` (`SOURCE_VERIFIED`) |
| Baseline ancestry | `v3.3.5` commit is ancestor of HEAD | `git merge-base --is-ancestor ... YES` (`SOURCE_VERIFIED`) |
| App identity | `com.a.musicplayer` (applicationId/namespace) | `android/app/build.gradle.kts` (`SOURCE_VERIFIED`) |
| Version | `3.3.5+72` | `pubspec.yaml` (`SOURCE_VERIFIED`) |

## HEAD delta since previous audit
Previous audit/chat baseline referenced `3daca367fac55005dc743cafc257008987a9f583`. Current HEAD is `b73c4ab9...` (7 commits ahead). Intervening commits inspected (`git log --name-status 3daca367..b73c4ab`):
- `af44750` feat(now-playing): extract duration/position resolution for tests (`lib/player/player_home_state.dart`, test, docs).
- `325a1f7` docs(v4): update phase 03 slice status.
- `f254f22` fix(now-playing): localize empty state and unify slider max helper (`lib/main.dart`, `player_home_state.dart`, test).
- `c185fa7` feat(companion): persist companion settings in AppSettings schema (`lib/app/app_models.dart`, companion persistence test).
- `2d8d5e8` test(library): cover favorites and playlist persistence round-trips.
- `e3cac49`/`b73c4ab` docs evidence updates.
**Impact on NEXUS docs:** AppSettings now contains `companionSettings` string field (`SOURCE_VERIFIED`, `lib/app/app_models.dart` L59/L172/L268/L321/L375/L433). Welcome path remains present (`SOURCE_VERIFIED`). No NEXUS implementation added.

## Existing architecture evidence
| Area | Finding | Evidence | Status |
|---|---|---|---|
| Entry | `main()` initializes bindings, desktop init on non-Android, `runApp(AMusicApp)` | `lib/main.dart` L47-57 | SOURCE_VERIFIED |
| App shell | `AMusicApp` StatefulWidget owns `SettingsController`, loads settings, builds MaterialApp with `_appTheme` | `lib/main.dart` L90-140 approx | SOURCE_VERIFIED |
| Theme | Dark Material theme, accent from settings, black scaffold, `ZoomPageTransitionsBuilder` on Android | `lib/main.dart` L59-88 | SOURCE_VERIFIED |
| Player UI | `main.dart` is large monolith with `part 'player/player_home_state.dart'`; many widgets/classes in same file | `lib/main.dart` header / grep | SOURCE_VERIFIED |
| Welcome trigger | post-frame callback calls `_maybeShowWelcome()` | `lib/player/player_home_state.dart` L284 | SOURCE_VERIFIED |
| Welcome guard/UI | checks `_welcomeShown` + native `isWelcomeSeen`; shows non-dismissible `showGeneralDialog` (`barrierDismissible:false`) containing `_WelcomeOverlay`; sets `setWelcomeSeen` after close | `lib/player/player_home_state.dart` L520-545 | SOURCE_VERIFIED |
| Welcome overlay | `_WelcomeOverlay` StatefulWidget with 2200ms animation, accent glow, logo, floating notes, hardcoded English copy, "Let's start" button | `lib/main.dart` L3342-3495 | SOURCE_VERIFIED |
| Android welcome persistence | SharedPreferences `a_settings` boolean `welcome_seen` via `isWelcomeSeen`/`setWelcomeSeen` | `android/app/src/main/kotlin/com/a/musicplayer/MainActivity.kt` L476-480 | SOURCE_VERIFIED |
| Desktop welcome persistence | desktop settings bridge handles `isWelcomeSeen`/`setWelcomeSeen` with `welcomeSeen` key | `lib/desktop/desktop_settings.dart` L133-139 | SOURCE_VERIFIED |
| Settings model | manual immutable `AppSettings` with many persisted fields; includes `companionSettings` JSON string; no nexus/welcome-name/tts fields | `lib/app/app_models.dart` L13+, grep | SOURCE_VERIFIED |
| Settings controller | loads/saves via method channel `com.a.musicplayer/settings` (`getSettings`/`setSettings`) | `lib/app/settings_controller.dart` | SOURCE_VERIFIED |
| Android settings bridge | manual key mapping into SharedPreferences `a_settings`; no `companionSettings`/nexus keys observed in inspected segment (partial) | `MainActivity.kt` L475-560 (partial) | SOURCE_PARTIAL |
| Playback | Media3/PlaybackService/WebMediaService, media session, notification/widget/lock controls, player/dsp channels | `AndroidManifest.xml`, `MainActivity.kt`, `pubspec.yaml` | SOURCE_VERIFIED |
| Splash | Android `LaunchTheme` uses `@drawable/launch_background` (splash_a) then `NormalTheme` black | `android/app/src/main/res/values/styles.xml` | SOURCE_VERIFIED |
| Permissions | no microphone/camera/contacts/location/account; includes audio/storage/notifications/FGS/wake/network/bluetooth/install/overlay | `AndroidManifest.xml` | SOURCE_VERIFIED |
| Localization | no gen-l10n/ARB/flutter_localizations/intl; hardcoded English strings; welcome `_t()` returns input | repo search, `main.dart` L3342+ | SOURCE_VERIFIED |
| TTS/voice | no flutter_tts/speech dependency or implementation found | `pubspec.yaml`, repo search | SOURCE_NOT_FOUND |
| MAX/JARVIS/NEXUS runtime | no implementation found | repo search | SOURCE_NOT_FOUND |
| ADA reference | no ADA reference docs/code found | repo search | SOURCE_NOT_FOUND |
| Companion | separate Phase 05 scaffold: `CompanionEvent/CompanionSettings/CompanionCooldown/CompanionController` (local-only) | `lib/companion/domain/entities.dart`, `lib/companion/application/controller.dart` | SOURCE_VERIFIED |
| V4 docs | V4_ENGINEERING/MIGRATION/PROJECT_MASTER_PLAN/releases docs exist; no `docs/NEXUS` before this mission | `docs/` tree | SOURCE_VERIFIED |
| CI | `build-apk.yml`, `build-windows.yml`, `dsp-verification.yml`, release 3.0.0/3.0.1, `v4-verification.yml` (analyze+guards+flutter test) | `.github/workflows/` | SOURCE_VERIFIED |
| Tests | widget/cue/desktop/online/player/companion tests present | `test/` | SOURCE_VERIFIED |

## Protected systems (verified/protected)
PlaybackService/Media3, DSP/native audio core, media session, notification/widget/lock controls, Android Auto, appId/namespace, signing, release workflows, V3.3.5 baseline, stable branches/tags. (`SOURCE_VERIFIED` by docs+manifest+gradle)

## Evidence gaps
- Deep Media3 audio-focus/duck/resume behavior not fully audited (`SOURCE_PARTIAL`).
- Full Android `settingsSnapshot()` key coverage not fully re-read in this mission (`SOURCE_PARTIAL`).
- No Flutter/Dart/Gradle runtime available locally (`TEST_NOT_EXECUTED`).
- No device validation (`DEVICE_NOT_EXECUTED`).

## W-04 Addendum (2026-12-31)
- **Baseline revalidated before W-04:** branch `v4-development`, HEAD `bbd8b6a31fbf2dec79093fa8ec2c8220bb30651a` == `origin/v4-development` at gate time, clean tracked state except unrelated untracked `docs/AUDIO_ENGINE_X/` (left untouched). NEXUS docs commit `53de387` present.
- **W-04 implementation evidence:** pure Dart domain added under `lib/nexus/awakening/domain/` (9 files) and tests under `test/nexus/awakening/domain/` (1 file). No production UI/settings/playback/DSP/TTS changes. `git diff --check` passed. Dart/Flutter SDK unavailable locally so tests not executed (`TEST_NOT_EXECUTED`).

## W-04.1 Verification Addendum (2026-12-31)
- Gate revalidated: HEAD `40536c727bca0b8798b2742aa8566ad2985a25d2` (W-04 commit) on `v4-development`, origin `bbd8b6a31fbf2dec79093fa8ec2c8220bb30651a`, ahead/behind 0/1. Clean tracked state; unrelated untracked `docs/AUDIO_ENGINE_X/` and `docs/V4_ENGINEERING/FOOBAR_*` preserved untouched.
- SDK: no Flutter/Dart available (`NO_FLUTTER`/`NO_DART`).
- Static verification: 9 domain files present; no forbidden imports; no `DateTime.now()`; `git diff --check` PASS; 52 tests in original file + 8 in hardening file = 60 test cases total (NOT EXECUTED).
- Hardening: added `test/nexus/awakening/domain/welcome_policy_hardening_test.dart` (authorized scope) to cover explicit matrix gaps. No production code changes.
