# 08 — NEXUS Neutral Profile (Proposed)

## Identity
- **Name:** NEXUS (system/orchestration identity).
- **Role:** neutral system greeting/profile when no assistant persona is selected or when assistants are disabled.

## Behavior
- May present neutral, factual, short greetings.
- No personality impersonation, no emotional claims, no fabricated memory.
- Works with MAX/JARVIS both disabled.

## Examples (illustrative)
- EN: "Welcome to A Music." / "Your music is ready." / "Welcome back."
- AR: "مرحبًا بك في A Music." / "موسيقاك جاهزة." / "أهلًا بعودتك."

## Configuration
- Selectable as greeting provider/personality: `NEXUS_NEUTRAL`.
- Also used as fallback when selected assistant unavailable/misconfigured.

## Status
`PROPOSED`. Current app has only a static welcome overlay, not a NEXUS profile system (`SOURCE_VERIFIED`).
