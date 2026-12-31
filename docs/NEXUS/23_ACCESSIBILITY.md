# 23 — Accessibility (Proposed)

## Requirements
- TalkBack/semantic labels for greeting container and actions.
- Skip and continue controls accessible and focusable.
- No forced time limit.
- No sound-only or color-only meaning.
- Reduced motion and animation-disabled mode.
- Large text / font scaling respect (`AppSettings.fontScale` exists; `SOURCE_VERIFIED`).
- RTL support for Arabic.
- High-contrast readable text over dark background.
- No per-character accessibility announcements.
- Speech cancellation user-controlled.
- No automatic speech that conflicts with screen reader without explicit policy.

## Behavior matrix
| Condition | Expected behavior |
|---|---|
| reduced motion | static/fade minimal; no floating/continuous motion |
| animation disabled | immediate text |
| screen reader active | announce final greeting once; focus action |
| large font | layout wraps, no clipping/truncation of critical action |
| RTL | direction/align/punctuation correct |
| TTS unavailable | text-only, no error modal |
| speech disabled | no TTS init |

## Current gap (SOURCE_VERIFIED)
Existing welcome is a non-dismissible dialog with animation and no explicit accessibility/reduced-motion/static-mode controls. Migration must improve this.
