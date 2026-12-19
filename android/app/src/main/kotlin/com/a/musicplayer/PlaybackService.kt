package com.a.musicplayer

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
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
        private const val SETTINGS_SCHEMA = 1
    }

    lateinit var player: ExoPlayer
        private set
    private val dspProcessor = AMusicDspProcessor()
    private var mediaSession: MediaSession? = null
    private val preferences by lazy { getSharedPreferences(PREFS, MODE_PRIVATE) }
    @Volatile private var dspConfiguration = DspConfiguration()
    @Volatile private var speed = 1f
    @Volatile private var lockPitch = true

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
        player.repeatMode = Player.REPEAT_MODE_OFF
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
        player.setMediaItems(items, startIndex.coerceIn(0, items.lastIndex), 0L)
        player.prepare()
        player.play()
    }

    fun playerState(): Map<String, Any?> {
        val item = player.currentMediaItem
        return mapOf(
            "isPlaying" to player.isPlaying,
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
        )
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        if (!player.isPlaying) stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        instance = null
        mediaSession?.run { player.release(); release() }
        mediaSession = null
        super.onDestroy()
    }
}
