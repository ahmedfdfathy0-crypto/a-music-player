# 30 — Implementation Roadmap (W-series)

All implementation phases require separate explicit authorization. This mission completed documentation foundation only.

| Phase | Name | Status | Scope | Exit evidence |
|---|---|---|---|---|
| W-00 | Baseline verification | DONE (revalidated) | repo/branch/HEAD/tag/cleanliness/welcome path | this doc set + git evidence |
| W-01 | ADA identification | PENDING_OWNER_REFERENCE | verify external ADA reference | reference report or waiver |
| W-02 | Product specification | DONE (docs) | product goals/modes/privacy/roles/settings/acceptance | docs 01-09,22,29,31 |
| W-02.5 | Architecture documentation foundation | DONE (this mission) | docs/NEXUS package | files created + local commit |
| W-03 | Formal state machine | DONE (docs) | states/transitions/invariants/cases | docs 11-12 |
| W-04 | Welcome policy implementation | NOT AUTHORIZED | pure Dart policy + tests | unit tests, no UI/TTS/playback changes |
| W-05 | Greeting engine | NOT AUTHORIZED | bounded catalog/composer/tests | unit tests, no LLM |
| W-06 | Presentation integration | NOT AUTHORIZED | migrate existing welcome to presenter | widget tests, no duplicate |
| W-07 | Display name integration | NOT AUTHORIZED | local name setting/edit/delete | tests + privacy checks |
| W-08 | Settings integration | NOT AUTHORIZED | schema/controller/UI wiring | migration-safe settings tests |
| W-09 | Storage migration | NOT AUTHORIZED | legacy welcome_seen migration | Android/desktop tests |
| W-10 | Voice abstraction | NOT AUTHORIZED | provider interface/fakes | unit tests, no real TTS |
| W-11 | Android TTS integration | NOT AUTHORIZED | native adapter/capability/preview | device matrix evidence |
| W-12 | Audio safety integration | NOT AUTHORIZED | playback audit + coordinator | no-regression playback tests |
| W-13 | Arabic/English localization | NOT AUTHORIZED | catalog/RTL/bidi | rendering/accessibility tests |
| W-14 | Franco/mixed-language research | NOT AUTHORIZED | input/pronunciation limits | research doc/update |
| W-15 | MAX/JARVIS profiles | NOT AUTHORIZED | independent profile configs | settings/tests |
| W-16 | Memory integration | DEFERRED | verified adapter only | separate memory spec+auth |
| W-17 | Privacy/accessibility hardening | NOT AUTHORIZED | controls/deletion/a11y audit | checklist + tests |
| W-18 | Performance validation | NOT AUTHORIZED | baseline/measurements | device metrics |
| W-19 | Engineering verification | NOT AUTHORIZED | CI + device matrix | evidence log |
| W-20 | Owner acceptance | NOT AUTHORIZED | review/signoff | owner decision |
| W-21-W-28 | Future subsystems/full validation | DEFERRED | conversation/language/memory/assistance/orchestration | separate specs/auth |
| W-29 | Release readiness | NOT AUTHORIZED | release decision only after evidence | separate release auth |

## Immediate next step
Owner reviews docs and decision register, then authorizes W-04 only (pure policy layer) with explicit file scope.

## W-04 Status Update (actual)
- **W-04:** `IMPLEMENTED_TESTS_NOT_EXECUTED` (pure Dart domain + unit tests authored; no local Dart/Flutter SDK for execution). Not wired to UI/startup/storage/playback/TTS.
