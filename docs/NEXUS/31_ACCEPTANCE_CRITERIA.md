# 31 — Acceptance Criteria

## Documentation mission (W-02.5/W-03) — this mission
- [x] Baseline revalidated (branch/HEAD/tag/clean/ancestry).
- [x] `docs/NEXUS/` created with non-empty, reviewable docs.
- [x] State machine and transition matrix specified.
- [x] Migration/settings/localization/voice/audio/memory/privacy/accessibility/performance/risks/decisions/roadmap/handoffs documented.
- [x] ADA reference marked pending/unverified; no fabricated external claims.
- [x] No production source/deps/build/signing/appId/release/tag/push changes.
- [x] Scope limited to `docs/NEXUS/`.

## Future subsystem acceptance (not met now)
### Functional
- [ ] First-run welcome works.
- [ ] Returning welcome works.
- [ ] User-selectable frequency works.
- [ ] Genuine cold-launch policy works.
- [ ] Duplicate welcome prevention works.
- [ ] Existing onboarding state migrates correctly.
- [ ] Display name optional/editable/deletable.
- [ ] MAX/JARVIS independently enable/disable.
- [ ] Both assistants can be enabled.
- [ ] Assistants can be disabled.
- [ ] Welcome can be disabled.
- [ ] App usable without NEXUS.

### Voice
- [ ] Speech optional.
- [ ] Text-only fallback works.
- [ ] Missing TTS engine handled.
- [ ] Missing voice/language handled.
- [ ] Speech cancellation works.
- [ ] No background speech.
- [ ] No unsafe playback interruption.
- [ ] No incorrect auto-resume.
- [ ] No microphone permission added.

### Localization
- [ ] Arabic rendering correct.
- [ ] English rendering correct.
- [ ] RTL correct.
- [ ] Mixed-language names render correctly.
- [ ] Arabic shaping intact.
- [ ] Missing Arabic voice does not remove Arabic text.

### Privacy
- [ ] No unauthorized data access.
- [ ] No automatic cloud transmission.
- [ ] No private data in logs.
- [ ] Display name local by default.
- [ ] Memory claims evidence-grounded.
- [ ] Personalization can be disabled.
- [ ] Greeting data can be cleared.

### Accessibility
- [ ] TalkBack works.
- [ ] Reduced motion works.
- [ ] Large text works.
- [ ] Skip works.
- [ ] Static mode works.
- [ ] No forced audio.
- [ ] No forced animation.

### Performance
- [ ] Startup impact measured.
- [ ] Low-end behavior measured.
- [ ] No major regression.
- [ ] No memory leak detected in tested scenarios.
- [ ] No duplicate initialization.
- [ ] No unbounded startup wait.

### Repository integrity
- [ ] App ID unchanged.
- [ ] Signing unchanged.
- [ ] DSP unchanged.
- [ ] Playback protected behavior unchanged.
- [ ] Frozen baseline unchanged.
- [ ] Stable branches unchanged.
- [ ] Release workflow unchanged unless separately authorized.
- [ ] CI evidence documented.
- [ ] Real-device limitations documented.

## W-04 Criteria (actual)
- Pure Dart policy domain exists: YES.
- Frequency modes implemented: YES.
- Trigger semantics explicit: YES.
- Typed input/decision/config: YES.
- Suppression reasons: YES.
- Deterministic/no clock/no storage/no UI/platform: YES (static inspection).
- Unit tests written: YES.
- Unit tests executed: NO (no Dart/Flutter SDK locally).
- Production UI/welcome/settings/playback/DSP/TTS changed: NO.
- Local commit: see Git Result in mission report.
