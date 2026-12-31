# 14 — Greeting Composer (Proposed)

## Purpose
Select bounded, original greeting templates and produce safe display/speech/semantic output. No LLM. (`PROPOSED`)

## Inputs
`GreetingContext` + user settings (personality, language, animation/speech mode) + recent template IDs.

## Output (`GreetingResult`)
- `templateId`
- `category`
- `personality`
- `language`
- `text` (display)
- `speechText` (may equal text; may be simpler)
- `semanticLabel` (for screen reader)
- `direction` (ltr/rtl)
- `supportsName`
- `fallbackUsed`

## Template rules
- Bounded local catalog (Dart data, no network).
- Original copy only.
- No emotional manipulation / no human claims.
- No memory claims without verified context token.
- Arabic templates use natural Arabic, not literal English translation.
- Name interpolation is optional and sanitized for length/rendering.
- If name missing/disabled: use non-name variant.

## Repeat avoidance
- Keep bounded recent template IDs (e.g., last 5) per category/personality.
- Deterministic fallback when all used.

## Fallback order
1. Selected personality+language template.
2. Neutral personality same language.
3. English neutral.
4. Static safe string "Welcome to A Music." / localized equivalent.

## Example catalog categories
`FIRST_INSTALL`, `RETURNING_GENERIC`, `MORNING`, `AFTERNOON`, `EVENING`, `NIGHT`, `AFTER_ABSENCE`, `LIBRARY_READY` (verified only), `PLAYBACK_RESUME` (verified only, deferred).
