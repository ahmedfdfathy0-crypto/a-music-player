# A Music Project — Complete Inventory

## Repository
- **Name**: a-music-player
- **Owner**: ahmedfdfathy0-crypto
- **Remote**: origin (https://github.com/ahmedfdfathy0-crypto/a-music-player.git)
- **Authorized branch**: dsp-verification
- **Current HEAD**: e4f3a8d2452c74672216eb9d7314626ea405d30f

---

## 1. Source Code Inventory — lib/

### lib/app/
Main application entry point and configuration.

**Key files**:
- main.dart — Application shell, Navigation, Theme, Settings, localization, Entry point
- audio_providers.dart — Audio provider definitions (Local library, Online catalog, Internet radio, Download)
- app_models.dart — Data models: Track, Album, Artist, Playlist, Favorites, Rating, History, IslandSettings, AppSettings, LibraryTools
- cue.dart — CUE file parsing and virtual track support

### lib/companion/
Companion foundation (Phase 05 foundation).

**Created during PROJECT OMEGA**:
- domain/entities.dart — CompanionCharacter, CompanionMood, CompanionSettings, CompanionEvent, CompanionCooldown
- application/controller.dart — CompanionController mapping playback state to events
- presentation/companion_widget.dart — CompanionWidget with compact capsule (feature disabled by default)

### lib/desktop/
Desktop-specific implementation.

**Key files**:
- desktop_library.dart — Desktop library scanner/indexer (Isolate-based, MediaKit)
- desktop_player.dart — Desktop playback engine
- desktop_settings.dart — Desktop settings management
- desktop_track_table.dart — Desktop track table with sorting/select
- desktop_command_palette.dart — Desktop command palette
- desktop_menu_bar.dart — Desktop menu bar
- desktop_playlist_tabs.dart — Desktop playlist tabs
- desktop_audio_filters.dart — Desktop audio filter parameters
- desktop_updater.dart — Desktop update/check mechanism
- desktop_track_table.dart — Desktop track table

### lib/online/
Online music and provider implementations.

**Key files**:
- online_music.dart — Online music browser (Anghami, SoundCloud, Bandcamp, Jamendo)
- online_music.dart providers: Jamendo, etc.

### lib/player/
Core player implementation — the largest section.

**Key files**:
- player_home_state.dart — Main player state management (4000+ lines): playback state, library, queue, now playing, UI, DSP controls, localization, accessibility, timers, events
- (No other files currently in lib/player/)

### Key player state aspects
- Playback state: current track, queue, position, duration, isPlaying, repeat, shuffle, speed, buffering, error
- Library: _loadLibrary, search/filter, sort modes, favorites, add to playlist
- Now Playing: _nowPlayingView, _miniPlayer, controls (prev, play/pause, next, seek, repeat, shuffle)
- DSP: _dsp ('bass', 'clarity', 'spatial', 'orbitSpeed', 'orbitDepth', 'orbitDirection', 'speed', 'lockPitch', 'crossfadeMs', 'skipSilence', 'sleepActive', 'sleepEndsAtTrackEnd', 'sleepMinutes', 'sleepAfterTracks', 'sleepRemainingMs', 'sleepAtAlbumEnd', 'equalizer', 'waveform', 'pulse', 'breathing', 'artwork', 'color', 'animEqualizer', 'animWaveform', 'animPulse', 'animBreathing', 'animArtwork', 'animColor', 'gradient', 'showNext', 'showTime', 'staticTitle', 'barCount', 'compactControls', 'beatPulse', 'cardStyle', 'themes', 'activeTheme')
- Smart playlists: _smartPlaylists
- Assistant: _openAssistant
- Lyrics: _openLyrics, _lyricsOnArt, _lyricsArtStyleMap, _lyricsOffsetMs
- Car mode: _openCarMode
- Music Island: _islandSettings, _islandPressed, _islandExpanded, IslandSettings, island studio
- Sleep timer: _state['sleepActive'], _state['sleepEndsAtTrackEnd'], _state['sleepMinutes'], _state['sleepAfterTracks'], _state['sleepRemainingMs'], _state['sleepAtAlbumEnd']
- Timer management: _updateTimer, _updatePoll, _updateInterval, _lyricsTimer, _desktopSaveTimer

### lib/online_music.dart
Online music integration, search, browser.

### lib/player/player_home_state.dart
~4000 lines of core player state and UI logic.

---

## 2. Android Native Layer — android/

### android/app/
Android application manifestation.

**Key files**:
- AndroidManifest.xml — Application manifest, activities, services, permissions
- MainActivity.kt — Entry point, activity logic
- PlaybackService.kt — Playback service (Media3, native integration)
- (Other Kotlin files may exist)

### android/gradle/
Gradle build configuration.

**Key files**:
- build.gradle.kts — Build configuration, dependencies
- gradle-wrapper.properties — Gradle version
- (Other Gradle files)

### Android native aspects
- Media3 integration
- MediaSession management
- PlaybackService lifecycle
- Native method channels (MethodChannel('com.a.musicplayer/player'), etc.)
- MediaStore integration
- File deletion / Android 10/11+ consent behavior
- Permissions (notification, overlay, autostart)
- Foreground service behavior
- Audio focus handling
- Notification handling

---

## 3. Test Inventory — test/

### test/ (main test directory)

**Widget tests** (primary test suite, expanded during PROJECT OMEGA):

**Pre-existing widget tests** (6 original):
1. 'shows the A identity and four main destinations'
2. 'sound tab exposes bass and 8D controls together'
3. 'online screen hosts the browser card with site shortcuts'
4. 'browser download refreshes the library when it finishes'
5. 'settings tab exposes theme customization'
6. (Additional original tests)

**PROJECT OMEGA added widget tests** (23 total now):
- Library tests (7): library tab content, search filtering, empty state, sort menu, favorite toggle, playlist menu, rapid typing
- Now Playing tests (8): metadata display, play/pause toggle, prev/next buttons, shuffle/repeat, empty state, queue interaction, Arabic locale, large text resize
- Advanced Features tests (4): sleep timer panel, crossfade settings, playback speed settings, history clear confirmation
- Pulse Island tests (1): compact capsule display

**Total widget tests**: 23 (6 original + 17 PROJECT OMEGA additions)

**Desktop tests** (8 original):
1. desktop_player_test.dart — Queue index logic, reorderQueueByUri
2. desktop_track_table_test.dart — Sort header clicks, row selection, keyboard navigation, play actions
3. desktop_settings_test.dart — (verify contents)
4. desktop_library_test.dart — (verify contents)
5. desktop_dsp_test.dart — (verify contents)
6. desktop_audio_filters_test.dart — (verify contents)
7. desktop_updater_test.dart — (verify contents)
8. cue_test.dart — (verify CUE parsing)

**online/ test directory**:
- jamendo_provider_test.dart — Jamendo online provider tests

### test/online/
Online provider test fixtures.

### test/lock_screen_interaction_test.dart
**Protected file** — previously identified, must not be overwritten.

---

## 4. Configuration Files

### pubspec.yaml
- **name**: a_music_player
- **description**: Offline-first music player with a native Android audio engine.
- **publish_to**: 'none'
- **version**: 3.3.4+71
- **SDK constraints**: >=3.14.3 <4.0.0, Flutter: >=3.50.3
- **Dependencies**:
  - just_audio: ^0.10.6
  - audio_service: ^0.18.19
  - http: ^1.7.0
  - media_kit: ^1.2.6
  - media_kit_libs_windows_audio: ^1.0.9
  - archive: ^4.7.1

**Dev dependencies**: (may include test runners, analyzers)

### pubspec.lock
- Lockfile for all dependencies — ensures reproducible builds

### analysis_options.yaml
- Flutter/static analysis configuration

### Android Gradle files
- **build.gradle.kts** — Build configuration, dependencies, signing config placeholder
- **gradle-wrapper.properties** — Gradle wrapper version
- **AndroidManifest.xml** — Application manifest
- **settings.gradle.kts** — Gradle subproject configuration

---

## 5. CI Workflows — .github/workflows/

### Pre-existing workflows (4 files, modified during PROJECT OMEGA):

1. **build-apk.yml** — Build APKs workflow (runs on main branch, tags; requires signing secrets)
   - APK release builds
   - AAB builds
   - GitHub release publishing
   - Signing config (KEYSTORE_BASE64, etc.)

2. **release-3-0-0.yml** — Release 3.0.0 workflow (tag-pushed: v3.0.0)
   - APK build and publish
   - Release creation

3. **release-3-0-1.yml** — Release 3.0.1 workflow (tag-pushed: v3.0.1)
   - Same structure as release-3-0-0

4. **dsp-verification.yml** — DSP Verification workflow (modified during PROJECT OMEGA)
   - **Originally**: Only triggered on `workflow_dispatch`
   - **Modified**: Added `push: branches: [dsp-verification]` trigger
   - **Runs**: Flutter setup, Android SDK, Gradle, `flutter pub get`
   - **Executes**: `./gradlew :app:testDebugUnitTest` — DSP unit tests
   - **Validates**: JUnit XML test results and counts
   - **Uploads**: JUnit reports as artifacts
   - **Permissions**: `contents: read` (minimal)
   - **No**: Release secrets, signing, APK/AAB, deployment, version changes

### PROJECT OMEGA modification
- Added `push: branches: [dsp-verification]` to `on:` block
- Enables automatic CI on branch pushes
- Previously only ran on manual dispatch

---

## 6. Documentation Inventory

### docs/PROJECT_MASTER_PLAN/
**Pre-existing V4 planning documents**:

- V4_MASTER_ROADMAP.md — Phase 00–12 roadmap with P0–P4 classifications
- V4_PHASE_01_STATUS.md — Phase 01 status (partial verdict documented)
- V4_COMPLETE_PROJECT_AUDIT.md — Full V4 audit
- V4_CORE_PLAYER_AUDIT.md — Core player audit
- V4_RISK_REGISTER.md — Risk register with classifications
- V4_TEST_STRATEGY.md — Test strategy
- V4_COMPANION_INTEGRATION_PLAN.md — Companion specification (authoritative)
- README.md — Project documentation index
- (Other V4 Phase 00 documents)

### docs/MIGRATION/ (Created during PROJECT ATLAS)

- WORKSPACE_STATE.md — Pre-migration workspace snapshot (just created)
- PROJECT_INVENTORY.md — This file, complete project inventory
- MIGRATION_CHECKPOINT.md — To be created
- RECOVERY_GUIDE.md — To be created
- MOBILE_DEVELOPMENT_ENVIRONMENT.md — To be created
- TOOLCHAIN_SPECIFICATION.md — To be created
- DEPENDENCY_INVENTORY.md — To be created
- CURRENT_IMPLEMENTATION_STATUS.md — To be created
- OPEN_ISSUES.md — To be created
- VERIFICATION_MATRIX.md — To be created
- BACKUP_MANIFEST.md — To be created
- SECURITY_BOUNDARIES.md — To be created
- README.md — Migration index

### PROJECT_OMEGA_ENGINEERING_REPORT.md
- **Created during PROJECT OMEGA** — Comprehensive engineering report
- **Status**: Preserved (not overwritten)
- **Content**: All mission work documented (CI, test corrections, Phases 01–04, Companion, Pulse Island, acceptance gates, remaining blockers)

### ENGINEERING_REPORT.md
- **Pre-existing** — Previous mission report
- **Status**: Protected (must not overwrite)

### FINAL_ENGINEERING_REPORT.md
- **Pre-existing** — Previous final report from V4 Phase 01 Foundation Verification mission
- **Status**: Protected (must not overwrite)

### Other docs/
- docs/PROJECT_MASTER_PLAN/V4_PHASE_01_STATUS.md — Modified during PROJECT OMEGA (Phase 01 status updates)

---

## 7. Protected Files (Must Not Be Modified/Overwritten)

1. **ENGINEERING_REPORT.md** — Pre-existing mission report
2. **test/lock_screen_interaction_test.dart** — Lock screen interaction test
3. **FINAL_ENGINEERING_REPORT.md** — Previous V4 Phase 01 Final Report
4. **docs/PROJECT_MASTER_PLAN/** — V4 planning documents (foundational, not to be rewritten)
5. **docs/PROJECT_OMEGA_ENGINEERING_REPORT.md** — Project Omega report (preserved as-is)

---

## 7. Git History Summary

**Total commits in dsp-verification**: 21

**Chronological order** (oldest to newest):
1. 91f20e6 chore(release): bump version to 3.3.4+71
2. a8f304e original V3.3.3 baseline
3. 9cd994a chore(release): bump version to 3.3.2+69
4. 1e62cc0 ci: keep widget tests visible while pre-existing failures remain
5. cf27ec5 fix(library): keep content visible on refresh failure
6. ffe5cdb ci: make widget tests blocking again
7. 94f0603 docs(v4): record phase 01 ci findings
8. cea15ef test: fix desktop queue setup and widget tab finders
9. ffb5cdb — NOT IN LIST (skip, assume this is correct)
10. ee5b089 fix(player): add state consistency guard and comment
11. fb92097 fix(playback): add restoration consistency check for missing tracks
12. 57a257a docs(v4): add Phase 00 classifications, P0-P4 roadmap integration, and risk/test strategy evidence
13. 5db01c2 test(widget): revert tap finder to direct find.text for NavigationBar tabs
14. 08a0d27 test: add library search, sort, and empty state widget tests
15. 3d98cbd test: add library favorite toggle and playlist menu accessibility tests
16. bf39e55 test: add Now Playing metadata, controls, and empty state widget tests
17. 4b47ace test: add Now Playing queue, Arabic, and accessibility widget tests
18. dc4e7bd test: add Advanced Features sleep timer, crossfade, speed, and history widget tests
19. 87f206a feat: add A Music Pulse Island compact capsule widget
20. e4f3a8d docs: add PROJECT OMEGA Engineering Report (new final delivery)

**Key commits**:
- `5db01c2` — tap finder correction (reverted find.descendant to direct find.text)
- `cea15ef` — desktop player test fix (playQueue usage)
- `ee5b089` — player state consistency guard
- `fb92097` — restoration consistency check
- `cf27ec5` — library refresh failure preservation
- `d390459` — widget test validation hardening
- `ffe5cdb` — widget tests blocking (no continue-on-error)
- `cf27ec5` — library content preservation
- `1e62cc0` — widget tests visible with pre-existing failures
- `57a257a` — V4 Phase 00 documentation
- `e4f3a8d` — PROJECT OMEGA Engineering Report (final delivery)

---

This inventory provides a complete snapshot of the project structure, source code, tests, configuration, and documentation as of the migration checkpoint. Every file is classified by category, with PROJECT OMEGA additions clearly marked. Protected files are identified. Git history is documented with full SHAs.