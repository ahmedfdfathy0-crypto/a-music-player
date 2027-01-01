# A Music Roadmap

## Status Rules
- **Completed:** implemented and evidenced.
- **In progress:** active work with defined scope.
- **Planned:** approved direction but not complete.
- **Deferred:** intentionally postponed.
- **Blocked:** waiting on evidence/decision/environment.

This roadmap does not mark future phases complete.

## Current Baseline
- Stable documented baseline: **V3.4.5** (`537e1eba5966b6f7ad8022b2c4efe46d468af601`)
- Frozen historical baseline: **V3.3.5**
- Active branch: `v4-development`

## Staged Roadmap

### Track A — Core Player Stability (In progress / highest priority)
- Preserve V3.3.5/V3.4.5 baseline integrity.
- Investigate and resolve playback incidents with evidence.
- Keep queue/auto-next/sleep-timer behavior protected.
- Device/runtime validation for real playback issues.

### Track B — Audio Engine Verification (Protected, ongoing)
- Maintain DSP/playback boundary.
- No algorithm changes without authorization.
- Add/maintain guard checks and runtime evidence.
- Separate Audio Engine X research remains planning-only.

### Track C — SENTINEL Diagnostics (In progress)
- Improve diagnostic reliability and report completeness.
- Use diagnostics for Phase 09/10 style investigations.
- Standardize raw report capture for device incidents.
- Keep diagnostics local/sanitized/observer-only.

### Track D — NEXUS Companion (Planned, not authorized for implementation)
- Documentation/planning foundation (exists).
- Owner decisions and scope approval.
- Future phased implementation (AWAKENING/policy/UI/memory/providers) only by separate authorization.
- Must remain optional/disabled-by-default and audio-safe.

### Track E — UI/UX and Product Experience (Planned / phased)
- Player/library/animation/lock-screen/island improvements per master plan.
- Accessibility and RTL improvements.
- No regressions to playback core.

### Track F — Online Music (Partial/Planned)
- Architecture/foundation/planning exists.
- Provider decisions and safe integration require explicit product decisions.
- Must not destabilize local playback.

### Track G — Performance & Final Stabilization (Planned)
- Low-end device performance passes.
- Memory/startup/jank profiling.
- Regression hardening and release readiness checks.

## Near-Term Execution Order
1. Review/verify Phase 10 diagnostics reliability changes (CI/tests).
2. Capture real-device raw diagnostic reports for Incident A/B.
3. Resolve playback root causes with evidence.
4. Continue V4 planned features only when core playback evidence is stable.
5. Revisit NEXUS implementation only after explicit authorization.

## References
- [../PROJECT_MASTER_PLAN/MASTER_PLAN.md](../PROJECT_MASTER_PLAN/MASTER_PLAN.md)
- [../PROJECT_MASTER_PLAN/IMPLEMENTATION_STATUS.md](../PROJECT_MASTER_PLAN/IMPLEMENTATION_STATUS.md)
- [../V4_ENGINEERING/V4_00_BASELINE_AND_MIGRATION.md](../V4_ENGINEERING/V4_00_BASELINE_AND_MIGRATION.md)
- [../SENTINEL/README.md](../SENTINEL/README.md)
- [../PROJECT_NEXUS/README.md](../PROJECT_NEXUS/README.md)
