# 28 — Risk Register

| Risk ID | Description | Category | Probability | Impact | Evidence status | Mitigation | Owner | Blocking | Validation phase |
|---|---|---|---|---|---|---|---|---|---|
| R-001 | Duplicate welcome on rebuild/recreation | lifecycle | M | H | SOURCE_VERIFIED trigger pattern | session id + single active controller + idempotent guards | eng | no | W-04/W-06 |
| R-002 | Existing-user migration failure (legacy welcome_seen) | migration | M | H | SOURCE_VERIFIED legacy key exists | explicit migration adapter + tests | eng | no | W-08/W-09 |
| R-003 | Startup regression | performance | M | H | TEST_NOT_EXECUTED | lazy init, no sync TTS/IO, measure baseline | eng | no | W-18 |
| R-004 | Settings corruption/partial schema | storage | M | M | PROPOSED | versioned schema, tolerant parser, defaults | eng | no | W-08/W-09 |
| R-005 | Android/desktop persistence divergence | platform parity | M | M | SOURCE_VERIFIED both have welcome flags | shared schema contract + parity tests | eng | no | W-08 |
| R-006 | Arabic shaping broken by animation | localization/UI | H | H | SOURCE_VERIFIED Arabic requirement; no impl | fade/word/static for Arabic; no code-unit slicing | eng/owner | no | W-13 |
| R-007 | Mixed bidi rendering issues | localization/UI | M | M | PROPOSED | bidi tests, Directionality, real device screenshots | eng | no | W-13 |
| R-008 | Unsupported TTS voice/language | voice | H | M | DEVICE_NOT_EXECUTED | capability check, text fallback, profile mapping | eng | no | W-11 |
| R-009 | TTS init latency | performance/voice | M | M | DEVICE_NOT_EXECUTED | lazy init, timeout, no startup block | eng | no | W-11/W-18 |
| R-010 | Audio-focus conflict | playback | M | H | SOURCE_PARTIAL | TEXT_ONLY default, coordinator contract, audit before duck/pause | eng | yes for duck/pause | W-12 |
| R-011 | Unsafe playback resume | playback | M | H | PROPOSED | session token ownership + no-resume rules | eng | yes for duck/pause | W-12 |
| R-012 | Background lifecycle race | lifecycle/voice | M | H | PROPOSED | cancel on background/dispose, idempotent cleanup | eng | no | W-06/W-11 |
| R-013 | Privacy leakage (name/history/logs) | privacy | L | H | PROPOSED | local-only defaults, redaction, no PII logs | eng/owner | no | W-17 |
| R-014 | Memory fabrication | product/privacy | M | H | OWNER_REQUIREMENT | NO VERIFIED RECORD rule + adapter status | eng | yes for memory greeting | W-16 |
| R-015 | Scope creep into assistant/LLM/memory | process | H | H | PROPOSED | phase gates, decision register, W-04 narrow handoff | owner/eng | no | all |
| R-016 | Companion overlap/confusion | architecture | M | M | SOURCE_VERIFIED separate scaffold | keep separate contracts/docs | eng | no | W-02.5+ |
| R-017 | JARVIS public branding/trademark risk | legal/branding | M | M | OWNER_DECISION_PENDING | owner review before public distribution | owner | no | before release |
| R-018 | Unverified ADA assumptions | design/legal | M | M | BLOCKED ref | PENDING_OWNER_REFERENCE, original design track | owner | no | W-01 |
| R-019 | Low-end device jank | performance | M | M | DEVICE_NOT_EXECUTED | simple animations, static fallback, profiling | eng | no | W-18 |
| R-020 | Widget-test coupling to old welcome | tests | H | M | SOURCE_VERIFIED historical fix | update mocks/seams in impl phase | eng | no | W-06/W-19 |
| R-021 | Accidental stable-baseline mutation | release safety | L | H | SOURCE_VERIFIED clean process so far | no tag/release/signing/appId changes; scope checks | eng | no | all |
