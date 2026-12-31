# NEXUS AWAKENING — Documentation Foundation (W-02.5 / W-03)

## Status
- **Planning status:** ACTIVE (documentation foundation).
- **Documentation status:** AUTHORED (this directory) — pending local commit after quality gates.
- **Implementation status:** NOT AUTHORIZED.
- **Build / release / push status:** NOT AUTHORIZED.

## Mission boundary (authorized)
This mission authorized repository inspection and documentation creation/correction only under `docs/NEXUS/`. It did **not** authorize production source changes, dependency changes, Gradle/manifest/signing/appId changes, playback/DSP/welcome/companion/settings implementation changes, test/CI/release workflow changes, builds, releases, tags, merges, rebases, pushes, or any change to frozen V3.3.5.

## NEXUS architecture map (proposed, not implemented)
- **A Music core (protected):** existing Flutter UI, Media3 playback service, DSP, library, settings, widgets, desktop bridge.
- **NEXUS (proposed orchestration layer):** capability registry, assistant identity/selection, privacy policy, context authorization, greeting orchestration, voice-provider coordination, future memory boundaries.
- **NEXUS AWAKENING (first subsystem, proposed):** welcome policy, greeting context/composer, presentation/state machine, optional voice, migration from existing welcome.
- **MAX (proposed personality):** music-oriented, friendly/concise; independent config.
- **JARVIS (proposed personality):** structured/calm/analytical; independent config.
- **NEXUS Neutral (proposed profile):** system-level neutral greeting when assistants disabled/unselected.
- **Future (deferred, separate authorization):** conversation, voice intelligence, short/long-term memory, language intelligence, music/advanced assistance, full orchestration.

## Evidence conventions
- `SOURCE_VERIFIED` — observed in current source/docs at cited path/symbol.
- `SOURCE_PARTIAL` — observed but incomplete/needs deeper audit.
- `SOURCE_NOT_FOUND` — searched, not found.
- `TEST_VERIFIED` / `TEST_NOT_EXECUTED` — test evidence status.
- `CI_NOT_EXECUTED` / `DEVICE_NOT_EXECUTED` — environment evidence status.
- `PROPOSED` — design proposal, not implemented.
- `OWNER_DECISION_PENDING` — requires owner approval.
- `BLOCKED` — cannot be completed with current evidence/authorization.
- `DEFERRED` — intentionally postponed to a later authorized phase.

## Document index
| # | Document | Purpose |
|---|---|---|
| 00 | [README](00_README.md) | Index, status, boundary, conventions |
| 01 | [Executive Overview](01_EXECUTIVE_OVERVIEW.md) | Product intent and non-goals |
| 02 | [Baseline & Evidence](02_BASELINE_AND_EVIDENCE.md) | Repo/baseline audit evidence |
| 03 | [Product Vision](03_PRODUCT_VISION.md) | A Music + NEXUS product vision |
| 04 | [System Architecture](04_SYSTEM_ARCHITECTURE.md) | Subsystem boundaries & dependency direction |
| 05 | [Capability Boundaries](05_CAPABILITY_BOUNDARIES.md) | What NEXUS may/may not do |
| 06 | [MAX Specification](06_MAX_SPECIFICATION.md) | MAX personality spec (proposed) |
| 07 | [JARVIS Specification](07_JARVIS_SPECIFICATION.md) | JARVIS personality spec (proposed) |
| 08 | [NEXUS Neutral Profile](08_NEXUS_NEUTRAL_PROFILE.md) | Neutral/system profile |
| 09 | [Awakening Experience](09_AWAKENING_EXPERIENCE.md) | First-run/returning experience |
| 10 | [Welcome Policy](10_WELCOME_POLICY.md) | Frequency/eligibility policy modes |
| 11 | [State Machine](11_STATE_MACHINE.md) | Formal state machine |
| 12 | [State Transition Matrix](12_STATE_TRANSITION_MATRIX.md) | Transition/invalid-transition matrix |
| 13 | [Greeting Context](13_GREETING_CONTEXT.md) | Authorized context contract |
| 14 | [Greeting Composer](14_GREETING_COMPOSER.md) | Template/composition contract |
| 15 | [Presentation & Animation](15_PRESENTATION_AND_ANIMATION.md) | Visual/animation/accessibility presentation |
| 16 | [Existing Welcome Migration](16_EXISTING_WELCOME_MIGRATION.md) | Migration from current welcome |
| 17 | [Settings & Storage](17_SETTINGS_AND_STORAGE.md) | Schema/storage/migration plan |
| 18 | [Localization & RTL](18_LOCALIZATION_AND_RTL.md) | Arabic/English/Franco/mixed strategy |
| 19 | [Voice Feasibility](19_VOICE_FEASIBILITY.md) | TTS provider comparison (research-only) |
| 20 | [Audio Safety](20_AUDIO_SAFETY.md) | Playback/DSP protection contract |
| 21 | [Memory Boundary](21_MEMORY_BOUNDARY.md) | Future memory adapter boundary |
| 22 | [Privacy & Data](22_PRIVACY_AND_DATA.md) | Data classification/privacy rules |
| 23 | [Accessibility](23_ACCESSIBILITY.md) | A11y requirements |
| 24 | [Performance](24_PERFORMANCE.md) | Performance budgets/measurement plan |
| 25 | [Companion Relationship](25_COMPANION_RELATIONSHIP.md) | Existing Companion vs NEXUS |
| 26 | [ADA Reference Status](26_ADA_REFERENCE_STATUS.md) | ADA reference status (pending) |
| 27 | [Test Strategy](27_TEST_STRATEGY.md) | Future test strategy |
| 28 | [Risk Register](28_RISK_REGISTER.md) | Risks and mitigations |
| 29 | [Decision Register](29_DECISION_REGISTER.md) | Owner decision register |
| 30 | [Implementation Roadmap](30_IMPLEMENTATION_ROADMAP.md) | W-series roadmap |
| 31 | [Acceptance Criteria](31_ACCEPTANCE_CRITERIA.md) | Acceptance criteria |
| 32 | [Phase Handoffs](32_PHASE_HANDOFFS.md) | Per-phase handoff contracts |

## Blockers (current)
- **B1 ADA reference unidentified** (`BLOCKED`/owner input) — no verified ADA repo/demo/license; original A Music track continues.
- **B2 No implementation authorization** — docs-only.
- **B3 No docs-write previously; now authorized for this mission only**.
- **B4 Localization infrastructure absent** (`SOURCE_VERIFIED`) — Arabic/English/RTL needs strategy decision.
- **B5 TTS device capabilities unknown** (`DEVICE_NOT_EXECUTED`).
- **B6 Media3 audio-focus/duck-pause contract not fully audited** (`SOURCE_PARTIAL`).
- **B7 No local Flutter/Android runtime in this environment** (`TEST_NOT_EXECUTED`/`CI_NOT_EXECUTED` locally).

## Next authorized phase (recommended)
**W-03 review / owner decision pass** over this documentation, then explicit authorization for **W-04 (pure welcome-policy layer only)** if approved. No implementation begins without separate authorization.

## Protected subsystems (must not be modified by NEXUS work without separate authorization)
PlaybackService / Media3 / media session / notification & widget controls / Android Auto / DSP & native audio core / equalizer / speed/pitch / audio session / existing library/playlists/favorites/delete/online search/downloads / unrelated settings / signing / appId+namespace / release workflows / V3.3.5 baseline / stable branches & tags.
