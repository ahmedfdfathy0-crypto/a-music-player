# 15 — Presentation & Animation (Proposed)

## Visual principles
- Original A Music identity: dark/black background, existing accent, existing logo, clean typography. (`SOURCE_VERIFIED` theme/accent/logo exist)
- Subtle motion, minimal glow, no noisy particle systems.
- Respect `AppSettings.animationMode`, font scale, pure black, blend, accent. (`SOURCE_VERIFIED` settings exist)

## Presentation styles (proposed)
| Style | Use | Motion | Fallback |
|---|---|---|---|
| CINEMATIC_MINIMAL | first install | fade/scale/glow, short | STATIC |
| TYPOGRAPHIC | returning | text focus | STATIC |
| WORD_REVEAL | EN/AR-safe reveal | word/chunk reveal | FADE/STATIC |
| FADE | default safe | opacity/translate small | STATIC |
| STATIC_ACCESSIBLE | reduced motion/accessibility | none | itself |

## Arabic-safe animation rule
- Do not animate by UTF-16 code-unit slicing.
- Do not break Arabic shaping/combining marks.
- Preferred for Arabic: full-text fade, word/chunk reveal, or static.
- Character-level typewriter only after real rendering tests prove shaping/bidi safety (`DEVICE_NOT_EXECUTED`).

## Accessibility
- Skip/continue controls always available.
- No forced timeout.
- No per-character screen-reader announcements; announce final greeting once via semantics.
- Focus lands on greeting container or primary action predictably.
- Large text/font scale supported.

## Lifecycle
- Single presenter instance per session.
- Dispose animation controller on dismiss/cancel/background/dispose.
- No Navigator pop after dispose; guard `mounted/context` safely.

## Existing overlay reference
Current `_WelcomeOverlay` uses `SingleTickerProviderStateMixin`, 2200ms controller, fade/scale and floating notes; barrier non-dismissible. (`SOURCE_VERIFIED`). Future design must preserve/improve skip/accessibility/lifecycle behavior.
