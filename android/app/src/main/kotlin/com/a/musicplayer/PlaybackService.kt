package com.a.musicplayer

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.DefaultAudioSink
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService

/** Owns Media3 playback and real-time PCM DSP independently from the Flutter Activity. */
@OptIn(UnstableApi::class)
class PlaybackService : MediaSessionService() {
    companion object {
        @Volatile var instance: PlaybackService? = null
            private set
        private const val PREFS = "a_settings"
        private const val SETTINGS_SCHEMA = 2
        private const val FADE_MS = 10_000L
    }

    lateinit var player: ExoPlayer
        private set
    private val dspProcessor = AMusicDspProcessor()
    private var mediaSession: MediaSession? = null
    private val preferences by lazy { getSharedPreferences(PREFS, MODE_PRIVATE) }
    @Volatile private var dspConfiguration = DspConfiguration()
    @Volatile private var speed = 1f
    @Volatile private var lockPitch = true
    private var savedShuffleEnabled = false
    private var savedRepeatMode = Player.REPEAT_MODE_OFF

    // Sleep timer: wall-clock deadline (timed mode) or end-of-current-track.
    // The volume is faded linearly over the last 10 s, then playback pauses
    // and the volume is restored so the next manual play starts at full level.
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile private var sleepDeadlineMs = 0L
    @Volatile private var sleepEndsAtTrackEnd = false
    @Volatile private var sleepMinutes = 0
    private val sleepTick = object : Runnable {
        override fun run() {
            if (!::player.isInitialized) return
            if (sleepEndsAtTrackEnd) {
                val duration = player.duration
                val remaining = if (duration > 0) duration - player.currentPosition else -1L
                if (remaining in 0..FADE_MS) {
                    player.volume = (remaining.toFloat() / FADE_MS.toFloat()).coerceIn(0f, 1f)
                }
                mainHandler.postDelayed(this, 250L)
                return
            }
            if (sleepDeadlineMs <= 0L) return
            val remaining = sleepDeadlineMs - SystemClock.elapsedRealtime()
            when {
                remaining <= 0L -> expireSleepTimer()
                remaining <= FADE_MS -> {
                    player.volume = (remaining.toFloat() / FADE_MS.toFloat()).coerceIn(0f, 1f)
                    mainHandler.postDelayed(this, 250L)
                }
                else -> mainHandler.postDelayed(this, 1000L)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        migrateSettingsIfNeeded()
        loadSettings()
        val renderers = object : DefaultRenderersFactory(this) {
            override fun buildAudioSink(
                context: Context,
                enableFloatOutput: Boolean,
                enableAudioTrackPlaybackParams: Boolean,
            ): AudioSink = DefaultAudioSink.Builder(context)
                .setEnableFloatOutput(enableFloatOutput)
                .setEnableAudioTrackPlaybackParams(enableAudioTrackPlaybackParams)
                .setAudioProcessors(arrayOf(dspProcessor))
                .build()
        }.setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_OFF)
        player = ExoPlayer.Builder(this, renderers)
            .setAudioAttributes(androidx.media3.common.AudioAttributes.DEFAULT, true)
            .setHandleAudioBecomingNoisy(true)
            .build()
        player.shuffleModeEnabled = savedShuffleEnabled
        player.repeatMode = savedRepeatMode
        player.addListener(object : Player.Listener {
            override fun onShuffleModeEnabledChanged(shuffleModeEnabled: Boolean) {
                preferences.edit().putBoolean("shuffle_enabled", shuffleModeEnabled).apply()
            }

            override fun onRepeatModeChanged(repeatMode: Int) {
                preferences.edit().putInt("repeat_mode", repeatMode).apply()
            }

            override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) {
                // End-of-track sleep timer: pause once the current track ends
                // (transition to the next item or to the ended state).
                if (sleepEndsAtTrackEnd && reason == Player.MEDIA_ITEM_TRANSITION_REASON_AUTO) {
                    expireSleepTimer()
                }
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                if (sleepEndsAtTrackEnd && playbackState == Player.STATE_ENDED) {
                    expireSleepTimer()
                }
            }
        })
        player.playbackParameters = PlaybackParameters(speed, if (lockPitch) 1f else speed)
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val sessionActivity = launchIntent?.let {
            PendingIntent.getActivity(this, 0, it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        mediaSession = MediaSession.Builder(this, player)
            .apply { if (sessionActivity != null) setSessionActivity(sessionActivity) }
            .build()
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? = mediaSession

    private fun migrateSettingsIfNeeded() {
        val version = preferences.getInt("settings_schema", 0)
        if (version < 1) {
            preferences.edit()
                .putBoolean("dsp_processed", false)
                .putString("dsp_mode", "airpods")
                .putInt("dsp_bass_tier", 0)
                .putFloat("dsp_clarity", 0.35f)
                .putBoolean("dsp_spatial", false)
                .putFloat("playback_speed", 1f)
                .putBoolean("lock_pitch", true)
                .putInt("settings_schema", 1)
                .apply()
        }
        if (version < 2) {
            preferences.edit()
                .putBoolean("shuffle_enabled", false)
                .putInt("repeat_mode", Player.REPEAT_MODE_OFF)
                .putInt("settings_schema", 2)
                .apply()
        }
        // Preserve unknown keys if an app version newer than this one wrote the preferences.
        if (version > SETTINGS_SCHEMA) return
    }

    private fun loadSettings() {
        dspConfiguration = DspConfiguration(
            processed = preferences.getBoolean("dsp_processed", false),
            mode = preferences.getString("dsp_mode", "airpods") ?: "airpods",
            bassTier = preferences.getInt("dsp_bass_tier", 0),
            clarity = preferences.getFloat("dsp_clarity", 0.35f),
            spatial = preferences.getBoolean("dsp_spatial", false),
        )
        dspProcessor.setConfiguration(dspConfiguration)
        speed = preferences.getFloat("playback_speed", 1f).coerceIn(0.75f, 1.25f)
        lockPitch = preferences.getBoolean("lock_pitch", true)
        savedShuffleEnabled = preferences.getBoolean("shuffle_enabled", false)
        savedRepeatMode = preferences.getInt("repeat_mode", Player.REPEAT_MODE_OFF)
            .coerceIn(Player.REPEAT_MODE_OFF, Player.REPEAT_MODE_ALL)
    }

    fun updateDsp(processed: Boolean, mode: String, bassTier: Int, clarity: Float, spatial: Boolean) {
        val next = DspConfiguration(
            processed = processed,
            mode = if (mode == "speaker") "speaker" else "airpods",
            bassTier = bassTier,
            clarity = clarity,
            spatial = spatial,
        )
        dspConfiguration = next
        dspProcessor.setConfiguration(next)
        preferences.edit()
            .putBoolean("dsp_processed", next.processed)
            .putString("dsp_mode", next.mode)
            .putInt("dsp_bass_tier", next.bassTier)
            .putFloat("dsp_clarity", next.clarity)
            .putBoolean("dsp_spatial", next.spatial)
            .apply()
    }

    fun updatePlaybackSpeed(value: Float, pitchLocked: Boolean) {
        speed = value.coerceIn(0.75f, 1.25f)
        lockPitch = pitchLocked
        if (::player.isInitialized) {
            player.playbackParameters = PlaybackParameters(speed, if (lockPitch) 1f else speed)
        }
        preferences.edit().putFloat("playback_speed", speed).putBoolean("lock_pitch", lockPitch).apply()
    }

    fun toggleShuffle(): Boolean {
        player.shuffleModeEnabled = !player.shuffleModeEnabled
        return player.shuffleModeEnabled
    }

    fun cycleRepeatMode(): Int {
        player.repeatMode = when (player.repeatMode) {
            Player.REPEAT_MODE_OFF -> Player.REPEAT_MODE_ALL
            Player.REPEAT_MODE_ALL -> Player.REPEAT_MODE_ONE
            else -> Player.REPEAT_MODE_OFF
        }
        return player.repeatMode
    }

    /**
     * Sets or cancels the sleep timer. [minutes] <= 0 cancels.
     * [endOfTrack] stops at the end of the current track instead of a deadline.
     */
    fun setSleepTimer(minutes: Int, endOfTrack: Boolean) {
        mainHandler.removeCallbacks(sleepTick)
        if (::player.isInitialized) player.volume = 1f
        if (minutes <= 0 && !endOfTrack) {
            sleepDeadlineMs = 0L
            sleepEndsAtTrackEnd = false
            sleepMinutes = 0
            return
        }
        sleepMinutes = minutes
        sleepEndsAtTrackEnd = endOfTrack
        sleepDeadlineMs = if (endOfTrack) 0L
            else SystemClock.elapsedRealtime() + minutes * 60_000L
        mainHandler.post(sleepTick)
    }

    private fun expireSleepTimer() {
        mainHandler.removeCallbacks(sleepTick)
        sleepDeadlineMs = 0L
        sleepEndsAtTrackEnd = false
        sleepMinutes = 0
        if (::player.isInitialized) {
            player.pause()
            player.volume = 1f
        }
    }

    fun sleepRemainingMs(): Long = when {
        sleepEndsAtTrackEnd -> {
            if (!::player.isInitialized || player.duration <= 0) -1L
            else (player.duration - player.currentPosition).coerceAtLeast(0L)
        }
        sleepDeadlineMs > 0L -> (sleepDeadlineMs - SystemClock.elapsedRealtime()).coerceAtLeast(0L)
        else -> -1L
    }

    /** Play/pause used by the Flutter toggle: resuming restores full volume. */
    fun togglePlay() {
        if (!::player.isInitialized) return
        if (player.isPlaying) {
            player.pause()
        } else {
            if (player.volume < 1f) player.volume = 1f
            player.play()
        }
    }

    fun dspState(): Map<String, Any> = mapOf(
        "processed" to dspConfiguration.processed,
        "mode" to dspConfiguration.mode,
        "bassTier" to dspConfiguration.bassTier,
        "clarity" to dspConfiguration.clarity.toDouble(),
        "spatial" to dspConfiguration.spatial,
        "speed" to speed.toDouble(),
        "lockPitch" to lockPitch,
    )

    fun playQueue(rows: List<Map<String, Any?>>, startIndex: Int) {
        val items = rows.map { row ->
            val metadata = MediaMetadata.Builder()
                .setTitle(row["title"] as? String ?: "Unknown track")
                .setArtist(row["artist"] as? String ?: "Unknown artist")
                .setAlbumTitle(row["album"] as? String ?: "")
                .build()
            MediaItem.Builder()
                .setMediaId(row["id"] as? String ?: row["uri"] as? String ?: "")
                .setUri(row["uri"] as? String ?: "")
                .setMediaMetadata(metadata)
                .build()
        }
        if (items.isEmpty()) return
        // A fresh queue starts at full volume; an active timer keeps running.
        if (player.volume < 1f) player.volume = 1f
        player.setMediaItems(items, startIndex.coerceIn(0, items.lastIndex), 0L)
        player.prepare()
        player.play()
    }

    fun playerState(): Map<String, Any?> {
        val item = player.currentMediaItem
        return mapOf(
            "isPlaying" to player.isPlaying,
            "shuffleEnabled" to player.shuffleModeEnabled,
            "repeatMode" to player.repeatMode,
            "trackId" to (item?.mediaId ?: ""),
            "title" to (item?.mediaMetadata?.title?.toString() ?: ""),
            "artist" to (item?.mediaMetadata?.artist?.toString() ?: ""),
            "positionMs" to player.currentPosition.coerceAtLeast(0L),
            "durationMs" to (if (player.duration < 0) 0L else player.duration),
            "isReady" to (player.playbackState == Player.STATE_READY),
            "processed" to dspConfiguration.processed,
            "mode" to dspConfiguration.mode,
            "bassTier" to dspConfiguration.bassTier,
            "clarity" to dspConfiguration.clarity.toDouble(),
            "spatial" to dspConfiguration.spatial,
            "speed" to speed.toDouble(),
            "lockPitch" to lockPitch,
            "sleepActive" to (sleepEndsAtTrackEnd || sleepDeadlineMs > 0L),
            "sleepMinutes" to sleepMinutes,
            "sleepEndsAtTrackEnd" to sleepEndsAtTrackEnd,
            "sleepRemainingMs" to sleepRemainingMs(),
        )
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        if (!player.isPlaying) stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        mainHandler.removeCallbacks(sleepTick)
        instance = null
        mediaSession?.run { player.release(); release() }
        mediaSession = null
        super.onDestroy()
    }
}
