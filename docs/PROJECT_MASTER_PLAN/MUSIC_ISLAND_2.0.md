# Music Island 2.0 (Planned)

## Goal
A compact, premium in-app playback surface (not an OS Dynamic Island clone).

## States
- Compact: artwork, title/artist (space-permitting), play/pause, progress indicator.
- Expanded: artwork, metadata, prev/play/next, seek/progress, open Now Playing, collapse.
- Empty/loading/error: clear fallback.

## Behavior
- Uses existing authoritative playback state.
- No duplicate playback controller/listeners.
- Optional visibility/customization (persisted).
- Respects animationMode and reduced motion.

## Accessibility/Performance
- Semantic labels, 48dp targets.
- No continuous off-screen animation.
- Efficient artwork loading.

## Status
NOT STARTED (planning only; existing Music Island code may exist but 2.0 redesign not implemented).
