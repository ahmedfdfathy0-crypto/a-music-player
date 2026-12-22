package com.a.musicplayer

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.CancellationException
import java.util.concurrent.Executors

/**
 * In-app update pipeline: checks GitHub releases, downloads the APK matching
 * this device's ABI and hands it to the system installer.
 *
 * The final install always needs the user's confirmation on Android unless
 * the app is a device owner / system app; that is a platform rule, not a bug.
 */
object UpdateManager {
    private const val REPO_API =
        "https://api.github.com/repos/ahmedfdfathy0-crypto/a-music-player/releases/latest"
    private const val USER_AGENT = "A-Music-Player"
    private const val MAX_ATTEMPTS = 2

    /** status: idle | downloading | ready | error */
    @Volatile
    private var state: Map<String, Any?> = mapOf("status" to "idle", "progress" to 0)

    @Volatile
    private var cancelRequested = false

    @Volatile
    private var restored = false

    private val executor = Executors.newSingleThreadExecutor()

    fun currentState(): Map<String, Any?> = state

    private fun set(vararg pairs: Pair<String, Any?>) {
        state = state.toMutableMap().apply {
            for ((key, value) in pairs) put(key, value)
        }
    }

    fun appVersion(context: Context): Map<String, Any?> = try {
        val info = context.packageManager.getPackageInfo(context.packageName, 0)
        @Suppress("DEPRECATION")
        val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
        mapOf("versionName" to (info.versionName ?: ""), "versionCode" to code)
    } catch (_: Exception) {
        mapOf("versionName" to "", "versionCode" to 0L)
    }

    /**
     * After a process restart, an APK downloaded earlier is still on disk:
     * expose it as ready instead of downloading it again.
     */
    fun ensureRestored(context: Context) {
        if (restored) return
        restored = true
        if (state["status"] == "downloading") return
        val dir = File(context.filesDir, "updates")
        val apks = dir.listFiles()?.filter { it.name.endsWith(".apk") }.orEmpty()
        if (apks.isEmpty()) return
        val apk = apks.maxByOrNull { it.lastModified() } ?: return
        val info = validate(context, apk)
        if (info == null) {
            runCatching { apk.delete() }
            return
        }
        set(
            "status" to "ready",
            "progress" to 100,
            "apkPath" to apk.absolutePath,
            "latest" to (info["versionName"] ?: ""),
        )
    }

    /**
     * True only when the file is a readable APK of this package with a
     * versionCode newer than the installed build, so a corrupt or downgraded
     * file can never be offered for install.
     */
    private fun validate(context: Context, apk: File): Map<String, Any?>? {
        return try {
            val info = context.packageManager.getPackageArchiveInfo(apk.absolutePath, 0) ?: return null
            if (info.packageName != context.packageName) return null
            @Suppress("DEPRECATION")
            val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
            val current = (appVersion(context)["versionCode"] as? Long) ?: 0L
            if (code <= current) return null
            mapOf("versionName" to (info.versionName ?: ""), "versionCode" to code)
        } catch (_: Exception) {
            null
        }
    }

    /** Blocking network call: run it from a background thread. */
    fun checkForUpdate(context: Context): Map<String, Any?> {
        return try {
            val conn = URL(REPO_API).openConnection() as HttpURLConnection
            conn.setRequestProperty("Accept", "application/vnd.github+json")
            conn.setRequestProperty("User-Agent", USER_AGENT)
            conn.connectTimeout = 8000
            conn.readTimeout = 8000
            try {
                if (conn.responseCode != 200) return mapOf("error" to "HTTP ${conn.responseCode}")
                val json = JSONObject(conn.inputStream.bufferedReader().readText())
                val latest = json.optString("tag_name")
                val notes = json.optString("body")
                val page = json.optString("html_url")
                var apkUrl = ""
                var universal = ""
                json.optJSONArray("assets")?.let { assets ->
                    for (i in 0 until assets.length()) {
                        val asset = assets.getJSONObject(i)
                        val name = asset.optString("name")
                        val url = asset.optString("browser_download_url")
                        if (name == abiAssetName()) apkUrl = url
                        if (name == "app-release.apk") universal = url
                    }
                }
                if (apkUrl.isEmpty()) apkUrl = universal
                val current = appVersion(context)
                mapOf(
                    "latest" to latest,
                    "url" to page,
                    "notes" to notes,
                    "apkUrl" to apkUrl,
                    "currentVersion" to (current["versionName"] ?: ""),
                    "currentCode" to (current["versionCode"] ?: 0L),
                )
            } finally {
                conn.disconnect()
            }
        } catch (e: Exception) {
            mapOf("error" to (e.message ?: "network"))
        }
    }

