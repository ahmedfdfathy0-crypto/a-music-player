package com.a.musicplayer

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Downloads a direct audio URL (podcast, internet archive, CC music...) into
 * the phone's Music library so it appears in the app after a rescan.
 *
 * Only direct audio files are supported: extracting from YouTube/Spotify
 * violates their terms and copyright, so it is deliberately not implemented.
 */
object AudioDownloader {
    @Volatile
    private var state: Map<String, Any?> = mapOf("status" to "idle", "progress" to 0)

    private val executor = Executors.newSingleThreadExecutor()

    @Volatile
    private var cancelRequested = false

    fun state(): Map<String, Any?> = state

    fun cancel() {
        if (state["status"] == "downloading") cancelRequested = true
    }

    private fun set(vararg pairs: Pair<String, Any?>) {
        state = state.toMutableMap().apply { for ((k, v) in pairs) put(k, v) }
    }

    fun start(context: Context, url: String, title: String, cookie: String? = null) {
        if (state["status"] == "downloading") return
        cancelRequested = false
        set("status" to "downloading", "progress" to 0, "title" to title, "error" to null)
        val app = context.applicationContext
        executor.execute {
            try {
                download(app, url, title, cookie)
            } catch (e: java.util.concurrent.CancellationException) {
                set("status" to "idle", "progress" to 0)
            } catch (e: Exception) {
                set("status" to "error", "error" to (e.message ?: "download failed"))
            }
        }
    }

    private fun download(app: Context, url: String, title: String, cookie: String?) {
        val conn = URL(url).openConnection() as HttpURLConnection
        conn.instanceFollowRedirects = true
        conn.setRequestProperty("User-Agent", "A-Music-Player")
        if (!cookie.isNullOrBlank()) conn.setRequestProperty("Cookie", cookie)
        conn.connectTimeout = 15000
        conn.readTimeout = 30000
        try {
            if (conn.responseCode !in 200..299) throw IllegalStateException("HTTP ${conn.responseCode}")
            val contentType = conn.contentType ?: ""
            val ext = guessExtension(url, contentType)
            val rawName = title.ifBlank { url.substringAfterLast('/').substringBefore('?') }
            val name = sanitize(rawName.ifBlank { "audio" }) + "." + ext
            val total = conn.contentLengthLong
            if (Build.VERSION.SDK_INT >= 29) {
                val resolver = app.contentResolver
                val values = ContentValues().apply {
                    put(MediaStore.Audio.Media.DISPLAY_NAME, name)
                    put(MediaStore.Audio.Media.MIME_TYPE, mimeFor(ext))
                    put(MediaStore.Audio.Media.RELATIVE_PATH, Environment.DIRECTORY_MUSIC + "/A")
                    put(MediaStore.Audio.Media.IS_PENDING, 1)
                }
                val uri = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
                    ?: throw IllegalStateException("cannot create file")
                try {
                    conn.inputStream.use { input ->
                        resolver.openOutputStream(uri)?.use { output ->
                            copy(input, output, total)
                        } ?: throw IllegalStateException("cannot open output")
                    }
                    values.clear()
                    values.put(MediaStore.Audio.Media.IS_PENDING, 0)
                    resolver.update(uri, values, null, null)
                } catch (e: Exception) {
                    runCatching { resolver.delete(uri, null, null) }
                    throw e
                }
            } else {
                // Legacy storage: app-specific folder needs no permission and is
                // still visible to the user through the file manager.
                val dir = File(app.getExternalFilesDir(Environment.DIRECTORY_MUSIC), "A").apply { mkdirs() }
                val file = File(dir, name)
                conn.inputStream.use { input -> file.outputStream().use { output -> copy(input, output, total) } }
                MediaScannerConnection.scanFile(app, arrayOf(file.absolutePath), null, null)
            }
            set("status" to "done", "progress" to 100, "savedName" to name)
        } finally {
            conn.disconnect()
        }
    }

    private fun copy(input: java.io.InputStream, output: java.io.OutputStream, total: Long) {
        val buffer = ByteArray(64 * 1024)
        var done = 0L
        var lastPercent = -1
        while (true) {
            if (cancelRequested) throw java.util.concurrent.CancellationException("cancelled")
            val read = input.read(buffer)
            if (read <= 0) break
            output.write(buffer, 0, read)
            done += read
            val percent = if (total > 0) ((done * 100) / total).toInt() else -1
            if (percent != lastPercent) {
                lastPercent = percent
                set("progress" to percent, "downloadedBytes" to done, "totalBytes" to total)
            }
        }
    }

    private fun sanitize(name: String): String =
        name.replace(Regex("[^0-9A-Za-z\\u0600-\\u06FF ._-]"), "_").take(80).trim().ifEmpty { "audio" }

    private fun guessExtension(url: String, contentType: String): String {
        val path = url.substringBefore('?').substringAfterLast('/')
        val ext = path.substringAfterLast('.', "").lowercase()
        if (ext in setOf("mp3", "m4a", "aac", "ogg", "opus", "flac", "wav")) return ext
        return when {
            contentType.contains("mpeg") -> "mp3"
            contentType.contains("mp4") || contentType.contains("aac") -> "m4a"
            contentType.contains("ogg") -> "ogg"
            contentType.contains("flac") -> "flac"
            contentType.contains("wav") -> "wav"
            else -> "mp3"
        }
    }

    private fun mimeFor(ext: String): String = when (ext) {
        "m4a", "aac" -> "audio/mp4"
        "ogg", "opus" -> "audio/ogg"
        "flac" -> "audio/flac"
        "wav" -> "audio/wav"
        else -> "audio/mpeg"
    }
}
