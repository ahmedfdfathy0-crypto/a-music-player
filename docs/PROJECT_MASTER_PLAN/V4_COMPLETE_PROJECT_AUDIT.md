# V4 Complete Project Audit (Phase 00)

## Status
- Phase: **V4 Phase 00 — Inspection/Audit/Architecture/Roadmap** (documentation only)
- Date: 2026-12-30
- Branch: `dsp-verification`
- Starting HEAD (this phase): `9487f999ad41e4a277d33e745e38fbe554004d06`
- Release baseline: `v3.3.2` (tag -> `9cd994aea1e6de5780add4077023ffcbc324d52e`, published)
- No app source code changed in this phase.

## Evidence sources inspected
- Repo state: `git status/branch/log/tag/remote`.
- Flutter/Dart: `pubspec.yaml`, `lib/main.dart`, `lib/player/player_home_state.dart`, `lib/app/app_models.dart`, `lib/app/settings_controller.dart`, `lib/app/platform_channels.dart`, `lib/online_music.dart`, `lib/online/*`, `lib/desktop/*` (structure), `lib/cue.dart`.
- Android native: `android/app/src/main/kotlin/com/a/musicplayer/*` (structure + key files by name/grep), `android/app/build.gradle.kts`.
- Tests/CI: `test/*`, `.github/workflows/*`, recent CI runs/releases via `gh`.
- Planning/spec: `docs/PROJECT_MASTER_PLAN/*`, owner-provided `A_MUSIC_COMPANION_SPEC_v1.1.md` (copied to `docs/PROJECT_MASTER_PLAN/A_MUSIC_COMPANION_SPEC.md`).

## Existing application architecture (verified)

### Flutter/UI
- Entry/UI monolith: `lib/main.dart` (~166k) plus `lib/player/player_home_state.dart` (large stateful controller/UI-part) hold most app UI/state.
- Modular slices exist: `lib/app/app_models.dart` (settings/models), `lib/app/settings_controller.dart` (native settings bridge), `lib/app/platform_channels.dart` (`com.a.musicplayer/player|dsp|settings`), `lib/online/*` (Jamendo foundation), `lib/desktop/*` (desktop shell/player/updater).
- State management: StatefulWidget + local state in `PlayerHomeState` + `SettingsController` (`ChangeNotifier`) persisted via native settings channel. No Provider/Riverpod/Bloc.

### Native Android
- Playback: `PlaybackService.kt` (Media3 ExoPlayer + MediaSession/notification integration, foreground service).
- Bridge/UI host: `MainActivity.kt` (method channels, permissions, library scan/metadata, lyrics, downloads/updates, settings bridge, browser/online helpers).
- DSP: `AMusicDspProcessor.kt` (**frozen**).
- Supporting: `MusicIslandService.kt`, `AMusicNotification.kt`, `AWidgetProvider.kt`, `ControlReceiver.kt`, `BootReceiver.kt`, `PlaybackTileService.kt`, `RemoteServer.kt`, `AudioDownloader.kt`, `UpdateManager.kt`, `ReplayGainReader.kt`, `TrimExporter.kt`, `WebBrowserActivity.kt`, `WebMediaService.kt`.

### Playback architecture
- Single playback path: Flutter -> `playerChannel` -> `MainActivity/PlaybackService` (Media3). Queue play uses `playQueue` with track maps.
- Native owns playback service/session; Flutter mirrors state via `getState`/refresh.
- No second player/service found.

### Persistence
- App settings persisted through Android `settingsChannel` (`getSettings`/`setSettings`) mapped by `AppSettings`.
- Local media metadata/lyrics/downloads handled by Android side (MediaStore/file/output paths) — details need deeper runtime verification.
- Local playlists/favorites/queues/ratings/bookmarks etc. stored in settings JSON fields (source evidence: `AppSettings` fields).

