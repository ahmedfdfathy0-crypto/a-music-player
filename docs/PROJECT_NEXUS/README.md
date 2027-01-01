# Project NEXUS — Planned Companion Architecture

## Status
- **Planning/documentation:** present
- **Implementation:** **NOT authorized / NOT implemented**
- **Production behavior impact:** none (this is planning documentation)

## Official Identity

- **NEXUS** — central companion system (orchestration layer).
- **MAX** — conversational assistant personality/profile.
- **JARVIS** — advanced AI assistant mode/profile.

NEXUS is a future optional companion layer for A Music. It is not the music engine and must never replace core playback.

## Product Intent (Planned)

NEXUS is designed to provide an assistant experience around A Music without harming playback stability or privacy. The companion may react to safe app-level context (for example playback state metadata exposed by existing interfaces) and assist the user through controlled, permission-aware features.

## Required Capability Targets (Planned)

- Language support targets: Modern Standard Arabic, Egyptian Arabic/mixed Arabic, English, Arabizi.
- User-selectable mode: MAX, JARVIS, or dual mode.
- Long-term expandable memory with explicit user controls.
- Music-aware contextual reactions based on safe, high-level playback events.
- Customizable companion characters.
- Optional animated companion.
- Accessibility and Arabic RTL support.
- Local/offline core capabilities where technically possible.
- Optional external AI providers (explicitly user-controlled).

## Architectural Restrictions (Mandatory)

- Companion must remain **optional and disabled by default**.
- Core companion functions must work offline where technically possible.
- No advertisements, subscriptions, or paid companion packs.
- Do not access raw audio or microphone.
- Do not create a second media player or MediaSession.
- Do not replace or modify the existing DSP architecture.
- Do not interfere with Media3 playback.
- Companion must consume safe, high-level playback events only.
- Any permitted app-level actions must use controlled existing interfaces.
- Floating mode requires explicit overlay permission.

## Proposed Layering

```text
A Music Core (protected)
  PlaybackService / Media3 / DSP / Library / UI state
        |
        | safe, read-only/high-level events + controlled actions
        v
NEXUS (planned orchestration)
  - identity/profile selection (MAX/JARVIS/Neutral)
  - policy/privacy gates
  - context authorization
  - memory boundary
  - optional voice/provider adapters
        |
        v
Companion UI (planned, optional)
  - text/voice presentation
  - animated character (optional)
  - accessibility/RTL
```

## Data / Privacy Position (Planned)

- Local-first by default.
- No raw audio capture.
- No hidden microphone access.
- External AI providers only when explicitly enabled/configured by user.
- User controls for memory visibility, deletion, export (design requirement).
- Permissions requested only for features that need them.

## Existing Detailed Planning Docs

Detailed (preserved) planning set exists under `docs/NEXUS/` (indexed by `docs/NEXUS/00_README.md`). This `docs/PROJECT_NEXUS/` page is the repository-standard summary; the `docs/NEXUS/` set contains deeper phase/spec material.

Key references:
- [../NEXUS/00_README.md](../NEXUS/00_README.md)
- [../NEXUS/04_SYSTEM_ARCHITECTURE.md](../NEXUS/04_SYSTEM_ARCHITECTURE.md)
- [../NEXUS/20_AUDIO_SAFETY.md](../NEXUS/20_AUDIO_SAFETY.md)
- [../NEXUS/22_PRIVACY_AND_DATA.md](../NEXUS/22_PRIVACY_AND_DATA.md)
- [../NEXUS/30_IMPLEMENTATION_ROADMAP.md](../NEXUS/30_IMPLEMENTATION_ROADMAP.md)

## Implementation Rule

No NEXUS production implementation starts without separate explicit authorization, phase scope, and acceptance criteria. Planning docs do not authorize code changes.
