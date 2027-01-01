package com.a.musicplayer

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.DefaultAudioSink
import androidx.media3.session.LibraryResult
import androidx.media3.session.MediaLibraryService
import androidx.media3.session.MediaLibraryService.LibraryParams
import androidx.media3.session.MediaLibraryService.MediaLibrarySession
import androidx.media3.session.MediaSession
import com.google.common.collect.ImmutableList
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import kotlin.math.min
import kotlin.math.pow
import org.json.JSONArray
import org.json.JSONObject

/** Owns Media3 playback and real-time PCM DSP independently from the Flutter Activity. */
@OptIn(UnstableApi::class)
class PlaybackService : MediaLibraryService() {
    companion object {
        @Volatile var instance: PlaybackService? = null
            private set
        private const val PREFS = "a_settings"
        private const val SETTINGS_SCHEMA = 7
        private const val FADE_MS = 10_000L
        const val ACTION_TOGGLE_PLAY = "com.a.musicplayer.action.TOGGLE_PLAY"
        const val ACTION_PLAY = "com.a.musicplayer.action.PLAY"
        const val ACTION_PAUSE = "com.a.musicplayer.action.PAUSE"
        const val ACTION_NEXT = "com.a.musicplayer.action.NEXT"
        const val ACTION_REWIND = "com.a.musicplayer.action.REWIND"
        const val ACTION_FAVORITE = "com.a.musicplayer.action.FAVORITE"
        const val ACTION_CLOSE = "com.a.musicplayer.action.CLOSE"
        const val ACTION_RESUME_LAST = "com.a.musicplayer.action.RESUME_LAST"
        const val ACTION_FORWARD = "com.a.musicplayer.action.FORWARD"
        const val ACTION_PREVIOUS = "com.a.musicplayer.action.PREVIOUS"
        const val ACTION_OPEN_AUDIO = "com.a.musicplayer.action.OPEN_AUDIO"
        const val ACTION_UPDATE_DOWNLOAD = "com.a.musicplayer.action.UPDATE_DOWNLOAD"

        /** Packages allowed to open a controller besides our own app and the system. */
        private val TRUSTED_CONTROLLER_PACKAGES = setOf(
            "android",
            "com.android.systemui",
            "com.android.bluetooth",
            "com.android.settings",
            "com.google.android.googlequicksearchbox", // Assistant
            "com.google.android.projection.gearhead", // Android Auto
            "com.google.android.wearable.app", // Wear OS companion
        )

        fun installCrashHandlerStatic(directory: java.io.File) {
            val previous = Thread.getDefaultUncaughtExceptionHandler()
            if (previous is CrashLogHandler) return
            Thread.setDefaultUncaughtExceptionHandler(CrashLogHandler(directory, previous))
        }
    }

    lateinit var player: ExoPlayer
        private set
    private val dspProcessor = AMusicDspProcessor()
    private val silenceProcessor = androidx.media3.exoplayer.audio.SilenceSkippingAudioProcessor()
    private var mediaSession: MediaLibrarySession? = null
    private var remoteServer: RemoteServer? = null
    private val preferences by lazy { getSharedPreferences(PREFS, MODE_PRIVATE) }
    @Volatile private var dspConfiguration = DspConfiguration()
    @Volatile private var speed = 1f
    @Volatile private var lockPitch = true
    @Volatile private var crossfadeMs = 0
    @Volatile private var gapless = true
    @Volatile private var replayGainEnabled = false
    @Volatile private var replayGainAlbum = false
    private val replayGainToken = java.util.concurrent.atomic.AtomicInteger(0)
    @Volatile private var lastError: String? = null
    private var lastFailedMediaId: String? = null
    private var consecutiveErrors = 0

    // Bounded native playback diagnostics (session only, no PII/paths/URIs).
    private val playbackDiagnostics = ArrayDeque<Map<String, Any?>>(128)
    private val playbackDiagnosticsMax = 200

    private fun recordPlaybackDiagnostic(
        event: String,
        reason: String? = null,
        error: String? = null,
        extras: Map<String, Any?> = emptyMap(),
    ) {
        if (!::player.isInitialized) return
        val item = runCatching { player.currentMediaItem }.getOrNull()
        val duration = runCatching { player.duration }.getOrDefault(-1L)
        val entry = LinkedHashMap<String, Any?>()
        entry["ts"] = System.currentTimeMillis()
        entry["event"] = event
        entry["playbackState"] = runCatching { player.playbackState }.getOrDefault(-1)
        entry["playWhenReady"] = runCatching { player.playWhenReady }.getOrDefault(false)
        entry["isPlaying"] = runCatching { player.isPlaying }.getOrDefault(false)
        entry["suppressionReason"] = runCatching { player.playbackSuppressionReason }.getOrDefault(-1)
        entry["positionMs"] = runCatching { player.currentPosition.coerceAtLeast(0L) }.getOrDefault(0L)
        entry["durationMs"] = if (duration < 0) 0L else duration
        entry["queueIndex"] = runCatching { player.currentMediaItemIndex }.getOrDefault(-1)
        entry["queueLength"] = runCatching { player.mediaItemCount }.getOrDefault(0)
        entry["hasMedia"] = (item != null)
        entry["reason"] = (reason ?: "")
        entry["volume"] = runCatching { player.volume.toDouble() }.getOrDefault(-1.0)
        entry["transitionGain"] = runCatching { dspProcessor.transitionGain.toDouble() }.getOrDefault(-1.0)
        entry["error"] = (error?.take(160) ?: "")
        for ((k, v) in extras) {
            if (k !in entry) entry[k] = v
        }
        synchronized(playbackDiagnostics) {
            playbackDiagnostics.addLast(entry)
            while (playbackDiagnostics.size > playbackDiagnosticsMax) {
                playbackDiagnostics.removeFirst()
            }
        }
    }

    private fun safeOutputRouteTypes(): String {
        return runCatching {
            val am = getSystemService(Context.AUDIO_SERVICE) as? android.media.AudioManager
                ?: return@runCatching "unknown"
            val devices = am.getDevices(android.media.AudioManager.GET_DEVICES_OUTPUTS)
            if (devices.isEmpty()) return@runCatching "none"
            devices.map { d ->
                when (d.type) {
                    android.media.AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "earpiece"
                    android.media.AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "speaker"
                    android.media.AudioDeviceInfo.TYPE_WIRED_HEADSET -> "wired_headset"
                    android.media.AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "wired_headphones"
                    android.media.AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> "bt_a2dp"
                    android.media.AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "bt_sco"
                    android.media.AudioDeviceInfo.TYPE_HDMI -> "hdmi"
                    android.media.AudioDeviceInfo.TYPE_USB_DEVICE -> "usb"
                    android.media.AudioDeviceInfo.TYPE_USB_HEADSET -> "usb_headset"
                    android.media.AudioDeviceInfo.TYPE_LINE_ANALOG -> "line_analog"
                    android.media.AudioDeviceInfo.TYPE_LINE_DIGITAL -> "line_digital"
                    else -> "type_${d.type}"
                }
            }.distinct().sorted().joinToString(",")
        }.getOrDefault("unknown")
    }

    fun drainPlaybackDiagnostics(): List<Map<String, Any?>> {
        synchronized(playbackDiagnostics) {
            val out = playbackDiagnostics.toList()
            playbackDiagnostics.clear()
            return out
        }
    }
    private var resumeAfterDisconnect = false
    private var vibrator: android.os.Vibrator? = null
    private var hapticBass = false
    private val hapticTick = object : Runnable {
        override fun run() {
            // Only runs while haptic bass is on and music is actually playing.
            if (!hapticBass || !::player.isInitialized || !player.isPlaying) return
            val level = dspProcessor.bassEnergy
            if (level > 0.08f) {
                try {
                    if (android.os.Build.VERSION.SDK_INT >= 26) {
                        vibrator?.vibrate(
                            android.os.VibrationEffect.createOneShot(
                                40,
                                (level * 255).toInt().coerceIn(1, 255),
                            ),
                        )
                    } else {
                        @Suppress("DEPRECATION")
                        vibrator?.vibrate(40)
                    }
                } catch (_: Exception) {
                }
            }
            mainHandler.postDelayed(this, 60L)
        }
    }

    // Resumes playback when the headset is plugged back in or Bluetooth reconnects.
    private val deviceReceiver = object : android.content.BroadcastReceiver() {
        override fun onReceive(context: android.content.Context?, intent: android.content.Intent?) {
            when (intent?.action) {
                android.media.AudioManager.ACTION_AUDIO_BECOMING_NOISY ->
                    resumeAfterDisconnect = ::player.isInitialized && player.isPlaying
                android.media.AudioManager.ACTION_HEADSET_PLUG -> {
                    val plugged = intent.getIntExtra("state", 0) == 1
                    if (plugged) resumeIfNeeded() else resumeAfterDisconnect = ::player.isInitialized && player.isPlaying
                }
                android.bluetooth.BluetoothA2dp.ACTION_CONNECTION_STATE_CHANGED -> {
                    val state = intent.getIntExtra(android.bluetooth.BluetoothProfile.EXTRA_STATE, -1)
                    if (state == android.bluetooth.BluetoothProfile.STATE_CONNECTED) resumeIfNeeded()
                }
            }
        }
    }

