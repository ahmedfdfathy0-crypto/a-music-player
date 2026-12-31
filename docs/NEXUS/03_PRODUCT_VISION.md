# 03 — Product Vision

## Vision
A Music V4 evolves from a conventional music player into a personalized, intelligent, multilingual music environment while remaining a fast, offline-first, privacy-conscious music player. (`OWNER_REQUIREMENT`)

## Product hierarchy (proposed)
- **A Music (core):** existing music-player core, playback infrastructure, audio engine, DSP, library, UI. (`SOURCE_VERIFIED` as existing product core)
- **NEXUS (platform layer):** system-level orchestration, capability registration, assistant identity management, privacy policy enforcement, context authorization, greeting orchestration, voice-provider coordination, future memory boundaries. (`PROPOSED`)
- **NEXUS AWAKENING (subsystem #1):** welcome, personalization, presentation, optional greeting voice. (`PROPOSED`)
- **MAX / JARVIS (future personalities):** independent assistant profiles with separate settings/capabilities. (`PROPOSED`, `DEFERRED` implementation)
- **Future NEXUS subsystems:** conversation, voice intelligence, short/long-term memory, context/language intelligence, music/advanced assistance, privacy orchestration, capability routing. (`DEFERRED`)

## User value
- First install feels intentional and personal, not generic.
- Returning users get a brief, optional, relevant greeting.
- User can choose no assistant, neutral NEXUS, MAX, JARVIS, or future dual mode.
- Arabic/English users get native-feeling UI/text behavior.
- Voice is optional and never required for usefulness.

## Non-goals (current mission/scope)
- No fake "AI" claims, no cloud dependency, no LLM, no memory fabrication.
- No account/login/social system.
- No change to playback/DSP/media behavior.
- No always-listening microphone behavior.
- No blocking onboarding.

## Success criteria (product)
- User can disable all NEXUS behavior and still use A Music normally.
- Welcome is skippable, fast, and lifecycle-safe.
- Personalization is local, optional, and deletable.
- Future MAX/JARVIS/memory can plug in through contracts without rewriting player core.
