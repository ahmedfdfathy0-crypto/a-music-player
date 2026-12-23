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
            0xFF00C853.toInt(), 0xFFAEEA00.toInt(), 0xFFFFD600.toInt(), 0xFFFF9100.toInt(),
            0xFF1DE9B6.toInt(), 0xFF2979FF.toInt(), 0xFF536DFE.toInt(), 0xFFAA00FF.toInt(),
            0xFFFF4081.toInt(), 0xFFB0BEC5.toInt(), 0xFFFFFFFF.toInt(), 0xFFFF7043.toInt(),
            // Must mirror AppSettings.accents in lib/main.dart.
            0xFFFF5252.toInt(), 0xFFFF80AB.toInt(), 0xFFB2FF59.toInt(), 0xFF64FFDA.toInt(),
            0xFF40C4FF.toInt(), 0xFF82B1FF.toInt(), 0xFFE040FB.toInt(), 0xFFEA80FC.toInt(),
            0xFFFFAB40.toInt(), 0xFF90A4AE.toInt(),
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
            .addAction(action(R.drawable.ic_shortcut_prev, "السابق", 1, PlaybackService.ACTION_PREVIOUS))
            .addAction(
                action(
                    if (playing) R.drawable.ic_shortcut_pause else R.drawable.ic_shortcut_play,
                    if (playing) "إيقاف" else "تشغيل",
                    2,
                    if (playing) PlaybackService.ACTION_PAUSE else PlaybackService.ACTION_PLAY,
                ),
            )
            .addAction(action(R.drawable.ic_shortcut_next, "التالي", 3, PlaybackService.ACTION_NEXT))
            .addAction(
                action(
                    if (isFavorite()) R.drawable.ic_shortcut_favorite else R.drawable.ic_shortcut_favorite_border,
                    "المفضلة",
                    6,
                    PlaybackService.ACTION_FAVORITE,
                ),
            )
            .addAction(action(R.drawable.ic_shortcut_close, "إغلاق", 7, PlaybackService.ACTION_CLOSE))
        largeArtwork()?.let { builder.setLargeIcon(it) }
        if (token != null) {
            builder.setStyle(
                Notification.MediaStyle()
                    .setMediaSession(token)
                    .setShowActionsInCompactView(0, 1, 2),
            )
        }
        return MediaNotification(NOTIFICATION_ID, builder.build())
    }

    private fun isFavorite(): Boolean {
        val id = player.currentMediaItem?.mediaId ?: return false
        val prefs = context.getSharedPreferences("a_settings", Context.MODE_PRIVATE)
        return (prefs.getStringSet("favorites", emptySet()) ?: emptySet()).contains(id)
    }

    private var lastArtKey: String? = null
    private var lastArt: android.graphics.Bitmap? = null

    private fun largeArtwork(): android.graphics.Bitmap? {
        val uri = player.currentMediaItem?.mediaMetadata?.artworkUri ?: return null
        val key = uri.toString()
        if (key == lastArtKey) return lastArt
        val bitmap = try {
            val bounds = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
            context.contentResolver.openInputStream(uri)?.use {
                android.graphics.BitmapFactory.decodeStream(it, null, bounds)
            }
                if (bounds.outWidth <= 0) return null
                var sample = 1
                val maxSide = maxOf(bounds.outWidth, bounds.outHeight)
                while (maxSide / sample > 512) sample *= 2
                val options = android.graphics.BitmapFactory.Options().apply { inSampleSize = sample }
                context.contentResolver.openInputStream(uri)?.use {
                    android.graphics.BitmapFactory.decodeStream(it, null, options)
                }
            } catch (_: Throwable) {
                // Includes OutOfMemoryError: a broken cover must never crash playback.
                null
            }
        lastArtKey = key
        lastArt = bitmap
        return bitmap
    }

    override fun handleCustomCommand(session: MediaSession, action: String, extras: Bundle): Boolean = false

    /** Media3 1.11 asks the provider for the channel it should post on. */
    override fun getNotificationChannelInfo(): MediaNotification.Provider.NotificationChannelInfo =
        MediaNotification.Provider.NotificationChannelInfo(
            CHANNEL_ID,
            context.getString(R.string.notification_channel_name),
        )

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