    private fun resumeIfNeeded() {
        if (!::player.isInitialized) return
        val autoPlay = preferences.getBoolean("headset_auto_play", true)
        // Resume only when playback was actually interrupted by a disconnect,
        // never just because a queue exists (that would surprise a paused user).
        val shouldPlay = autoPlay && resumeAfterDisconnect
        resumeAfterDisconnect = false
        if (shouldPlay && !player.isPlaying && player.mediaItemCount > 0) player.play()
    }

    private fun registerDeviceReceiver() {
        val filter = android.content.IntentFilter().apply {
            addAction(android.media.AudioManager.ACTION_AUDIO_BECOMING_NOISY)
            addAction(android.media.AudioManager.ACTION_HEADSET_PLUG)
            if (android.os.Build.VERSION.SDK_INT < 31 ||
                checkSelfPermission(android.Manifest.permission.BLUETOOTH_CONNECT) == android.content.pm.PackageManager.PERMISSION_GRANTED
            ) {
                addAction(android.bluetooth.BluetoothA2dp.ACTION_CONNECTION_STATE_CHANGED)
            }
        }
        androidx.core.content.ContextCompat.registerReceiver(
            this, deviceReceiver, filter,
            androidx.core.content.ContextCompat.RECEIVER_NOT_EXPORTED,
        )
    }

    // A-B repeat: loops the current track between two positions.
    @Volatile private var abA = -1L
    @Volatile private var abB = -1L
    private val abTick = object : Runnable {
        override fun run() {
            if (::player.isInitialized && abA >= 0 && abB > abA && player.isPlaying && player.currentPosition >= abB) {
                player.seekTo(abA)
            }
            mainHandler.postDelayed(this, 120L)
        }
    }
    private var savedShuffleEnabled = false
    private var savedRepeatMode = Player.REPEAT_MODE_OFF

