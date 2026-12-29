# GitHub Workflow & Source-of-Truth Policy

## Purpose
This is the permanent repository governance, backup, recovery, and integration policy for **A Music** (`ahmedfdfathy0-crypto/a-music-player`). It applies to all current and future work, regardless of which AI agent, coding environment, or personal workspace is used.

## 1. Core Principle — GitHub Is the Permanent Source of Truth

### A. Personal AI workspace (NOT the source of truth)
- A local/cloud workspace used by an AI agent may contain a clone of the repo.
- It may also contain temporary edits, uncommitted files, generated files, and experiments.
- It can be deleted, reset, lost, or replaced at any time.
- **Rule:** Never treat a personal workspace as the only permanent copy of important project work. Saving a file in a workspace is **not** a backup.

### B. GitHub repository (authoritative source of truth)
- The permanent version-controlled project archive.
- Stores reviewed source changes, documentation, tests, and approved project configuration.
- Provides commit history and recovery points.
- **Rule:** The GitHub repository is the authoritative source for recoverable project work. Approved work becomes safe only after it is committed and pushed, and the remote SHA is verified.

## 2. Permanent Development Workflow (Mandatory)

### Stage 1 — Inspect
Before editing:
- Verify repository identity (`git remote -v`).
- Verify current branch (`git branch --show-current`).
- Verify actual HEAD SHA (`git rev-parse HEAD`).
- Verify remote tracking state (`git status --short --branch`, `git fetch`/`git rev-parse origin/<branch>` as appropriate).
- Inspect staged, unstaged, and untracked files separately (`git status`, `git diff --cached`, `git diff`).
- Identify existing owner changes; preserve them.
- Read relevant project documentation in `docs/PROJECT_MASTER_PLAN/`.

### Stage 2 — Implement
- Work on the authorized development branch (normally `dsp-verification`).
- Preserve existing owner changes.
- Make targeted changes only; avoid unrelated modifications.
- Keep implementation and documentation synchronized.
- Do not modify protected components without explicit owner authorization.

### Stage 3 — Verify
Run available checks and record exact results. Distinguish:
- Source implemented
- Static checks passed (e.g., `git diff --check`, format/parse checks)
- Unit tests passed
- Widget tests passed
- Integration tests passed
- CI passed (with run/SHA evidence)
- Physical-device verified
- Blocked / not executed (with reason)

**Rule:** Never claim a verification level that did not actually occur.

### Stage 4 — Review
Before committing:
- Inspect full diff (`git diff`; and `git diff --cached` after staging).
- Review every changed file.
- Check for accidental/unrelated changes.
- Check for secrets/credentials/keystore material.
- Verify protected project components remain untouched.
- Confirm implementation matches the requested scope.

### Stage 5 — Commit
- Create a meaningful Git commit containing only reviewed and approved files.
- Stage files explicitly by path; **never** use `git add .` or `git add -A`.
- Never include unrelated owner files or untracked files not part of the task.
- Use clear commit messages (e.g., `feat(player): ...`, `fix(...): ...`, `docs: ...`).

### Stage 6 — Push and Backup
- Push approved commits normally to `origin/dsp-verification` (or the authorized branch).
- Verify:
  - Push command succeeded.
  - Remote branch SHA (`git rev-parse origin/dsp-verification`).
  - Local and remote are synchronized.
  - Commit is visible on GitHub.
- **Rule:** Do not claim a successful backup without checking remote state.
- If push fails: preserve local work, do not use destructive commands, report the exact error/reason.

### Stage 7 — Documentation
Update relevant documentation in the same change set when appropriate. Record:
- Feature/change name
- Implementation status
- Commit SHA
- Tests executed / not executed / blocked
- Known limitations
- Remaining work

**Rule:** A feature must not be marked fully verified merely because source code was committed.

## 3. Branch Strategy

### `dsp-verification` (development branch)
Purpose:
- Feature implementation
- Engineering fixes
- Tests
- Documentation updates
- Reviewable development history
- Safe backup of approved incremental work

Rules:
- All normal development happens here unless the owner explicitly authorizes another branch.
- Do not force-push, reset, rebase, or destructively rewrite history.

### `main` (stable integration branch)
Purpose:
- Integrated stable project
- Approved application source
- Complete documentation
- Stable project configuration
- Reviewed and validated project state

Rules:
- Do not directly develop features on `main`.
- Do not automatically merge every development commit into `main`.
- Merges to `main` require explicit owner authorization and controlled review.

## 4. Final Main Integration (`dsp-verification` → `main`)

Only when the owner explicitly authorizes final integration:

1. Confirm exact source and target branch SHAs.
2. Confirm development work is complete and scoped.
3. Review entire commit history since divergence.
4. Inspect the complete diff (`git diff main...dsp-verification` or equivalent).
5. Verify all required files are included (source, docs, tests, config as intended).
6. Verify README integration and links.
7. Verify all project documentation is present/updated.
8. Verify tests and CI evidence for the relevant SHAs.
9. Check for conflicts.
10. Review the proposed merge.
11. Obtain explicit owner authorization before merging.
12. Merge using a safe, reviewable method (normal merge/PR flow as authorized; no force-push).
13. Run post-merge verification on `main`.
14. Confirm remote `main` contains intended changes.

**Rule:** Do not delete `dsp-verification` immediately after merging. Preserve it until the owner confirms integration and recovery requirements are satisfied.

## 5. README and Documentation Rules

