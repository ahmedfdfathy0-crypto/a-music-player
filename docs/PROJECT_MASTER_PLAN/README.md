# A Music — Project Master Plan

## Purpose
This directory is the permanent engineering reference for A Music's product roadmap, UI/UX direction, release/distribution strategy, CI/CD plan, security policy, and implementation status. It is intended to be usable without prior chat context.

## Document Index
| Document | Purpose |
|---|---|
| [MASTER_PLAN.md](MASTER_PLAN.md) | Overall product direction, principles, dependencies, and sequence |
| [V4_COMPLETE_PROJECT_AUDIT.md](V4_COMPLETE_PROJECT_AUDIT.md) | V4 Phase 00 complete audit (evidence-based) |
| [V4_CORE_PLAYER_AUDIT.md](V4_CORE_PLAYER_AUDIT.md) | V4 core player feature audit |
| [V4_COMPANION_INTEGRATION_PLAN.md](V4_COMPANION_INTEGRATION_PLAN.md) | V4 Companion integration architecture/plan |
| [V4_MASTER_ROADMAP.md](V4_MASTER_ROADMAP.md) | V4 phased roadmap and acceptance criteria |
| [V4_RISK_REGISTER.md](V4_RISK_REGISTER.md) | V4 risks and mitigations |
| [V4_TEST_STRATEGY.md](V4_TEST_STRATEGY.md) | V4 verification/test strategy |
| [A_MUSIC_COMPANION_SPEC.md](A_MUSIC_COMPANION_SPEC.md) | Authoritative Companion spec v1.1 (copied as provided) |
| [UI_UX_ROADMAP.md](UI_UX_ROADMAP.md) | Phase-by-phase UI/UX roadmap and acceptance criteria |
| [LOCK_SCREEN_DESIGN.md](LOCK_SCREEN_DESIGN.md) | Lock Screen 2.0 design, Android integration boundaries, settings |
| [ANIMATION_INTERACTION_SYSTEM.md](ANIMATION_INTERACTION_SYSTEM.md) | Motion/touch/haptic system and reduced-motion rules |
| [PLAYER_EXPERIENCE.md](PLAYER_EXPERIENCE.md) | Now Playing/Mini Player/queue/lyrics/controls plan |
| [MUSIC_ISLAND_2.0.md](MUSIC_ISLAND_2.0.md) | Music Island 2.0 planned experience |
| [LIBRARY_REDESIGN.md](LIBRARY_REDESIGN.md) | Library information architecture and performance plan |
| [ONLINE_MUSIC_PLAN.md](ONLINE_MUSIC_PLAN.md) | Online search/lyrics/provider handling plan |
| [ONLINE_MUSIC_ARCHITECTURE.md](ONLINE_MUSIC_ARCHITECTURE.md) | Phase 01 Online Music architecture/foundation (current) |
| [ONLINE_MUSIC_PROVIDER_SPEC.md](ONLINE_MUSIC_PROVIDER_SPEC.md) | Provider contract/capabilities/error rules |
| [ONLINE_MUSIC_DATA_MODELS.md](ONLINE_MUSIC_DATA_MODELS.md) | Online domain models and identity rules |
| [ONLINE_MUSIC_PLAYBACK_INTEGRATION.md](ONLINE_MUSIC_PLAYBACK_INTEGRATION.md) | Safe integration with existing playback/MediaSession |
| [ONLINE_MUSIC_ROADMAP.md](ONLINE_MUSIC_ROADMAP.md) | Phased Online Music roadmap and open decisions |
| [ONLINE_MUSIC_PROVIDER_RESEARCH.md](ONLINE_MUSIC_PROVIDER_RESEARCH.md) | Phase 02 provider research/evidence comparison |
| [ONLINE_MUSIC_PROVIDER_DECISION.md](ONLINE_MUSIC_PROVIDER_DECISION.md) | Phase 02 recommendation/decision matrix (owner approval required) |
| [ONLINE_MUSIC_PRODUCT_DECISIONS.md](ONLINE_MUSIC_PRODUCT_DECISIONS.md) | Phase 02 product decisions (screen/auth/streaming/scope) |
| [ONLINE_MUSIC_PHASE02_REPORT.md](ONLINE_MUSIC_PHASE02_REPORT.md) | Phase 02 final research report |
| [ONLINE_MUSIC_PHASE03_REPORT.md](ONLINE_MUSIC_PHASE03_REPORT.md) | Phase 03 Jamendo foundation implementation report |
| [THEMES_CUSTOMIZATION.md](THEMES_CUSTOMIZATION.md) | Theme/color/customization model |
| [PERFORMANCE_QUALITY_PLAN.md](PERFORMANCE_QUALITY_PLAN.md) | Performance, stability, accessibility, low-end device criteria |
| [GITHUB_RELEASE_STRATEGY.md](GITHUB_RELEASE_STRATEGY.md) | Future release process and artifact rules |
| [ANDROID_ABI_DISTRIBUTION.md](ANDROID_ABI_DISTRIBUTION.md) | ABI target policy and verification requirements |
| [BUILD_CI_CD_PIPELINE.md](BUILD_CI_CD_PIPELINE.md) | Future CI/CD pipeline design (not activated by this doc) |
| [RELEASE_DOCUMENTATION.md](RELEASE_DOCUMENTATION.md) | Release report template |
| [CURRENT_RELEASE_REPORT.md](CURRENT_RELEASE_REPORT.md) | Current release/build/publish attempt report (2026-12-30) |
| [RELEASE_HISTORY_POLICY.md](RELEASE_HISTORY_POLICY.md) | How historical releases are preserved and documented |
| [SECURITY_SIGNING_POLICY.md](SECURITY_SIGNING_POLICY.md) | Signing/secrets/security requirements |
| [GITHUB_WORKFLOW_POLICY.md](GITHUB_WORKFLOW_POLICY.md) | Permanent GitHub source-of-truth, backup, recovery, branch/integration workflow |
| [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md) | Permanent status tracker with evidence |

## How to Use
- **Planning a feature:** read [MASTER_PLAN.md](MASTER_PLAN.md) and the relevant feature document.
- **Implementing UI:** read [UI_UX_ROADMAP.md](UI_UX_ROADMAP.md), [ANIMATION_INTERACTION_SYSTEM.md](ANIMATION_INTERACTION_SYSTEM.md), [THEMES_CUSTOMIZATION.md](THEMES_CUSTOMIZATION.md).
- **Preparing release (future, authorized only):** read [GITHUB_RELEASE_STRATEGY.md](GITHUB_RELEASE_STRATEGY.md), [ANDROID_ABI_DISTRIBUTION.md](ANDROID_ABI_DISTRIBUTION.md), [BUILD_CI_CD_PIPELINE.md](BUILD_CI_CD_PIPELINE.md), [RELEASE_DOCUMENTATION.md](RELEASE_DOCUMENTATION.md), [SECURITY_SIGNING_POLICY.md](SECURITY_SIGNING_POLICY.md).
- **Updating progress:** update [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md) with status, evidence, commit SHA, and verification level.
- **Repo workflow/backup/recovery/integration:** read [GITHUB_WORKFLOW_POLICY.md](GITHUB_WORKFLOW_POLICY.md) before committing, pushing, merging, or recovering work.

## Update Rules
- Record decisions as requirements (MUST), recommendations (SHOULD), or options (MAY).
- Mark unimplemented items as planned; do not mark VERIFIED without evidence.
- Keep historical evidence (SHAs/tags/releases) immutable; add corrections as new notes.
- Never add secrets, keystore material, tokens, or private credentials.
