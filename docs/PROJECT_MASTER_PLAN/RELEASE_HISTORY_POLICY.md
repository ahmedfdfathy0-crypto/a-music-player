# Release History Policy

## Purpose
Preserve trustworthy release history and improve documentation without rewriting facts.

## Evidence Sources
Git tags, GitHub Releases, commit history, changelogs, CI logs, handoff reports.

## Rules
- Never rewrite historical commit SHAs.
- Never silently replace old release artifacts.
- Never delete historical releases.
- If an old note is incomplete, add a dated clarification with evidence.
- Missing info must be marked `UNDOCUMENTED`.

## Historical Improvement Process
1. Collect available evidence.
2. Summarize what is known.
3. Mark unknowns explicitly.
4. Link to tags/commits/releases.
5. Do not guess build/device results.
