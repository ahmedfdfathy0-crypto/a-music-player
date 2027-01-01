# A Music

**A Music** is a modern Android music player built with Flutter and a native Android playback/DSP stack. It focuses on local-library playback, a dedicated audio-engine boundary, queue-driven playback, and evidence-based diagnostics (SENTINEL) while keeping the core player stable.

> Developer: **Ahmed** · Instagram: [ahm._x8](https://www.instagram.com/ahm._x8) · Repository: [a-music-player](https://github.com/ahmedfdfathy0-crypto/a-music-player) · Releases: [GitHub Releases](https://github.com/ahmedfdfathy0-crypto/a-music-player/releases)

![V4 Verification](https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/workflows/v4-verification.yml/badge.svg?branch=v4-development)
![Build APKs](https://github.com/ahmedfdfathy0-crypto/a-music-player/actions/workflows/build-apk.yml/badge.svg)

## Project Identity

- **Official name:** A Music
- **Package / application ID:** `com.a.musicplayer` (stable, unchanged)
- **Current documented baseline:** V3.4.5 (`version: 3.4.5+73`, baseline SHA `537e1eba5966b6f7ad8022b2c4efe46d468af601`)
- **Frozen historical baseline:** V3.3.5 tag `v3.3.5` (preserved)
- **Active development branch:** `v4-development`
- **Current generation:** V4 (stabilization, diagnostics, and controlled feature work on top of the V3.3.5 frozen baseline)

## What A Music Is

A Music is an offline-first local music player for Android. It combines a Flutter UI with a native Android playback service (Media3/ExoPlayer) and a native DSP processor. The project is engineered around a protected playback/audio boundary: playback, queue, audio focus, and DSP behavior are treated as sensitive core systems.

## What It Solves

- Reliable local music playback from the device library (MediaStore).
- Background playback with Android media session/notification integration.
- Queue and playback controls with a dedicated native playback service.
- Audio enhancement through a native DSP path (existing, protected implementation).
- Evidence-first debugging for playback issues through SENTINEL diagnostics.

## Main Application Capabilities (Current / Baseline)

- **Local library:** songs, albums, artists, genres/playlists/library views backed by Android MediaStore scanning.
- **Playback:** native Media3/ExoPlayer service, background playback, notification/media-session controls, queue playback.
- **Audio engine:** native DSP processor and audio settings (existing implementation; protected boundary).
- **Player UX:** now-playing UI, queue, search/filter/sort, favorites/recents/history-oriented library features (as implemented in current codebase).
- **Diagnostics:** SENTINEL local diagnostics recorder/export for playback troubleshooting (sanitized, local-only).
- **Android integration:** Flutter UI + Kotlin native layer via MethodChannel, app widgets/island-related Android components (as present in codebase).

## Planned / Not Implemented (Do Not Treat as Completed)

- **NEXUS Companion (MAX / JARVIS):** architecture/planning documentation exists; implementation is not authorized/complete.
- **Online music expansion:** architecture/foundation planning exists; provider/streaming decisions and full product rollout are not complete.
- **Lock Screen 2.0 / major UI redesign phases:** planned in master plan; not claimed complete.
- **Automatic audio-issue resolution:** not claimed; playback issues require evidence-based investigation.

## Architecture Summary

A Music uses a layered architecture:

- **Flutter UI (Dart):** screens, state, library presentation, settings UI, diagnostics UI.
- **Platform bridge (MethodChannel):** explicit commands/events between Flutter and Android.
- **Native Android playback (Kotlin):** `PlaybackService` (Media3/ExoPlayer session/service), queue/media item handling, playback state.
- **Native DSP:** `AMusicDspProcessor` and related DSP configuration/application path (protected).
- **Diagnostics:** native playback diagnostics queue + Flutter drain/mapper/recorder/export (SENTINEL).

See: [docs/ARCHITECTURE/README.md](docs/ARCHITECTURE/README.md)

## Technology Stack

- **UI:** Flutter (Dart)
- **Android native:** Kotlin, Android SDK/Gradle
- **Playback:** AndroidX Media3 / ExoPlayer, MediaSession/MediaSessionService
- **Platform integration:** Flutter MethodChannel
- **Build/CI:** GitHub Actions workflows (`v4-verification.yml`, `build-apk.yml`, release/DSP workflows present)
- **Minimum/target Android config:** see `android/app/build.gradle.kts` and Flutter project config

## Audio Engine Overview

The audio engine is a protected core subsystem. It includes the native playback service, Media3 player configuration, queue progression, and DSP processing. Changes to DSP algorithms, playback behavior, queue/auto-next behavior, audio focus handling, and Media3 configuration require explicit authorization and evidence.

See: [docs/AUDIO_ENGINE/README.md](docs/AUDIO_ENGINE/README.md)

## Playback and Queue Architecture

Playback is owned by the native Android service (single playback owner). Flutter sends commands and renders authoritative playback state; it does not own a second playback engine. Queue progression/auto-next behavior is handled in the native playback path and is covered by playback guards and SENTINEL evidence.

See: [docs/ARCHITECTURE/PLAYBACK_AND_QUEUE.md](docs/ARCHITECTURE/PLAYBACK_AND_QUEUE.md)

## SENTINEL Diagnostics

SENTINEL is the project's evidence-first diagnostics system for playback/runtime investigations. It captures sanitized, bounded local diagnostic events and exports a local report. It does not upload data automatically and does not claim physical audio output measurement.

See: [docs/SENTINEL/README.md](docs/SENTINEL/README.md)

## Privacy and Security

- No automatic diagnostic upload.
- Diagnostic reports are sanitized/bounded and intended for local export/sharing by the user.
- Secrets/keystore/signing material must never be committed.
- NEXUS (planned) is optional, disabled-by-default by design, and must follow strict permission/privacy boundaries.

See: [docs/SECURITY/README.md](docs/SECURITY/README.md)

## Installation / Development Requirements

### Prerequisites
- Flutter SDK compatible with the repository's `pubspec.yaml`
- Android SDK / platform tools
- JDK/Gradle toolchain compatible with Android Gradle Plugin setup
- Android device/emulator for playback validation (physical device required for real audio evidence)

### Setup
```bash
flutter pub get
```

### Run (debug)
```bash
flutter run
```

## Testing Instructions

```bash
flutter test
flutter analyze
```

Project-specific guard scripts (when relevant):
```bash
bash scripts/check_playback_guards.sh
bash scripts/check_delete_guards.sh
bash scripts/check_release_rules.sh
```

> Note: Real playback/audio behavior requires Android runtime/device validation. Passing unit/CI checks does not prove audible output.

## Build Instructions

Debug APK:
```bash
flutter build apk --debug
```

Release APKs (authorized release flow only; requires proper signing config/secrets):
```bash
flutter build apk --release --split-per-abi
flutter build apk --release
```

See: [docs/PROJECT_MASTER_PLAN/GITHUB_RELEASE_STRATEGY.md](docs/PROJECT_MASTER_PLAN/GITHUB_RELEASE_STRATEGY.md) and [docs/PROJECT_MASTER_PLAN/SECURITY_SIGNING_POLICY.md](docs/PROJECT_MASTER_PLAN/SECURITY_SIGNING_POLICY.md)

## Roadmap

The roadmap is staged and evidence-driven. High-level tracks:
- Core player stability and playback correctness
- Audio engine verification (protected)
- SENTINEL diagnostics reliability
- NEXUS architecture/planning (separate implementation authorization required)
- UI/UX and performance improvements
- Release/CI hardening

See: [docs/ROADMAP/README.md](docs/ROADMAP/README.md)

## Known Limitations

- Some historical docs are planning/audit artifacts and may describe future work; check status labels.
- Real-device audio behavior cannot be fully proven by static analysis or unit tests.
- NEXUS is documented as a planned subsystem and is not implemented.
- Playback issues are tracked evidence-first; no silent "fixed" claim without runtime evidence.

## Contribution Guidelines

- Preserve protected playback/DSP boundaries unless explicitly authorized.
- Do not commit secrets, keystore files, tokens, or local credentials.
- Prefer small, reviewable changes with tests/guards.
- Use evidence-based claims (source, tests, CI, device runtime).
- Keep docs accurate: mark implemented vs planned vs deferred.

## Documentation Index

- [Project Repository Standard](docs/PROJECT_REPOSITORY_STANDARD.md)
- [Architecture](docs/ARCHITECTURE/README.md)
- [Audio Engine](docs/AUDIO_ENGINE/README.md)
- [SENTINEL Diagnostics](docs/SENTINEL/README.md)
- [Project NEXUS (planned)](docs/PROJECT_NEXUS/README.md)
- [Security & Privacy](docs/SECURITY/README.md)
- [Roadmap](docs/ROADMAP/README.md)
- [Project Master Plan](docs/PROJECT_MASTER_PLAN/README.md)
- [V4 Engineering](docs/V4_ENGINEERING/README.md)

## License

No license file is currently present in the repository root. Treat usage/distribution status as **unspecified** until an explicit license is added by the owner.
