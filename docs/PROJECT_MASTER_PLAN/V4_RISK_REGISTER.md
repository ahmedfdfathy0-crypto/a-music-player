# V4 Risk Register (Phase 00)

| ID | Risk | Impact | Likelihood | Evidence | Mitigation | Owner decision |
|---|---|---|---:|---|---|---|
| R1 | Playback regression while changing core UI/state | High | Medium | Large `player_home_state.dart`/native bridge | No second player; isolate UI changes; playback regression tests/checklists | No |
| R2 | DSP accidental modification | Critical | Low | DSP frozen but in repo | Keep DSP files untouched; CI DSP tests; code review guard | No |
| R3 | Local library data/persistence breakage | High | Medium | playlists/favorites/queues stored in settings JSON | Backward-compatible schema only; migration tests; no ID changes | No |
| R4 | Monolith code (`main.dart`/`PlayerHomeState`) causes unintended side effects | High | High | file sizes/complexity | Small phase commits, targeted refactors only, tests per touched flow | No |
| R5 | Companion affects playback performance | High | Medium | animation/timers/render load | Disabled by default; performance modes; isolate controller; playback-unaffected acceptance test | No |
| R6 | Overlay/floating companion conflicts with Music Island | High | Medium | `MusicIslandService.kt` and overlay permission already exist | Separate feature flags/services; permission audit; phase 10 deferred | Yes (scope/timing) |
| R7 | Unsafe character packs (path traversal/malicious files) | High | Medium | spec requires store/packs | Strict manifest schema, allowlist file types, size limits, checksum/signature, no code execution | Yes (source/trust model) |
| R8 | CI blind spot in widget tests | Medium | High | build-apk widget tests continue-on-error; GTK hook failure | Fix CI test environment/split desktop deps; do not treat as pass | No |
| R9 | Online Music pressure derails V4 core | Medium | Medium | Jamendo foundation exists | Keep Online Music frozen; docs only | No |
| R10 | Version/signing/release accidental change | High | Low | prior release workflows sensitive | No version/signing/appId changes in V4 phases unless release-authorized | No |
| R11 | Accessibility/RTL regressions | Medium | Medium | Arabic/English support required | RTL/font-scale/semantics checklist per UI phase | No |
| R12 | Insufficient device coverage | High | Medium | no local device/SDK in this workspace | Real device matrix before V4 stabilization/release | Yes (device access) |