### Testing/CI
- Flutter tests: `test/widget_test.dart`, desktop tests, `test/cue_test.dart`, `test/online/jamendo_provider_test.dart`; owner-protected `test/lock_screen_interaction_test.dart` exists (untracked locally).
- Android DSP tests: `android/app/src/test/kotlin/com/a/musicplayer/audio/*` (JUnit/JVM, historical CI evidence).
- CI workflows: `build-apk.yml`, `build-windows.yml`, `dsp-verification.yml`, release workflows. Widget tests are `continue-on-error` in build-apk due desktop native hook environment issue observed.

## Core player audit summary

| Area | Status | Evidence | Notes / risk |
|---|---|---|---|
| App startup/navigation/main layout | Existing / Needs verification | `main.dart`, `PlayerHomeState` tabs/layout | Large monolith; behavior needs runtime QA. |
| Now Playing | Existing | `player_home_state.dart` now-playing/controls/lyrics sections | Recently polished (source); runtime/RTL QA pending. |
| Mini Player | Existing | `player_home_state.dart` (`mini player` section) | Source-polished; runtime QA pending. |
| Queue management | Existing | `playQueue`, `getQueue`, named queues, smart queue | Needs focused regression tests. |
| Playback controls/seek/repeat/shuffle | Existing | player channel commands/state | Native-state sync complexity. |
| Background/notification/lock controls | Existing | `PlaybackService`, `AMusicNotification`, lock settings | Device QA pending. |
| Local library scan/search/sort | Existing | `MainActivity`/`PlayerHomeState`/`AppSettings` | Large-file complexity; no runtime verification this phase. |
| Albums/Artists/Genres/Folders/Playlists/Favorites | Existing/Partial | tabs/smart lists/playlists in `PlayerHomeState` | Playlists modal-based; redesign partially done. |
| Metadata/tag/covers/cue | Existing/Partial | `cue.dart`, tag/cover override settings, Android helpers | Needs targeted audit/tests. |
| Lyrics | Partial | lyrics fetch/save/offset/auto-lyrics code present | Provider/runtime behavior not fully verified. |
| Sleep timer/crossfade/speed/EQ | Existing | settings/DSP/playback keys (`sleep`, `crossfadeMs`, `speed`, EQ) | Runtime device verification pending. |
| Settings/personalization | Existing | `AppSettings` + settings UI | Large settings surface; consistency risk. |
| Desktop | Existing | `lib/desktop/*` | Separate target; not primary V4 Android focus. |
| Online Music (Jamendo foundation) | Partial (foundation/gated) | `lib/online/*`, docs Phase 01-03 | Frozen for V4 roadmap execution except preservation. |
| Quran/Recitations/Browser | Existing | `online_music.dart` | Must remain intact. |

## Suspected/confirmed issues (evidence-based)
- **Confirmed CI issue:** widget tests fail in build-apk workflow due `cnativeapi` GTK/X11/Xi hook on Ubuntu runner (workflow `continue-on-error`). Not app runtime regression evidence.
- **Confirmed risk:** very large `main.dart` / `player_home_state.dart` / `MainActivity.kt` / `PlaybackService.kt` increase regression risk and slow safe changes.
- **Suspected (needs verification):** runtime behavior for lyrics provider quality, lock-screen/notification behavior across OEMs, library refresh edge cases, background playback edge cases, accessibility semantics on custom controls.
- **No confirmed DSP/playback engine defect** found in this audit phase.

## Protected systems (must remain unchanged)
- DSP engine frozen (`AMusicDspProcessor.kt` + algorithms/constants/tests).
- Playback architecture (Media3/MediaSession/PlaybackService/MainActivity/player channel) — no second player/service/session.
- Local Library behavior/persistence/identity.
- Signing identity/keystore/secrets/appId/namespace/release config.
- Version unchanged in Phase 00 (`3.3.2+69` remains). No source-code changes made in this phase.
- Online Music development frozen (foundation preserved).
- No APK/AAB, no GitHub Release, no main merge.

## Audit limitations
- Static inspection only; no Flutter/Android runtime, no device/emulator, no local `flutter analyze/test/build`.
- Large files were sampled by targeted grep/section reads, not full line-by-line review.
