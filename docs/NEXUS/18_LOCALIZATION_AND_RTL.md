# 18 — Localization & RTL (Proposed)

## Current state (SOURCE_VERIFIED)
- No Flutter `l10n.yaml`, no ARB, no `flutter_localizations`/`intl` dependency.
- User-visible strings mostly hardcoded English in Dart UI.
- Welcome overlay uses `_t(String en) => widget.tr(en);` but effectively returns English.
- `AppSettings.language` exists (`'en'` default).

## Requirements
- Arabic and English required. (`OWNER_REQUIREMENT`)
- RTL layout correct for Arabic.
- Mixed Arabic/English names/text render safely (bidi).
- Franco-Arabic preserved as user-entered text; no silent rewrite.
- No naive UTF-16 code-unit slicing for Arabic animation.

## Strategy comparison
| Option | Pros | Cons | Recommendation |
|---|---|---|---|
| Dedicated NEXUS Dart catalog | low blast radius, fast for subsystem, no repo-wide migration | parallel to existing strings | **Phase 1 recommended** |
| Flutter ARB/gen-l10n | standard, scalable, pluralization/accessibility tooling | repo-wide migration, dependency/config impact | evaluate later |
| Continue hardcoded strings | none | unmaintainable, bad Arabic/RTL | reject |

## Animation safety for Arabic
| Mode | Arabic safety | Recommendation |
|---|---|---|
| Static | safest | allowed/default fallback |
| Fade whole text | safe | recommended |
| Word/chunk reveal | usually safe with shaping | recommended candidate |
| Grapheme-aware reveal | possible but needs proof | only after device/font tests |
| Code-unit/char slicing | unsafe | forbidden |

## Franco-Arabic / mixed input
- Treat as input/display style, not locale.
- Preserve exact user-entered display name.
- Do not auto-transliterate or claim pronunciation accuracy.
- TTS for Franco-Arabic: unsupported/unknown; fallback to text or user-selected Arabic/English voice with explicit limitation.

## Validation (future)
- Arabic device/emulator screenshots.
- RTL layout checks.
- Mixed bidi strings (`"أهلًا يا Ahmed"`, `"Welcome يا أحمد"`).
- Font scaling 1.0/1.3/large.
- Screen reader semantic labels.
