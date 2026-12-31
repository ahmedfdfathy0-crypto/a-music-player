# 22 — Privacy & Data

## Principles
Local-first, minimum necessary, explicit opt-in, independent controls, user deletion, no hidden cloud transmission, no raw private payloads in logs. (`OWNER_REQUIREMENT`)

## Data classification (proposed)
| Data item | Source | Purpose | Required | Storage | Retention | Transmission | Speech exposure | Deletion | Logging |
|---|---|---|---|---|---|---|---|---|---|
| `welcome_seen` legacy | existing local flag | migration | existing | SharedPreferences/desktop settings | until migrated | none | no | reset via app data/reset flow | no value logs |
| `firstInstallCompleted` | migration/new setting | suppress first-install repeat | yes | local settings | until reset | none | no | resettable | non-sensitive event only |
| `displayName` | user input | personalization | no | local settings | until user deletes | none by default | only if enabled | user can clear | never log raw name |
| `language/personality/frequency` | user settings | greeting behavior | no/defaulted | local settings | until changed/reset | none | n/a | resettable | no |
| `lastWelcomeAt/localDate` | app local event | frequency/cooldown | no | local settings | bounded | none | no | clearable | no raw timestamp in analytics |
| `recentTemplateIds` | local composer | repetition avoidance | no | local settings | bounded small list | none | no | clearable | no |
| voice settings | user selection | TTS | no | local settings | until changed | none | n/a | resettable | no |
| playback-active summary | runtime/player state | audio safety/context | no | runtime only initially | ephemeral | none | never private details | n/a | no |
| future memory records | future adapter | contextual greeting | no | future local store | policy-defined | none by default | only authorized | user delete/export policy | no raw payload |

## Forbidden initial access
Contacts, messages, camera, microphone, location, browser history, account identity, notification content, external conversation history. (`OWNER_REQUIREMENT`)

## User controls (proposed)
- Disable greetings/voice/personalization/contextual use.
- Edit/delete display name.
- Reset welcome settings.
- Clear greeting history/recent IDs.
- Disable memory integration when exists.

## Diagnostics policy
Allowed: non-sensitive counters, error categories, durations, capability booleans. Forbidden: display names, greeting text with personal data, memory payloads, raw history.
