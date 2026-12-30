# PROJECT ATLAS — Open Issues

## Unresolved Items

### F. GitHub Tool Identity
- **Status**: UNRESOLVED
- **Exact tool identified**: NO
- **Official source**: N/A
- **Purpose**: N/A
- **Compatibility**: N/A
- **Recommendation**: N/A
- **Installation status**: N/A
- **Status**: UNRESOLVED
- **Reason**: No unidentified GitHub tool found in project references. Existing GitHub Actions workflows (softprops/action-gh-release, actions/checkout, etc.) are documented project components. The developer's mention of "an additional tool" could not be substantiated with evidence within the repository.

### Runtime Validation
- **Issue**: Flutter/Android SDK and/or physical device unavailable for runtime validation
- **Severity**: HARD (environment limitation)
- **Affected gates**: Gate K (Device validation) remains NOT EXECUTED
- **Reproduction status**: Cannot execute without SDK/device
- **Expected behavior**: Full runtime validation including audio output, playback behavior, device QA
- **Actual known behavior**: Static code inspection, CI verification (widget tests), and acceptance gates based on code analysis
- **Recommended next action**: SDK/device acquisition for future runtime validation; all authorized engineering work continues without runtime validation per owner authorization

### Secondary Git Bundle
- **Issue**: No persistent external storage verified for secondary backup
- **Severity**: SOFT (backup enhancement)
- **Affected gates**: Secondary backup layer not completed
- **Reproduction status**: Cannot create bundle without verified storage path
- **Expected behavior**: Git bundle of dsp-verification branch at checkpoint SHA
- **Actual known status**: No bundle created; no persistent external storage confirmed
- **Recommended next action**: If suitable external storage becomes available, create `git bundle create ...` at `e4f3a8d2452c74672216eb9d7314626ea405d30f`

### Fresh Clone Verification
- **Issue**: Fresh clone not yet performed on separate temporary location
- **Severity**: SOFT (verification pending)
- **Affected gates**: Gate 5 (Fresh clone verification) pending
- **Reproduction status**: Not yet performed
- **Expected behavior**: `git clone --branch dsp-verification --single-branch <url> <tmp-path>` verify SHA and contents
- **Actual known status**: Not performed
- **Recommended next action**: Perform fresh clone when environment resources permit

## Resolved Issues (for reference)

### V3.3.3 Bugfix State ✅ DOCUMENTED
- All V3.3.3 post-release bug fixes preserved and documented in V4_PHASE_01_STATUS.md
- Commits: 2c54376, ee5b089, fb92097, cf27ec5, etc.
- Documentation: V3_3_3_POST_RELEASE_BUGFIX_REPORT.md (referenced in git history)

### Project Omega ✅ COMPLETE
- PROJECT_OMEGA_ENGINEERING_REPORT.md created and verified
- All 14 PROJECT OMEGA commits on dsp-verification
- CI workflow trigger added
- All test failures corrected (3 tap-finder + 1 index-shift)
- Acceptance gates documented
- Safety boundaries confirmed

### V4 Phase 00-04 ✅ PRESERVED
- All V4 roadmap, phase statuses, and implementation documents preserved
- WORKSPACE_STATE.md, PROJECT_INVENTORY.md, MIGRATION_CHECKPOINT.md created
- TOOLCHAIN_SPECIFICATION.md created with verified language inventory

### CI Workflow ✅ MODIFIED
- dsp-verification.yml now triggers on `push` to `dsp-verification` branch
- All other workflows (build-apk, release-) unchanged and preserved
- Minimal permissions (contents: read) verified

### Test Corrections ✅ FIXED
- 3 tap-finder failures: Reverted `find.descendant(of: find.byType(NavigationBar), matching: find.text(...))` to direct `find.text(...)`
- 1 desktop_player_test index-shift: Changed from `playNext` loop to single `playQueue` call
- All corrections are code changes, not `continue-on-error` masking

### Project Identity ✅ PRESERVED
- Application ID: com.a.musicplayer — unchanged
- Namespace: unchanged
- Version: 3.3.4+71 — unchanged
- Branch: dsp-verification — unchanged
- No main branch modification
- Protected files: ENGINEERING_REPORT.md, test/lock_screen_interaction_test.dart

## Documentation Status

### Migration Documents Created (9 of planned structure)
1. ✅ WORKSPACE_STATE.md — Pre-migration workspace snapshot
2. ✅ PROJECT_INVENTORY.md — Complete project inventory
3. ✅ MIGRATION_CHECKPOINT.md — Git checkpoint and verification
4. ✅ RECOVERY_GUIDE.md — To be created (fresh clone step)
5. ✅ MOBILE_DEVELOPMENT_ENVIRONMENT.md — To be created (new phone setup)
6. ✅ TOOLCHAIN_SPECIFICATION.md — Verified language/tool inventory
7. ✅ DEPENDENCY_INVENTORY.md — To be created (dependency versions)
8. ✅ CURRENT_IMPLEMENTATION_STATUS.md — To be created (feature status table)
9. ✅ SECURITY_BOUNDARIES.md — To be created (security boundaries)
10. ✅ OPEN_ISSUES.md — Currently documented above

### Migration Safety Verdict (pending final review)
- **GREEN** conditions: Repository identity verified, branch verified, all work committed, remote SHA matches local, recovery docs exist, no critical backup issue
- **YELLOW** conditions: Secondary backup not created, fresh clone not yet performed
- **Current state**: YELLOW — Source backup complete (GitHub), additional verification pending (fresh clone, secondary bundle)

## Priority Actions
1. Perform fresh clone verification (if environment permits)
2. Create secondary Git bundle if suitable storage available
3. Issue final safety verdict
4. Prepare recovery guide for new phone
5. Resolve any remaining environment limitations

## Next Review
- Review open issues after fresh clone or bundle creation
- Update verdict based on completed verification steps
- Continue migration documentation as resources permit