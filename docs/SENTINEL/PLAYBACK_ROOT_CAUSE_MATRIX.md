# Playback Root Cause Matrix — SENTINEL-PLAYBACK-001

Bug: Automatic next-track transition produces silent playback until seeking.
Severity: CRITICAL / RELEASE BLOCKER
Status: ROOT_CAUSE_NOT_CONFIRMED (source evidence gathered; device reproduction not performed)

## Symptom (user-reported)

- Track finishes naturally, next track auto-advances.
- UI/progress shows playback advancing (isPlaying/timeline appears active).
- No audible sound.
- Manual seek to beginning restores audible playback.

## Evidence gathered (source)

- V3.3.5 and v4-development both contain transition fix: onMediaItemTransition resets `dspProcessor.transitionGain = 1f`, sets `suppressFadeInForMediaId`, restores `player.volume = 1f` when no timed sleep fade (PlaybackService.kt).
- V3.3.5 and v4-development both contain manual-play/expire gain restore.
- `crossfadeTick` (100ms) overwrites `dspProcessor.transitionGain` when crossfadeMs>0. It suppresses fade-in for suppressFadeInForMediaId but still applies fade-out formula when `duration>0 && duration-position < fade`.
- `fadeTick` manipulates `player.volume` for sleep timer only.
- No explicit seek handler restores gain/volume; seek likely restores by changing player/DSP/sink state.
- DSP processor is frozen/protected; internal DSP state across track transitions not fully observable from this environment.

## Hypotheses

| ID | Hypothesis | Evidence | Status | Affected files | Next proof |
|---|---|---|---|---|---|
| H01 | Transition gain restored to 1 but crossfadeTick overwrites it to near-zero due to stale position/duration race around transition boundary | Tick reads player position/duration every 100ms; transition handler resets gain but tick may run after with stale/edge values. Seek changes position and would move out of fade-out window. | SUPPORTED_BY_SOURCE_PATTERN (not confirmed) | PlaybackService.kt | Instrument gain/position/duration/mediaId around transition; device repro with crossfade on/off |
| H02 | Fade-out applies to new track when short duration / unknown duration timing makes `duration-position < fade` true unexpectedly | Tick uses duration-position<fade even when suppressFadeIn is active. For very short tracks or transient duration values this can compute near-zero. | OPEN | PlaybackService.kt | Log duration/position/mediaId in tick; test short tracks/crossfade values |
| H03 | `player.volume` left at 0 by sleep-timer fade path not fully canceled | fadeTick sets player.volume; expire restores. But if edge case leaves deadline/state inconsistent, volume could remain low. Symptom would require volume 0 while progress advances. | OPEN | PlaybackService.kt | Check sleep state at bug time; inspect diagnostics |
| H04 | DSP processor internal state after track boundary (flush/reset/config) causes silence until seek flushes/resets | Seek restores sound (user report) - common symptom of audio sink/processor buffer/state issue. DSP is frozen; integration boundary needs inspection. | OPEN (HIGH RISK) | AMusicDspProcessor.kt, PlaybackService.kt | Device logcat/Media3 audio sink state; inspect processor queueEndOfStream/flush/reset on transition |
| H05 | Audio focus/output route change coincident with transition | Would need route/focus event evidence | OPEN | PlaybackService.kt | Device logs/diagnostic events |
| H06 | ExoPlayer/Media3 renderer/sink state after auto transition (not app gain) | Progress advances means player timeline advances; audio sink may be stuck. Seek may trigger rebuffer/flush. | OPEN | PlaybackService.kt / Media3 | Media3 logs, player error listeners, renderer counters |
| H07 | Native/Flutter state desync (UI shows playing but service/player in odd state) | User says "progress advances" - suggests real playback clock advances | LESS_LIKELY | MainActivity.kt/player_home_state.dart | Compare native player.isPlaying/position vs Flutter |

## What is NOT confirmed

- No device reproduction performed.
- No logcat/runtime transition timeline captured.
- No proof that transitionGain is actually 0 at failure time.
- No proof that player.volume is actually 0 at failure time.
- No proof DSP/sink is the cause.

## Safe next diagnostic steps (authorized)

1. Add local playback diagnostic timeline events around MEDIA_TRANSITION/AUTO_NEXT/GAIN_STATE (no PII, no audio content).
2. Add source-level guard/test for transition gain invariants in service logic where testable (Kotlin unit tests).
3. On real device: reproduce with crossfade off/on, sleep off, capture logs and diagnostic export.
4. If H01/H02 confirmed: minimal fix in PlaybackService transition/tick ordering (not DSP algorithm change).

## Release impact

RELEASE BLOCKER remains OPEN until audible device verification passes or equivalent trustworthy evidence closes it.