    // Sleep timer: wall-clock deadline (timed mode) or end-of-current-track.
    // The volume is faded linearly over the last 10 s, then playback pauses
    // and the volume is restored so the next manual play starts at full level.
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile private var sleepDeadlineMs = 0L
    @Volatile private var sleepEndsAtTrackEnd = false
    @Volatile private var sleepMinutes = 0
    @Volatile private var sleepAfterTracks = 0
    @Volatile private var sleepAtAlbumEnd = false
    private var sleepAlbumKey: String? = null
    // Prevents the crossfade fade-in from silencing a track that just started
    // after an automatic/manual media transition. Cleared once playback passes
    // the fade-in window.
    @Volatile private var suppressFadeInForMediaId: String? = null
    private val sleepTick = object : Runnable {
        override fun run() {
            if (!::player.isInitialized) return
            if (sleepEndsAtTrackEnd) {
                val duration = player.duration
                val remaining = if (duration > 0) duration - player.currentPosition else -1L
                when {
                    duration > 0 && remaining <= 0L -> {
                        expireSleepTimer()
                    }
                    remaining in 0..FADE_MS -> {
                        player.volume = (remaining.toFloat() / FADE_MS.toFloat()).coerceIn(0f, 1f)
                        mainHandler.postDelayed(this, 250L)
                    }
                    else -> mainHandler.postDelayed(this, 250L)
                }
                return
            }
            if (sleepAfterTracks > 0 || sleepAtAlbumEnd) {
                // Fade the final track of the count or album, then pause on
                // the transition.
                val duration = player.duration
                val remaining = if (duration > 0) duration - player.currentPosition else -1L
                val lastOne = sleepAfterTracks == 1 || (sleepAtAlbumEnd && nextItemStartsNewAlbum())
                when {
                    lastOne && duration > 0 && remaining <= 0L -> {
                        expireSleepTimer()
                    }
                    lastOne && remaining in 0..FADE_MS -> {
                        player.volume = (remaining.toFloat() / FADE_MS.toFloat()).coerceIn(0f, 1f)
                        mainHandler.postDelayed(this, 250L)
                    }
                    else -> mainHandler.postDelayed(this, 250L)
                }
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

    // Applies the crossfade envelope from the playback position: fade in at
    // the start of a track and out before its end. ExoPlayer's gapless
    // transition means the two fades meet without a silent gap.
    private val crossfadeTick = object : Runnable {
        override fun run() {
            if (::player.isInitialized) {
                val fade = crossfadeMs
                if (fade > 0 && player.isPlaying) {
                    val position = player.currentPosition
                    val duration = player.duration
                    val currentId = player.currentMediaItem?.mediaId
                    val suppressFadeIn = suppressFadeInForMediaId != null &&
                        suppressFadeInForMediaId == currentId
                    val gain = when {
                        // Transition protection window: keep next track fully audible.
                        // Do not apply fade-out here; short tracks or stale duration
                        // near transition can otherwise produce near-zero gain.
                        suppressFadeIn -> 1f
                        position < fade -> position.toFloat() / fade
                        duration > 0 && duration - position < fade -> (duration - position).toFloat() / fade
                        else -> 1f
                    }
                    dspProcessor.transitionGain = gain.coerceIn(0f, 1f)
                    if (suppressFadeIn && position >= fade) {
                        suppressFadeInForMediaId = null
                    }
                } else {
                    dspProcessor.transitionGain = 1f
                }
            }
            if (crossfadeMs > 0) mainHandler.postDelayed(this, 100L)
        }
    }

    // Periodically persist the queue position so a process restart resumes where
    // the user left off instead of opening on a dead session.
    private val saveTick = object : Runnable {
        private var ticks = 0

        override fun run() {
            // Persist the position only while playing: no pointless writes when paused.
            if (::player.isInitialized && player.isPlaying) {
                savePosition()
                ticks++
                // Re-assert the island every minute: the system may stop a
                // non-foreground service, and it should come back on its own.
                if (ticks % 12 == 0) MusicIslandService.refresh(this@PlaybackService)
            }
            mainHandler.postDelayed(this, 5000L)
        }
    }

    private val sessionCallback = object : MediaSession.Callback {
        /** Only well-known system media controllers may inspect or control playback. */
        override fun onConnect(
            session: MediaSession,
            controller: MediaSession.ControllerInfo,
        ): MediaSession.ConnectionResult {
            val ownApp = controller.packageName == packageName
            val allowed = ownApp || controller.isTrusted ||
                controller.packageName in TRUSTED_CONTROLLER_PACKAGES
            if (!allowed) return MediaSession.ConnectionResult.reject()
            // Let Media3 apply its own per-controller command limits.
            return super.onConnect(session, controller)
        }
    }

    // -- Android Auto / media browser ---------------------------------------

    private data class LibraryTrack(
        val id: Long,
        val title: String,
        val artist: String,
        val album: String,
        val albumId: Long,
        val durationMs: Long,
    )

    @Volatile private var libraryTracks: List<LibraryTrack>? = null
    @Volatile private var libraryLoadedAt = 0L

    private fun tracks(): List<LibraryTrack> {
        val cached = libraryTracks
        if (cached != null && System.currentTimeMillis() - libraryLoadedAt < 60_000L) {
            return cached
        }
        val rows = mutableListOf<LibraryTrack>()
        try {
            val projection = arrayOf(
                android.provider.MediaStore.Audio.Media._ID,
                android.provider.MediaStore.Audio.Media.TITLE,
                android.provider.MediaStore.Audio.Media.ARTIST,
                android.provider.MediaStore.Audio.Media.ALBUM,
                android.provider.MediaStore.Audio.Media.ALBUM_ID,
                android.provider.MediaStore.Audio.Media.DURATION,
            )
            contentResolver.query(
                android.provider.MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                projection,
                "${android.provider.MediaStore.Audio.Media.IS_MUSIC} != 0",
                null,
                "${android.provider.MediaStore.Audio.Media.TITLE} COLLATE NOCASE",
            )?.use { cursor ->
                while (cursor.moveToNext()) {
                    rows.add(
                        LibraryTrack(
                            id = cursor.getLong(0),
                            title = cursor.getString(1) ?: "Unknown",
                            artist = cursor.getString(2) ?: "Unknown",
                            album = cursor.getString(3) ?: "",
                            albumId = cursor.getLong(4),
                            durationMs = cursor.getLong(5),
                        ),
                    )
                }
            }
        } catch (_: Exception) {
        }
        libraryTracks = rows
        libraryLoadedAt = System.currentTimeMillis()
        return rows
    }

    private fun node(id: String, title: String): MediaItem = MediaItem.Builder()
        .setMediaId(id)
        .setMediaMetadata(
            MediaMetadata.Builder()
                .setTitle(title)
                .setIsBrowsable(true)
                .setIsPlayable(false)
                .build(),
        )
        .build()

    private fun songItem(track: LibraryTrack): MediaItem {
        val uri = android.content.ContentUris.withAppendedId(
            android.provider.MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            track.id,
        )
        return MediaItem.Builder()
            .setMediaId(uri.toString())
            .setUri(uri)
            .setMediaMetadata(
                MediaMetadata.Builder()
                    .setTitle(track.title)
                    .setArtist(track.artist)
                    .setAlbumTitle(track.album)
                    .setDurationMs(track.durationMs)
                    .setIsBrowsable(false)
                    .setIsPlayable(true)
                    .apply {
                        if (track.albumId > 0) {
                            setArtworkUri(Uri.parse("content://media/external/audio/albumart/${track.albumId}"))
                        }
                    }
                    .build(),
            )
            .build()
    }

    private fun albumKey(track: LibraryTrack): String = track.album.ifBlank { "Unknown album" }

    private fun libraryChildren(parentId: String): List<MediaItem> = when {
        parentId == "root" -> listOf(
            node("songs", "كل الأغاني"),
            node("albums", "الألبومات"),
            node("artists", "الفنانون"),
        )
        parentId == "songs" -> tracks().map(::songItem)
        parentId == "albums" -> tracks().map(::albumKey).distinct().sorted().map { node("album:$it", it) }
        parentId == "artists" -> tracks().map { it.artist }.distinct().sorted().map { node("artist:$it", it) }
        parentId.startsWith("album:") -> {
            val album = parentId.removePrefix("album:")
            tracks().filter { albumKey(it) == album }.map(::songItem)
        }
        parentId.startsWith("artist:") -> {
            val artist = parentId.removePrefix("artist:")
            tracks().filter { it.artist == artist }.map(::songItem)
        }
        else -> emptyList()
    }

    private fun libraryItem(mediaId: String): MediaItem? {
        if (mediaId == "root") return node("root", "A Music")
        if (mediaId == "songs") return node("songs", "كل الأغاني")
        if (mediaId == "albums") return node("albums", "الألبومات")
        if (mediaId == "artists") return node("artists", "الفنانون")
        if (mediaId.startsWith("album:")) return node(mediaId, mediaId.removePrefix("album:"))
        if (mediaId.startsWith("artist:")) return node(mediaId, mediaId.removePrefix("artist:"))
        val id = try {
            android.content.ContentUris.parseId(Uri.parse(mediaId))
        } catch (_: Exception) {
            return null
        }
        val track = tracks().firstOrNull { it.id == id } ?: return null
        return songItem(track)
    }

    private val libraryCallback = object : MediaLibrarySession.Callback {
        override fun onConnect(
            session: MediaSession,
            controller: MediaSession.ControllerInfo,
        ): MediaSession.ConnectionResult = sessionCallback.onConnect(session, controller)

        override fun onGetLibraryRoot(
            session: MediaLibrarySession,
            browser: MediaSession.ControllerInfo,
            params: LibraryParams?,
        ): ListenableFuture<LibraryResult<MediaItem>> =
            Futures.immediateFuture(LibraryResult.ofItem(node("root", "A Music"), params))

        override fun onGetChildren(
            session: MediaLibrarySession,
            browser: MediaSession.ControllerInfo,
            parentId: String,
            page: Int,
            pageSize: Int,
            params: LibraryParams?,
        ): ListenableFuture<LibraryResult<ImmutableList<MediaItem>>> {
            val children = libraryChildren(parentId)
            val size = pageSize.coerceAtLeast(1)
            val from = (page.coerceAtLeast(0) * size).coerceAtMost(children.size)
            val to = (from + size).coerceAtMost(children.size)
            return Futures.immediateFuture(
                LibraryResult.ofItemList(
                    ImmutableList.copyOf(children.subList(from, to)),
                    params,
                ),
            )
        }

        override fun onGetItem(
            session: MediaLibrarySession,
            browser: MediaSession.ControllerInfo,
            mediaId: String,
        ): ListenableFuture<LibraryResult<MediaItem>> {
            val item = libraryItem(mediaId)
            return Futures.immediateFuture(
                if (item == null) LibraryResult.ofError(LibraryResult.RESULT_ERROR_BAD_VALUE)
                else LibraryResult.ofItem(item, null),
            )
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        installCrashHandler()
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
                .setAudioProcessors(arrayOf(silenceProcessor, dspProcessor))
                .build()
        }.setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_OFF)
        player = ExoPlayer.Builder(this, renderers)
            .setAudioAttributes(
                androidx.media3.common.AudioAttributes.Builder()
                    .setUsage(C.USAGE_MEDIA)
                    .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
                    .build(),
                true,
            )
            .setHandleAudioBecomingNoisy(true)
            .setSeekBackIncrementMs(10_000)
            .setSeekForwardIncrementMs(10_000)
            // Larger buffers keep playback smooth while the DSP works hard
            // or the app is in the background.
            .setLoadControl(
                androidx.media3.exoplayer.DefaultLoadControl.Builder()
                    .setBufferDurationsMs(20_000, 90_000, 3_000, 6_000)
                    .build(),
            )
            .build()
        player.setWakeMode(C.WAKE_MODE_LOCAL)
        // Never pause at end of a media item: auto-advance is handled by ExoPlayer
        // (and repeat mode). "Gapless" is kept as a user setting for compatibility,
        // but it must not block next-track transitions.
        player.pauseAtEndOfMediaItems = false
        if (crossfadeMs > 0) mainHandler.post(crossfadeTick)
        silenceProcessor.setEnabled(preferences.getBoolean("skip_silence", false))
        applySpectrumGate()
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
                saveQueue()
                recordHistory(mediaItem)
                applyReplayGain(mediaItem)
                AWidgetProvider.refreshAll(this@PlaybackService)
                // Auto/manual transitions must start audible. Crossfade fade-out at the
                // end of the previous track may have driven transitionGain toward 0.
                // Reset gain and suppress the start-of-track fade-in for this item.
                suppressFadeInForMediaId = mediaItem?.mediaId
                dspProcessor.transitionGain = 1f
                // Restore volume unless a timed sleep fade is actively controlling it.
                if (sleepDeadlineMs <= 0L) {
                    player.volume = 1f
                }
                recordPlaybackDiagnostic(
                    event = "media_item_transition",
                    reason = when (reason) {
                        Player.MEDIA_ITEM_TRANSITION_REASON_AUTO -> "auto"
                        Player.MEDIA_ITEM_TRANSITION_REASON_REPEAT -> "repeat"
                        Player.MEDIA_ITEM_TRANSITION_REASON_SEEK -> "seek"
                        Player.MEDIA_ITEM_TRANSITION_REASON_PLAYLIST_CHANGED -> "playlist_changed"
                        else -> "reason_$reason"
                    },
                )
                if (reason == Player.MEDIA_ITEM_TRANSITION_REASON_AUTO) {
                    if (sleepEndsAtTrackEnd) expireSleepTimer()
                    if (sleepAfterTracks > 0) {
                        sleepAfterTracks--
                        if (sleepAfterTracks == 0) expireSleepTimer()
                    }
                    if (sleepAtAlbumEnd && albumKey(mediaItem) != sleepAlbumKey) {
                        expireSleepTimer()
                    }
                }
                // Sleep "after N tracks"/album boundary may now target the current track.
                syncPauseAtEndForSleep()
            }

            override fun onIsPlayingChanged(isPlaying: Boolean) {
                AWidgetProvider.refreshAll(this@PlaybackService)
                preferences.edit().putBoolean("queue_playing", player.playWhenReady).apply()
                if (isPlaying) MusicIslandService.refresh(this@PlaybackService)
                if (isPlaying && hapticBass) {
                    mainHandler.removeCallbacks(hapticTick)
                    mainHandler.post(hapticTick)
                }
                recordPlaybackDiagnostic(event = "is_playing_changed", reason = if (isPlaying) "playing" else "not_playing")
            }

            override fun onPlayWhenReadyChanged(playWhenReady: Boolean, reason: Int) {
                recordPlaybackDiagnostic(
                    event = "play_when_ready_changed",
                    reason = when (reason) {
                        Player.PLAY_WHEN_READY_CHANGE_REASON_USER_REQUEST -> "user_request"
                        Player.PLAY_WHEN_READY_CHANGE_REASON_AUDIO_FOCUS_LOSS -> "audio_focus_loss"
                        Player.PLAY_WHEN_READY_CHANGE_REASON_AUDIO_BECOMING_NOISY -> "audio_becoming_noisy"
                        Player.PLAY_WHEN_READY_CHANGE_REASON_REMOTE -> "remote"
                        Player.PLAY_WHEN_READY_CHANGE_REASON_END_OF_MEDIA_ITEM -> "end_of_media_item"
                        else -> "reason_$reason"
                    },
                )
            }

            override fun onPlaybackSuppressionReasonChanged(playbackSuppressionReason: Int) {
                recordPlaybackDiagnostic(
                    event = "playback_suppression_changed",
                    reason = "suppression_$playbackSuppressionReason",
                )
            }

            override fun onPositionDiscontinuity(
                oldPosition: Player.PositionInfo,
                newPosition: Player.PositionInfo,
                reason: Int,
            ) {
                val reasonName = when (reason) {
                    Player.DISCONTINUITY_REASON_AUTO_TRANSITION -> "auto_transition"
                    Player.DISCONTINUITY_REASON_SEEK -> "seek"
                    Player.DISCONTINUITY_REASON_SEEK_ADJUSTMENT -> "seek_adjustment"
                    Player.DISCONTINUITY_REASON_SKIP -> "skip"
                    Player.DISCONTINUITY_REASON_REMOVE -> "remove"
                    Player.DISCONTINUITY_REASON_INTERNAL -> "internal"
                    Player.DISCONTINUITY_REASON_SILENCE_SKIP -> "silence_skip"
                    else -> "reason_$reason"
                }
                recordPlaybackDiagnostic(
                    event = "position_discontinuity",
                    reason = reasonName,
                    extras = mapOf(
                        "discontinuityReason" to reasonName,
                        "oldPositionMs" to oldPosition.positionMs.coerceAtLeast(0L),
                        "newPositionMs" to newPosition.positionMs.coerceAtLeast(0L),
                        "oldMediaItemIndex" to oldPosition.mediaItemIndex,
                        "newMediaItemIndex" to newPosition.mediaItemIndex,
                        "routeTypes" to safeOutputRouteTypes(),
                    ),
                )
            }

            override fun onAudioSessionIdChanged(audioSessionId: Int) {
                recordPlaybackDiagnostic(
                    event = "audio_session_changed",
                    reason = "session_$audioSessionId",
                    extras = mapOf(
                        "audioSessionId" to audioSessionId,
                        "routeTypes" to safeOutputRouteTypes(),
                    ),
                )
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                recordPlaybackDiagnostic(
                    event = "playback_state_changed",
                    reason = when (playbackState) {
                        Player.STATE_IDLE -> "idle"
                        Player.STATE_BUFFERING -> "buffering"
                        Player.STATE_READY -> "ready"
                        Player.STATE_ENDED -> "ended"
                        else -> "state_$playbackState"
                    },
                )
                if (playbackState == Player.STATE_READY) {
                    lastError = null
                    lastFailedMediaId = null
                    consecutiveErrors = 0
                }
                if (sleepEndsAtTrackEnd && playbackState == Player.STATE_ENDED) {
                    expireSleepTimer()
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                lastError = error.message ?: error.errorCodeName
                recordPlaybackDiagnostic(
                    event = "player_error",
                    reason = "code_${error.errorCode}",
                    error = (error.errorCodeName ?: "PlaybackException").take(120),
                )
                val failedId = player.currentMediaItem?.mediaId
                consecutiveErrors++
                // A broken queue (all files missing/corrupt, repeat-all) must not
                // spin forever: stop after a small run of consecutive failures.
                if ((failedId != null && failedId == lastFailedMediaId) || consecutiveErrors >= 5) {
                    player.pause()
                    return
                }
                lastFailedMediaId = failedId
                if (player.hasNextMediaItem() || player.repeatMode == Player.REPEAT_MODE_ALL) {
                    val wasPlaying = player.playWhenReady
                    player.seekToNext()
                    player.prepare()
                    if (wasPlaying) player.play()
                } else {
                    player.pause()
                }
            }
        })
        player.playbackParameters = PlaybackParameters(speed, if (lockPitch) 1f else speed)
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val sessionActivity = launchIntent?.let {
            PendingIntent.getActivity(this, 0, it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        setMediaNotificationProvider(AMusicNotificationProvider(this, player))
        mediaSession = MediaLibrarySession.Builder(this, player, libraryCallback)
            .apply { if (sessionActivity != null) setSessionActivity(sessionActivity) }
            .build()
        restoreQueue()
        applyReplayGain(player.currentMediaItem)
        registerDeviceReceiver()
        vibrator = getSystemService(android.content.Context.VIBRATOR_SERVICE) as? android.os.Vibrator
        hapticBass = preferences.getBoolean("haptic_bass", false)
        if (hapticBass) mainHandler.post(hapticTick)
        remoteServer = RemoteServer(8737, this).also { it.start() }
        mainHandler.postDelayed(saveTick, 5000L)
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaLibrarySession? =
        mediaSession

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_TOGGLE_PLAY -> togglePlay()
            ACTION_PLAY -> if (!player.isPlaying) togglePlay()
            ACTION_PAUSE -> if (player.isPlaying) togglePlay()
            ACTION_RESUME_LAST -> if (player.mediaItemCount > 0) {
                player.prepare()
                player.play()
            }
            ACTION_NEXT -> if (player.hasNextMediaItem()) player.seekToNextMediaItem()
            ACTION_REWIND -> player.seekBack()
            ACTION_FAVORITE -> toggleFavorite()
            ACTION_CLOSE -> {
                player.stop()
                stopSelf()
            }
            ACTION_FORWARD -> player.seekForward()
            ACTION_PREVIOUS -> if (player.hasPreviousMediaItem()) player.seekToPreviousMediaItem()
            ACTION_OPEN_AUDIO, Intent.ACTION_VIEW -> intent.data?.let { playSingle(it) }
            ACTION_UPDATE_DOWNLOAD -> {
                // Only accept update URLs that point to our own GitHub release assets.
                val url = intent?.getStringExtra("apk_url")
                val version = intent?.getStringExtra("apk_version") ?: ""
                if (!url.isNullOrBlank() && url.startsWith("https://github.com/") &&
                    (url.contains("/releases/download/") || url.contains(".apk"))
                ) {
                    UpdateManager.startDownload(this, url, version)
                }
            }
        }
        if (intent == null) {
            // START_STICKY restart after the system killed the process: resume
            // only if the user had not paused before the kill.
            if (preferences.getBoolean("queue_playing", false) && player.mediaItemCount > 0) {
                player.prepare()
                player.play()
            }
        }
        return START_STICKY
    }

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
        if (version < 3) {
            val tier = preferences.getInt("dsp_bass_tier", 0)
            val bass = when (tier) {
                1 -> 0.28f
                2 -> 0.52f
                3 -> 0.76f
                4 -> 1f
                else -> 0f
            }
            preferences.edit()
                .putFloat("dsp_bass", bass)
                .putFloat("dsp_orbit_speed", 1f)
                .putFloat("dsp_orbit_depth", 0.6f)
                .putInt("dsp_orbit_direction", 1)
                .putInt("settings_schema", 3)
                .apply()
        }
        if (version < 4) {
            preferences.edit()
                .putBoolean("dsp_eq_enabled", false)
                .putString("dsp_eq_gains", "0,0,0,0,0,0,0,0,0,0")
                .putFloat("dsp_eq_preamp", 0f)
                .putBoolean("dsp_resample96k", false)
                .putBoolean("dsp_upmix71", false)
                .putInt("settings_schema", 4)
                .apply()
        }
        if (version < 5) {
            preferences.edit()
                .putBoolean("dsp_bass_mono", false)
                .putFloat("dsp_stereo_width", 1f)
                .putInt("settings_schema", 5)
                .apply()
        }
        if (version < 6) {
            preferences.edit()
                .putBoolean("dsp_karaoke", false)
                .putFloat("dsp_karaoke_amount", 0.8f)
                .putInt("settings_schema", 6)
                .apply()
        }
        if (version < 7) {
            // Audio Engine 3.3: unified output-rate mode replaces the lone
            // 96 kHz switch; an old 96 kHz choice carries over as mode 2.
            preferences.edit()
                .putInt("dsp_output_rate", if (preferences.getBoolean("dsp_resample96k", false)) 2 else 0)
                .putFloat("dsp_master_gain_db", 0f)
                .putBoolean("dsp_lookahead", false)
                .putInt("dsp_engine_quality", 1)
                .putInt("settings_schema", 7)
                .apply()
        }
    }

