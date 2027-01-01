# A Music — Project Repository Standard

## Status
- **Type:** Documentation / repository organization report
- **Date:** 2026-12-31 (local repository audit)
- **Repository:** `ahmedfdfathy0-crypto/a-music-player`
- **Branch:** `v4-development`
- **Starting HEAD (this mission):** `537e1eba5966b6f7ad8022b2c4efe46d468af601`
- **Production code changes:** none (documentation-only mission)

## 1. Project Identity

**A Music** is a modern Android music player (Flutter + native Android/Kotlin) with a protected playback/DSP architecture and local evidence-first diagnostics (SENTINEL).

- Official name: **A Music**
- Package ID: `com.a.musicplayer`
- Current documented baseline: **V3.4.5** (`3.4.5+73`)
- Frozen baseline tag: **v3.3.5** (preserved)
- Active branch: **v4-development**

The repository presents A Music as a core-player-first project: playback correctness, audio-engine integrity, diagnostics evidence, and controlled roadmap execution take priority over unverified feature expansion.

## 2. Documentation Structure

### Canonical entry points
- `README.md` — project overview, setup, build/test, roadmap, limitations.
- `docs/PROJECT_REPOSITORY_STANDARD.md` — this standard/report.

### Organized documentation domains
- `docs/ARCHITECTURE/` — app/native architecture, playback/queue/state/data flow.
- `docs/AUDIO_ENGINE/` — audio engine boundaries, DSP/playback responsibilities, protection rules.
- `docs/SENTINEL/` — diagnostics architecture, investigations, evidence, runtime test plans.
- `docs/PROJECT_NEXUS/` — official NEXUS Companion planning summary (MAX/JARVIS) and boundaries.
- `docs/SECURITY/` — permissions, privacy, secrets, data handling, consent.
- `docs/ROADMAP/` — staged roadmap and status rules.

### Existing historical/planning domains (preserved)
- `docs/PROJECT_MASTER_PLAN/` — master plan and phase reports.
- `docs/V4_ENGINEERING/` — V4 engineering baseline/audit notes.
- `docs/NEXUS/` — detailed NEXUS planning/spec set (untracked/preserved work; not moved).
- `docs/AUDIO_ENGINE_X/` — Audio Engine X research/planning (untracked/preserved work; not moved).
- `docs/ENVIRONMENT/`, `docs/MIGRATION/`, `docs/releases/` — environment/migration/release records.

## 3. Architecture References

Primary references:
- [docs/ARCHITECTURE/README.md](ARCHITECTURE/README.md)
- [docs/ARCHITECTURE/PLAYBACK_AND_QUEUE.md](ARCHITECTURE/PLAYBACK_AND_QUEUE.md)
- [docs/AUDIO_ENGINE/README.md](AUDIO_ENGINE/README.md)
- [docs/SENTINEL/README.md](SENTINEL/README.md)
- [docs/PROJECT_MASTER_PLAN/MASTER_PLAN.md](PROJECT_MASTER_PLAN/MASTER_PLAN.md)

Source-of-truth code areas (for audits):
- Flutter UI/state: `lib/`
- Native playback service: `android/app/src/main/kotlin/com/a/musicplayer/PlaybackService.kt`
- Native bridge: `android/app/src/main/kotlin/com/a/musicplayer/MainActivity.kt`
- Native DSP: `android/app/src/main/kotlin/com/a/musicplayer/AMusicDspProcessor.kt`
- Android manifest/service declarations: `android/app/src/main/AndroidManifest.xml`

## 4. Security / Privacy Standards

- No secrets, keystore material, tokens, or private credentials in git.
- Diagnostics are local-only, bounded, sanitized; no automatic upload.
- Sensitive permissions (storage/media/audio/overlay as applicable) must be documented and user-consented.
- NEXUS is planned as optional/disabled-by-default; no raw audio/mic access; no second playback engine; no DSP/Media3 interference.
- Release/signing policy remains governed by existing master-plan security docs and GitHub secrets.

See: [docs/SECURITY/README.md](SECURITY/README.md)

## 5. Documentation Rules

- Distinguish **implemented**, **partially implemented**, **planned**, **deferred**, and **deprecated**.
- Do not mark future phases complete.
- Do not claim playback/audio fixes without evidence (source + tests/CI + device runtime where required).
- Preserve historical evidence (SHAs/tags/releases) as immutable records.
- Do not move/delete existing docs without reference review and content preservation.
- Keep README badges verifiable (linked to real workflows/files).

## 6. Remaining Documentation Gaps

- README badges reflect workflow existence; they do not by themselves prove current runtime audio correctness.
- Some master-plan/NEXUS docs contain detailed plans that need periodic status reconciliation against actual code.
- `docs/NEXUS/` is a rich untracked planning set; it should be reviewed for commit/push as a deliberate docs batch (preserving content) when appropriate.
- `docs/AUDIO_ENGINE_X/` is untracked planning/research and should remain clearly separated from the protected production audio engine.
- License is unspecified (no root LICENSE file) — owner decision required.
- Public API/reference-level Dart/Kotlin docs are limited; architecture docs provide high-level mapping but not full symbol-level reference.
- Device/runtime evidence for current playback issues remains incomplete (SENTINEL Phase 09/10 follow-up).

## 7. Safe Scope Statement

This mission created/updated documentation only. It did not modify DSP algorithms, playback/queue/auto-next behavior, audio focus, Media3 configuration, signing identity, keystore, application ID, version, or release tags. All untracked work was preserved.
