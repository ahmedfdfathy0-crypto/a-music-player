# Animation & Interaction System

## Goals
Immediate, consistent, premium feedback without harming performance or accessibility.

## Motion Tokens (recommended)
| Token | Duration | Use |
|---|---:|---|
| Fast | 120–160ms | button press, icon state |
| Standard | 180–250ms | panels, small transitions |
| Slow | 280–350ms | artwork/mode transitions |

Easing: standard ease-out for entry, ease-in-out for state changes. Avoid bouncy overshoot for core controls.

## Interaction Rules
- Press feedback: subtle scale/opacity (MUST be quick).
- Disabled: no press animation, clear visual state.
- Selected: clear color/shape state, not color-only.
- Touch targets: >= 48dp effective where practical.
- Rapid taps: guard against accidental double command for critical actions (next/prev/play).

## Haptics
- Controlled by `touchHaptics` (and do not conflict with `hapticBass`).
- Use light selection/click feedback for primary controls.
- Respect user setting; no haptics when disabled.

## Reduced Motion / Off
- `animationMode=0` Full: normal transitions.
- `animationMode=1` Reduced: shorter/simpler, no decorative motion.
- `animationMode=2` Off: no nonessential animation; instant state feedback.
- Also respect platform accessibility reduced-motion signals where available.

## Performance
- No continuous animations on off-screen widgets.
- No whole-screen rebuild on playback progress tick.
- Dispose animation controllers/listeners.