    private fun loadSettings() {
        dspConfiguration = DspConfiguration(
            processed = preferences.getBoolean("dsp_processed", false),
            mode = preferences.getString("dsp_mode", "airpods") ?: "airpods",
            bass = preferences.getFloat("dsp_bass", 0f),
            clarity = preferences.getFloat("dsp_clarity", 0.35f),
            spatial = preferences.getBoolean("dsp_spatial", false),
            orbitSpeed = preferences.getFloat("dsp_orbit_speed", 1f),
            orbitDepth = preferences.getFloat("dsp_orbit_depth", 0.6f),
            orbitDirection = preferences.getInt("dsp_orbit_direction", 1),
            eqEnabled = preferences.getBoolean("dsp_eq_enabled", false),
            eqGains = (preferences.getString("dsp_eq_gains", null) ?: "")
                .split(',')
                .mapNotNull { it.trim().toFloatOrNull() }
                .let { gains -> List(10) { i -> gains.getOrElse(i) { 0f } } },
            eqPreamp = preferences.getFloat("dsp_eq_preamp", 0f),
            resample96k = preferences.getBoolean("dsp_resample96k", false),
            upmix71 = preferences.getBoolean("dsp_upmix71", false),
            bassMono = preferences.getBoolean("dsp_bass_mono", false),
            stereoWidth = preferences.getFloat("dsp_stereo_width", 1f),
            karaoke = preferences.getBoolean("dsp_karaoke", false),
            karaokeAmount = preferences.getFloat("dsp_karaoke_amount", 0.8f),
            subBass = preferences.getFloat("dsp_sub_bass", 0f),
            noiseGate = preferences.getFloat("dsp_noise_gate", 0f),
            denoise = preferences.getFloat("dsp_denoise", 0f),
            crossfeed = preferences.getFloat("dsp_crossfeed", 0f),
            nightMode = preferences.getBoolean("dsp_night_mode", false),
            bassFrequency = preferences.getFloat("dsp_bass_frequency", 105f),
            bassHarmonics = preferences.getFloat("dsp_bass_harmonics", 0f),
            balance = preferences.getFloat("dsp_balance", 0f),
            outputRate = preferences.getInt(
                "dsp_output_rate",
                if (preferences.getBoolean("dsp_resample96k", false)) 2 else 0,
            ),
            masterGainDb = preferences.getFloat("dsp_master_gain_db", 0f),
            lookaheadLimiter = preferences.getBoolean("dsp_lookahead", false),
            engineQuality = preferences.getInt("dsp_engine_quality", 1),
        )
        dspProcessor.setConfiguration(dspConfiguration)
        speed = preferences.getFloat("playback_speed", 1f).coerceIn(0.5f, 3f)
        lockPitch = preferences.getBoolean("lock_pitch", true)
        crossfadeMs = preferences.getInt("crossfade_ms", 0).coerceIn(0, 12000)
        gapless = preferences.getBoolean("gapless", true)
        replayGainEnabled = preferences.getBoolean("replay_gain", false)
        replayGainAlbum = preferences.getBoolean("replay_gain_album", false)
        savedShuffleEnabled = preferences.getBoolean("shuffle_enabled", false)
        savedRepeatMode = preferences.getInt("repeat_mode", Player.REPEAT_MODE_OFF)
            .coerceIn(Player.REPEAT_MODE_OFF, Player.REPEAT_MODE_ALL)
    }

