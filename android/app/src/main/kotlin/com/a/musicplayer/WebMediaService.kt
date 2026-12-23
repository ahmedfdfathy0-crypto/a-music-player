package com.a.musicplayer

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder

/**
 * Keeps the process in the foreground while the in-app WebView plays audio, so
 * the page keeps streaming after the user leaves the app or locks the screen.
 *
 * It deliberately does not own a MediaSession or audio focus: the WebView's
 * Chromium media session already talks to the system media controls, and a
 * second session would fight with the Media3 notification of the player. The
 * notification here only offers pause/resume of the page and a close action.
 */
class WebMediaService : Service() {
    companion object {
        private const val CHANNEL_ID = "web_browser_media"
        private const val NOTIFICATION_ID = 7301
        private const val ACTION_START = "com.a.musicplayer.action.WEB_MEDIA_START"
        private const val ACTION_UPDATE = "com.a.musicplayer.action.WEB_MEDIA_UPDATE"
        private const val ACTION_TOGGLE = "com.a.musicplayer.action.WEB_MEDIA_TOGGLE"
        private const val ACTION_STOP = "com.a.musicplayer.action.WEB_MEDIA_STOP"
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_SITE = "site"
        private const val EXTRA_PLAYING = "playing"

        /** The open browser screen, when there is one, receives transport commands. */
        @Volatile
        var commandListener: ((String) -> Unit)? = null

        @Volatile
        private var running = false

        fun start(context: Context, title: String, site: String) {
            val intent = Intent(context, WebMediaService::class.java)
                .setAction(ACTION_START)
                .putExtra(EXTRA_TITLE, title)
                .putExtra(EXTRA_SITE, site)
            if (Build.VERSION.SDK_INT >= 26) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun update(context: Context, title: String, playing: Boolean) {
            if (!running) return
            val intent = Intent(context, WebMediaService::class.java)
                .setAction(ACTION_UPDATE)
                .putExtra(EXTRA_TITLE, title)
                .putExtra(EXTRA_PLAYING, playing)
            context.startService(intent)
        }

        fun stop(context: Context) {
            if (!running) return
            context.startService(
                Intent(context, WebMediaService::class.java).setAction(ACTION_STOP),
            )
        }
    }

    private var title = ""
    private var site = ""
    private var playing = true
    private var foreground = false

    override fun onCreate() {
        super.onCreate()
        running = true
        if (Build.VERSION.SDK_INT >= 26) {
            val manager = getSystemService(NotificationManager::class.java)
            if (manager?.getNotificationChannel(CHANNEL_ID) == null) {
                manager?.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_ID,
                        "Web browser playback",
                        NotificationManager.IMPORTANCE_LOW,
                    ).apply { setShowBadge(false) },
                )
            }
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                title = intent.getStringExtra(EXTRA_TITLE).orEmpty()
                site = intent.getStringExtra(EXTRA_SITE).orEmpty()
                playing = true
                startForeground(NOTIFICATION_ID, buildNotification())
                foreground = true
            }
            ACTION_UPDATE -> {
                if (!foreground) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                title = intent.getStringExtra(EXTRA_TITLE) ?: title
                playing = intent.getBooleanExtra(EXTRA_PLAYING, playing)
                getSystemService(NotificationManager::class.java)
                    ?.notify(NOTIFICATION_ID, buildNotification())
            }
            ACTION_TOGGLE -> commandListener?.invoke("toggle")
            ACTION_STOP -> {
                commandListener?.invoke("pause")
                if (foreground) stopForeground(STOP_FOREGROUND_REMOVE)
                foreground = false
                stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    private fun buildNotification(): Notification {
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val toggle = PendingIntent.getService(
            this,
            1,
            Intent(this, WebMediaService::class.java).setAction(ACTION_TOGGLE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val close = PendingIntent.getService(
            this,
            2,
            Intent(this, WebMediaService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val icon = Icon.createWithResource(this, R.drawable.ic_stat_a)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_a)
            .setContentTitle(title.ifBlank { "A" })
            .setContentText(
                if (playing) {
                    if (site.isBlank()) "Playing in the browser" else "Playing from $site"
                } else {
                    "Paused"
                },
            )
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(
                Notification.Action.Builder(
                    icon,
                    if (playing) "Pause" else "Resume",
                    toggle,
                ).build(),
            )
            .addAction(Notification.Action.Builder(icon, "Close", close).build())
            .build()
    }

    override fun onDestroy() {
        running = false
        foreground = false
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
