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

    /** status: idle | downloading | ready | error */
    @Volatile
    private var state: Map<String, Any?> = mapOf("status" to "idle", "progress" to 0)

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
        set(
            "status" to "downloading",
            "progress" to 0,
            "latest" to version,
            "error" to null,
            "apkPath" to null,
        )
        val app = context.applicationContext
        executor.execute {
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
                                val read = input.read(buffer)
                                if (read <= 0) break
                                output.write(buffer, 0, read)
                                downloaded += read
                                val percent = if (total > 0) ((downloaded * 100) / total).toInt() else -1
                                if (percent != lastPercent) {
                                    lastPercent = percent
                                    set("progress" to percent)
                                }
                            }
                        }
                    }
                    if (!temp.renameTo(target)) {
                        temp.copyTo(target, overwrite = true)
                        temp.delete()
                    }
                    // Keep only the freshly downloaded APK.
                    runCatching {
                        dir.listFiles()?.forEach { if (it != target) it.delete() }
                    }
                    set("status" to "ready", "progress" to 100, "apkPath" to target.absolutePath)
                } finally {
                    conn.disconnect()
                }
            } catch (e: Exception) {
                runCatching { temp.delete() }
                set("status" to "error", "error" to (e.message ?: "download failed"))
            }
        }
    }

    /** Opens the system installer for the downloaded APK. */
    fun install(context: Context): Map<String, Any?> {
        val path = state["apkPath"] as? String ?: return mapOf("error" to "no apk")
        val apk = File(path)
        if (!apk.exists()) return mapOf("error" to "apk missing")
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
