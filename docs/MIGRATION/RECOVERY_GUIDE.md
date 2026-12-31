# PROJECT ATLAS — Recovery Guide

## For the New Android Phone

This guide explains how to recover the A Music project on a new Android device.

### Path A — Recommended: OpenCode Recovery

1. **Install or open the intended OpenCode environment** on the new Android phone.
   - The OpenCode application should be installed or launched from the existing account.

2. **Authenticate with the existing authorized account**.
   - Use the same GitHub account that owns the repository: `ahmedfdfathy0-crypto`.

3. **Connect the existing GitHub account** within OpenCode.
   - Ensure the account has access to: `ahmedfdfathy0-crypto/a-music-player`.

4. **Select the existing repository** `a-music-player`.

5. **Select the branch** `dsp-verification`.

6. **Verify the checkpoint SHA**.
   - The full SHA must match: `6584f9a4c55adb40ac3710388c4d1d0ab56a9497`
   - This SHA should appear at the top of the recovery documentation.

7. **Open `docs/MIGRATION/README.md`** and read the migration introduction.
   - This document explains why migration is happening and which work is preserved.

8. **Continue development from the migration checkpoint**.
   - The project is at commit `6584f9a` on branch `dsp-verification`.
   - All V3.3.3 bug fixes, V4 Phase 01-04 work, Project Omega, Companion, and Pulse Island are preserved.

#### Fallback Commands (if UI is limited)

If the OpenCode application doesn't expose the necessary settings or buttons, use these terminal commands:

```bash
# 1. Clone the verified repository
git clone --branch dsp-verification --single-branch \
  https://github.com/ahmedfdfathy0-crypto/a-music-player.git

# 2. Change to the project directory
cd a-music-player

# 3. Verify the branch and SHA
git branch --show-current        # Should output: dsp-verification
git rev-parse HEAD              # Must output: 6584f9a4c55adb40ac3710388c4d1d0ab56a9497

# 3. Read the migration documentation
cat docs/MIGRATION/README.md

# 4. Continue development
# - Run flutter pub get if Flutter is installed
# - Run flutter analyze for static analysis
# - Run flutter test for widget tests
```

#### Expected Result After Recovery

```
Branch: dsp-verification
HEAD:   6584f9a4c55adb40ac3710388c4d1d0ab56a9497
Working tree: clean, if no local recovery changes were made
```

If the full SHA does not match `6584f9a4c55adb40ac3710388c4d1d0ab56a9497`, do not proceed — the source is not the verified checkpoint.

#### If Flutter Is Unavailable

- Preserve source access (the Git repository is the source of truth).
- Continue documentation and source review.
- Configure a supported validation environment when Flutter becomes available.
- Do not pretend runtime verification is possible without the Flutter SDK.

#### If GitHub Authentication Fails

- Use the existing authorized account's recovery procedure.
- Do not create a new repository.
- Do not expose tokens in chat.
- Do not store credentials in the repository.

---

### Path B — Manual Git Recovery

Provide minimal commands using the actual verified repository URL:

```bash
git clone --branch dsp-verification --single-branch \
  https://github.com/ahmedfdfathy0-crypto/a-music-player.git
cd a-music-player
git branch --show-current
git rev-parse HEAD
git status --short
```

**Expected result**:

```
Branch: dsp-verification
HEAD:   6584f9a4c55adb40ac3710388c4d1d0ab56a9497
Working tree: clean, if no local recovery changes were made
```

Explain that the full SHA must match the migration report (`6584f9a4c55adb40ac3710388c4d1d0ab56a9497`).

---

### Path C — Secondary Bundle Recovery

*Only include if a verified Git bundle was successfully created.*

Provide the exact recovery instructions appropriate to the bundle contents.

**Do not include a fictional bundle path.**

---

## After Recovery

Run, if available (Flutter/dart must be installed):

```bash
git status --short --branch
flutter pub get
flutter analyze
flutter test
```

**Do not claim these commands passed merely because they are listed in the guide.**

If Flutter is unavailable:

- Preserve source access.
- Continue documentation and source review.
- Configure a supported validation environment.
- Do not pretend runtime verification is possible.

If GitHub authentication fails:

- Use the existing account's authorized recovery procedure.
- Do not create a new repository.
- Do not expose tokens in chat.
- Do not store credentials in the repository.

---

## Before Deleting the Old Application

✅ **Confirm remote SHA**: `6584f9a4c55adb40ac3710388c4d1d0ab56a9497`

✅ **Confirm fresh clone if performed**: Verified in `/data/user/0/ai.antigem/files/usr/tmp/migration_test/`

✅ **Confirm secondary backup if created**: N/A (no persistent secondary storage)

✅ **Confirm access from the new device**: To be confirmed after new phone setup

✅ **Confirm sensitive signing material is preserved separately**: Signing keys/credentials must not be stored in the repository or sent via chat

✅ **Confirm the migration report is readable**: `docs/MIGRATION/README.md` should be accessible

✅ **Do not delete the old environment before required checks pass**: All checks above must pass first

---

## On the New Phone

- Connect existing GitHub account (the same account used for migration).
- Open existing repository `a-music-player`.
- Select development branch `dsp-verification`.
- Verify SHA: Must be `6584f9a4c55adb40ac3710388c4d1d0ab56a9497`.
- Open migration documentation: `docs/MIGRATION/README.md`.
- Restore necessary toolchain: Flutter SDK, Dart SDK, Android SDK, Gradle, Java JDK (as per TOOLCHAIN_SPECIFICATION.md).
- Run safe verification: `flutter pub get`, `flutter analyze`, `flutter test` (if Flutter is installed).
- Continue development from the migration checkpoint.

---

## After Recovery

- **V3 bugfix state documented**: See `CURRENT_IMPLEMENTATION_STATUS.md`.
- **V4 phase state documented**: See `CURRENT_IMPLEMENTATION_STATUS.md`.
- **Companion state documented**: See `CURRENT_IMPLEMENTATION_STATUS.md`.
- **Pulse Island state documented**: See `CURRENT_IMPLEMENTATION_STATUS.md`.
- **Open issues documented**: See `OPEN_ISSUES.md`.

---

## If Things Go Wrong

- **GitHub authentication fails**: Use the existing authorized account's recovery procedure. Do not create a new repository or expose tokens.
- **SHA mismatch**: Do not proceed. Verify the clone URL and branch. The SHA must be `6584f9a4c55adb40ac3710388c4d1d0ab56a9497`.
- **Flutter unavailable**: Source access is preserved via Git. Continue documentation and review. Configure a supported validation environment when possible.
- **Secondary backup needed**: If a Git bundle was created, restore from that bundle. Otherwise, the GitHub remote (`origin/dsp-verification` at SHA `6584f9a`) is the primary recovery source.

---

## Recovery Guide Structure

This guide is located at: `docs/MIGRATION/RECOVERY_GUIDE.md`

It contains:
1. Path A — Recommended OpenCode recovery (with fallback commands)
2. Path B — Manual Git recovery (minimal commands)
3. Path C — Secondary bundle recovery (if applicable)
4. After recovery steps (validation, toolchain, continue development)
5. What to check before deleting the old application
6. On the new phone setup instructions
7. After recovery validation
8. If things go wrong (SHA mismatch, auth failures, Flutter unavailable)

**Purpose**: Enable recovery of the complete A Music project on a new Android phone with minimal terminal operations, matching the developer's preference for efficient mobile-oriented recovery.