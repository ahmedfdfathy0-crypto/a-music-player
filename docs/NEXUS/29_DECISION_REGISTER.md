# 29 — Decision Register

| ID | Question | Options | Recommendation | Rationale | Trade-offs | Reversible | Owner approval | Implementation dependency |
|---|---|---|---|---|---|---|---|---|
| D-001 | ADA reference | provide reference / waive / keep pending | keep pending, proceed original track | no verified reference in repo | less external inspiration evidence | yes | PENDING | W-01 |
| D-002 | Existing welcome evolution | evolve existing / replace fully / add parallel | evolve existing behind adapter | preserves migration path, avoids duplicate | refactor needed | partly | PENDING | W-06 |
| D-003 | Default frequency | first only / once per day / every cold launch / after absence / smart | first install + once per day | low annoyance, useful return greeting | less frequent than every launch | yes | PENDING | W-04 |
| D-004 | Default speech | off / on when available | off by default | privacy/audio safety/unknown TTS | less "wow" initially | yes | PENDING | W-10/W-11 |
| D-005 | Audio interaction | TEXT_ONLY / NO_INTERRUPT / DUCK / PAUSE | TEXT_ONLY initial | protects playback | less voice integration | yes | PENDING | W-12 |
| D-006 | Neutral profile | enabled / disabled | enabled | safe fallback with assistants off | extra mode | yes | PENDING | W-04/W-15 |
| D-007 | MAX independence | independent / coupled | independent | owner requirement | more config surface | yes | PENDING | W-15 |
| D-008 | JARVIS independence | independent / coupled | independent | owner requirement | more config surface | yes | PENDING | W-15 |
| D-009 | Display name | none / optional local / required | optional local | personalization without friction | less personalization by default | yes | PENDING | W-07 |
| D-010 | Speak display name | never / optional / default on | optional off by default | shared-surface privacy | extra tap | yes | PENDING | W-07/W-11 |
| D-011 | Shared-surface privacy | speak name/context / never / opt-in | never by default | avoid leaking private info | less personalization | yes | PENDING | W-11/W-17 |
| D-012 | Language default | system/app/en/ar/ask | follow app language, fallback en/ar choices | consistent with settings | may need UX for first install | yes | PENDING | W-13 |
| D-013 | Localization strategy | NEXUS catalog / full ARB migration / hardcoded | NEXUS catalog first | low blast radius | parallel catalogs temporarily | yes | PENDING | W-13 |
| D-014 | Settings schema | nested versioned payload / many top-level keys | nested versioned payload | migration/evolution safer | parse/validate needed | medium | PENDING | W-08 |
| D-015 | TTS provider | Android native channel / Flutter plugin / cloud | Android native channel first | no dependency, local-first | more platform code | medium | PENDING | W-10/W-11 |
| D-016 | Cloud in initial scope | allow / forbid | forbid initial scope | privacy/cost/secrets/offline | no cloud voice/AI | yes | PENDING | W-10+ |
| D-017 | Memory scope v1 | none / last-session only / broader | none in awakening v1 | no fabrication risk | less contextual | yes | PENDING | W-16 |
| D-018 | Companion relationship | merge / keep separate / replace | keep separate | different purpose/maturity | integration later | yes | PENDING | W-25+ |
| D-019 | JARVIS public naming | keep / rename / internal only | owner review before public release | branding/trademark risk | possible rename cost | medium | PENDING | release |
| D-020 | Animation strategy | character typewriter / word reveal / fade / static | fade+word reveal; static fallback; Arabic-safe | RTL/shaping safety | less flashy typewriter | yes | PENDING | W-06/W-13 |
| D-021 | Android/desktop parity | Android only / both | both for settings/policy, Android-only voice first | existing desktop support exists | extra work | medium | PENDING | W-08/W-11 |
| D-022 | Implementation authorization | deny / authorize W-04 only / broader | authorize W-04 only after docs review | controlled scope | slower | yes | PENDING | W-04 |
