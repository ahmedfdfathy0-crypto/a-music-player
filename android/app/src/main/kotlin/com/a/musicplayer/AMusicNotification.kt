package com.a.musicplayer

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Bundle
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.session.CommandButton
import androidx.media3.session.MediaNotification
import androidx.media3.session.MediaSession
import com.google.common.collect.ImmutableList

/**
 * Black notification with the app's accent color, following the theme picked
 * in Settings. Uses the platform MediaStyle so no extra support library is
 * needed on minSdk 24.
 */
@UnstableApi
class AMusicNotificationProvider(
    private val context: Context,
    private val player: Player,
) : MediaNotification.Provider {

    companion object {
        const val CHANNEL_ID = "a_playback_v2"
        const val NOTIFICATION_ID = 1001

        // Mirrors AppSettings.accents in lib/main.dart.
        private val ACCENTS = intArrayOf(
            0xFFE10600.toInt(), 0xFFFF3B30.toInt(), 0xFFFF6B00.toInt(), 0xFFFF1744.toInt(),
            0xFFE91E63.toInt(), 0xFFB388FF.toInt(), 0xFF00E5FF.toInt(), 0xFFFFB300.toInt(),
        )

        fun accentColor(context: Context): Int {
            val prefs = context.getSharedPreferences("a_settings", Context.MODE_PRIVATE)
            val index = prefs.getInt("theme_accent", 0).coerceIn(0, ACCENTS.size - 1)
            return ACCENTS[index]
        }
    }

    private val accent: Int get() = accentColor(context)

    override fun createNotification(
        mediaSession: MediaSession,
        mediaButtonPreferences: ImmutableList<CommandButton>,
        actionFactory: MediaNotification.ActionFactory,
        onNotificationChangedCallback: MediaNotification.Provider.Callback,
    ): MediaNotification {
        ensureChannel()
        val token = mediaSession.platformToken as? android.media.session.MediaSession.Token
        val metadata = player.mediaMetadata
        val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val contentIntent = launchIntent?.let {
            PendingIntent.getActivity(
                context, 0, it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val playing = player.isPlaying
        val builder = Notification.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_a)
            .setColor(accent)
            .setContentTitle(metadata.title?.toString() ?: "A")
            .setContentText(metadata.artist?.toString() ?: "")
            .setContentIntent(contentIntent)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setShowWhen(false)
            .setOnlyAlertOnce(true)
            .setOngoing(playing)
            .addAction(action(R.drawable.ic_shortcut_play, "السابق", 1, PlaybackService.ACTION_PREVIOUS))
            .addAction(action(R.drawable.ic_shortcut_rewind, "‏-10 ثوانٍ", 4, PlaybackService.ACTION_REWIND))
            .addAction(
                action(
                    if (playing) R.drawable.ic_shortcut_pause else R.drawable.ic_shortcut_play,
                    if (playing) "إيقاف" else "تشغيل",
                    2,
                    if (playing) PlaybackService.ACTION_PAUSE else PlaybackService.ACTION_PLAY,
                ),
            )
            .addAction(action(R.drawable.ic_shortcut_forward, "‏+10 ثوانٍ", 5, PlaybackService.ACTION_FORWARD))
            .addAction(action(R.drawable.ic_shortcut_play, "التالي", 3, PlaybackService.ACTION_NEXT))
        if (token != null) {
            builder.setStyle(
                Notification.MediaStyle()
                    .setMediaSession(token)
                    .setShowActionsInCompactView(0, 2, 4),
            )
        }
        return MediaNotification(NOTIFICATION_ID, builder.build())
    }

    override fun handleCustomCommand(session: MediaSession, action: String, extras: Bundle): Boolean = false

    private fun action(iconRes: Int, title: String, requestCode: Int, actionName: String): Notification.Action {
        val intent = Intent(context, PlaybackService::class.java).setAction(actionName)
        val pending = PendingIntent.getService(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Action.Builder(Icon.createWithResource(context, iconRes), title, pending).build()
    }

    private fun ensureChannel() {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (manager.getNotificationChannel(CHANNEL_ID) == null) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                context.getString(R.string.notification_channel_name),
                NotificationManager.IMPORTANCE_LOW,
            )
            channel.setShowBadge(false)
            manager.createNotificationChannel(channel)
        }
    }
}