    fun updateDsp(
        processed: Boolean,
        mode: String,
        bass: Float,
        clarity: Float,
        spatial: Boolean,
        orbitSpeed: Float,
        orbitDepth: Float,
        orbitDirection: Int,
        eqEnabled: Boolean,
        eqGains: List<Float>,
        eqPreamp: Float,
        resample96k: Boolean,
        upmix71: Boolean,
        bassMono: Boolean,
        stereoWidth: Float,
        karaoke: Boolean,
        karaokeAmount: Float,
        subBass: Float = dspConfiguration.subBass,
        noiseGate: Float = dspConfiguration.noiseGate,
        denoise: Float = dspConfiguration.denoise,
        crossfeed: Float = dspConfiguration.crossfeed,
        nightMode: Boolean = dspConfiguration.nightMode,
        bassFrequency: Float = dspConfiguration.bassFrequency,
        bassHarmonics: Float = dspConfiguration.bassHarmonics,
        balance: Float = dspConfiguration.balance,
        outputRate: Int = dspConfiguration.outputRate,
        masterGainDb: Float = dspConfiguration.masterGainDb,
        lookaheadLimiter: Boolean = dspConfiguration.lookaheadLimiter,
        engineQuality: Int = dspConfiguration.engineQuality,
    ) {
        val formatChanged = resample96k != dspConfiguration.resample96k ||
            upmix71 != dspConfiguration.upmix71 ||
            outputRate != dspConfiguration.outputRate ||
            engineQuality != dspConfiguration.engineQuality
        val next = DspConfiguration(
            processed = processed,
            mode = if (mode == "speaker") "speaker" else "airpods",
            bass = bass,
            clarity = clarity,
            spatial = spatial,
            orbitSpeed = orbitSpeed,
            orbitDepth = orbitDepth,
            orbitDirection = orbitDirection,
            eqEnabled = eqEnabled,
            eqGains = eqGains,
            eqPreamp = eqPreamp,
            // Keep the legacy flag in sync with the unified rate mode.
            resample96k = outputRate.coerceIn(0, 2) == 2 ||
                (outputRate.coerceIn(0, 2) == 0 && resample96k),
            upmix71 = upmix71,
            bassMono = bassMono,
            stereoWidth = stereoWidth,
            karaoke = karaoke,
            karaokeAmount = karaokeAmount,
            subBass = subBass,
            noiseGate = noiseGate,
            denoise = denoise,
            crossfeed = crossfeed,
            nightMode = nightMode,
            bassFrequency = bassFrequency,
            bassHarmonics = bassHarmonics,
            balance = balance,
            outputRate = outputRate.coerceIn(0, 2),
            masterGainDb = masterGainDb,
            lookaheadLimiter = lookaheadLimiter,
            engineQuality = engineQuality.coerceIn(0, 2),
        )
        dspConfiguration = next
        dspProcessor.setConfiguration(next)
        preferences.edit()
            .putBoolean("dsp_processed", next.processed)
            .putString("dsp_mode", next.mode)
            .putFloat("dsp_bass", next.bass)
            .putFloat("dsp_clarity", next.clarity)
            .putBoolean("dsp_spatial", next.spatial)
            .putFloat("dsp_orbit_speed", next.orbitSpeed)
            .putFloat("dsp_orbit_depth", next.orbitDepth)
            .putInt("dsp_orbit_direction", next.orbitDirection)
            .putBoolean("dsp_eq_enabled", next.eqEnabled)
            .putString("dsp_eq_gains", next.eqGains.joinToString(","))
            .putFloat("dsp_eq_preamp", next.eqPreamp)
            .putBoolean("dsp_resample96k", next.resample96k)
            .putBoolean("dsp_upmix71", next.upmix71)
            .putBoolean("dsp_bass_mono", next.bassMono)
            .putFloat("dsp_stereo_width", next.stereoWidth)
            .putBoolean("dsp_karaoke", next.karaoke)
            .putFloat("dsp_karaoke_amount", next.karaokeAmount)
            .putFloat("dsp_sub_bass", next.subBass)
            .putFloat("dsp_noise_gate", next.noiseGate)
            .putFloat("dsp_denoise", next.denoise)
            .putFloat("dsp_crossfeed", next.crossfeed)
            .putBoolean("dsp_night_mode", next.nightMode)
            .putFloat("dsp_bass_frequency", next.bassFrequency)
            .putFloat("dsp_bass_harmonics", next.bassHarmonics)
            .putFloat("dsp_balance", next.balance)
            .putInt("dsp_output_rate", next.outputRate)
            .putFloat("dsp_master_gain_db", next.masterGainDb)
            .putBoolean("dsp_lookahead", next.lookaheadLimiter)
            .putInt("dsp_engine_quality", next.engineQuality)
            .apply()
        // The output format is fixed when the audio pipeline is configured,
        // so restart the current item to apply resampler/upmix changes.
        if (formatChanged && ::player.isInitialized && player.mediaItemCount > 0) {
            val position = player.currentPosition
            val wasPlayWhenReady = player.playWhenReady
            player.stop()
            player.prepare()
            player.seekTo(position)
            if (wasPlayWhenReady) player.play()
        }
    }

    fun setCrossfade(milliseconds: Int) {
        crossfadeMs = milliseconds.coerceIn(0, 12000)
        preferences.edit().putInt("crossfade_ms", crossfadeMs).apply()
        mainHandler.removeCallbacks(crossfadeTick)
        if (crossfadeMs == 0) {
            dspProcessor.transitionGain = 1f
        } else {
            mainHandler.post(crossfadeTick)
        }
    }

    fun setGapless(enabled: Boolean) {
        gapless = enabled
        // Keep preference for compatibility/UI, but do not pause at end of each
        // media item for normal playback (that breaks automatic next-track playback).
        // Sleep-timer "end of track / last track" may temporarily require pausing.
        syncPauseAtEndForSleep()
        preferences.edit().putBoolean("gapless", enabled).apply()
    }

    fun setReplayGain(enabled: Boolean, album: Boolean) {
        replayGainEnabled = enabled
        replayGainAlbum = album
        preferences.edit()
            .putBoolean("replay_gain", enabled)
            .putBoolean("replay_gain_album", album)
            .apply()
        applyReplayGain(if (::player.isInitialized) player.currentMediaItem else null)
    }

    /**
     * Reads the ReplayGain tag of the current file off the main thread and
     * hands the linear gain to the DSP. A stale read never wins: the token is
     * checked before applying.
     */
    private fun applyReplayGain(item: MediaItem?) {
        val token = replayGainToken.incrementAndGet()
        if (!replayGainEnabled || item == null) {
            dspProcessor.replayGainLinear = 1f
            return
        }
        val uri = item.localConfiguration?.uri
        if (uri == null) {
            dspProcessor.replayGainLinear = 1f
            return
        }
        val album = replayGainAlbum
        Thread {
            val info = ReplayGainReader.read(this, uri, album)
            var linear = 1f
            if (info != null) {
                linear = 10.0.pow(info.gainDb / 20.0).toFloat()
                val peak = info.peak
                if (peak != null) linear = min(linear, 0.98f / peak)
                linear = linear.coerceIn(0.05f, 4f)
            }
            if (token == replayGainToken.get()) dspProcessor.replayGainLinear = linear
        }.start()
    }

    fun updatePlaybackSpeed(value: Float, pitchLocked: Boolean) {
        speed = value.coerceIn(0.5f, 3f)
        lockPitch = pitchLocked
        if (::player.isInitialized) {
            player.playbackParameters = PlaybackParameters(speed, if (lockPitch) 1f else speed)
        }
        preferences.edit().putFloat("playback_speed", speed).putBoolean("lock_pitch", lockPitch).apply()
    }

    fun setAbRepeat(a: Long, b: Long) {
        abA = a
        abB = b
        mainHandler.removeCallbacks(abTick)
        if (a >= 0 && b > a) mainHandler.post(abTick)
    }

    fun shuffleQueue(): Boolean {
        if (!::player.isInitialized || player.mediaItemCount == 0) return false
        player.shuffleModeEnabled = true
        player.seekToDefaultPosition(0)
        player.play()
        return true
    }

