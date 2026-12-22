package com.a.musicplayer

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/** Home-screen player card: current track and transport controls. */
class AWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_REFRESH = "com.a.musicplayer.action.WIDGET_REFRESH"

        fun refreshAll(context: Context) {
            // Widget refreshes happen from background callbacks: never crash the process.
            runCatching {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(ComponentName(context, AWidgetProvider::class.java))
                for (id in ids) manager.updateAppWidget(id, buildViews(context))
            }
        }

        private fun pending(context: Context, action: String, code: Int): PendingIntent =
            PendingIntent.getService(
                context,
                code,
                Intent(context, PlaybackService::class.java).setAction(action),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

        fun buildViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_player)
            val service = PlaybackService.instance
            val item = service?.player?.currentMediaItem
            val playing = service?.player?.isPlaying == true
            views.setTextViewText(
                R.id.widget_title,
                item?.mediaMetadata?.title?.toString() ?: "A",
            )
            views.setTextViewText(
                R.id.widget_artist,
                item?.mediaMetadata?.artist?.toString() ?: context.getString(R.string.app_name),
            )
            views.setImageViewResource(
                R.id.widget_play,
                if (playing) R.drawable.ic_shortcut_pause else R.drawable.ic_shortcut_play,
            )
            views.setOnClickPendingIntent(
                R.id.widget_play,
                pending(context, if (playing) PlaybackService.ACTION_PAUSE else PlaybackService.ACTION_PLAY, 10),
            )
            views.setOnClickPendingIntent(
                R.id.widget_prev,
                pending(context, PlaybackService.ACTION_PREVIOUS, 11),
            )
            views.setOnClickPendingIntent(
                R.id.widget_next,
                pending(context, PlaybackService.ACTION_NEXT, 12),
            )
            return views
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context))
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) refreshAll(context)
    }
}
