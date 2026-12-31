# 21 — Memory Boundary (Deferred)

## Core rule
**NO VERIFIED RECORD = NO MEMORY CLAIM.** (`OWNER_REQUIREMENT`)

## What NEXUS AWAKENING may do now (proposed)
- Use non-memory local context: first install state, language, time bucket, optional display name.
- Use verified absence timestamp only if implemented and authorized.

## What it must not do now
- Create memory DB, conversation history store, or hidden profile.
- Claim listening history/emotions/habits without verified records.
- Integrate LLM or cloud memory.

## Future memory categories (separate authorization)
Session context, short-term memory, long-term memory, explicit preferences, verified events, derived summaries, expiration/deletion, provenance.

## Adapter contract (conceptual)
`MemoryGreetingAdapter.getAuthorizedGreetingContext(request)`
Returns: `status` (`NO_RECORD|AUTHORIZED|DENIED|UNAVAILABLE|EXPIRED|INVALID`), `records[]`, `provenance`, `timestamp`, `scope`.

## Provenance requirements
Every memory item used for greeting must include source, timestamp, permission scope, and validation status. No raw freeform memory injected into spoken text without sanitization and user authorization.

## Status
`DEFERRED`, `NOT IMPLEMENTED`. No memory subsystem found (`SOURCE_NOT_FOUND`).
