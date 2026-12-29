# A Music — Master Plan

## Vision
A Music aims to be a polished, stable, responsive Android music player with a distinctive identity, reliable playback, smooth interactions, practical customization, Arabic/English support, low-resource-device compatibility, and a professional, secure release process.

## Core Principles
- **Reliability first:** playback, persistence, and state restoration before decorative features.
- **Real Android behavior:** use supported Android/Media3 APIs; do not claim unsupported system control.
- **Premium but lightweight:** smooth, restrained motion and visuals; no heavy effects by default.
- **Accessible:** readable contrast, scalable text (80%–140%), RTL/LTR support, reduced motion.
- **Maintainable:** clear ownership of state, no duplicate playback engines, no conflicting settings stores.
- **Secure releases:** stable signing identity, no secrets in repo/logs/artifacts.

## Current Baseline (historical evidence)
- Branch: `dsp-verification`
- Reported baseline for this plan: `9685b8b9e50dfc2419c23f57b01414dc5c41b50d`
- DSP engine: CLOSED (no algorithm changes). Historical DSP CI: run 52603300494, commit `bbc4ced473d040ffb6bee82aff574f02382ff8ad`, 85/85 PASS (scope-limited).
- Recent UI/persistence commits (source-level): `c9c2738`, `22b5503`, `fa2cd80`, `15a9e15`, `9685b8b`.

## Development Sequence (agreed)
1. Now Playing improvements
2. Lock Screen 2.0
3. Mini Player improvements
4. Music Island 2.0
5. Library redesign
6. Online Music improvements
7. Themes and customization
8. Unified animation and interaction system
9. Lyrics finalization
10. Full UI/UX review
11. Performance and stability verification

## Dependencies
- Settings/persistence model must exist before UI preferences rely on it.
- Media3/MediaSession is the single playback integration layer.
- Animation mode and theme tokens must be centralized before broad UI rollout.
- ABI/release pipeline depends on completed quality verification and explicit owner authorization.

## Out of Scope / Locked
- DSP algorithm changes (frozen).
- Signing identity/app ID/release config changes (owner authorization required).
- APK/AAB/release publication (separate authorized mission).
