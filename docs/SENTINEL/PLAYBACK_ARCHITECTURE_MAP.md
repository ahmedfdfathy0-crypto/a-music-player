# Playback Architecture Map (Source-Verified)

Status: VERIFIED_IN_SOURCE (not device-verified)
Commit: d07026af8ce2d89d7a57f7fd325e2d5a3869331a

## Actual production flow (Android)

Flutter UI (`lib/player/player_home_state.dart`, `lib/main.dart`)
  -> Platform channels (`lib/app/platform_channels.dart`, `com.a.musicplayer/player` etc.)
  -> `android/.../MainActivity.kt` (method/event bridge, binds service)
  -> `android/.../PlaybackService.kt` (`MediaLibraryService`, owns playback)
  -> Media3 `ExoPlayer` (single instance)
  -> `DefaultRenderersFactory` (`EXTENSION_RENDERER_MODE_OFF`)
  -> `DefaultAudioSink` audio processors:
       1. `AMusicDspProcessor` (custom BaseAudioProcessor, PCM)
       2. `SilenceSkippingAudioProcessor` (Media3)
  -> Android AudioTrack/output (via Media3)

## Ownership (verified)

| Concern | Owner | Evidence |
|---|---|---|
| Player instance | `PlaybackService.player` (ExoPlayer) | PlaybackService.kt |
| Queue/media items | ExoPlayer playlist in PlaybackService | PlaybackService.kt |
| MediaSession | `MediaLibrarySession` in PlaybackService | PlaybackService.kt |
| Audio focus/attributes | ExoPlayer audio attributes USAGE_MEDIA/CONTENT_TYPE_MUSIC, handleAudioBecomingNoisy | PlaybackService.kt |
| DSP config/state | `AMusicDspProcessor` (single instance) | PlaybackService.kt / AMusicDspProcessor.kt |
| Transition gain (crossfade) | `PlaybackService.crossfadeTick` writes `dspProcessor.transitionGain` | PlaybackService.kt |
| Sleep timer volume fade | `PlaybackService.fadeTick` writes `player.volume` | PlaybackService.kt |
| ReplayGain application | `PlaybackService` + `ReplayGainReader.kt` | PlaybackService.kt / ReplayGainReader.kt |
| Queue/position persistence | PlaybackService saveTick/saveQueue/savePosition | PlaybackService.kt |
| Flutter playback UI state | `lib/player/player_home_state.dart` | player_home_state.dart |
| Desktop playback | `lib/desktop/desktop_player.dart` (media_kit/mpv), separate from Android Media3 | desktop_player.dart |

## Key transition path (automatic next)

`ExoPlayer` auto-advances (pauseAtEndOfMediaItems=false) ->
`onMediaItemTransition(mediaItem, reason=AUTO)` in PlaybackService:
  - saveQueue(); recordHistory(); applyReplayGain(); refresh widget
  - suppressFadeInForMediaId = mediaItem?.mediaId
  - dspProcessor.transitionGain = 1f
  - if no timed sleep fade: player.volume = 1f
  - handle sleep-end-of-track / after-tracks / album-boundary
  - syncPauseAtEndForSleep()

`crossfadeTick` (every 100ms while crossfadeMs>0):
  - if playing: computes gain from position/duration; suppresses fade-in for suppressFadeInForMediaId
  - if fade-out window: gain = (duration-position)/fade
  - else gain = 1f
  - writes dspProcessor.transitionGain
  - clears suppress when position >= fade

## Key seek path

Seek is issued to ExoPlayer (service/MainActivity command path). No explicit gain restore in seek handler observed.
CrossfadeTick continues to run and will compute gain from new position.

## Protected boundaries

- AMusicDspProcessor signal-processing algorithms: FROZEN (no change in this mission).
- Single player/queue/MediaSession: preserved.
- No second audio engine.