    private fun abiAssetName(): String {
        val abis = Build.SUPPORTED_ABIS
        return when {
            abis.contains("arm64-v8a") -> "app-arm64-v8a-release.apk"
            abis.contains("armeabi-v7a") -> "app-armeabi-v7a-release.apk"
            abis.contains("x86_64") -> "app-x86_64-release.apk"
            else -> "app-release.apk"
        }
    }

    /** Downloads in the background; poll [currentState] for progress. */
    fun startDownload(context: Context, apkUrl: String, version: String) {
        if (state["status"] == "downloading") return
        cancelRequested = false
        restored = true
        set(
            "status" to "downloading",
            "progress" to 0,
            "downloadedBytes" to 0L,
            "totalBytes" to 0L,
            "latest" to version,
            "error" to null,
            "apkPath" to null,
        )
        val app = context.applicationContext
        executor.execute {
            var lastError = "download failed"
            for (attempt in 1..MAX_ATTEMPTS) {
                try {
                    downloadOnce(app, apkUrl, version)
                    return@execute
                } catch (e: Exception) {
                    lastError = e.message ?: "download failed"
                    if (cancelRequested || e is CancellationException) break
                    if (attempt < MAX_ATTEMPTS) runCatching { Thread.sleep(1500L) }
                }
            }
            set(
                "status" to if (cancelRequested) "idle" else "error",
                "error" to if (cancelRequested) null else lastError,
            )
        }
    }

    fun cancelDownload() {
        if (state["status"] == "downloading") cancelRequested = true
    }

    private fun downloadOnce(app: Context, apkUrl: String, version: String) {
        val dir = File(app.filesDir, "updates").apply { mkdirs() }
        val safeVersion = version.replace(Regex("[^0-9A-Za-z._-]"), "_").ifEmpty { "latest" }
        val target = File(dir, "A-$safeVersion.apk")
        val temp = File(dir, "A-$safeVersion.apk.part")
        try {
            val conn = URL(apkUrl).openConnection() as HttpURLConnection
            conn.instanceFollowRedirects = true
            conn.setRequestProperty("User-Agent", USER_AGENT)
            conn.connectTimeout = 15000
            conn.readTimeout = 30000
            try {
                if (conn.responseCode !in 200..299) {
                    throw IllegalStateException("HTTP ${conn.responseCode}")
                }
                val total = conn.contentLengthLong
                conn.inputStream.use { input ->
                    temp.outputStream().use { output ->
                        val buffer = ByteArray(64 * 1024)
                        var downloaded = 0L
                        var lastPercent = -1
                        while (true) {
                            if (cancelRequested) throw CancellationException("cancelled")
                            val read = input.read(buffer)
                            if (read <= 0) break
                            output.write(buffer, 0, read)
                            downloaded += read
                            val percent = if (total > 0) ((downloaded * 100) / total).toInt() else -1
                            if (percent != lastPercent) {
                                lastPercent = percent
                                set(
                                    "progress" to percent,
                                    "downloadedBytes" to downloaded,
                                    "totalBytes" to if (total > 0) total else 0L,
                                )
                            }
                        }
                    }
                }
                if (cancelRequested) throw CancellationException("cancelled")
                if (!temp.renameTo(target)) {
                    temp.copyTo(target, overwrite = true)
                    temp.delete()
                }
                val info = validate(app, target)
                    ?: throw IllegalStateException("invalid APK or already installed")
                // Keep only the freshly downloaded APK.
                runCatching {
                    dir.listFiles()?.forEach { if (it != target) it.delete() }
                }
                set(
                    "status" to "ready",
                    "progress" to 100,
                    "apkPath" to target.absolutePath,
                    "latest" to (info["versionName"] ?: version),
                    "error" to null,
                )
            } finally {
                conn.disconnect()
            }
        } catch (e: Exception) {
            runCatching { temp.delete() }
            throw e
        }
    }

    /** Opens the system installer for the downloaded APK. */
    fun install(context: Context): Map<String, Any?> {
        ensureRestored(context)
        val path = state["apkPath"] as? String ?: return mapOf("error" to "no apk")
        val apk = File(path)
        if (!apk.exists()) {
            set("status" to "idle", "apkPath" to null)
            return mapOf("error" to "apk missing")
        }
        if (validate(context, apk) == null) {
            runCatching { apk.delete() }
            set("status" to "idle", "apkPath" to null)
            return mapOf("error" to "invalid or already installed")
        }
        if (Build.VERSION.SDK_INT >= 26 && !context.packageManager.canRequestPackageInstalls()) {
            runCatching {
                context.startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:${context.packageName}"),
                    ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
            }
            return mapOf("needsPermission" to true)
        }
        return try {
            val uri = FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                apk,
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            mapOf("started" to true)
        } catch (e: Exception) {
            mapOf("error" to (e.message ?: "install failed"))
        }
    }
}
