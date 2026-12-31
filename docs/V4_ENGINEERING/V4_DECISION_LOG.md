# V4 Decision Log

| Date | Decision | Reason | Alternatives | Authorization source | Reversible | Impact |
|---|---|---|---|---|---|---|
| 2026-12-31 | Use `v4-development` branch from `dsp-verification` (b36babc) | Contains frozen V3.3.5 baseline + ancestry verified | branch from v4-preservation (would miss V3.3.5 release fixes/docs) | Mission instructions | yes (branch) | safe V4 isolation |
| 2026-12-31 | Keep `v4-preservation` intact; integrate by reviewed cherry-pick/copy | Avoid blind merge of unrelated history | merge v4-preservation wholesale | Mission instructions | yes | preserves recovery |
| 2026-12-31 | Treat preserved companion source as scaffold (Phase 05 seed), not complete feature | Source is minimal/hardcoded/not integrated; spec is much larger | claim complete (forbidden) | Mission instructions | yes | honest status |