    fun clearQueue() {
        if (!::player.isInitialized) return
        player.clearMediaItems()
        preferences.edit().remove("queue_json").remove("queue_index").remove("queue_position").apply()
    }

    fun installCrashHandler() = installCrashHandlerStatic(filesDir)

    /** Runs [block] on the player thread and returns its result. */
    fun <T> onMain(block: () -> T): T {
        if (Looper.myLooper() == Looper.getMainLooper()) return block()
        val latch = java.util.concurrent.CountDownLatch(1)
        var result: T? = null
        var failure: Throwable? = null
        mainHandler.post {
            try {
                result = block()
            } catch (t: Throwable) {
                failure = t
            } finally {
                latch.countDown()
            }
        }
        latch.await(2, java.util.concurrent.TimeUnit.SECONDS)
        failure?.let { throw it }
        @Suppress("UNCHECKED_CAST")
        return result as T
    }

    fun remoteUrl(): String? = remoteServer?.url

    fun spectrumSnapshot(): List<Float> = dspProcessor.spectrumSnapshot().toList()

    /** Current low-end energy, used to pulse the island with the beat. */
    fun bassEnergy(): Float = dspProcessor.bassEnergy

    // Two independent consumers share one FFT: the Flutter playing screen and
    // the floating island. The FFT runs only while at least one needs it.
    @Volatile private var uiSpectrumEnabled = false
    @Volatile private var islandSpectrumEnabled = false

    private fun applySpectrumGate() =
        dspProcessor.setSpectrumEnabled(uiSpectrumEnabled || islandSpectrumEnabled)

    fun setSpectrumEnabled(enabled: Boolean) {
        uiSpectrumEnabled = enabled
        applySpectrumGate()
    }

    /** Skips silent stretches (audiobooks, live recordings) without touching DSP. */
    fun setSkipSilence(enabled: Boolean) {
        silenceProcessor.setEnabled(enabled)
        preferences.edit().putBoolean("skip_silence", enabled).apply()
    }

    fun setIslandSpectrumEnabled(enabled: Boolean) {
        islandSpectrumEnabled = enabled
        applySpectrumGate()
    }

    fun nudgeBass(delta: Float) {
        val c = dspConfiguration
        updateDsp(
            c.processed, c.mode, (c.bass + delta).coerceIn(0f, 1f), c.clarity, c.spatial,
            c.orbitSpeed, c.orbitDepth, c.orbitDirection, c.eqEnabled, c.eqGains, c.eqPreamp,
            c.resample96k, c.upmix71, c.bassMono, c.stereoWidth, c.karaoke, c.karaokeAmount,
        )
    }

    fun toggleSpatial() {
        val c = dspConfiguration
        updateDsp(
            c.processed, c.mode, c.bass, c.clarity, !c.spatial,
            c.orbitSpeed, c.orbitDepth, c.orbitDirection, c.eqEnabled, c.eqGains, c.eqPreamp,
            c.resample96k, c.upmix71, c.bassMono, c.stereoWidth, c.karaoke, c.karaokeAmount,
        )
    }

    fun toggleEqualizer() {
        val c = dspConfiguration
        updateDsp(
            c.processed, c.mode, c.bass, c.clarity, c.spatial,
            c.orbitSpeed, c.orbitDepth, c.orbitDirection, !c.eqEnabled, c.eqGains, c.eqPreamp,
            c.resample96k, c.upmix71, c.bassMono, c.stereoWidth, c.karaoke, c.karaokeAmount,
        )
    }

    fun isCurrentFavorite(): Boolean {
        if (!::player.isInitialized) return false
        val id = player.currentMediaItem?.mediaId ?: return false
        return (preferences.getStringSet("favorites", emptySet()) ?: emptySet()).contains(id)
    }

    fun toggleFavorite() {
        if (!::player.isInitialized) return
        val id = player.currentMediaItem?.mediaId ?: return
        val favorites = HashSet(preferences.getStringSet("favorites", emptySet()) ?: emptySet())
        if (!favorites.remove(id)) favorites.add(id)
        preferences.edit().putStringSet("favorites", favorites).apply()
        refreshNotification()
    }

    fun setHapticBass(enabled: Boolean) {
        hapticBass = enabled
        preferences.edit().putBoolean("haptic_bass", enabled).apply()
        mainHandler.removeCallbacks(hapticTick)
        if (enabled) {
            mainHandler.post(hapticTick)
        } else {
            try { vibrator?.cancel() } catch (_: Exception) {}
        }
    }

