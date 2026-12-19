package com.a.musicplayer

import android.Manifest
import android.content.ContentUris
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val playerChannelName = "com.a.musicplayer/player"
    private val dspChannelName = "com.a.musicplayer/dsp"
    private val requestCode = 4107
    private var pendingTrackResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startService(android.content.Intent(this, PlaybackService::class.java))
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, playerChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "getTracks" -> withAudioPermission(result)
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
                        service.setSleepTimer(minutes, endOfTrack)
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
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, dspChannelName).setMethodCallHandler { call, result ->
            val service = PlaybackService.instance
            when (call.method) {
                "getDspState" -> result.success(service?.dspState() ?: mapOf(
                    "processed" to false, "mode" to "airpods", "bassTier" to 0,
                    "clarity" to 0.35, "spatial" to false, "speed" to 1.0, "lockPitch" to true,
                ))
                "setDsp" -> {
                    if (service == null) {
                        result.error("PLAYER_NOT_READY", "Audio service is starting.", null)
                    } else {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                        val current = service.dspState()
                        service.updateDsp(
                            processed = args["processed"] as? Boolean ?: current["processed"] as Boolean,
                            mode = args["mode"] as? String ?: current["mode"] as String,
                            bassTier = (args["bassTier"] as? Number)?.toInt() ?: current["bassTier"] as Int,
                            clarity = (args["clarity"] as? Number)?.toFloat() ?: (current["clarity"] as Double).toFloat(),
                            spatial = args["spatial"] as? Boolean ?: current["spatial"] as Boolean,
                        )
                        result.success(service.dspState())
                    }
                }
                "setPlayback" -> {
                    if (service == null) {
                        result.error("PLAYER_NOT_READY", "Audio service is starting.", null)
                    } else {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                        val current = service.dspState()
                        val speed = (args["speed"] as? Number)?.toFloat() ?: (current["speed"] as Double).toFloat()
                        val lockPitch = args["lockPitch"] as? Boolean ?: current["lockPitch"] as Boolean
                        service.updatePlaybackSpeed(speed, lockPitch)
                        result.success(service.dspState())
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun audioPermission(): String = if (Build.VERSION.SDK_INT >= 33) {
        Manifest.permission.READ_MEDIA_AUDIO
    } else {
        Manifest.permission.READ_EXTERNAL_STORAGE
    }

    private fun withAudioPermission(result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(this, audioPermission()) == PackageManager.PERMISSION_GRANTED) {
            result.success(scanAudio())
            return
        }
        if (pendingTrackResult != null) {
            result.error("PERMISSION_PENDING", "Audio permission request is already in progress.", null)
            return
        }
        pendingTrackResult = result
        val requested = mutableListOf(audioPermission())
        if (Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requested.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        requestPermissions(requested.toTypedArray(), requestCode)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != this.requestCode) return
        val result = pendingTrackResult ?: return
        pendingTrackResult = null
        if (ContextCompat.checkSelfPermission(this, audioPermission()) == PackageManager.PERMISSION_GRANTED) {
            result.success(scanAudio())
        } else {
            result.error("AUDIO_PERMISSION_DENIED", "Allow audio access to scan music stored on this device.", null)
        }
    }

    private fun scanAudio(): List<Map<String, Any?>> {
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val baseProjection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.MIME_TYPE,
        )
        // MediaStore's BITRATE column is available from Android 11 (API 30).
        val hasBitrateColumn = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
        val projection = if (hasBitrateColumn) baseProjection + MediaStore.Audio.Media.BITRATE else baseProjection
        val rows = mutableListOf<Map<String, Any?>>()
        val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} >= ?"
        val selectionArgs = arrayOf("30000")
        val sortOrder = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"
        val cursor = if (hasBitrateColumn) {
            try {
                contentResolver.query(collection, projection, selection, selectionArgs, sortOrder)
            } catch (_: IllegalArgumentException) {
                null
            } ?: contentResolver.query(collection, baseProjection, selection, selectionArgs, sortOrder)
        } else {
            contentResolver.query(collection, baseProjection, selection, selectionArgs, sortOrder)
        } ?: return rows
        cursor.use {
            val idCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val durationCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val mimeTypeCol = it.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
            val bitrateCol = if (hasBitrateColumn) it.getColumnIndex(MediaStore.Audio.Media.BITRATE) else -1
            while (it.moveToNext()) {
                val audioId = it.getLong(idCol)
                val uri = ContentUris.withAppendedId(collection, audioId).toString()
                rows.add(mapOf(
                    "id" to uri,
                    "uri" to uri,
                    "title" to it.getString(titleCol).orEmpty(),
                    "artist" to it.getString(artistCol).orEmpty(),
                    "album" to it.getString(albumCol).orEmpty(),
                    "durationMs" to it.getLong(durationCol),
                    "mimeType" to if (mimeTypeCol >= 0) it.getString(mimeTypeCol).orEmpty() else "",
                    "bitrateBps" to if (bitrateCol >= 0 && !it.isNull(bitrateCol)) it.getLong(bitrateCol) else 0L,
                ))
            }
        }
        return rows
    }
}
