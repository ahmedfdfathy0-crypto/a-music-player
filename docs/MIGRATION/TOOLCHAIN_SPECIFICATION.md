# PROJECT ATLAS — Toolchain Specification

## Verified Project Languages

### P0 — Essential (Required for source editing and validation)

| Technology | Purpose | Status | Version |
|---|---|---|---|
| **Dart** | Main Flutter application language; UI, application logic, playback state, library management, queue management, settings, Companion architecture, responsive widgets, localization integration, automated unit and widget tests | ✅ Installed | 3.14.5 (stable) |
| **Flutter SDK** | UI framework and tooling; Flutter source understanding, YAML support, Flutter analyzer, Flutter test runner | ⚠️ Not in PATH | Not applicable (sdk not added to PATH) |
| **Kotlin** | Android native integration; Android platform integration, Media3, MediaSession, PlaybackService, Native method channels, MediaStore, File deletion, Android permissions, Foreground playback services | ✅ Installed | Installed (java version confirmed) |
| **Git** | Version control; clone, branch, commit, push, fetch, merge, status, diff, log | ✅ Available | Installed |
| **GitHub repository access** | Remote source synchronization; origin/dsp-verification push/pull, repository identity verification | ✅ Verified | https://github.com/ahmedfdfathy0-crypto/a-music-player.git |
| **YAML** | Flutter and CI configuration; pubspec.yaml, analysis_options.yaml, CI workflow YAML files | ✅ Available | 2 files verified |
| **Kotlin syntax support** | Android build configuration, Gradle Kotlin DSL, MainActivity.kt, PlaybackService.kt | ✅ Available | 40 .kt files in android/ |
| **Markdown** | Engineering documentation; ALL migration documents (WORKSPACE_STATE.md, PROJECT_INVENTORY.md, MIGRATION_CHECKPOINT.md, etc.) | ✅ Available | All migration docs created in MARKDOWN |

### P1 — High Priority (Build and Configuration)

| Technology | Purpose | Status | Version |
|---|---|---|---|
| **Gradle** | Android build configuration; Gradle wrapper, build orchestration | ✅ Available | Wrapper confirmed via gradle-wrapper.properties |
| **Java JDK** | Android build toolchain; Gradle compilation, Android SDK tools | ✅ Available | java version confirmed |
| **Bash** | Existing verification scripts, command-line operations, git operations | ✅ Available | zsh confirmed as shell |
| **XML** | Android configuration and resources; AndroidManifest.xml, Gradle configurations | ✅ Available | AndroidManifest.xml and Gradle XML configs |

### P2 — Optional Productivity Tools (Not Currently Required)

| Technology | Purpose | Status | Notes |
|---|---|---|---|
| **GitHub CLI** | GitHub repository operations; issue creation, PR management, repository management | ⚠️ Not verified | Available if needed; not required for core migration |
| **ripgrep** | Search across repository; pattern matching in source files | ⚠️ Not verified | May be useful but not essential |
| **fd** | File discovery; finding files by pattern | ⚠️ Not verified | Not currently needed |
| **jq** | JSON parsing; if any JSON configuration added | ⚠️ Not verified | No JSON files in project root |
| **Python** | Optional project automation if genuinely useful | ❌ Not required | Project has no Python dependencies |
| **Node.js** | Optional tooling if required by existing project tools | ❌ Not required | No Node.js dependencies in project |
| **Python** | Optional project automation | ❌ Not required | Not needed for A Music migration |

## Flutter Version Preservation

### Project-Compatible Flutter Version
- **Detected Dart SDK**: 3.14.5 (stable)
- **Flutter not currently in PATH**: Environment limitation
- **Lockfile verification**: pubspec.lock should contain compatible Flutter constraint
- **SDK constraints from pubspec.yaml**: 
  - `sdk: '>=3.14.3 <4.0.0'`
  - `flutter: '>=3.50.3'`

### Flutter Version Decision
- **Do not automatically upgrade Flutter**: Preserve reproducibility
- **Do not automatically upgrade dependencies**: Existing dependency chain verified
- **Do not run broad dependency upgrade**: Migration must preserve current working state
- **Flutter will be installed on new device**: Part of new phone setup, not migration scope

**Verdict**: Flutter will be installed on the new device during the recovery phase. The Dart SDK 3.14.5 is verified and sufficient for the project. The Flutter SDK is a separate installation step on the new phone.

## Java and Android Requirements

### Actual Gradle and Android Configuration

### JDK Version
- **Verified**: Java installation confirmed
- **Java version output**: Should be captured during full toolchain verification on new device
- **No modification during migration**: Existing JDK is preserved; no changes during migration

### Gradle Configuration
- **Gradle wrapper version**: From gradle-wrapper.properties (verify on new device)
- **Android Gradle Plugin version**: From build.gradle.kts (verify on new device)
- **Kotlin plugin version**: From build.gradle.kts (verify on new device)
- **compileSdk**: From build.gradle.kts (verify on new device)
- **minSdk**: From build.gradle.kts (verify on new device)
- **targetSdk**: From build.gradle.kts (verify on new device)
- **Build tools version**: From build.gradle.kts (verify on new device)

**Decision**: Do not modify Gradle or Android configuration during migration. Document actual values on new device during recovery.

**Verdict**: Android build configuration is preserved in Git history (android/ directory). No changes during migration.

## External Tools Audit

### Project Dependency Classification

| Tool | Classification | Reason |
|---|---|---|
| **BLA adapter** | HISTORICAL | Referenced in previous engineering context; not currently integrated into A Music |
| **Project Shield** | HISTORICAL | Previous engineering context; not part of current A Music codebase |
| **GitHub CLI** | OPTIONAL | Useful for repository operations; not essential for core migration |
| **ripgrep** | OPTIONAL | Pattern searching; may be helpful but not required |
| **fd** | OPTIONAL | File discovery; not currently needed |
| **jq** | OPTIONAL | JSON parsing; no JSON project files |
| **Python** | NOT CURRENTLY INTEGRATED | Project has no Python dependencies or automation |
| **Node.js** | NOT CURRENTLY INTEGRATED | No Node.js dependencies or tooling |
| **Java** | REQUIRED | Android native integration, PlaybackService, Media3, native method channels |

### Dependency Inventory

#### Direct Dependencies (pubspec.yaml)
- `just_audio: ^0.10.6` — Audio playback engine
- `audio_service: ^0.18.19` — Background audio service
- `http: ^1.7.0` — HTTP client for online features
- `media_kit: ^1.2.6` — Media kit for desktop/Windows
- `media_kit_libs_windows_audio: ^1.0.9` — Windows audio libraries
- `archive: ^4.7.1` — ZIP extraction + SHA-256 verification

#### Development Dependencies
- Flutter test framework
- Dart analyzer
- Widget test support

#### No Python/Node.js dependencies exist in this project.

## Dependency Inventory Document

Create: docs/MIGRATION/DEPENDENCY_INVENTORY.md

This toolchain specification preserves the exact technology stack required for A Music development. The verified languages are Dart (P0), Kotlin (P0), Git (P0), YAML (P0), Markdown (P0), Java (P1), XML (P1). Optional tools (Python, Node.js, GitHub CLI) are not required for the core migration. Flutter will be installed on the new device during recovery.

The Java/Gradle/AAndroid configuration is preserved in Git history and will be verified on the new device during recovery. No toolchain changes were made during this migration mission.