    fun refreshNotification() {
        mediaSession?.let { onUpdateNotification(it) }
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
     * Sets or cancels the sleep timer. Every mode at 0/false cancels.
     * [endOfTrack] stops at the end of the current track, [afterTracks] after
     * that many more tracks and [endOfAlbum] when the album changes.
     */
    fun setSleepTimer(
        minutes: Int,
        endOfTrack: Boolean,
        afterTracks: Int = 0,
        endOfAlbum: Boolean = false,
    ) {
        mainHandler.removeCallbacks(sleepTick)
        if (::player.isInitialized) player.volume = 1f
        val tracks = afterTracks.coerceIn(0, 999)
        if (minutes <= 0 && !endOfTrack && tracks == 0 && !endOfAlbum) {
            sleepDeadlineMs = 0L
            sleepEndsAtTrackEnd = false
            sleepMinutes = 0
            sleepAfterTracks = 0
            sleepAtAlbumEnd = false
            sleepAlbumKey = null
            syncPauseAtEndForSleep()
            return
        }
        sleepMinutes = minutes
        sleepEndsAtTrackEnd = endOfTrack
        sleepAfterTracks = tracks
        sleepAtAlbumEnd = endOfAlbum
        sleepAlbumKey = if (endOfAlbum && ::player.isInitialized) albumKey(player.currentMediaItem) else null
        sleepDeadlineMs = if (endOfTrack || tracks > 0 || endOfAlbum) 0L
            else SystemClock.elapsedRealtime() + minutes * 60_000L
        syncPauseAtEndForSleep()
        mainHandler.post(sleepTick)
    }

    private fun albumKey(item: MediaItem?): String {
        val album = item?.mediaMetadata?.albumTitle?.toString().orEmpty()
        return album.ifBlank { item?.mediaMetadata?.artist?.toString().orEmpty() }
    }

    private fun nextItemStartsNewAlbum(): Boolean {
        if (!::player.isInitialized) return true
        val index = player.nextMediaItemIndex
        if (index == C.INDEX_UNSET) return true
        return albumKey(player.getMediaItemAt(index)) != albumKey(player.currentMediaItem)
    }

    /**
     * Sleep-timer "end of track / last track / album boundary" means stop at
     * the end of the current media item. Normal playback must keep
     * pauseAtEndOfMediaItems=false so auto-next works (v3.3.3 fix).
     */
    private fun syncPauseAtEndForSleep() {
        if (!::player.isInitialized) return
        val shouldPause = sleepEndsAtTrackEnd ||
            sleepAfterTracks == 1 ||
            (sleepAtAlbumEnd && nextItemStartsNewAlbum())
        player.pauseAtEndOfMediaItems = shouldPause
    }

    private fun expireSleepTimer() {
        mainHandler.removeCallbacks(sleepTick)
        sleepDeadlineMs = 0L
        sleepEndsAtTrackEnd = false
        sleepMinutes = 0
        sleepAfterTracks = 0
        sleepAtAlbumEnd = false
        sleepAlbumKey = null
        if (::player.isInitialized) {
            player.pause()
            player.volume = 1f
            syncPauseAtEndForSleep()
        }
        // Restore gain so the next manual play is audible even if a crossfade
        // fade-out had driven transitionGain toward 0.
        dspProcessor.transitionGain = 1f
        suppressFadeInForMediaId = null
    }

    fun sleepRemainingMs(): Long = when {
        sleepEndsAtTrackEnd -> {
            if (!::player.isInitialized || player.duration <= 0) -1L
            else (player.duration - player.currentPosition).coerceAtLeast(0L)
        }
        sleepAfterTracks == 1 || (sleepAtAlbumEnd && nextItemStartsNewAlbum()) -> {
            if (!::player.isInitialized || player.duration <= 0) -1L
            else (player.duration - player.currentPosition).coerceAtLeast(0L)
        }
        sleepAfterTracks > 0 || sleepAtAlbumEnd -> -1L
        sleepDeadlineMs > 0L -> (sleepDeadlineMs - SystemClock.elapsedRealtime()).coerceAtLeast(0L)
        else -> -1L
    }

    /** Play/pause used by the Flutter toggle: resuming restores full volume. */
    fun togglePlay() {
        if (!::player.isInitialized) return
        when {
            player.isPlaying -> player.pause()
            player.playbackState == Player.STATE_ENDED -> {
                // Finished queue: rewind and restart instead of a dead play().
                player.seekToDefaultPosition()
                player.prepare()
                player.play()
            }
            player.playbackState == Player.STATE_IDLE -> {
                // Stopped or failed earlier: prepare before playing.
                player.prepare()
                player.play()
            }
            else -> {
                if (player.volume < 1f) player.volume = 1f
                player.play()
            }
        }
    }

    fun dspState(): Map<String, Any> = mapOf(
        "processed" to dspConfiguration.processed,
        "mode" to dspConfiguration.mode,
        "bass" to dspConfiguration.bass.toDouble(),
        "clarity" to dspConfiguration.clarity.toDouble(),
        "spatial" to dspConfiguration.spatial,
        "orbitSpeed" to dspConfiguration.orbitSpeed.toDouble(),
        "orbitDepth" to dspConfiguration.orbitDepth.toDouble(),
        "orbitDirection" to dspConfiguration.orbitDirection,
        "eqEnabled" to dspConfiguration.eqEnabled,
        "eqGains" to dspConfiguration.eqGains,
        "eqPreamp" to dspConfiguration.eqPreamp.toDouble(),
        "resample96k" to dspConfiguration.resample96k,
        "upmix71" to dspConfiguration.upmix71,
        "bassMono" to dspConfiguration.bassMono,
        "stereoWidth" to dspConfiguration.stereoWidth.toDouble(),
        "karaoke" to dspConfiguration.karaoke,
        "karaokeAmount" to dspConfiguration.karaokeAmount.toDouble(),
        "subBass" to dspConfiguration.subBass.toDouble(),
        "noiseGate" to dspConfiguration.noiseGate.toDouble(),
        "denoise" to dspConfiguration.denoise.toDouble(),
        "crossfeed" to dspConfiguration.crossfeed.toDouble(),
        "nightMode" to dspConfiguration.nightMode,
        "bassFrequency" to dspConfiguration.bassFrequency.toDouble(),
        "bassHarmonics" to dspConfiguration.bassHarmonics.toDouble(),
        "balance" to dspConfiguration.balance.toDouble(),
        "outputRate" to dspConfiguration.outputRate,
        "masterGainDb" to dspConfiguration.masterGainDb.toDouble(),
        "lookaheadLimiter" to dspConfiguration.lookaheadLimiter,
        "engineQuality" to dspConfiguration.engineQuality,
        "engineInputRate" to (dspProcessor.engineInfo()["inputRate"] ?: 0),
        "engineOutputRate" to (dspProcessor.engineInfo()["outputRate"] ?: 0),
        "engineChannels" to (dspProcessor.engineInfo()["channels"] ?: 0),
        "engineEncoding" to (dspProcessor.engineInfo()["encoding"] ?: ""),
        "engineResampling" to (dspProcessor.engineInfo()["resampling"] ?: false),
        "engineTaps" to (dspProcessor.engineInfo()["taps"] ?: 0),
        "skipSilence" to preferences.getBoolean("skip_silence", false),
        "crossfadeMs" to crossfadeMs,
        "gapless" to gapless,
        "replayGain" to replayGainEnabled,
        "replayGainAlbum" to replayGainAlbum,
        "speed" to speed.toDouble(),
        "lockPitch" to lockPitch,
    )

    private fun mediaItemFromRow(row: Map<String, Any?>): MediaItem {
        val metadata = MediaMetadata.Builder()
            .setTitle(row["title"] as? String ?: "Unknown track")
            .setArtist(row["artist"] as? String ?: "Unknown artist")
            .setAlbumTitle(row["album"] as? String ?: "")
            .build()
        val albumId = (row["albumId"] as? Number)?.toLong() ?: -1L
        val withArt = if (albumId > 0) {
            metadata.buildUpon()
                .setArtworkUri(android.net.Uri.parse("content://media/external/audio/albumart/$albumId"))
                .build()
        } else {
            metadata
        }
        return MediaItem.Builder()
            .setMediaId(row["id"] as? String ?: row["uri"] as? String ?: "")
            .setUri(row["uri"] as? String ?: "")
            .setMediaMetadata(withArt)
            .apply {
                // CUE virtual tracks: play only this slice of the album file.
                val clipStart = (row["cueStartMs"] as? Number)?.toLong() ?: -1L
                val clipEnd = (row["cueEndMs"] as? Number)?.toLong() ?: -1L
                if (clipStart > 0 || clipEnd > 0) {
                    val clipping = MediaItem.ClippingConfiguration.Builder()
                    if (clipStart > 0) clipping.setStartPositionMs(clipStart)
                    if (clipEnd > clipStart && clipEnd > 0) clipping.setEndPositionMs(clipEnd)
                    setClippingConfiguration(clipping.build())
                }
            }
            .build()
    }

    fun playQueue(rows: List<Map<String, Any?>>, startIndex: Int) {
        if (!::player.isInitialized) return
        val items = rows.map { mediaItemFromRow(it) }
        if (items.isEmpty()) return
        // A fresh queue starts at full volume; an active timer keeps running.
        if (player.volume < 1f) player.volume = 1f
        // Recover from a dead or failed state instead of silently doing nothing
        // (this is what made "tap any song" stop working after the process died).
        if (player.playerError != null || player.playbackState == Player.STATE_IDLE) {
            player.stop()
        }
        player.setMediaItems(items, startIndex.coerceIn(0, items.lastIndex), 0L)
        player.prepare()
        player.play()
        saveQueue()
    }

    /** Plays an internet radio / HTTP audio stream. */
    fun playStream(url: String, title: String) {
        if (!::player.isInitialized) return
        val item = MediaItem.Builder()
            .setMediaId(url)
            .setUri(url)
            .setMediaMetadata(
                MediaMetadata.Builder()
                    .setTitle(title.ifBlank { url })
                    .setArtist("Internet radio")
                    .build(),
            )
            .build()
        if (player.volume < 1f) player.volume = 1f
        player.setMediaItem(item)
        player.prepare()
        player.play()
    }

    /** Plays a single audio file opened from another app (e.g. a 320 kbps MP3). */
    fun playSingle(uri: Uri) {
        val name = uri.lastPathSegment?.substringAfterLast('/')?.substringBeforeLast('.') ?: "Audio"
        val item = MediaItem.Builder()
            .setMediaId(uri.toString())
            .setUri(uri)
            .setMediaMetadata(MediaMetadata.Builder().setTitle(name).build())
            .build()
        if (player.volume < 1f) player.volume = 1f
        player.setMediaItem(item)
        player.prepare()
        player.play()
        saveQueue()
    }

    fun queueSnapshot(): List<Map<String, Any?>> {
        if (!::player.isInitialized) return emptyList()
        val current = player.currentMediaItemIndex
        return (0 until player.mediaItemCount).map { i ->
            val item = player.getMediaItemAt(i)
            val clip = item.clippingConfiguration
            mapOf(
                "index" to i,
                "id" to item.mediaId,
                "title" to (item.mediaMetadata.title?.toString() ?: ""),
                "artist" to (item.mediaMetadata.artist?.toString() ?: ""),
                "uri" to (item.localConfiguration?.uri?.toString() ?: ""),
                "album" to (item.mediaMetadata.albumTitle?.toString() ?: ""),
                "cueStartMs" to clip.startPositionMs,
                "cueEndMs" to clip.endPositionMs,
                "isCurrent" to (i == current),
            )
        }
    }

    fun moveQueueItem(from: Int, to: Int) {
        if (!::player.isInitialized) return
        if (from !in 0 until player.mediaItemCount || to !in 0 until player.mediaItemCount) return
        player.moveMediaItem(from, to)
        saveQueue()
    }

    fun removeQueueItem(index: Int) {
        if (!::player.isInitialized) return
        if (index !in 0 until player.mediaItemCount) return
        player.removeMediaItem(index)
        saveQueue()
    }

    fun jumpToQueueItem(index: Int) {
        if (!::player.isInitialized) return
        if (index !in 0 until player.mediaItemCount) return
        player.seekToDefaultPosition(index)
        player.play()
    }

    fun enqueueNext(row: Map<String, Any?>) {
        if (!::player.isInitialized) return
        val item = mediaItemFromRow(row)
        if (player.mediaItemCount == 0) {
            // Nothing is loaded: start it immediately.
            player.setMediaItem(item)
            player.prepare()
            player.play()
            saveQueue()
            return
        }
        // With shuffle enabled the playback order ignores the list index,
        // so "play next" would not be next at all. Turning shuffle off makes
        // the request truthful.
        if (player.shuffleModeEnabled) player.shuffleModeEnabled = false
        val index = (player.currentMediaItemIndex + 1).coerceIn(0, player.mediaItemCount)
        player.addMediaItem(index, item)
        saveQueue()
    }

    private var lastHistoryId: String? = null

    private fun recordHistory(item: MediaItem?) {
        item ?: return
        val id = item.mediaId
        if (id.isEmpty() || id == lastHistoryId) return
        lastHistoryId = id
        try {
            val recent = JSONArray(preferences.getString("recent_json", "[]"))
            val next = JSONArray()
            next.put(
                JSONObject()
                    .put("id", id)
                    .put("title", item.mediaMetadata.title?.toString() ?: "")
                    .put("artist", item.mediaMetadata.artist?.toString() ?: "")
                    .put("at", System.currentTimeMillis()),
            )
            for (i in 0 until recent.length()) {
                val row = recent.getJSONObject(i)
                if (row.optString("id") != id && next.length() < 50) next.put(row)
            }
            val counts = JSONObject(preferences.getString("play_counts", "{}"))
            counts.put(id, counts.optInt(id) + 1)
            val day = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US)
                .format(java.util.Date())
            val daily = JSONObject(preferences.getString("daily_json", "{}"))
            daily.put(day, daily.optInt(day) + 1)
            val listened = preferences.getLong("listened_ms", 0L) +
                (if (player.duration > 0) player.duration else 0L)
            preferences.edit()
                .putString("recent_json", next.toString())
                .putString("play_counts", counts.toString())
                .putString("daily_json", daily.toString())
                .putLong("listened_ms", listened)
                .apply()
        } catch (_: Exception) {
        }
    }

