# 10 — Welcome Policy (Proposed)

## Purpose
Pure decision layer: determine if a welcome should be shown, why, and in which mode. No UI, no TTS, no playback side effects. (`PROPOSED`)

## Policy modes
| Mode | Eligibility | Suppression/cooldown | Persistence | Notes |
|---|---|---|---|---|
| `FIRST_INSTALL_ONLY` | first install not completed | after completed/skipped per completion rule | `firstInstallCompleted` | migration must map legacy `welcome_seen=true` |
| `EVERY_COLD_LAUNCH` | genuine cold launch and enabled | none beyond session dedupe | last launch/session marker | explicit opt-in only; never rebuild/rotation/permission return |
| `ONCE_PER_DAY` | local calendar day not greeted | same local day suppressed | `lastWelcomeLocalDate` + timestamp | handle timezone/clock changes |
| `AFTER_ABSENCE` | now-lastSeen >= threshold | threshold not met | `lastSeenAt` (verified) | no claim without verified timestamp |
| `SMART_WELCOME` | first install OR after absence OR important verified context, with cooldown | cooldown + daily cap | timestamps + recent reason ids | bounded, deterministic rules; no LLM |
| `DISABLED` | never | always | setting only | no init/TTS work |

## Inputs (`WelcomePolicyInput`, conceptual)
- `nowUtc`, `nowLocalDate`, `monotonicBootstrapId`/session id
- `firstInstallCompleted` (migrated)
- `frequencyMode`, `enabled`
- `lastWelcomeCompletedAt`, `lastWelcomeLocalDate`, `lastSeenAt`
- `appLifecycleKind` (cold/warm/resume/recreation)
- `hasActiveWelcomeSession`
- `reducedMotion`, `speechEnabled`, `ttsAvailable`
- `playbackActive` (optional verified signal)
- `language`, `personalitySelection`

## Output (`WelcomeDecision`, conceptual)
- `shouldPresent` bool
- `reason` enum (`FIRST_INSTALL`, `DAILY`, `ABSENCE`, `COLD_LAUNCH`, `DISABLED`, `ALREADY_SHOWN_SESSION`, `NOT_COLD_LAUNCH`, `COOLDOWN`, `MISSING_DATA`, `SETTINGS_CORRUPT_FALLBACK`)
- `greetingCategory`
- `presentationMode` (`FULL`/`COMPACT`/`STATIC`)
- `speechEligible`
- `contextRequirements`

## Lifecycle rules
- Only genuine cold launch starts a new eligibility session. (`PROPOSED`)
- Widget rebuild/recomposition must not trigger policy. (`PROPOSED`; current code triggers in post-frame callback - migration must add session guard `SOURCE_VERIFIED` risk)
- Activity recreation/config change/permission return/file picker return/settings return must not count as new cold launch unless process/session truly new.
- Deep-link/notification launch: eligible only if policy allows and no active session; do not interrupt active playback UI dangerously.

## Edge cases
- Clock moved backward: use monotonic cooldown guard where available; never negative absence.
- Timezone changed: local-date comparison uses current local date at evaluation.
- Missing/corrupt timestamps: fail safe to neutral/skip (not crash), record diagnostic category.
- Existing V3 users: legacy `welcome_seen=true` => not first install.

## Test cases (future)
eligible first install; legacy migrated user suppressed; once-per-day same day suppressed; day rollover allowed; absence threshold met/not met; disabled always suppressed; rebuild/recreation does not duplicate; corrupted settings fallback.

## W-04 Implementation (actual, local)
- **Status:** `IMPLEMENTED_TESTS_NOT_EXECUTED` (Dart SDK unavailable locally).
- **Files:** `lib/nexus/awakening/domain/welcome_frequency_mode.dart`, `welcome_trigger.dart`, `welcome_category.dart`, `welcome_suppression_reason.dart`, `welcome_local_date.dart`, `welcome_policy_config.dart`, `welcome_policy_input.dart`, `welcome_decision.dart`, `welcome_policy.dart`.
- **Entry point:** `const WelcomePolicy().evaluate(WelcomePolicyInput input, {WelcomePolicyConfig config = WelcomePolicyConfig.provisionalDefault})`.
- **Config defaults (provisional, W-04):** `absenceThreshold=24h` (positive required), `minimumCooldown=12h` (>=0), `suppressUnknownTriggers=true`, `policyVersion='w4-v1'`.
- **Evaluation order (actual):** 1) validate config 2) validate input semantics 3) disabled/mode-disabled gate 4) active-welcome gate 5) duplicate-session gate 6) trigger gate 7) mode evaluation. First-install precedence is applied inside mode evaluation (first-install modes present first-install before daily/absence gates).
- **Trigger policy (actual):** eligible=`freshInstallLaunch`,`verifiedColdLaunch`; suppressed as unsupported=`foregroundResume`,`activityRecreation`,`widgetRebuild`,`settingsReturn`,`permissionReturn`,`notificationLaunch`,`deepLinkLaunch` (conservative default); `unknown` suppressed as `unknownTrigger` (or unsupported if configured).
- **Speech field:** `speechPreferenceEligible` (preference-level only; not provider readiness/capability).
- **Time rules:** no clock access; adapter supplies `nowUtc` + `currentLocalDate`. Future `lastWelcomeAtUtc` => `clockRollback`. Future `lastValidInteractionAtUtc` => `invalidTimeState`. Missing local date for once-per-day/smart daily path => `missingRequiredContext`. Last welcome local date in future => `clockRollback`.
- **Not wired:** existing welcome/UI/storage/playback/TTS unchanged.
