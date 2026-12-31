# 04 — System Architecture (Proposed)

## Architectural stance
NEXUS is an orchestration layer, not a monolithic assistant class. Components have narrow responsibilities and are testable independently. Music player remains fully usable when NEXUS is disabled/unavailable. (`PROPOSED`)

## Component map
```mermaid
flowchart TD
    A[App Launch / PlayerHome] --> B[Awakening Entry Adapter]
    B --> C[AwakeningPolicy]
    C -->|skip| Z[No-op / Player]
    C -->|show| D[GreetingContextProvider]
    D --> E[GreetingComposer]
    E --> F[PresentationController]
    F --> G[WelcomePresenter UI]
    F --> H[VoiceEngine]
    H --> I[SpeechProvider Adapter]
    H --> J[PlaybackSpeechCoordinator]
    J --> K[Existing PlaybackService/Media3 boundary]
    D --> L[MemoryGreetingAdapter]
    L --> M[Future Memory Subsystem]
    C --> N[Settings/State Store]
    F --> N
    O[Assistant Registry] --> E
    O --> H
    P[PrivacyPolicy/Diagnostics] --> C
    P --> D
    P --> H
```

## Dependency direction (proposed)
- `presentation UI -> presentation controller -> application/domain (policy/composer/contracts)`
- `domain -> interfaces only` (clock, settings store, context providers, speech provider, playback coordinator, memory adapter)
- `platform adapters -> Android/Desktop implementations`
- `existing player` depends on a tiny Awakening entry adapter only; Awakening never owns playback/DSP.

## Proposed module boundaries
| Module | Responsibility | Must not do |
|---|---|---|
| `nexus/core` | capability registry, typed results, ids | UI, playback, DB |
| `nexus/awakening/domain` | policy input/decision, greeting models, state machine enums | Flutter widgets, platform channels |
| `nexus/awakening/application` | policy evaluation, context assembly, greeting composition, orchestration | direct Media3/DSP calls |
| `nexus/awakening/presentation` | animation strategy, presenter widgets, accessibility semantics | persistence, TTS internals |
| `nexus/awakening/data` | settings store adapter/migration | business rules |
| `nexus/assistants/*` | MAX/JARVIS/neutral profile metadata | playback control, memory writes |
| `nexus/voice/*` | speech request/result/provider abstraction | music volume/DSP mutation |
| `nexus/memory/*` | read-only adapter interface | storage implementation in v1 |
| `nexus/privacy/*` | consent/redaction gates | UI rendering |
| `nexus/diagnostics/*` | non-sensitive counters/events | PII logging |

## Existing code touchpoints (future, not now)
- Entry: `_maybeShowWelcome()` in `lib/player/player_home_state.dart` (`SOURCE_VERIFIED`).
- UI: `_WelcomeOverlay` in `lib/main.dart` (`SOURCE_VERIFIED`).
- Settings: `AppSettings`/`SettingsController` + Android `MainActivity` SharedPreferences bridge + desktop bridge (`SOURCE_VERIFIED`).
- No direct touch to `PlaybackService` internals except through a future adapter contract (`PROPOSED`).

## Invariants
- One active welcome presentation at most.
- One active speech request at most.
- No startup dependency on TTS/memory/network/cloud/LLM.
- No fabricated memory claims.
- No playback/DSP mutation by Awakening.
- Failure => skip/fallback, never block player.
