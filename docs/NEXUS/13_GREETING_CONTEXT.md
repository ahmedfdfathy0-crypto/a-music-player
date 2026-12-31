# 13 — Greeting Context (Proposed)

## Purpose
Provide only authorized, verified context for greeting composition. (`PROPOSED`)

## Context object (conceptual)
`GreetingContext`
- `category` (FIRST_INSTALL/RETURNING/DAILY/AFTER_ABSENCE/CONTEXTUAL/NEUTRAL)
- `languageMode` (en/ar/system)
- `localTimeBucket` (morning/afternoon/evening/night)
- `displayName` (optional, user-provided)
- `displayNameEnabled` / `speakDisplayName`
- `personality` (MAX/JARVIS/NEXUS_NEUTRAL)
- `firstInstall` bool
- `absenceDuration` (optional, verified)
- `playbackStateSummary` (optional, verified, minimal: none/paused/playing)
- `verifiedMemoryContext` (future, adapter-supplied, may be null)

## Authorized initial sources
| Field | Source | Status |
|---|---|---|
| first install | migrated `welcome_seen` / new firstInstallCompleted | SOURCE_VERIFIED legacy exists |
| language | existing app settings `language` (`en` default) | SOURCE_VERIFIED (`AppSettings.language`) |
| time bucket | device local clock | PROPOSED (no impl) |
| display name | future local setting | PROPOSED |
| playback summary | future read-only adapter to player state | PROPOSED; playback state exists but adapter not defined |
| memory | future MemoryGreetingAdapter | DEFERRED |

## Forbidden sources
Contacts, messages, notifications, browser history, location, account identity, microphone, camera, files outside app-owned settings, cloud profile. (`OWNER_REQUIREMENT`)

## Rules
- Missing optional field => omit gracefully.
- No fabricated values.
- No sensitive field in logs.
- Context provider returns typed unavailability, not guessed data.