    fun historyState(): Map<String, Any> = mapOf(
        "recent" to (preferences.getString("recent_json", "[]") ?: "[]"),
        "counts" to (preferences.getString("play_counts", "{}") ?: "{}"),
        "daily" to (preferences.getString("daily_json", "{}") ?: "{}"),
        "listenedMs" to preferences.getLong("listened_ms", 0L),
    )

    fun clearHistory() {
        lastHistoryId = null
        preferences.edit()
            .remove("recent_json")
            .remove("play_counts")
            .remove("daily_json")
            .remove("listened_ms")
            .apply()
    }

    private fun nextQueueItem(): MediaItem? {
        val index = player.nextMediaItemIndex
        return if (index != C.INDEX_UNSET && index in 0 until player.mediaItemCount) {
            player.getMediaItemAt(index)
        } else {
            null
        }
    }

    fun playerState(): Map<String, Any?> {
        val item = player.currentMediaItem
        return mapOf(
            "isPlaying" to player.isPlaying,
            "playWhenReady" to player.playWhenReady,
            "playbackState" to player.playbackState,
            "playbackSuppressionReason" to player.playbackSuppressionReason,
            "shuffleEnabled" to player.shuffleModeEnabled,
            "repeatMode" to player.repeatMode,
            "trackId" to (item?.mediaId ?: ""),
            "title" to (item?.mediaMetadata?.title?.toString() ?: ""),
            "artist" to (item?.mediaMetadata?.artist?.toString() ?: ""),
            "positionMs" to player.currentPosition.coerceAtLeast(0L),
            "durationMs" to (if (player.duration < 0) 0L else player.duration),
            "isReady" to (player.playbackState == Player.STATE_READY),
            "hasQueue" to (player.mediaItemCount > 0),
            "nextTitle" to (nextQueueItem()?.mediaMetadata?.title?.toString() ?: ""),
            "abA" to abA,
            "abB" to abB,
            "nextArtist" to (nextQueueItem()?.mediaMetadata?.artist?.toString() ?: ""),
            "error" to lastError,
            "remoteUrl" to remoteUrl(),
            "sleepActive" to (sleepEndsAtTrackEnd || sleepDeadlineMs > 0L ||
                sleepAfterTracks > 0 || sleepAtAlbumEnd),
            "sleepMinutes" to sleepMinutes,
            "sleepEndsAtTrackEnd" to sleepEndsAtTrackEnd,
            "sleepAfterTracks" to sleepAfterTracks,
            "sleepEndsAtAlbum" to sleepAtAlbumEnd,
            "sleepRemainingMs" to sleepRemainingMs(),
            "powerSaveMode" to (getSystemService(android.os.PowerManager::class.java)?.isPowerSaveMode ?: false),
            "batteryPct" to batteryPct(),
            "bassEnergy" to dspProcessor.bassEnergy.coerceIn(0f, 1f),
            "islandStudioRequest" to consumeIslandStudioRequest(),
        )
    }

    /** One-shot flag set by the island's long press; the UI opens the studio and clears it. */
    private fun consumeIslandStudioRequest(): Boolean {
        if (!preferences.getBoolean("island_studio_request", false)) return false
        preferences.edit().putBoolean("island_studio_request", false).apply()
        return true
    }

    /** Battery percentage, or 100 when the device does not report it. */
    private fun batteryPct(): Int {
        val manager = getSystemService(android.os.BatteryManager::class.java) ?: return 100
        val level = manager.getIntProperty(android.os.BatteryManager.BATTERY_PROPERTY_CAPACITY)
        return if (level < 0) 100 else level.coerceIn(0, 100)
    }

    private fun saveQueue() {
        if (!::player.isInitialized || player.mediaItemCount == 0) return
        try {
            val arr = JSONArray()
            for (i in 0 until player.mediaItemCount) {
                val item = player.getMediaItemAt(i)
                val clip = item.clippingConfiguration
                val row = JSONObject()
                    .put("id", item.mediaId)
                    .put("uri", item.localConfiguration?.uri?.toString() ?: "")
                    .put("title", item.mediaMetadata.title?.toString() ?: "")
                    .put("artist", item.mediaMetadata.artist?.toString() ?: "")
                    .put("album", item.mediaMetadata.albumTitle?.toString() ?: "")
                val art = item.mediaMetadata.artworkUri?.toString() ?: ""
                val albumId = Regex("/albumart/(\\d+)").find(art)?.groupValues?.get(1)?.toLongOrNull() ?: -1L
                if (albumId > 0) row.put("albumId", albumId)
                if (clip.startPositionMs > 0 || clip.endPositionMs > 0) {
                    row.put("cueStartMs", clip.startPositionMs).put("cueEndMs", clip.endPositionMs)
                }
                arr.put(row)
            }
            preferences.edit()
                .putString("queue_json", arr.toString())
                .putInt("queue_index", player.currentMediaItemIndex)
                .putLong("queue_position", player.currentPosition.coerceAtLeast(0L))
                .putBoolean("queue_playing", player.playWhenReady)
                .apply()
        } catch (_: Exception) {
        }
    }

    private fun savePosition() {
        if (!::player.isInitialized || player.mediaItemCount == 0) return
        preferences.edit()
            .putInt("queue_index", player.currentMediaItemIndex)
            .putLong("queue_position", player.currentPosition.coerceAtLeast(0L))
            .putBoolean("queue_playing", player.playWhenReady)
            .apply()
    }

    private fun restoreQueue() {
        val json = preferences.getString("queue_json", null) ?: return
        try {
            val arr = JSONArray(json)
            val items = (0 until arr.length()).mapNotNull { i ->
                val row = arr.getJSONObject(i)
                val uri = row.optString("uri")
                if (uri.isEmpty()) return@mapNotNull null
                val albumId = row.optLong("albumId", -1L)
                val metadata = MediaMetadata.Builder()
                    .setTitle(row.optString("title"))
                    .setArtist(row.optString("artist"))
                    .setAlbumTitle(row.optString("album"))
                    .apply {
                        if (albumId > 0) {
                            setArtworkUri(Uri.parse("content://media/external/audio/albumart/$albumId"))
                        }
                    }
                    .build()
                val builder = MediaItem.Builder()
                    .setMediaId(row.optString("id"))
                    .setUri(uri)
                    .setMediaMetadata(metadata)
                val clipStart = if (row.has("cueStartMs")) row.optLong("cueStartMs") else -1L
                val clipEnd = if (row.has("cueEndMs")) row.optLong("cueEndMs") else -1L
                if (clipStart > 0 || clipEnd > 0) {
                    val clipping = MediaItem.ClippingConfiguration.Builder()
                    if (clipStart > 0) clipping.setStartPositionMs(clipStart)
                    if (clipEnd > clipStart && clipEnd > 0) clipping.setEndPositionMs(clipEnd)
                    builder.setClippingConfiguration(clipping.build())
                }
                builder.build()
            }
            if (items.isEmpty()) return
            val index = preferences.getInt("queue_index", 0).coerceIn(0, items.lastIndex)
            val position = preferences.getLong("queue_position", 0L)
            player.setMediaItems(items, index, position)
            player.prepare()
        } catch (_: Exception) {
        }
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        saveQueue()
        // Deliberately do NOT call super.onTaskRemoved: MediaSessionService
        // stops itself when the player is paused, which made the app die in
        // the background and required a restart before tracks could play
        // again. Keeping the session alive makes reopening instant and keeps
        // the notification controls working.
    }

    override fun onDestroy() {
        try { unregisterReceiver(deviceReceiver) } catch (_: Exception) {}
        mainHandler.removeCallbacks(hapticTick)
        try { vibrator?.cancel() } catch (_: Exception) {}
        remoteServer?.stop()
        mainHandler.removeCallbacks(abTick)
        mainHandler.removeCallbacks(sleepTick)
        mainHandler.removeCallbacks(saveTick)
        mainHandler.removeCallbacks(crossfadeTick)
        saveQueue()
        instance = null
        mediaSession?.run { player.release(); release() }
        mediaSession = null
        super.onDestroy()
    }
}


/** Appends uncaught exceptions to crash.log so failures can be diagnosed. */
class CrashLogHandler(
    private val directory: java.io.File,
    private val previous: Thread.UncaughtExceptionHandler?,
) : Thread.UncaughtExceptionHandler {
    override fun uncaughtException(thread: Thread, error: Throwable) {
        try {
            val stamp = java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ss", java.util.Locale.US)
                .format(java.util.Date())
            java.io.File(directory, "crash.log").appendText(
                "\n=== $stamp ${thread.name}\n" + android.util.Log.getStackTraceString(error) + "\n",
            )
        } catch (_: Exception) {
        }
        previous?.uncaughtException(thread, error)
    }
}
