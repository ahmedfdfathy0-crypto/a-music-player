# Online Music Plan

## Scope
Improve existing supported online/search/lyrics behaviors without unauthorized sources.

## Requirements
- Debounced search and stale-response protection (request generation/cancellation).
- Distinguish: loading, empty, no connection, timeout, service unavailable, invalid response, unsupported.
- No raw stack traces to users.
- No unauthorized scraping/copyright bypass.

## Lyrics Policy
- Use only providers with acceptable documented/public usage for the implemented method.
- Candidate scoring: normalized title/artist, duration proximity, version awareness.
- States: synced available, plain available, not found, unavailable, offline.
- No fake lyrics; no silent wrong-match caching.

## Caching
- Cache only validated successful results; include metadata/version where practical.
- Do not cache transient failures as success.

## Status
IN PROGRESS (basic matching hardening done; full provider/UX decision pending runtime evidence).
