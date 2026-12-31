# 01 — Executive Overview

## Purpose
NEXUS AWAKENING is the proposed first subsystem of **PROJECT NEXUS** for A Music V4. It defines an original, local-first, privacy-oriented welcome/personalization/presentation foundation that can later host genuine assistant capabilities (MAX/JARVIS) without compromising the existing music player. (`PROPOSED`)

## What this is
- A controlled, optional, extensible application subsystem for first-install and returning-user welcome experiences.
- A personalization foundation (display name, language, personality, frequency, animation/speech preferences).
- A migration path from the existing minimal welcome (`isWelcomeSeen`/`_WelcomeOverlay`) to a policy-driven system.
- An architecture/spec foundation for later voice and memory work (separately authorized).

## What this is NOT
- Not a decorative splash screen and not a duplicate Android launch screen.
- Not a permanently blocking startup dialog.
- Not a fake AI interface that claims capabilities it does not have.
- Not a mandatory account, cloud, internet, microphone, or TTS dependency.
- Not a playback engine, DSP engine, or media-session replacement.
- Not an implementation of MAX/JARVIS conversation, LLM, or memory database in this phase.

## Core principles (owner requirements)
1. Music player first: A Music remains fast, offline-first, and fully usable with NEXUS disabled. (`OWNER_REQUIREMENT`)
2. Personalization with control: display name and greetings are optional, editable, deletable. (`OWNER_REQUIREMENT`)
3. Original A Music identity: dark/accent visual language, no ADA/proprietary copying. (`OWNER_REQUIREMENT`)
4. Independent assistants: MAX and JARVIS independently configurable; neutral mode available. (`OWNER_REQUIREMENT`)
5. Privacy by default: local-first, no hidden transmission, no unauthorized data access. (`OWNER_REQUIREMENT`)
6. Accessibility and performance: reduced motion/static/RTL/large-text/screen-reader support; no startup blocking. (`OWNER_REQUIREMENT`)
7. Evidence-grounded memory only: no fabricated personal claims. (`OWNER_REQUIREMENT`)

## Current reality (verified)
- Existing welcome is a one-time static dialog (`_WelcomeOverlay`) gated by `welcome_seen` (`SOURCE_VERIFIED`, see 02/16).
- No TTS, no MAX/JARVIS runtime, no NEXUS memory DB, no ARB/gen-l10n localization system found (`SOURCE_VERIFIED` / `SOURCE_NOT_FOUND`).
- Existing Companion scaffold is separate and minimal (`SOURCE_VERIFIED`, see 25).

## Deliverable of this mission
Documentation-only architecture/spec package under `docs/NEXUS/`, plus local commit on `v4-development` after quality gates. No production code changes.
