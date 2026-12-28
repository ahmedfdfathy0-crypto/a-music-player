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

    /** Parsed APK identity when the file is a readable APK of this package. */
    private fun apkInfo(context: Context, apk: File): Map<String, Any?>? {
        return try {
            val info = context.packageManager.getPackageArchiveInfo(apk.absolutePath, 0) ?: return null
            if (info.packageName != context.packageName) return null
            @Suppress("DEPRECATION")
            val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
            mapOf("versionName" to (info.versionName ?: ""), "versionCode" to code)
        } catch (_: Exception) {
            null
        }
    }

    /**
     * True only when the file is a readable APK of this package with a
     * versionCode newer than the installed build, so a corrupt or downgraded
     * file can never be offered for install.
     */
    private fun validate(context: Context, apk: File): Map<String, Any?>? {
        val info = apkInfo(context, apk) ?: return null
        val code = (info["versionCode"] as? Long) ?: 0L
        val current = (appVersion(context)["versionCode"] as? Long) ?: 0L
        return if (code > current) info else null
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

    // ------------------------------------------------------------ notifications

    private const val UPDATE_CHANNEL = "app_updates"
    private const val UPDATE_NOTIFICATION_ID = 2001

    private fun ensureChannel(context: Context) {
        val manager = context.getSystemService(android.app.NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(UPDATE_CHANNEL) == null) {
            val channel = android.app.NotificationChannel(
                UPDATE_CHANNEL,
                "Updates",
                android.app.NotificationManager.IMPORTANCE_LOW,
            ).apply { setShowBadge(false) }
            manager.createNotificationChannel(channel)
        }
    }

    private fun builder(context: Context): android.app.Notification.Builder? {
        val manager = context.getSystemService(android.app.NotificationManager::class.java) ?: return null
        if (!manager.areNotificationsEnabled()) return null
        ensureChannel(context)
        val open = android.app.PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE,
        )
        return android.app.Notification.Builder(context, UPDATE_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_a)
            .setColor(0xFFE10600.toInt())
            .setContentIntent(open)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
    }

    /** A new release was found: shows its changelog summary with a download action. */
    fun showAvailable(context: Context, version: String, summary: String, apkUrl: String) {
        val notification = builder(context) ?: return
        notification
            .setContentTitle("تحديث جديد متاح: v$version")
            .setContentText(summary)
            .setStyle(android.app.Notification.BigTextStyle().bigText(summary))
        if (apkUrl.isNotBlank()) {
            val download = android.app.PendingIntent.getService(
                context,
                1,
                Intent(context, PlaybackService::class.java)
                    .setAction(PlaybackService.ACTION_UPDATE_DOWNLOAD)
                    .putExtra("apk_url", apkUrl)
                    .putExtra("apk_version", version),
                android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE,
            )
            notification.addAction(
                android.app.Notification.Action.Builder(
                    android.graphics.drawable.Icon.createWithResource(context, android.R.drawable.stat_sys_download),
                    "تنزيل",
                    download,
                ).build(),
            )
        }
        runCatching {
            context.getSystemService(android.app.NotificationManager::class.java)
                ?.notify(UPDATE_NOTIFICATION_ID, notification.build())
        }
    }

    private fun showProgress(context: Context, percent: Int) {
        val notification = builder(context) ?: return
        notification
            .setContentTitle("جاري تنزيل التحديث")
            .setContentText("$percent%")
            .setProgress(100, percent, false)
        runCatching {
            context.getSystemService(android.app.NotificationManager::class.java)
                ?.notify(UPDATE_NOTIFICATION_ID, notification.build())
        }
    }

    /** The APK is downloaded: an install action opens the app and the system installer. */
    fun showReady(context: Context) {
        val notification = builder(context) ?: return
        val install = android.app.PendingIntent.getActivity(
            context,
            2,
            Intent(context, MainActivity::class.java)
                .putExtra(MainActivity.EXTRA_INSTALL_UPDATE, true)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE,
        )
        notification
            .setContentTitle("التحديث جاهز للتثبيت")
            .setContentText("اضغط «تثبيت» لإكمال التحديث")
            .addAction(
                android.app.Notification.Action.Builder(
                    android.graphics.drawable.Icon.createWithResource(context, android.R.drawable.stat_sys_download_done),
                    "تثبيت",
                    install,
                ).build(),
            )
        runCatching {
            context.getSystemService(android.app.NotificationManager::class.java)
                ?.notify(UPDATE_NOTIFICATION_ID, notification.build())
        }
    }

    fun cancelNotification(context: Context) {
        runCatching {
            context.getSystemService(android.app.NotificationManager::class.java)?.cancel(UPDATE_NOTIFICATION_ID)
        }
    }

    private fun abiAssetName(): String {        val abis = Build.SUPPORTED_ABIS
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
            val existing = if (temp.exists()) temp.length() else 0L
            if (existing > 0) conn.setRequestProperty("Range", "bytes=$existing-")
            try {
                if (conn.responseCode !in 200..299) {
                    // Stale partial range: drop it and retry from scratch once.
                    if (conn.responseCode == 416 && temp.exists()) {
                        temp.delete()
                        throw IllegalStateException("HTTP 416")
                    }
                    throw IllegalStateException("HTTP ${conn.responseCode}")
                }
                val resuming = existing > 0 && conn.responseCode == 206
                val total = (if (resuming) existing else 0L) + conn.contentLengthLong
                // Guard against runaway/mistaken downloads.
                if (total > 350L * 1024L * 1024L) throw IllegalStateException("APK too large")
                conn.inputStream.use { input ->
                    java.io.FileOutputStream(temp, resuming).use { output ->
                        val buffer = ByteArray(64 * 1024)
                        var downloaded = if (resuming) existing else 0L
                        var lastPercent = -1
                        var lastNotified = -1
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
                            if (percent >= 0 && percent % 10 == 0 && percent != lastNotified) {
                                lastNotified = percent
                                showProgress(app, percent)
                            }
                        }
                    }
                }
                if (cancelRequested) throw CancellationException("cancelled")
                if (!temp.renameTo(target)) {
                    temp.copyTo(target, overwrite = true)
                    temp.delete()
                }
                val parsed = apkInfo(app, target)
                if (parsed == null) {
                    runCatching { target.delete() }
                    throw IllegalStateException("corrupt APK")
                }
                val currentCode = (appVersion(app)["versionCode"] as? Long) ?: 0L
                if (((parsed["versionCode"] as? Long) ?: 0L) <= currentCode) {
                    // Not an error: the downloaded build is not newer than what is installed.
                    runCatching { target.delete() }
                    set(
                        "status" to "uptodate",
                        "progress" to 0,
                        "latest" to (parsed["versionName"] ?: version),
                        "apkPath" to null,
                        "error" to null,
                    )
                    return
                }
                // Keep only the freshly downloaded APK.
                runCatching {
                    dir.listFiles()?.forEach { if (it != target) it.delete() }
                }
                set(
                    "status" to "ready",
                    "progress" to 100,
                    "apkPath" to target.absolutePath,
                    "latest" to (parsed["versionName"] ?: version),
                    "error" to null,
                )
                showReady(app)
            } finally {
                conn.disconnect()
            }
        } catch (e: Exception) {
            // Keep the partial file on network errors so the next attempt resumes;
            // drop it when the user cancelled.
            if (cancelRequested) runCatching { temp.delete() }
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
        val parsed = apkInfo(context, apk)
        if (parsed == null) {
            runCatching { apk.delete() }
            set("status" to "idle", "apkPath" to null)
            return mapOf("error" to "corrupt APK")
        }
        val currentCode = (appVersion(context)["versionCode"] as? Long) ?: 0L
        if (((parsed["versionCode"] as? Long) ?: 0L) <= currentCode) {
            runCatching { apk.delete() }
            set("status" to "uptodate", "apkPath" to null)
            return mapOf("uptodate" to true)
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