- Root `README.md` is the primary GitHub project landing page. Keep it accurate, professional, updated, easy to navigate, and linked to master documentation.
- All approved permanent project documents must be stored inside the repository (primary location: `docs/PROJECT_MASTER_PLAN/`).
- Do not leave important project specifications exclusively in an AI workspace.
- Preserve independent specifications as independent documents; do not rewrite or silently replace original specifications.
- When integrating an external specification:
  - Preserve its original content.
  - Record its version.
  - Record its source and purpose.
  - Link it from the relevant documentation index.
  - Do not silently change its product identity or scope.

## 6. Recovery and Restoration Policy

### Recovery scenarios
A. AI workspace deleted
B. AI agent replaced
C. Local workspace corrupted
D. Accidental source modification
E. Failed feature implementation
F. Missing documentation
G. Broken recent commit

### Recovery principle
Start from the latest verified remote GitHub state. Use Git history and safe revert/corrective commits where appropriate. **Never** recommend destructive reset/clean operations without explicit owner authorization and a verified backup.

### How to recover

#### Clone and re-establish environment
```bash
git clone https://github.com/ahmedfdfathy0-crypto/a-music-player.git
cd a-music-player
git checkout dsp-verification
git pull --ff-only origin dsp-verification
git status --short --branch
git rev-parse HEAD
```
Then install required toolchains per project docs (Flutter/Android SDK) in a safe environment. Do not store secrets in the repo.

#### Inspect latest verified state
```bash
git fetch origin
git log --oneline --decorate -10
git rev-parse HEAD
git rev-parse origin/dsp-verification
git status --short --branch
```

#### Restore a previous file version (safe, local)
```bash
git show <commit>:path/to/file > /tmp/recovered_file
# review, then copy to working tree if appropriate
```
Or revert a specific file to a known good commit after review:
```bash
git restore --source <commit> -- path/to/file
```

#### Recover from a failed/broken recent commit
- Preferred: create a corrective commit on top (preserves history).
- If the bad commit is already pushed and must be undone: use `git revert <commit>` (safe, non-destructive) after review.
- Do **not** use `git reset --hard`, force-push, or history rewrite without explicit owner authorization and verified backup.

#### Missing documentation/spec
- Restore from Git history if previously committed.
- If only present in external workspace/upload, copy into the repo as a clearly named document, record source/version, and commit/push after review.

#### Accidental local modification
- Inspect `git diff` before discarding anything.
- Restore only specific unintended files after confirming they are not owner work: `git restore -- path/to/file`.
- Never use broad destructive cleanup.

## 7. Backup Completeness

GitHub source control protects **versioned project files**. It does **not** automatically back up every external dependency or secret.

| Category | Backed up by GitHub? | Policy |
|---|---|---|
| Tracked source files | Yes (when committed/pushed) | Commit reviewed changes |
| Documentation | Yes | Keep in repo |
| Tests | Yes | Keep in repo |
| Build configuration (reviewed) | Yes | Keep in repo; no secrets |
| External dependencies (pub/gradle packages) | No (reproducible via manifests/lockfiles) | Keep manifests/lockfiles versioned |
| Local-only files/untracked scratch | No | Do not rely on them; commit if important |
| Signing secrets/keystore passwords | No | Never commit; store securely outside repo |
| External service credentials/tokens | No | Never commit; use secret manager/CI secrets |
| Generated build outputs (APK/AAB) | No (unless intentionally released) | Do not commit build outputs |

### Never commit
- Keystore files (`*.jks`, `*.keystore`, key material)
- Signing passwords
- API tokens / private credentials
- Personal access tokens
- Private user data

### Safe restoration of required config
- Document required variable/key *names* only (never values).
- Use local environment variables or CI secret stores for sensitive values.
- Keep signing identity stable; do not regenerate/replace keys without explicit owner authorization.

## 8. CI and Automated Verification

Expected future CI process (design/expectation; not activated by this policy alone):
- Dart formatting check
- Flutter analysis (`flutter analyze`)
- Unit tests
- Widget tests
- Android native tests where applicable
- Relevant static checks
- Secret scanning where available

Rules:
- CI verification is separate from physical-device verification.
- Record CI evidence by run ID/URL and commit SHA.
- Do not activate or modify release workflows in this mission/policy update.
- Do not build APK/AAB as part of this governance task.

## 9. Strict Project Protection

Never modify without explicit authorization:
- DSP algorithms
- `android/app/src/main/kotlin/com/a/musicplayer/AMusicDspProcessor.kt`
- DSP coefficients and processing order
- DSP regression tests
- Application ID
- Signing identity
- Keystore
- Version numbers
- Release configuration
- Production publishing configuration

Never:
- Force-push
- Overwrite owner changes
- Silently delete untracked files
- Claim a remote backup exists without verifying it
- Use `git reset --hard`, `git clean`, or destructive rebase without explicit owner authorization and verified backup

## 10. Operational Checklist (Quick)

Before work:
- [ ] Correct repo/branch/HEAD/remote confirmed
- [ ] Working tree inspected; owner changes identified

Before commit:
- [ ] Full diff reviewed
- [ ] Only intended files staged (explicit paths)
- [ ] No secrets/protected-file changes
- [ ] Checks run and recorded honestly

After push:
- [ ] Push succeeded
- [ ] Remote SHA verified equal to local SHA
- [ ] Status/docs updated

Before merge to main (owner-authorized only):
- [ ] Full history/diff reviewed
- [ ] Docs/README/tests/CI evidence reviewed
- [ ] Explicit owner authorization recorded
- [ ] Post-merge verification completed
