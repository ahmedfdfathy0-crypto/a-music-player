# 09 — Awakening Experience (Proposed)

## Experience goals
Distinctive, fast, skippable, accessible, optional, personalizable, offline-first, Arabic/English compatible, playback-safe, no cloud dependency. (`OWNER_REQUIREMENT`)

## First-install flow (proposed)
```mermaid
flowchart TD
    A[Android launch splash] --> B[Flutter app init]
    B --> C[Existing onboarding/permissions if any]
    C --> D[AwakeningPolicy.evaluate]
    D -->|ineligible| H[Home/Player]
    D -->|eligible first install| E[Welcome presentation]
    E --> F[Optional name/language/personality/voice setup - skippable]
    F --> G[Continue/Skip]
    G --> H[Home/Player usable]
```

## Returning-user flow (proposed)
```mermaid
flowchart TD
    A[Cold launch eligible] --> B[Policy + context]
    B -->|suppressed| D[Home/Player]
    B -->|eligible| C[Compact greeting - text/optional speech]
    C --> E[Auto-complete timeout or user dismiss]
    E --> D[Home/Player]
```

## Modes
| Mode | Description | Default proposal |
|---|---|---|
| FIRST_INSTALL | one-time intro/personalization | enabled, skippable |
| RETURNING_USER | compact greeting on eligible reopen | enabled by policy |
| EVERY_COLD_LAUNCH | every genuine cold launch | explicit opt-in |
| ONCE_PER_DAY | one eligible greeting per local day | recommended default candidate |
| AFTER_ABSENCE | greet after threshold | optional |
| CONTEXTUAL | uses verified local context only | off until verified |
| SILENT | text/animation only | default when speech off/unavailable |
| SPOKEN | text + optional TTS | OFF by default |
| DISABLED | no presentation/init | supported |

## Visual direction (original A Music)
- Dark/black background consistent with existing theme (`SOURCE_VERIFIED`: black scaffold/theme).
- Existing accent color/glow, no forced red.
- Existing logo/brand (`assets/brand/` exists per pubspec assets).
- Minimal motion; static/reduced-motion fallback.
- No ADA/proprietary assets/copy.

## Copy rules
- Short, natural, non-manipulative.
- No fabricated memory/emotion.
- No hardcoded real user name; `{name}` placeholder only when user provided name.
- English and Arabic variants required; Franco-Arabic treated as input text, not TTS locale.

## Dismissal/skip
- User can skip/continue immediately.
- No forced wait for animation/TTS/network.
- Completion semantics must distinguish completed vs skipped vs failed/interrupted (see 11/16).
