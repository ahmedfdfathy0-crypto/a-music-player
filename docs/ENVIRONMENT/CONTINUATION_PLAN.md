# PROJECT REBORN — V4 Roadmap Continuation Plan

## Current Status

### V4 Phase 01 — Core Player Foundation
- **Status**: PARTIAL — Code improvements validated, runtime validation pending
- **Completed**: 7 source-level fixes, test corrections (3 tap-finder + 1 index-shift), CI workflow trigger
- **Remaining**: Runtime validation (no Flutter/Android SDK/device), full acceptance gate completion
- **Next**: Verify acceptance gates, add regression tests, prepare for Phase 02 transition

### V4 Phase 02 — Local Library
- **Status**: PARTIAL — Library architecture verified, 7 widget tests added
- **Completed**: Search/filter/sort implementation, favorites, playlist menu
- **Remaining**: Full library behavior verification, device QA
- **Next**: Continue to Phase 03, add comprehensive library tests

### V4 Phase 03 — Now Playing
- **Status**: PARTIAL — Now Playing interface verified, 8 widget tests added
- **Completed**: Metadata display, controls, queue, Arabic locale, large text resize
- **Remaining**: Full accessibility validation, device QA
- **Next**: Continue to Phase 04, enhance accessibility

### V4 Phase 04 — Advanced Features
- **Status**: PARTIAL — Advanced features verified, 4 widget tests added
- **Completed**: Sleep timer, crossfade, speed, history clear
- **Remaining**: Full feature validation, device QA
- **Next**: Companion and Pulse Island enhancements

### Companion Foundation
- **Status**: FOUNDATION — Feature disabled by default, no DSP impact
- **Completed**: Domain/entities, application/controller, presentation/widget
- **Remaining**: Test addition, Arabic/English localization, accessibility
- **Next**: Add test coverage, enhance capsule features

### Pulse Island
- **Status**: IMPLEMENTED — Minimal placeholder capsule
- **Completed**: lib/pulse_island.dart with _PulseCapsule
- **Remaining**: Enhanced expanded state, animation, full test suite
- **Next**: Improve compact/expanded behavior, add test coverage

## Continuation Priorities

### Priority 1: V4 Phase 01 Acceptance
- Verify all acceptance gates
- Add regression tests for bug fixes
- Prepare transition to Phase 02
- Document remaining runtime requirements

### Priority 2: V4 Phases 02-04 Verification
- Continue library improvements (Phase 02)
- Enhance Now Playing (Phase 03)
- Consolidate advanced features (Phase 04)
- Ensure cross-phase integration

### Priority 3: Companion & Pulse Island
- Add test coverage for Companion foundation
- Enhance Pulse Island compact/expanded behavior
- Improve localization and accessibility
- Verify no DSP/playback interference

### Priority 4: Environment & Toolchain
- Configure Flutter/Dart on new device
- Set up Android SDK and Gradle
- Configure CI workflows
- Produce toolchain specification

### Priority 5: Engineering Reports
- Produce final PROJECT REBORN report
- Update acceptance gates
- Document all remaining work
- Prepare recovery guide for new device

## Execution Order

1. **Immediate**: Verify Phase 01 acceptance gates, add regression tests
2. **Short-term**: Continue V4 Phases 02-04, enhance Companion/Pulse Island
3. **Medium-term**: Configure development environment on new phone
4. **Long-term**: Produce final engineering report, prepare for device migration

## Evidence Requirements

Each phase must have:
- [ ] Source-level implementation verified
- [ ] Static analysis passed
- [ ] Automated tests executed (when environment permits)
- [ ] Remaining runtime requirements documented
- [ ] Acceptance gate status updated
- [ ] Evidence recorded in implementation status matrix

## Safety Boundaries

- No main branch modification
- No signing/version/DSP changes
- Protected files preserved
- All work on dsp-verification branch only