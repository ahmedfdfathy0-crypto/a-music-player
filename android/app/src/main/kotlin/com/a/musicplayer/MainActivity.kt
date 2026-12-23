package com.a.musicplayer

import android.Manifest
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        const val EXTRA_INSTALL_UPDATE = "install_update"
    }

    private val playerChannelName = "com.a.musicplayer/player"
    private val dspChannelName = "com.a.musicplayer/dsp"
    private val settingsChannelName = "com.a.musicplayer/settings"
    private val requestCode = 4107
    private var pendingTrackResult: MethodChannel.Result? = null
    private var pendingExport: String? = null
    private var pendingRestore: MethodChannel.Result? = null
    private var pendingPlaylistImport: MethodChannel.Result? = null
    private var pendingCueImport: MethodChannel.Result? = null
    private val backupRequestCode = 4201
    private val restoreRequestCode = 4202
    private val playlistRequestCode = 4203
    private val cueRequestCode = 4206
    private val tagRequestCode = 4204
    private val coverRequestCode = 4205
    private val writePermissionRequestCode = 4206
    private val deleteRequestCode = 4207
    private val deletePermissionRequestCode = 4208
    private var pendingTagResult: MethodChannel.Result? = null
    private var pendingTagUri: Uri? = null
    private var pendingTagValues: android.content.ContentValues? = null
    private var pendingCoverResult: MethodChannel.Result? = null
    private var pendingDeleteResult: MethodChannel.Result? = null
    private var pendingDeleteUri: Uri? = null
    private var pendingForceRescan = false
    private var memoryTracks: List<Map<String, Any?>>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        PlaybackService.installCrashHandlerStatic(filesDir)
        startService(Intent(this, PlaybackService::class.java))
        handleInstallIntent(intent)
    }

    /** Notification "install" action brings the activity here, then opens the installer. */
    private fun handleInstallIntent(intent: Intent?) {
        if (intent?.getBooleanExtra(EXTRA_INSTALL_UPDATE, false) != true) return
        intent.removeExtra(EXTRA_INSTALL_UPDATE)
        window.decorView.post { UpdateManager.install(this) }
    }

    override fun onStart() {
        super.onStart()
        MusicIslandService.setAppVisible(true)
    }

    override fun onStop() {
        MusicIslandService.setAppVisible(false)
        // Make the background-only island appear immediately when leaving.
        MusicIslandService.refresh(this)
        super.onStop()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        forwardIntent(intent)
        handleInstallIntent(intent)
    }

    /** Audio files opened from other apps and home-screen shortcuts reach the service. */
    private fun forwardIntent(intent: Intent?) {
        intent ?: return
        when (intent.action) {
            Intent.ACTION_VIEW -> intent.data?.let {
                startService(
                    Intent(this, PlaybackService::class.java)
                        .setAction(PlaybackService.ACTION_OPEN_AUDIO)
                        .setData(it),
                )
            }
            "com.a.musicplayer.RESUME" -> startService(
                Intent(this, PlaybackService::class.java).setAction(PlaybackService.ACTION_PLAY),
            )
            "com.a.musicplayer.PAUSE" -> startService(
                Intent(this, PlaybackService::class.java).setAction(PlaybackService.ACTION_PAUSE),
            )
            "com.a.musicplayer.TOGGLE" -> startService(
                Intent(this, PlaybackService::class.java).setAction(PlaybackService.ACTION_TOGGLE_PLAY),
            )
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        forwardIntent(intent)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, playerChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "getTracks" -> withAudioPermission(result, call.argument<Boolean>("forceRescan") ?: false)
                "getState" -> result.success(PlaybackService.instance?.playerState() ?: emptyMap<String, Any?>())
                "playQueue" -> {
                    val rows = call.argument<List<Map<String, Any?>>>("tracks") ?: emptyList()
                    val index = call.argument<Int>("index") ?: 0
                    val service = PlaybackService.instance
                    if (service == null) result.error("PLAYER_NOT_READY", "Playback service is starting; try again.", null)
                    else { service.playQueue(rows, index); result.success(null) }
                }
                "togglePlay" -> {
                    PlaybackService.instance?.togglePlay()
                    result.success(null)
                }
                "setSleepTimer" -> {
                    val service = PlaybackService.instance
                    if (service == null) result.error("PLAYER_NOT_READY", "Audio service is starting.", null)
                    else {
                        val minutes = (call.argument<Number>("minutes") ?: 0).toInt()
                        val endOfTrack = call.argument<Boolean>("endOfTrack") ?: false
                        val afterTracks = (call.argument<Number>("afterTracks") ?: 0).toInt()
                        val endOfAlbum = call.argument<Boolean>("endOfAlbum") ?: false
                        service.setSleepTimer(minutes, endOfTrack, afterTracks, endOfAlbum)
                        result.success(service.playerState())
                    }
                }
                "toggleShuffle" -> {
                    val service = PlaybackService.instance
                    if (service == null) result.error("PLAYER_NOT_READY", "Audio service is starting.", null)
                    else result.success(service.toggleShuffle())
                }
                "cycleRepeat" -> {
                    val service = PlaybackService.instance
                    if (service == null) result.error("PLAYER_NOT_READY", "Audio service is starting.", null)
                    else result.success(service.cycleRepeatMode())
                }
                "seekTo" -> {
                    PlaybackService.instance?.player?.seekTo((call.arguments as? Number)?.toLong() ?: 0L)
                    result.success(null)
                }
                "next" -> { PlaybackService.instance?.player?.seekToNextMediaItem(); result.success(null) }
                "previous" -> { PlaybackService.instance?.player?.seekToPreviousMediaItem(); result.success(null) }
                "getAlbumArt" -> {
                    val albumId = (call.argument<Number>("albumId") ?: -1).toLong()
                    Thread {
                        val bytes = readAlbumArt(albumId)
                        runOnUiThread { result.success(bytes) }
                    }.start()
                }
                "getAlbumMood" -> {
                    val albumId = (call.argument<Number>("albumId") ?: -1).toLong()
                    Thread {
                        val color = readAlbumMood(albumId)
                        runOnUiThread { result.success(color) }
                    }.start()
                }
                "getAudioOutput" -> result.success(audioOutput())
                "shareImage" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val bytes = args["bytes"] as? ByteArray
                    val text = args["text"] as? String ?: ""
                    if (bytes == null) {
                        result.error("BAD_ARGUMENT", "Missing image.", null)
                    } else {
                        try {
                            val dir = File(cacheDir, "shared").apply { mkdirs() }
                            val file = File(dir, "now_playing.png")
                            file.writeBytes(bytes)
                            val uri = androidx.core.content.FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file,
                            )
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = "image/png"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                if (text.isNotBlank()) putExtra(Intent.EXTRA_TEXT, text)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(send, "Share"))
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message, null)
                        }
                    }
                }
                "trimAudio" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val uri = Uri.parse(args["uri"] as? String ?: "")
                    val start = (args["startMs"] as? Number)?.toLong() ?: 0L
                    val end = (args["endMs"] as? Number)?.toLong() ?: 0L
                    val format = args["format"] as? String ?: "wav"
                    if (uri.toString().isBlank() || end <= start) {
                        result.error("BAD_ARGUMENT", "Invalid range.", null)
                    } else {
                        Thread {
                            var path: String? = null
                            var message: String? = null
                            try {
                                path = TrimExporter.export(this, uri, start, end, format)
                            } catch (e: Exception) {
                                message = e.message ?: "Export failed."
                            }
                            runOnUiThread {
                                if (path != null) result.success(path)
                                else result.error("TRIM_FAILED", message, null)
                            }
                        }.start()
                    }
                }
                "shareFile" -> {
                    val path = call.arguments as? String
                    val file = if (path == null) null else File(path)
                    if (file == null || !file.exists()) {
                        result.error("NO_FILE", "File not found.", null)
                    } else {
                        try {
                            val uri = androidx.core.content.FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file,
                            )
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = if (file.extension == "wav") "audio/wav" else "audio/mp4"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(send, "Share"))
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message, null)
                        }
                    }
                }
                "showCastDialog" -> {
                    showCastDialog()
                    result.success(null)
                }
                "deleteTrack" -> deleteTrack(call.arguments as? String ?: "", result)
                "getSpectrum" -> result.success(PlaybackService.instance?.spectrumSnapshot() ?: emptyList<Float>())
                "setSpectrumEnabled" -> {
                    PlaybackService.instance?.setSpectrumEnabled(call.arguments == true)
                    result.success(null)
                }
                "getQueue" -> result.success(PlaybackService.instance?.queueSnapshot() ?: emptyList<Map<String, Any?>>())
                "jumpTo" -> {
                    PlaybackService.instance?.jumpToQueueItem((call.arguments as? Number)?.toInt() ?: -1)
                    result.success(null)
                }
                "removeFromQueue" -> {
                    PlaybackService.instance?.removeQueueItem((call.arguments as? Number)?.toInt() ?: -1)
                    result.success(null)
                }
                "moveInQueue" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    PlaybackService.instance?.moveQueueItem(
                        (args["from"] as? Number)?.toInt() ?: -1,
                        (args["to"] as? Number)?.toInt() ?: -1,
                    )
                    result.success(null)
                }
                "downloadAudio" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val url = args["url"] as? String
                    val title = args["title"] as? String ?: ""
                    if (url.isNullOrBlank()) {
                        result.error("BAD_ARGUMENT", "Missing URL.", null)
                    } else {
                        AudioDownloader.start(this, url, title)
                        result.success(AudioDownloader.state())
                    }
                }
                "getDownloadState" -> result.success(AudioDownloader.state())
                "cancelAudioDownload" -> {
                    AudioDownloader.cancel()
                    result.success(AudioDownloader.state())
                }
                "searchOnline" -> {
                    val args = call.arguments as? Map<*, *>
                    val source = args?.get("source") as? String ?: "itunes"
                    val query = (args?.get("query") as? String)
                        ?: (call.arguments as? String)
                        ?: ""
                    val entity = args?.get("entity") as? String ?: "song"
                    val limit = (args?.get("limit") as? Number)?.toInt() ?: 25
                    val offset = (args?.get("offset") as? Number)?.toInt() ?: 0
                    val artistOnly = args?.get("artistOnly") as? Boolean ?: false
                    val page = (args?.get("page") as? Number)?.toInt() ?: 1
                    val server = args?.get("server") as? String ?: ""
                    val surahList = args?.get("surahList") as? String ?: ""
                    val identifier = args?.get("identifier") as? String ?: ""
                    Thread {
                        val rows = when (source) {
                            "quran_reciters" -> quranReciters(query)
                            "quran_surahs" -> quranSurahs(server, surahList)
                            "archive" -> archiveSearch(query, page)
                            "archive_files" -> archiveFiles(identifier)
                            else -> searchOnlineMusic(query, entity, limit, offset, artistOnly)
                        }
                        runOnUiThread { result.success(rows) }
                    }.start()
                }
                "playStream" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val url = args["url"] as? String
                    val title = args["title"] as? String ?: "Radio"
                    if (url.isNullOrBlank()) result.error("BAD_ARGUMENT", "Missing stream URL.", null)
                    else {
                        PlaybackService.instance?.playStream(url, title)
                        result.success(null)
                    }
                }
                "playNext" -> {
                    val row = call.argument<Map<String, Any?>>("track")
                    if (row == null) result.error("BAD_ARGUMENT", "Missing track.", null)
                    else {
                        PlaybackService.instance?.enqueueNext(row)
                        result.success(null)
                    }
                }
                "setAbRepeat" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    PlaybackService.instance?.setAbRepeat(
                        (args["a"] as? Number)?.toLong() ?: -1L,
                        (args["b"] as? Number)?.toLong() ?: -1L,
                    )
                    result.success(null)
                }
                "shuffleQueue" -> {
                    val ok = PlaybackService.instance?.shuffleQueue() ?: false
                    result.success(ok)
                }
                "clearQueue" -> {
                    PlaybackService.instance?.clearQueue()
                    result.success(null)
                }
                "getCrashLog" -> result.success(
                    try { File(filesDir, "crash.log").takeIf { it.exists() }?.readText() } catch (e: Exception) { null },
                )
                "clearCrashLog" -> {
                    File(filesDir, "crash.log").delete()
                    result.success(null)
                }
                "getHistory" -> result.success(PlaybackService.instance?.historyState() ?: emptyMap<String, Any>())
                "getGenres" -> Thread {
                    val rows = scanGenres()
                    runOnUiThread { result.success(rows) }
                }.start()
                "clearHistory" -> {
                    PlaybackService.instance?.clearHistory()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, dspChannelName).setMethodCallHandler { call, result ->
            val service = PlaybackService.instance
            when (call.method) {
                "getDspState" -> result.success(service?.dspState() ?: defaultDspState())
                "setDsp" -> {
                    if (service == null) {
                        result.error("PLAYER_NOT_READY", "Audio service is starting.", null)
                    } else {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                        val current = service.dspState()
                        service.updateDsp(
                            processed = args["processed"] as? Boolean ?: current["processed"] as Boolean,
                            mode = args["mode"] as? String ?: current["mode"] as String,
                            bass = (args["bass"] as? Number)?.toFloat() ?: (current["bass"] as Double).toFloat(),
                            clarity = (args["clarity"] as? Number)?.toFloat() ?: (current["clarity"] as Double).toFloat(),
                            spatial = args["spatial"] as? Boolean ?: current["spatial"] as Boolean,
                            orbitSpeed = (args["orbitSpeed"] as? Number)?.toFloat() ?: (current["orbitSpeed"] as Double).toFloat(),
                            orbitDepth = (args["orbitDepth"] as? Number)?.toFloat() ?: (current["orbitDepth"] as Double).toFloat(),
                            orbitDirection = (args["orbitDirection"] as? Number)?.toInt() ?: current["orbitDirection"] as Int,
                            eqEnabled = args["eqEnabled"] as? Boolean ?: current["eqEnabled"] as Boolean,
                            eqGains = (args["eqGains"] as? List<*>)?.map { (it as? Number)?.toFloat() ?: 0f }
                                ?: current["eqGains"] as List<Float>,
                            eqPreamp = (args["eqPreamp"] as? Number)?.toFloat() ?: (current["eqPreamp"] as Double).toFloat(),
                            resample96k = args["resample96k"] as? Boolean ?: current["resample96k"] as Boolean,
                            upmix71 = args["upmix71"] as? Boolean ?: current["upmix71"] as Boolean,
                            bassMono = args["bassMono"] as? Boolean ?: current["bassMono"] as Boolean,
                            stereoWidth = (args["stereoWidth"] as? Number)?.toFloat() ?: (current["stereoWidth"] as Double).toFloat(),
                            karaoke = args["karaoke"] as? Boolean ?: current["karaoke"] as Boolean,
                            karaokeAmount = (args["karaokeAmount"] as? Number)?.toFloat() ?: (current["karaokeAmount"] as Double).toFloat(),
                            subBass = (args["subBass"] as? Number)?.toFloat() ?: (current["subBass"] as Double).toFloat(),
                            noiseGate = (args["noiseGate"] as? Number)?.toFloat() ?: (current["noiseGate"] as Double).toFloat(),
                            denoise = (args["denoise"] as? Number)?.toFloat() ?: (current["denoise"] as Double).toFloat(),
                            crossfeed = (args["crossfeed"] as? Number)?.toFloat() ?: (current["crossfeed"] as Double).toFloat(),
                            nightMode = args["nightMode"] as? Boolean ?: current["nightMode"] as Boolean,
                            bassFrequency = (args["bassFrequency"] as? Number)?.toFloat() ?: (current["bassFrequency"] as Double).toFloat(),
                            bassHarmonics = (args["bassHarmonics"] as? Number)?.toFloat() ?: (current["bassHarmonics"] as Double).toFloat(),
                            balance = (args["balance"] as? Number)?.toFloat() ?: (current["balance"] as Double).toFloat(),
                        )
                        result.success(service.dspState())
                    }
                }
                "setSkipSilence" -> {
                    service?.setSkipSilence(call.arguments == true)
                    result.success(null)
                }
                "setPlayback" -> {                    if (service == null) {
                        result.error("PLAYER_NOT_READY", "Audio service is starting.", null)
                    } else {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                        val current = service.dspState()
                        val speed = (args["speed"] as? Number)?.toFloat() ?: (current["speed"] as Double).toFloat()
                        val lockPitch = args["lockPitch"] as? Boolean ?: current["lockPitch"] as Boolean
                        service.updatePlaybackSpeed(speed, lockPitch)
                        (args["crossfadeMs"] as? Number)?.let { service.setCrossfade(it.toInt()) }
                        (args["gapless"] as? Boolean)?.let { service.setGapless(it) }
                        val replayGain = args["replayGain"] as? Boolean
                        val replayGainAlbum = args["replayGainAlbum"] as? Boolean
                        if (replayGain != null || replayGainAlbum != null) {
                            service.setReplayGain(
                                replayGain ?: current["replayGain"] as Boolean,
                                replayGainAlbum ?: current["replayGainAlbum"] as Boolean,
                            )
                        }
                        result.success(service.dspState())
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, settingsChannelName).setMethodCallHandler { call, result ->
            val prefs = getSharedPreferences("a_settings", MODE_PRIVATE)
            when (call.method) {
                "getSettings" -> result.success(settingsSnapshot(prefs))
                "isWelcomeSeen" -> result.success(prefs.getBoolean("welcome_seen", false))
                "setWelcomeSeen" -> {
                    prefs.edit().putBoolean("welcome_seen", true).apply()
                    result.success(null)
                }
                "getIslandSettings" -> result.success(MusicIslandService.snapshot(prefs))
                "setIslandSettings" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val snapshot = MusicIslandService.save(prefs, args)
                    MusicIslandService.refresh(this)
                    result.success(snapshot)
                }
                "canDrawOverlays" -> result.success(android.provider.Settings.canDrawOverlays(this))
                "checkForUpdates" -> Thread {
                    val info = UpdateManager.checkForUpdate(this)
                    runOnUiThread { result.success(info) }
                }.start()
                "downloadUpdate" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val url = args["url"] as? String
                    val version = args["version"] as? String ?: ""
                    if (url.isNullOrBlank()) {
                        result.error("BAD_ARGUMENT", "Missing APK URL.", null)
                    } else {
                        UpdateManager.startDownload(this, url, version)
                        result.success(UpdateManager.currentState())
                    }
                }
                "getUpdateState" -> {
                    UpdateManager.ensureRestored(this)
                    result.success(UpdateManager.currentState())
                }
                "cancelUpdate" -> {
                    UpdateManager.cancelDownload()
                    result.success(UpdateManager.currentState())
                }
                "installUpdate" -> result.success(UpdateManager.install(this))
                "getAppVersion" -> result.success(UpdateManager.appVersion(this))
                "showUpdateNotification" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    UpdateManager.showAvailable(
                        this,
                        args["version"] as? String ?: "",
                        args["summary"] as? String ?: "",
                        args["apkUrl"] as? String ?: "",
                    )
                    result.success(null)
                }
                "hideUpdateNotification" -> {
                    UpdateManager.cancelNotification(this)
                    result.success(null)
                }
                "setSettings" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val editor = prefs.edit()
                    (args["accentIndex"] as? Number)?.let { editor.putInt("theme_accent", it.toInt()) }
                    (args["blend"] as? Number)?.let { editor.putFloat("theme_blend", it.toFloat()) }
                    (args["pureBlack"] as? Boolean)?.let { editor.putBoolean("theme_pure_black", it) }
                    (args["sortMode"] as? Number)?.let { editor.putInt("sort_mode", it.toInt()) }
                    (args["includeVideos"] as? Boolean)?.let { editor.putBoolean("include_videos", it) }
                    (args["fontScale"] as? Number)?.let { editor.putFloat("font_scale", it.toFloat()) }
                    (args["streams"] as? String)?.let { editor.putString("streams_json", it) }
                    (args["headsetAutoPlay"] as? Boolean)?.let { editor.putBoolean("headset_auto_play", it) }
                    (args["startOnBoot"] as? Boolean)?.let { editor.putBoolean("start_on_boot", it) }
                    (args["hapticBass"] as? Boolean)?.let {
                        editor.putBoolean("haptic_bass", it)
                        PlaybackService.instance?.setHapticBass(it)
                    }
                    (args["performanceProfile"] as? Number)?.let {
                        editor.putInt("performance_profile", it.toInt().coerceIn(0, 2))
                    }
                    (args["adaptivePerformance"] as? Boolean)?.let {
                        editor.putBoolean("adaptive_performance", it)
                    }
                    (args["language"] as? String)?.let {
                        editor.putString("ui_language", if (it == "ar") "ar" else "en")
                    }
                    (args["favorites"] as? List<*>)?.let { list ->
                        editor.putStringSet("favorites", list.mapNotNull { it?.toString() }.toSet())
                    }
                    (args["soundProfiles"] as? String)?.let {
                        editor.putString("sound_profiles", it)
                    }
                    (args["moodTheme"] as? Boolean)?.let {
                        editor.putBoolean("mood_theme", it)
                    }
                    (args["vizStyle"] as? Number)?.let {
                        editor.putInt("viz_style", it.toInt().coerceIn(0, 5))
                    }
                    (args["themePresets"] as? String)?.let {
                        editor.putString("theme_presets", it)
                    }
                    (args["lyricsArtStyle"] as? String)?.let {
                        editor.putString("lyrics_art_style", it)
                    }
                    (args["autoLyrics"] as? Boolean)?.let {
                        editor.putBoolean("auto_lyrics", it)
                    }
                    (args["lyricsKnown"] as? String)?.let {
                        editor.putString("lyrics_known", it)
                    }
                    (args["lyricsOffsetMs"] as? Number)?.let {
                        editor.putInt("lyrics_offset_ms", it.toInt().coerceIn(-10000, 10000))
                    }
                    (args["deviceProfile"] as? String)?.let {
                        editor.putString("device_profile", it)
                    }
                    (args["updateInbox"] as? String)?.let {
                        editor.putString("update_inbox", it)
                    }
                    (args["outputDspMemory"] as? String)?.let {
                        editor.putString("output_dsp_memory", it)
                    }
                    (args["ratings"] as? String)?.let {
                        editor.putString("ratings", it)
                    }
                    (args["deviceLayout"] as? Number)?.let {
                        editor.putInt("device_layout", it.toInt().coerceIn(0, 2))
                    }
                    (args["playlists"] as? String)?.let {
                        editor.putString("playlists", it)
                    }
                    (args["namedQueues"] as? String)?.let {
                        editor.putString("named_queues", it)
                    }
                    (args["audiobookMode"] as? Boolean)?.let {
                        editor.putBoolean("audiobook_mode", it)
                    }
                    (args["bookPositions"] as? String)?.let {
                        editor.putString("book_positions", it)
                    }
                    (args["tagOverrides"] as? String)?.let {
                        editor.putString("tag_overrides", it)
                    }
                    (args["coverOverrides"] as? String)?.let {
                        editor.putString("cover_overrides", it)
                    }
                    (args["parametricEq"] as? String)?.let {
                        editor.putString("parametric_eq", it)
                    }
                    (args["libraryTools"] as? Boolean)?.let {
                        editor.putBoolean("library_tools", it)
                    }
                    (args["cueAlbums"] as? String)?.let {
                        editor.putString("cue_albums", it)
                    }
                    (args["skippedUpdate"] as? String)?.let {
                        editor.putString("skipped_update", it)
                    }
                    (args["autoDownloadUpdates"] as? Boolean)?.let {
                        editor.putBoolean("auto_download_updates", it)
                    }
                    editor.apply()
                    result.success(settingsSnapshot(prefs))
                }
                "requestBatteryExemption" -> {
                    try {
                        startActivity(
                            Intent(
                                android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                Uri.parse("package:$packageName"),
                            ),
                        )
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("NO_SETTINGS", e.message, null)
                    }
                }
                "openBatterySettings" -> {
                    try {
                        startActivity(Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("NO_SETTINGS", e.message, null)
                    }
                }
                "openNotificationSettings" -> {
                    try {
                        startActivity(
                            Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName),
                        )
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("NO_SETTINGS", e.message, null)
                    }
                }
                "openOverlaySettings" -> {
                    try {
                        startActivity(
                            Intent(
                                android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName"),
                            ),
                        )
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("NO_SETTINGS", e.message, null)
                    }
                }
                "isTelevision" -> result.success(isTelevision())
                "getLyrics" -> {
                    val uri = call.arguments as? String
                    Thread {
                        val text = uri?.let {
                            lyricsCacheFile(it).takeIf { f -> f.isFile && f.length() in 1..1_000_000 }?.readText()
                                ?: readLyrics(it)
                        }
                        runOnUiThread { result.success(text) }
                    }.start()
                }
                "saveLyrics" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val uri = args["uri"] as? String
                    val text = args["text"] as? String
                    if (uri != null && text != null) {
                        Thread {
                            try {
                                lyricsCacheFile(uri).writeText(text.take(1_000_000))
                            } catch (_: Exception) {
                            }
                        }.start()
                    }
                    result.success(null)
                }
                "fetchLyrics" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val title = args["title"] as? String ?: ""
                    val artist = args["artist"] as? String ?: ""
                    val duration = (args["durationMs"] as? Number)?.toLong() ?: 0L
                    Thread {
                        val text = fetchOnlineLyrics(title, artist, duration)
                        runOnUiThread { result.success(text) }
                    }.start()
                }
                "exportSettings" -> {
                    pendingExport = call.arguments as? String ?: ""
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/json"
                        putExtra(Intent.EXTRA_TITLE, "a-music-settings.json")
                    }
                    try {
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, backupRequestCode)
                        result.success(null)
                    } catch (e: Exception) {
                        pendingExport = null
                        result.error("NO_PICKER", e.message, null)
                    }
                }
                "importSettings" -> {
                    if (pendingRestore != null) {
                        result.error("RESTORE_PENDING", "Another restore is in progress.", null)
                    } else {
                        pendingRestore = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, restoreRequestCode)
                        } catch (e: Exception) {
                            pendingRestore = null
                            result.error("NO_PICKER", e.message, null)
                        }
                    }
                }
                "pickCueFiles" -> {
                    if (pendingCueImport != null) {
                        result.error("IMPORT_PENDING", "Another import is in progress.", null)
                    } else {
                        pendingCueImport = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, cueRequestCode)
                        } catch (e: Exception) {
                            pendingCueImport = null
                            result.error("NO_PICKER", e.message, null)
                        }
                    }
                }
                "importPlaylistFile" -> {
                    if (pendingPlaylistImport != null) {
                        result.error("IMPORT_PENDING", "Another import is in progress.", null)
                    } else {
                        pendingPlaylistImport = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf(
                                    "audio/x-mpegurl",
                                    "application/vnd.apple.mpegurl",
                                    "text/plain",
                                    "application/octet-stream",
                                ),
                            )
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, playlistRequestCode)
                        } catch (e: Exception) {
                            pendingPlaylistImport = null
                            result.error("NO_PICKER", e.message, null)
                        }
                    }
                }
                "shareText" -> {
                    val text = call.arguments as? String
                    if (text.isNullOrBlank()) result.error("BAD_ARGUMENT", "Missing text.", null)
                    else {
                        try {
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            startActivity(Intent.createChooser(send, "Share settings"))
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("NO_APP", e.message, null)
                        }
                    }
                }
                "updateMediaTags" -> updateMediaTags(
                    call.arguments as? Map<*, *> ?: emptyMap<Any, Any>(),
                    result,
                )
                "pickCoverImage" -> pickCoverImage(result)
                "getCacheInfo" -> {
                    val lyricsFiles = File(filesDir, "lyrics").listFiles() ?: emptyArray()
                    val library = libraryCacheFile()
                    result.success(
                        mapOf(
                            "lyricsBytes" to lyricsFiles.sumOf { it.length() },
                            "lyricsCount" to lyricsFiles.size,
                            "libraryBytes" to (if (library.exists()) library.length() else 0L),
                        ),
                    )
                }
                "clearCaches" -> {
                    File(filesDir, "lyrics").deleteRecursively()
                    libraryCacheFile().delete()
                    memoryTracks = null
                    result.success(null)
                }
                "openUrl" -> {
                    val url = call.arguments as? String
                    if (url.isNullOrBlank()) result.error("BAD_ARGUMENT", "Missing URL.", null)
                    else {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("NO_APP", e.message, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    // Update checks live in UpdateManager (network, download and install).

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == backupRequestCode) {
            val json = pendingExport
            pendingExport = null
            val uri = data?.data
            if (resultCode == RESULT_OK && json != null && uri != null) {
                try {
                    contentResolver.openOutputStream(uri)?.use { it.write(json.toByteArray()) }
                } catch (_: Exception) {
                }
            }
        } else if (requestCode == restoreRequestCode) {
            val result = pendingRestore
            pendingRestore = null
            val uri = data?.data
            if (resultCode == RESULT_OK && uri != null) {
                val text = try {
                    contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
                } catch (e: Exception) {
                    null
                }
                if (text != null) result?.success(text)
                else result?.error("READ_FAILED", "Could not read the backup file.", null)
            } else {
                result?.success(null)
            }
        } else if (requestCode == playlistRequestCode) {
            val result = pendingPlaylistImport
            pendingPlaylistImport = null
            val uri = data?.data
            if (resultCode == RESULT_OK && uri != null) {
                val text = try {
                    contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
                } catch (e: Exception) {
                    null
                }
                if (text != null) result?.success(text)
                else result?.error("READ_FAILED", "Could not read the playlist file.", null)
            } else {
                result?.success(null)
            }
        } else if (requestCode == cueRequestCode) {
            val result = pendingCueImport
            pendingCueImport = null
            val rows = mutableListOf<Map<String, Any?>>()
            if (resultCode == RESULT_OK) {
                val uris = mutableListOf<Uri>()
                data?.clipData?.let { clip ->
                    for (i in 0 until clip.itemCount) uris.add(clip.getItemAt(i).uri)
                }
                data?.data?.let { uris.add(it) }
                for (uri in uris.distinct()) {
                    try {
                        val name = contentResolver.query(
                            uri, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME),
                            null, null, null,
                        )?.use { c -> if (c.moveToFirst()) c.getString(0) else null } ?: uri.lastPathSegment ?: "cue"
                        val text = contentResolver.openInputStream(uri)
                            ?.bufferedReader()?.use { it.readText() }
                        if (text != null && text.length <= 1_000_000) {
                            rows.add(mapOf("name" to name, "text" to text))
                        }
                    } catch (_: Exception) {
                    }
                }
            }
            result?.success(rows)
        } else if (requestCode == deleteRequestCode) {
            if (resultCode == RESULT_OK) {
                finishPendingDelete()
            } else {
                val result = pendingDeleteResult
                clearPendingDelete()
                result?.success(false)
            }
        } else if (requestCode == tagRequestCode) {
            if (resultCode == RESULT_OK) {
                finishPendingTagWrite()
            } else {
                val result = pendingTagResult
                clearPendingTag()
                result?.success("cancelled")
            }
        } else if (requestCode == coverRequestCode) {
            val result = pendingCoverResult
            pendingCoverResult = null
            val source = data?.data
            if (resultCode == RESULT_OK && source != null) {
                try {
                    val directory = File(filesDir, "covers").apply { mkdirs() }
                    val target = File(directory, "cover_${System.currentTimeMillis()}.img")
                    contentResolver.openInputStream(source)?.use { input ->
                        target.outputStream().use { output -> input.copyTo(output) }
                    }
                    result?.success(target.absolutePath)
                } catch (e: Exception) {
                    result?.error("COPY_FAILED", e.message, null)
                }
            } else {
                result?.success(null)
            }
        }
    }

    private fun isTelevision(): Boolean {
        val uiMode = resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_TYPE_MASK
        return uiMode == android.content.res.Configuration.UI_MODE_TYPE_TELEVISION ||
            packageManager.hasSystemFeature(PackageManager.FEATURE_TELEVISION) ||
            packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
    }

    /** Deletes one audio file from the device, with per-file consent on Android 10+. */
    private fun deleteTrack(uriString: String, result: MethodChannel.Result) {
        if (uriString.isBlank()) {
            result.error("NO_URI", "Track has no URI.", null)
            return
        }
        val uri = Uri.parse(uriString)
        try {
            val rows = contentResolver.delete(uri, null, null)
            result.success(rows > 0)
        } catch (error: SecurityException) {
            pendingDeleteResult = result
            pendingDeleteUri = uri
            when {
                Build.VERSION.SDK_INT >= 30 -> {
                    try {
                        val pending = MediaStore.createDeleteRequest(contentResolver, listOf(uri))
                        startIntentSenderForResult(pending.intentSender, deleteRequestCode, null, 0, 0, 0)
                    } catch (e: Exception) {
                        clearPendingDelete()
                        result.error("DELETE_FAILED", e.message, null)
                    }
                }
                Build.VERSION.SDK_INT == 29 -> {
                    val sender = (error as? android.app.RecoverableSecurityException)
                        ?.userAction?.actionIntent?.intentSender
                    if (sender == null) {
                        clearPendingDelete()
                        result.error("DELETE_FAILED", error.message, null)
                    } else {
                        startIntentSenderForResult(sender, deleteRequestCode, null, 0, 0, 0)
                    }
                }
                else -> {
                    if (ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.WRITE_EXTERNAL_STORAGE,
                        ) == PackageManager.PERMISSION_GRANTED
                    ) {
                        clearPendingDelete()
                        result.error("DELETE_FAILED", error.message, null)
                    } else {
                        requestPermissions(
                            arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                            deletePermissionRequestCode,
                        )
                    }
                }
            }
        } catch (error: Exception) {
            result.error("DELETE_FAILED", error.message, null)
        }
    }

    private fun clearPendingDelete() {
        pendingDeleteResult = null
        pendingDeleteUri = null
    }

    private fun finishPendingDelete() {
        val result = pendingDeleteResult ?: return
        val uri = pendingDeleteUri ?: return
        clearPendingDelete()
        try {
            result.success(contentResolver.delete(uri, null, null) > 0)
        } catch (e: Exception) {
            result.error("DELETE_FAILED", e.message, null)
        }
    }

    /**
     * Writes title/artist/album into MediaStore. Android 10+ asks the user
     * for per-file write consent instead of demanding all-files access.
     */
    private fun updateMediaTags(args: Map<*, *>, result: MethodChannel.Result) {
        val uriString = args["uri"] as? String
        if (uriString.isNullOrBlank()) {
            result.error("NO_URI", "Track has no URI.", null)
            return
        }
        val uri = Uri.parse(uriString)
        val values = android.content.ContentValues().apply {
            (args["title"] as? String)?.let { put(MediaStore.Audio.Media.TITLE, it) }
            (args["artist"] as? String)?.let { put(MediaStore.Audio.Media.ARTIST, it) }
            (args["album"] as? String)?.let { put(MediaStore.Audio.Media.ALBUM, it) }
        }
        if (values.size() == 0) {
            result.success("unchanged")
            return
        }
        try {
            val rows = contentResolver.update(uri, values, null, null)
            result.success(if (rows > 0) "ok" else "unchanged")
        } catch (error: SecurityException) {
            pendingTagResult = result
            pendingTagUri = uri
            pendingTagValues = values
            when {
                Build.VERSION.SDK_INT >= 30 -> {
                    try {
                        val pending = MediaStore.createWriteRequest(contentResolver, listOf(uri))
                        startIntentSenderForResult(pending.intentSender, tagRequestCode, null, 0, 0, 0)
                    } catch (e: Exception) {
                        clearPendingTag()
                        result.error("WRITE_FAILED", e.message, null)
                    }
                }
                Build.VERSION.SDK_INT == 29 -> {
                    val sender = (error as? android.app.RecoverableSecurityException)
                        ?.userAction?.actionIntent?.intentSender
                    if (sender == null) {
                        clearPendingTag()
                        result.error("WRITE_FAILED", error.message, null)
                    } else {
                        startIntentSenderForResult(sender, tagRequestCode, null, 0, 0, 0)
                    }
                }
                else -> {
                    if (ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.WRITE_EXTERNAL_STORAGE,
                        ) == PackageManager.PERMISSION_GRANTED
                    ) {
                        clearPendingTag()
                        result.error("WRITE_FAILED", error.message, null)
                    } else {
                        requestPermissions(
                            arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                            writePermissionRequestCode,
                        )
                    }
                }
            }
        } catch (error: Exception) {
            result.error("WRITE_FAILED", error.message, null)
        }
    }

    private fun clearPendingTag() {
        pendingTagResult = null
        pendingTagUri = null
        pendingTagValues = null
    }

    private fun finishPendingTagWrite() {
        val result = pendingTagResult ?: return
        val uri = pendingTagUri ?: return
        val values = pendingTagValues ?: return
        clearPendingTag()
        try {
            val rows = contentResolver.update(uri, values, null, null)
            result.success(if (rows > 0) "ok" else "unchanged")
        } catch (e: Exception) {
            result.error("WRITE_FAILED", e.message, null)
        }
    }

    /** Cast device picker; sending is explicit so a route change never surprises the user. */
    private fun showCastDialog() {
        try {
            val castContext = com.google.android.gms.cast.framework.CastContext.getSharedInstance(this)
            val button = androidx.mediarouter.app.MediaRouteButton(this)
            castContext.mergedSelector?.let { button.routeSelector = it }
            val container = android.widget.FrameLayout(this).apply {
                setPadding(48, 32, 48, 8)
                addView(button)
            }
            android.app.AlertDialog.Builder(this)
                .setTitle("Chromecast")
                .setMessage("اختر جهاز Cast ثم اضغط «إرسال».")
                .setView(container)
                .setPositiveButton("إرسال") { _, _ -> castCurrent() }
                .setNegativeButton("إغلاق", null)
                .show()
        } catch (e: Exception) {
            android.widget.Toast.makeText(
                this,
                e.message ?: "Cast unavailable",
                android.widget.Toast.LENGTH_LONG,
            ).show()
        }
    }

    private fun castCurrent() {
        try {
            val castContext = com.google.android.gms.cast.framework.CastContext.getSharedInstance(this)
            val session = castContext.sessionManager.currentCastSession
            val client = session?.remoteMediaClient
            if (session == null || client == null || !session.isConnected) {
                android.widget.Toast.makeText(
                    this,
                    "لا يوجد جهاز Cast متصل.",
                    android.widget.Toast.LENGTH_LONG,
                ).show()
                return
            }
            val item = PlaybackService.instance?.player?.currentMediaItem
            val uri = item?.localConfiguration?.uri
            if (uri == null || (uri.scheme != "http" && uri.scheme != "https")) {
                android.widget.Toast.makeText(
                    this,
                    "المحتوى المحلي لا يمكن إرساله إلى Cast.",
                    android.widget.Toast.LENGTH_LONG,
                ).show()
                return
            }
            val metadata = com.google.android.gms.cast.MediaMetadata(
                com.google.android.gms.cast.MediaMetadata.MEDIA_TYPE_MUSIC_TRACK,
            ).apply {
                putString(com.google.android.gms.cast.MediaMetadata.KEY_TITLE, item.mediaMetadata.title?.toString().orEmpty())
                putString(com.google.android.gms.cast.MediaMetadata.KEY_ARTIST, item.mediaMetadata.artist?.toString().orEmpty())
            }
            val info = com.google.android.gms.cast.MediaInfo.Builder(uri.toString())
                .setStreamType(com.google.android.gms.cast.MediaInfo.STREAM_TYPE_BUFFERED)
                .setContentType("audio/mpeg")
                .setMetadata(metadata)
                .build()
            client.load(info)
            android.widget.Toast.makeText(this, "بدأ الإرسال إلى Cast.", android.widget.Toast.LENGTH_SHORT).show()
        } catch (e: Exception) {
            android.widget.Toast.makeText(
                this,
                e.message ?: "Cast failed",
                android.widget.Toast.LENGTH_LONG,
            ).show()
        }
    }

    private fun pickCoverImage(result: MethodChannel.Result) {
        if (pendingCoverResult != null) {
            result.error("PICKER_BUSY", "An image picker is already open.", null)
            return
        }
        pendingCoverResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
        }
        try {
            startActivityForResult(intent, coverRequestCode)
        } catch (e: Exception) {
            pendingCoverResult = null
            result.error("NO_PICKER", e.message, null)
        }
    }

    private fun settingsSnapshot(prefs: android.content.SharedPreferences): Map<String, Any> = mapOf(
        "accentIndex" to prefs.getInt("theme_accent", 0),
        "blend" to prefs.getFloat("theme_blend", 0.35f).toDouble(),
        "pureBlack" to prefs.getBoolean("theme_pure_black", false),
        "sortMode" to prefs.getInt("sort_mode", 0),
        "language" to (prefs.getString("ui_language", "en") ?: "en"),
        "includeVideos" to prefs.getBoolean("include_videos", false),
        "fontScale" to prefs.getFloat("font_scale", 1f).toDouble(),
        "streams" to (prefs.getString("streams_json", "[]") ?: "[]"),
        "headsetAutoPlay" to prefs.getBoolean("headset_auto_play", true),
        "startOnBoot" to prefs.getBoolean("start_on_boot", false),
        "hapticBass" to prefs.getBoolean("haptic_bass", false),
        "soundProfiles" to (prefs.getString("sound_profiles", "{}") ?: "{}"),
        "moodTheme" to prefs.getBoolean("mood_theme", false),
        "vizStyle" to prefs.getInt("viz_style", 0),
        "themePresets" to (prefs.getString("theme_presets", "{}") ?: "{}"),
        "lyricsArtStyle" to (prefs.getString("lyrics_art_style", "{}") ?: "{}"),
        "autoLyrics" to prefs.getBoolean("auto_lyrics", false),
        "lyricsKnown" to (prefs.getString("lyrics_known", "") ?: ""),
        "lyricsOffsetMs" to prefs.getInt("lyrics_offset_ms", 0).coerceIn(-10000, 10000),
        "deviceProfile" to (prefs.getString("device_profile", "Automatic") ?: "Automatic"),
        "updateInbox" to (prefs.getString("update_inbox", "[]") ?: "[]"),
        "outputDspMemory" to (prefs.getString("output_dsp_memory", "{}") ?: "{}"),
        "ratings" to (prefs.getString("ratings", "{}") ?: "{}"),
        "deviceLayout" to prefs.getInt("device_layout", 0),
        "playlists" to (prefs.getString("playlists", "[]") ?: "[]"),
        "namedQueues" to (prefs.getString("named_queues", "[]") ?: "[]"),
        "audiobookMode" to prefs.getBoolean("audiobook_mode", false),
        "bookPositions" to (prefs.getString("book_positions", "{}") ?: "{}"),
        "tagOverrides" to (prefs.getString("tag_overrides", "{}") ?: "{}"),
        "coverOverrides" to (prefs.getString("cover_overrides", "{}") ?: "{}"),
        "parametricEq" to (prefs.getString("parametric_eq", "[]") ?: "[]"),
        "libraryTools" to prefs.getBoolean("library_tools", true),
        "cueAlbums" to (prefs.getString("cue_albums", "[]") ?: "[]"),
        "skippedUpdate" to (prefs.getString("skipped_update", "") ?: ""),
        "autoDownloadUpdates" to prefs.getBoolean("auto_download_updates", false),
        "performanceProfile" to prefs.getInt("performance_profile", 1).coerceIn(0, 2),
        "adaptivePerformance" to prefs.getBoolean("adaptive_performance", true),
        "ignoringBatteryOptimizations" to
            (getSystemService(android.os.PowerManager::class.java)?.isIgnoringBatteryOptimizations(packageName) ?: false),
        "notificationsEnabled" to
            (getSystemService(android.app.NotificationManager::class.java)?.areNotificationsEnabled() ?: true),
        "overlayPermission" to android.provider.Settings.canDrawOverlays(this),
        "favorites" to (prefs.getStringSet("favorites", emptySet()) ?: emptySet()).toList(),
    )

    private fun defaultDspState(): Map<String, Any> = mapOf(
        "processed" to false,
        "mode" to "airpods",
        "bass" to 0.0,
        "clarity" to 0.35,
        "spatial" to false,
        "orbitSpeed" to 1.0,
        "orbitDepth" to 0.6,
        "orbitDirection" to 1,
        "eqEnabled" to false,
        "eqGains" to List(10) { 0f },
        "eqPreamp" to 0.0,
        "resample96k" to false,
        "upmix71" to false,
        "bassMono" to false,
        "stereoWidth" to 1.0,
        "karaoke" to false,
        "karaokeAmount" to 0.8,
        "subBass" to 0.0,
        "noiseGate" to 0.0,
        "denoise" to 0.0,
        "crossfeed" to 0.0,
        "nightMode" to false,
        "bassFrequency" to 105.0,
        "bassHarmonics" to 0.0,
        "balance" to 0.0,
        "skipSilence" to false,
        "crossfadeMs" to 0,
        "gapless" to true,
        "replayGain" to false,
        "replayGainAlbum" to false,
        "speed" to 1.0,
        "lockPitch" to true,
    )

    private fun audioPermission(): String = if (Build.VERSION.SDK_INT >= 33) {
        Manifest.permission.READ_MEDIA_AUDIO
    } else {
        Manifest.permission.READ_EXTERNAL_STORAGE
    }

    private fun withAudioPermission(result: MethodChannel.Result, force: Boolean) {
        if (ContextCompat.checkSelfPermission(this, audioPermission()) == PackageManager.PERMISSION_GRANTED) {
            result.success(loadTracks(force))
            return
        }
        if (pendingTrackResult != null) {
            result.error("PERMISSION_PENDING", "Audio permission request is already in progress.", null)
            return
        }
        pendingTrackResult = result
        pendingForceRescan = force
        val requested = mutableListOf(audioPermission())
        if (Build.VERSION.SDK_INT >= 33 &&
            getSharedPreferences("a_settings", MODE_PRIVATE).getBoolean("include_videos", false) &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.READ_MEDIA_VIDEO) != PackageManager.PERMISSION_GRANTED
        ) {
            requested.add(Manifest.permission.READ_MEDIA_VIDEO)
        }
        if (Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requested.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        requestPermissions(requested.toTypedArray(), requestCode)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == writePermissionRequestCode) {
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                finishPendingTagWrite()
            } else {
                val result = pendingTagResult
                clearPendingTag()
                result?.error("WRITE_PERMISSION_DENIED", "Storage write access is needed.", null)
            }
            return
        }
        if (requestCode == deletePermissionRequestCode) {
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                finishPendingDelete()
            } else {
                val result = pendingDeleteResult
                clearPendingDelete()
                result?.error("DELETE_PERMISSION_DENIED", "Storage write access is needed.", null)
            }
            return
        }
        if (requestCode != this.requestCode) return
        val result = pendingTrackResult ?: return
        pendingTrackResult = null
        if (ContextCompat.checkSelfPermission(this, audioPermission()) == PackageManager.PERMISSION_GRANTED) {
            result.success(loadTracks(pendingForceRescan))
        } else {
            result.error("AUDIO_PERMISSION_DENIED", "Allow audio access to scan music stored on this device.", null)
        }
    }

    /** Returns the cached library when possible so the app opens instantly. */
    private fun libraryCacheFile(): File = File(filesDir, "library_cache5.json")

    private fun loadTracks(force: Boolean): List<Map<String, Any?>> {
        memoryTracks?.let { if (!force) return it }
        val file = libraryCacheFile()
        if (!force) {
            try {
                if (file.exists()) {
                    val parsed = parseTracks(file.readText())
                    memoryTracks = parsed
                    return parsed
                }
            } catch (_: Exception) {
            }
        }
        val rows = scanAudio(getSharedPreferences("a_settings", MODE_PRIVATE).getBoolean("include_videos", false))
        memoryTracks = rows
        try {
            file.writeText(rows.toJson().toString())
        } catch (_: Exception) {
        }
        return rows
    }

    private fun parseTracks(json: String): List<Map<String, Any?>> {
        val arr = JSONArray(json)
        return (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            mapOf(
                "id" to o.optString("id"),
                "uri" to o.optString("uri"),
                "title" to o.optString("title"),
                "artist" to o.optString("artist"),
                "album" to o.optString("album"),
                "albumId" to o.optLong("albumId"),
                "durationMs" to o.optLong("durationMs"),
                "dateAdded" to o.optLong("dateAdded"),
                "mimeType" to o.optString("mimeType"),
                "bitrateBps" to o.optLong("bitrateBps"),
                "folder" to o.optString("folder"),
                "year" to o.optInt("year"),
                "fileName" to o.optString("fileName"),
            )
        }
    }

    private fun List<Map<String, Any?>>.toJson(): JSONArray {
        val arr = JSONArray()
        forEach { row ->
            arr.put(
                JSONObject()
                    .put("id", row["id"])
                    .put("uri", row["uri"])
                    .put("title", row["title"])
                    .put("artist", row["artist"])
                    .put("album", row["album"])
                    .put("albumId", row["albumId"])
                    .put("durationMs", row["durationMs"])
                    .put("dateAdded", row["dateAdded"])
                    .put("mimeType", row["mimeType"])
                    .put("bitrateBps", row["bitrateBps"])
                    .put("folder", row["folder"])
                    .put("year", row["year"])
                    .put("fileName", row["fileName"]),
            )
        }
        return arr
    }

    /**
     * Genres and their track ids: MediaStore keeps genres in a separate table,
     * so each genre is asked for its members.
     */
    private fun scanGenres(): List<Map<String, Any?>> {
        val rows = mutableListOf<Map<String, Any?>>()
        try {
            contentResolver.query(
                MediaStore.Audio.Genres.EXTERNAL_CONTENT_URI,
                arrayOf(MediaStore.Audio.Genres._ID, MediaStore.Audio.Genres.NAME),
                null, null, null,
            )?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Genres._ID)
                val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Genres.NAME)
                while (cursor.moveToNext()) {
                    val genreId = cursor.getLong(idCol)
                    val name = cursor.getString(nameCol)?.trim().orEmpty()
                    if (name.isEmpty() || name.equals("<unknown>", true)) continue
                    val members = mutableListOf<Long>()
                    try {
                        contentResolver.query(
                            MediaStore.Audio.Genres.Members.getContentUri("external", genreId),
                            arrayOf(MediaStore.Audio.Genres.Members._ID),
                            null, null, null,
                        )?.use { memberCursor ->
                            val memberCol = memberCursor.getColumnIndexOrThrow(MediaStore.Audio.Genres.Members._ID)
                            while (memberCursor.moveToNext()) members.add(memberCursor.getLong(memberCol))
                        }
                    } catch (_: Exception) {
                    }
                    if (members.isNotEmpty()) rows.add(mapOf("name" to name, "ids" to members))
                }
            }
        } catch (_: Exception) {
        }
        rows.sortBy { (it["name"] as? String)?.lowercase() ?: "" }
        return rows
    }

    private fun scanAudio(includeVideos: Boolean): List<Map<String, Any?>> {
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val baseProjection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.MIME_TYPE,
            MediaStore.Audio.Media.YEAR,
            MediaStore.Audio.Media.DISPLAY_NAME,
        )
        // MediaStore's BITRATE column is available from Android 11 (API 30).
        val hasBitrateColumn = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
        // RELATIVE_PATH (Android 10+) gives the folder without touching the file system.
        val hasRelativePath = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        val pathColumn = if (hasRelativePath) MediaStore.Audio.Media.RELATIVE_PATH else MediaStore.Audio.Media.DATA
        val extraProjection = arrayOf(pathColumn)
        val projection = baseProjection + extraProjection +
            (if (hasBitrateColumn) arrayOf(MediaStore.Audio.Media.BITRATE) else emptyArray())
        val rows = mutableListOf<Map<String, Any?>>()
        val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} >= ?"
        val selectionArgs = arrayOf("30000")
        val sortOrder = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"
        val cursor = if (hasBitrateColumn) {
            try {
                contentResolver.query(collection, projection, selection, selectionArgs, sortOrder)
            } catch (_: IllegalArgumentException) {
                null
            } ?: contentResolver.query(collection, baseProjection + extraProjection, selection, selectionArgs, sortOrder)
        } else {
            contentResolver.query(collection, projection, selection, selectionArgs, sortOrder)
        } ?: return rows
        cursor.use {
            val idCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdCol = it.getColumnIndex(MediaStore.Audio.Media.ALBUM_ID)
            val durationCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val dateAddedCol = it.getColumnIndex(MediaStore.Audio.Media.DATE_ADDED)
            val mimeTypeCol = it.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
            val yearCol = it.getColumnIndex(MediaStore.Audio.Media.YEAR)
            val fileNameCol = it.getColumnIndex(MediaStore.Audio.Media.DISPLAY_NAME)
            val pathCol = it.getColumnIndex(pathColumn)
            val bitrateCol = if (hasBitrateColumn) it.getColumnIndex(MediaStore.Audio.Media.BITRATE) else -1
            while (it.moveToNext()) {
                val audioId = it.getLong(idCol)
                val uri = ContentUris.withAppendedId(collection, audioId).toString()
                val rawPath = if (pathCol >= 0) it.getString(pathCol).orEmpty() else ""
                val folder = when {
                    rawPath.isEmpty() -> ""
                    hasRelativePath -> rawPath.trimEnd('/')
                    else -> File(rawPath).parent ?: ""
                }
                rows.add(mapOf(
                    "id" to uri,
                    "uri" to uri,
                    "title" to it.getString(titleCol).orEmpty(),
                    "artist" to it.getString(artistCol).orEmpty(),
                    "album" to it.getString(albumCol).orEmpty(),
                    "albumId" to if (albumIdCol >= 0) it.getLong(albumIdCol) else -1L,
                    "durationMs" to it.getLong(durationCol),
                    "dateAdded" to if (dateAddedCol >= 0) it.getLong(dateAddedCol) else 0L,
                    "mimeType" to if (mimeTypeCol >= 0) it.getString(mimeTypeCol).orEmpty() else "",
                    "bitrateBps" to if (bitrateCol >= 0 && !it.isNull(bitrateCol)) it.getLong(bitrateCol) else 0L,
                    "folder" to folder,
                    "year" to if (yearCol >= 0) it.getInt(yearCol) else 0,
                    "fileName" to if (fileNameCol >= 0) it.getString(fileNameCol).orEmpty() else "",
                ))
            }
        }
        if (includeVideos) {
            rows += scanVideos()
            rows.sortBy { (it["title"] as? String)?.lowercase() ?: "" }
        }
        return rows
    }

    /**
     * Video files are listed too: the playback service has no video surface,
     * so ExoPlayer renders only their audio track.
     */
    private fun scanVideos(): List<Map<String, Any?>> {
        val collection = MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(
            MediaStore.Video.Media._ID,
            MediaStore.Video.Media.TITLE,
            MediaStore.Video.Media.DURATION,
            MediaStore.Video.Media.MIME_TYPE,
            MediaStore.Video.Media.DATE_ADDED,
        )
        val rows = mutableListOf<Map<String, Any?>>()
        val cursor = try {
            contentResolver.query(
                collection, projection,
                "${MediaStore.Video.Media.DURATION} >= ?", arrayOf("30000"),
                "${MediaStore.Video.Media.TITLE} COLLATE NOCASE ASC",
            )
        } catch (_: Exception) {
            null
        } ?: return rows
        cursor.use {
            val idCol = it.getColumnIndexOrThrow(MediaStore.Video.Media._ID)
            val titleCol = it.getColumnIndexOrThrow(MediaStore.Video.Media.TITLE)
            val durationCol = it.getColumnIndexOrThrow(MediaStore.Video.Media.DURATION)
            val mimeCol = it.getColumnIndex(MediaStore.Video.Media.MIME_TYPE)
            val dateCol = it.getColumnIndex(MediaStore.Video.Media.DATE_ADDED)
            while (it.moveToNext()) {
                val id = it.getLong(idCol)
                val uri = ContentUris.withAppendedId(collection, id).toString()
                rows.add(mapOf(
                    "id" to uri,
                    "uri" to uri,
                    "title" to (it.getString(titleCol) ?: "Video"),
                    "artist" to "Video · audio only",
                    "album" to "",
                    "albumId" to -1L,
                    "durationMs" to it.getLong(durationCol),
                    "dateAdded" to if (dateCol >= 0) it.getLong(dateCol) else 0L,
                    "mimeType" to ((if (mimeCol >= 0) it.getString(mimeCol) else "") ?: ""),
                    "bitrateBps" to 0L,
                ))
            }
        }
        return rows
    }

    /** Cached lyrics live in filesDir/lyrics/<mediaId>.lrc across app restarts. */
    private fun lyricsCacheFile(uriString: String): File {
        // Hash the whole URI: two files with the same name must never share lyrics.
        val digest = java.security.MessageDigest.getInstance("SHA-256")
            .digest(uriString.toByteArray())
        val id = digest.take(12)
            .joinToString("") { (it.toInt() and 0xFF).toString(16).padStart(2, '0') }
        val dir = File(filesDir, "lyrics").apply { mkdirs() }
        return File(dir, "$id.lrc")
    }

    private fun readLyrics(uriString: String): String? {
        val audioPath = try {
            contentResolver.query(
                Uri.parse(uriString), arrayOf(MediaStore.Audio.Media.DATA), null, null, null,
            )?.use { c -> if (c.moveToFirst()) c.getString(0) else null }
        } catch (_: Exception) {
            null
        }
        val audio = audioPath?.let { File(it) } ?: return null
        val parent = audio.parentFile ?: return null
        val base = audio.name.substringBeforeLast('.')
        for (ext in listOf("lrc", "LRC", "txt", "lyrics")) {
            val candidate = File(parent, "$base.$ext")
            if (candidate.isFile && candidate.length() in 1..1_000_000) return candidate.readText()
        }
        return null
    }

    /** Removes file extensions and bracketed marketing suffixes from metadata. */
    private fun cleanMetadata(value: String): String {
        var v = value.trim()
        v = v.replace(Regex("\\.[A-Za-z0-9]{2,4}$"), "")
        v = v.replace(Regex("[\\[(].*?[\\])]"), " ")
        v = v.replace(Regex("(?i)\\b(official|video|audio|lyrics?|hd|hq|mv|remaster(ed)?)\\b"), " ")
        return v.replace(Regex("\\s+"), " ").trim(' ', '-', '_')
    }

    /** lrclib first (synced LRC), then lyrics.ovh as a plain-text fallback. */
    private fun fetchOnlineLyrics(title: String, artist: String, durationMs: Long): String? {
        if (title.isBlank()) return null
        if (!hasInternet()) return "__err__:offline"
        val cleanTitle = cleanMetadata(title).ifEmpty { title.trim() }
        val cleanArtist = cleanMetadata(artist)
        fromLrclib(cleanTitle, cleanArtist, durationMs)?.let { return it }
        return fromLyricsOvh(cleanTitle, cleanArtist)
    }

    /** Whether any network currently reports internet access. */
    private fun hasInternet(): Boolean = try {
        val manager = getSystemService(android.net.ConnectivityManager::class.java)
        val network = manager?.activeNetwork
        val caps = network?.let { manager.getNetworkCapabilities(it) }
        caps?.hasCapability(android.net.NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
    } catch (_: Exception) {
        false
    }

    private fun fromLrclib(title: String, artist: String, durationMs: Long): String? {
        val encodedArtist = java.net.URLEncoder.encode(artist, "UTF-8")
        val encodedTitle = java.net.URLEncoder.encode(title, "UTF-8")
        val direct = "artist_name=$encodedArtist&track_name=$encodedTitle" +
            if (durationMs > 0) "&duration=${durationMs / 1000}" else ""
        try {
            // 1) Exact match.
            httpText("https://lrclib.net/api/get?$direct")?.let { body ->
                lyricsFrom(JSONObject(body))?.let { return it }
            }
            // 2) Exact match often misses (feat., remaster, duration drift):
            //    search several query shapes and score the results.
            val queries = listOf("$artist $title", "$title $artist", title).distinct()
            for (query in queries) {
                val search = runCatching {
                    httpText(
                        "https://lrclib.net/api/search?q=" +
                            java.net.URLEncoder.encode(query, "UTF-8"),
                    )
                }.getOrNull() ?: continue
                val best = bestMatch(JSONArray(search), title, artist, durationMs)
                if (best != null) return lyricsFrom(best)
            }
            return null
        } catch (_: Exception) {
            return null
        }
    }

    /** Picks the row whose title/artist/duration best match the local track. */
    private fun bestMatch(rows: JSONArray, title: String, artist: String, durationMs: Long): JSONObject? {
        val t = title.lowercase()
        val a = artist.lowercase()
        var best: JSONObject? = null
        var bestScore = Double.MAX_VALUE
        for (i in 0 until rows.length()) {
            val row = rows.getJSONObject(i)
            if (lyricsFrom(row) == null) continue
            val name = row.optString("trackName").lowercase()
            val rowArtist = row.optString("artistName").lowercase()
            var score = 0.0
            if (!name.contains(t) && !t.contains(name)) score += 4
            if (a.isNotBlank() && !rowArtist.contains(a) && !a.contains(rowArtist)) score += 2
            val rowDuration = (row.optDouble("duration", 0.0) * 1000).toLong()
            if (durationMs > 0 && rowDuration > 0) {
                score += kotlin.math.abs(rowDuration - durationMs) / 10_000.0
            }
            if (score < bestScore) {
                bestScore = score
                best = row
            }
        }
        return best
    }

    private fun lyricsFrom(json: JSONObject): String? {
        val synced = json.optString("syncedLyrics")
        if (synced.isNotBlank()) return synced
        return json.optString("plainLyrics").ifBlank { null }
    }

    /** Legal online search: iTunes previews (30 s) for almost any song. */
    /**
     * One page of iTunes catalogue results. [entity] is song, album, artist or
     * musicVideo; [artistOnly] restricts the term to the artist name so a
     * singer's whole catalogue can be paged through instead of a handful.
     */
    private fun searchOnlineMusic(
        query: String,
        entity: String,
        limit: Int,
        offset: Int,
        artistOnly: Boolean,
    ): List<Map<String, Any?>> {
        if (query.isBlank()) return emptyList()
        val safeEntity = entity.takeIf { it in setOf("song", "album", "artist", "musicVideo") } ?: "song"
        // The catalogue calls artists "musicArtist"; the UI keeps the short name.
        val apiEntity = if (safeEntity == "artist") "musicArtist" else safeEntity
        return try {
            val url = "https://itunes.apple.com/search?term=" +
                java.net.URLEncoder.encode(query, "UTF-8") +
                "&media=music&entity=$apiEntity" +
                "&limit=${limit.coerceIn(1, 200)}&offset=${offset.coerceAtLeast(0)}" +
                (if (artistOnly) "&attribute=artistTerm" else "")
            val conn = java.net.URL(url).openConnection() as java.net.HttpURLConnection
            conn.setRequestProperty("User-Agent", "A-Music-Player")
            conn.connectTimeout = 8000
            conn.readTimeout = 8000
            try {
                if (conn.responseCode != 200) return emptyList()
                val json = JSONObject(conn.inputStream.bufferedReader().readText())
                val results = json.optJSONArray("results") ?: return emptyList()
                (0 until results.length()).mapNotNull { i ->
                    val row = results.getJSONObject(i)
                    val preview = row.optString("previewUrl")
                    val trackId = row.optLong("trackId", 0L)
                    val collectionId = row.optLong("collectionId", 0L)
                    val artistId = row.optLong("artistId", 0L)
                    val id = when {
                        trackId > 0 -> trackId
                        collectionId > 0 -> collectionId
                        else -> artistId
                    }
                    // Albums and artists have no preview; they open their songs.
                    if (preview.isEmpty() && safeEntity == "song") return@mapNotNull null
                    mapOf(
                        "kind" to safeEntity,
                        "id" to id,
                        "trackId" to trackId,
                        "collectionId" to collectionId,
                        "artistId" to artistId,
                        "title" to when (safeEntity) {
                            "artist" -> row.optString("artistName")
                            "album" -> row.optString("collectionName")
                            else -> row.optString("trackName").ifBlank { row.optString("collectionName") }
                        },
                        "artist" to row.optString("artistName"),
                        "album" to row.optString("collectionName"),
                        "durationMs" to row.optLong("trackTimeMillis"),
                        "url" to preview,
                        "art" to row.optString("artworkUrl100"),
                        "genre" to row.optString("primaryGenreName"),
                        "year" to row.optString("releaseDate").take(4),
                        "trackCount" to row.optInt("trackCount"),
                    )
                }
            } finally {
                conn.disconnect()
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    // -- Quran: full surahs from the open mp3quran.net library ---------------

    private var quranRecitersCache: JSONArray? = null
    private var surahNames: Map<Int, String>? = null

    private fun quranReciters(query: String): List<Map<String, Any?>> {
        val cachedReciters = quranRecitersCache
        val reciters = if (cachedReciters != null) {
            cachedReciters
        } else {
            val loaded = try {
                httpText("https://mp3quran.net/api/v3/reciters?language=ar")
                    ?.let { JSONObject(it).optJSONArray("reciters") }
            } catch (_: Exception) {
                null
            }
            if (loaded == null) return emptyList()
            quranRecitersCache = loaded
            loaded
        }
        val term = query.trim()
        val rows = mutableListOf<Map<String, Any?>>()
        for (i in 0 until reciters.length()) {
            val reciter = reciters.getJSONObject(i)
            val name = reciter.optString("name")
            if (term.isNotEmpty() && !name.contains(term)) continue
            val moshafs = reciter.optJSONArray("moshaf") ?: continue
            for (j in 0 until moshafs.length()) {
                val moshaf = moshafs.getJSONObject(j)
                rows.add(
                    mapOf(
                        "kind" to "quranReciter",
                        "id" to "${reciter.optInt("id")}-${moshaf.optInt("id")}",
                        "title" to name,
                        "artist" to moshaf.optString("name"),
                        "album" to "",
                        "durationMs" to 0,
                        "url" to "",
                        "server" to moshaf.optString("server"),
                        "surahList" to moshaf.optString("surah_list"),
                        "surahTotal" to moshaf.optInt("surah_total"),
                        "art" to "",
                    ),
                )
            }
        }
        return rows
    }

    private fun quranSurahs(server: String, surahList: String): List<Map<String, Any?>> {
        val cachedNames = surahNames
        val names = if (cachedNames != null) {
            cachedNames
        } else {
            val loaded = try {
                httpText("https://mp3quran.net/api/v3/suwar")
                    ?.let { JSONObject(it).optJSONArray("suwar") }
                    ?.let { arr ->
                        (0 until arr.length()).associate { i ->
                            val row = arr.getJSONObject(i)
                            row.optInt("id") to row.optString("name")
                        }
                    }
            } catch (_: Exception) {
                null
            }
            if (loaded == null) return emptyList()
            surahNames = loaded
            loaded
        }
        val base = server.trimEnd('/') + "/"
        return surahList.split(',')
            .mapNotNull { it.trim().toIntOrNull() }
            .distinct()
            .mapNotNull { number ->
                val name = names[number] ?: return@mapNotNull null
                mapOf(
                    "kind" to "quranSurah",
                    "id" to number,
                    "title" to "سورة $name",
                    "artist" to "",
                    "album" to "",
                    "durationMs" to 0,
                    "url" to base + String.format(java.util.Locale.US, "%03d", number) + ".mp3",
                    "art" to "",
                    "surah" to number,
                )
            }
    }

    // -- Internet Archive: free full-length audio ----------------------------

    private fun archiveSearch(query: String, page: Int): List<Map<String, Any?>> {
        if (query.isBlank()) return emptyList()
        return try {
            val q = java.net.URLEncoder.encode("mediatype:audio AND ($query)", "UTF-8")
            val url = "https://archive.org/advancedsearch.php?q=$q" +
                "&fl%5B%5D=identifier&fl%5B%5D=title&fl%5B%5D=creator&fl%5B%5D=year" +
                "&rows=30&page=${page.coerceAtLeast(1)}&output=json"
            val text = httpText(url) ?: return emptyList()
            val docs = JSONObject(text).optJSONObject("response")?.optJSONArray("docs")
                ?: return emptyList()
            (0 until docs.length()).mapNotNull { i ->
                val doc = docs.getJSONObject(i)
                val id = doc.optString("identifier")
                if (id.isEmpty()) {
                    null
                } else {
                    val creator = doc.opt("creator")?.let { value ->
                        if (value is JSONArray) value.optString(0) else value.toString()
                    }.orEmpty()
                    mapOf(
                        "kind" to "archiveItem",
                        "id" to id,
                        "title" to doc.optString("title").ifBlank { id },
                        "artist" to creator,
                        "album" to "",
                        "durationMs" to 0,
                        "url" to "",
                        "art" to "",
                        "year" to doc.optString("year"),
                    )
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun archiveFiles(identifier: String): List<Map<String, Any?>> {
        if (identifier.isBlank()) return emptyList()
        return try {
            val text = httpText(
                "https://archive.org/metadata/" +
                    java.net.URLEncoder.encode(identifier, "UTF-8"),
            ) ?: return emptyList()
            val files = JSONObject(text).optJSONArray("files") ?: return emptyList()
            (0 until files.length()).mapNotNull { i ->
                val file = files.getJSONObject(i)
                val format = file.optString("format")
                val playable = format.contains("MP3", true) ||
                    format.contains("FLAC", true) ||
                    format.contains("Ogg", true)
                if (!playable) return@mapNotNull null
                val name = file.optString("name")
                if (name.isEmpty()) return@mapNotNull null
                mapOf(
                    "kind" to "archiveFile",
                    "id" to name,
                    "title" to file.optString("title").ifBlank { name.substringBeforeLast('.') },
                    "artist" to file.optString("artist"),
                    "album" to identifier,
                    "durationMs" to ((file.optString("length").toDoubleOrNull() ?: 0.0) * 1000).toLong(),
                    "url" to "https://archive.org/download/$identifier/" + Uri.encode(name),
                    "art" to "",
                    "size" to file.optString("size"),
                )
            }.take(300)
        } catch (_: Exception) {
            emptyList()
        }
    }

    /** Small GET helper with short timeouts so a dead server never blocks the UI. */
    private fun httpText(url: String): String? {
        val conn = java.net.URL(url).openConnection() as java.net.HttpURLConnection
        conn.setRequestProperty(
            "User-Agent",
            "A-Music-Player (github.com/ahmedfdfathy0-crypto/a-music-player)",
        )
        conn.connectTimeout = 7000
        conn.readTimeout = 7000
        return try {
            if (conn.responseCode != 200) null else conn.inputStream.bufferedReader().readText()
        } finally {
            conn.disconnect()
        }
    }

    private fun fromLyricsOvh(title: String, artist: String): String? {
        return try {
            val url = "https://api.lyrics.ovh/v1/" +
                java.net.URLEncoder.encode(artist, "UTF-8") + "/" +
                java.net.URLEncoder.encode(title, "UTF-8")
            val conn = java.net.URL(url).openConnection() as java.net.HttpURLConnection
            conn.setRequestProperty("User-Agent", "A-Music-Player")
            conn.connectTimeout = 8000
            conn.readTimeout = 8000
            try {
                if (conn.responseCode != 200) return null
                JSONObject(conn.inputStream.bufferedReader().readText())
                    .optString("lyrics")
                    .ifBlank { null }
            } finally {
                conn.disconnect()
            }
        } catch (_: Exception) {
            null
        }
    }

    /** Reads embedded album art; returns null when the device has none. */
    private fun readAlbumArt(albumId: Long): ByteArray? {
        if (albumId <= 0) return null
        val uri = ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), albumId)
        return try {
            contentResolver.openInputStream(uri)?.use { it.readBytes() }
        } catch (_: Exception) {
            null
        }
    }

    /** Currently connected output: type and product name when the system exposes it. */
    private fun audioOutput(): Map<String, Any?> {
        return try {
            val am = getSystemService(android.media.AudioManager::class.java)
                ?: return mapOf("type" to "unknown", "name" to "")
            val devices = am.getDevices(android.media.AudioManager.GET_DEVICES_OUTPUTS)
            fun info(type: String, name: String) = mapOf("type" to type, "name" to name)
            devices.firstOrNull {
                it.type == android.media.AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                    it.type == android.media.AudioDeviceInfo.TYPE_BLUETOOTH_SCO
            }?.let { return info("bluetooth", it.productName?.toString() ?: "") }
            devices.firstOrNull { it.type == android.media.AudioDeviceInfo.TYPE_USB_HEADSET }
                ?.let { return info("usb", it.productName?.toString() ?: "") }
            devices.firstOrNull {
                it.type == android.media.AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                    it.type == android.media.AudioDeviceInfo.TYPE_WIRED_HEADSET
            }?.let { return info("wired", it.productName?.toString() ?: "") }
            info("speaker", "")
        } catch (_: Exception) {
            mapOf("type" to "unknown", "name" to "")
        }
    }

    /** Average artwork color, lifted so it stays readable on the black UI. */
    private fun readAlbumMood(albumId: Long): Int? {
        if (albumId <= 0) return null
        val uri = ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), albumId)
        return try {
            val bounds = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
            contentResolver.openInputStream(uri)?.use {
                android.graphics.BitmapFactory.decodeStream(it, null, bounds)
            }
            if (bounds.outWidth <= 0) return null
            var sample = 1
            while (bounds.outWidth / sample > 32) sample *= 2
            val options = android.graphics.BitmapFactory.Options().apply { inSampleSize = sample }
            val bitmap = contentResolver.openInputStream(uri)?.use {
                android.graphics.BitmapFactory.decodeStream(it, null, options)
            } ?: return null
            var r = 0L
            var g = 0L
            var b = 0L
            var count = 0
            for (y in 0 until bitmap.height) {
                for (x in 0 until bitmap.width) {
                    val c = bitmap.getPixel(x, y)
                    if (android.graphics.Color.alpha(c) < 40) continue
                    r += android.graphics.Color.red(c)
                    g += android.graphics.Color.green(c)
                    b += android.graphics.Color.blue(c)
                    count++
                }
            }
            bitmap.recycle()
            if (count == 0) return null
            val hsl = FloatArray(3)
            androidx.core.graphics.ColorUtils.colorToHSL(
                android.graphics.Color.rgb((r / count).toInt(), (g / count).toInt(), (b / count).toInt()),
                hsl,
            )
            hsl[1] = hsl[1].coerceIn(0.45f, 0.9f)
            hsl[2] = hsl[2].coerceIn(0.55f, 0.8f)
            androidx.core.graphics.ColorUtils.HSLToColor(hsl)
        } catch (_: Exception) {
            null
        }
    }
}
