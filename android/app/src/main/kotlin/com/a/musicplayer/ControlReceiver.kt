package com.a.musicplayer

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Automation hook (Tasker, MacroDroid, adb):
 *
 *   adb shell am broadcast -a com.a.musicplayer.CONTROL --es command next
 *
 * Supported commands: play, pause, toggle, next, prev, bass_up, bass_down,
 * spatial, eq, shuffle, repeat, sleep_15, sleep_30, sleep_60, sleep_off,
 * sleep_track.
 */
class ControlReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != "com.a.musicplayer.CONTROL") return
        val service = PlaybackService.instance
        if (service == null) {
            // Start the service for start-style commands; others need a running session.
            val cmd = intent.getStringExtra("command")?.lowercase()
            if (cmd == "play" || cmd == "toggle") {
                val start = Intent(context, PlaybackService::class.java)
                    .setAction(PlaybackService.ACTION_TOGGLE_PLAY)
                try { context.startForegroundService(start) } catch (_: Exception) {
                    try { context.startService(start) } catch (_: Exception) {}
                }
            }
            return
        }
        val player = service.player
        when (intent.getStringExtra("command")?.lowercase()) {
            "play" -> if (!player.isPlaying) service.togglePlay()
            "pause" -> if (player.isPlaying) service.togglePlay()
            "toggle" -> service.togglePlay()
            "next" -> if (player.hasNextMediaItem()) player.seekToNextMediaItem()
            "prev" -> if (player.hasPreviousMediaItem()) player.seekToPreviousMediaItem()
            "bass_up" -> service.nudgeBass(0.25f)
            "bass_down" -> service.nudgeBass(-0.25f)
            "spatial" -> service.toggleSpatial()
            "eq" -> service.toggleEqualizer()
            "shuffle" -> service.toggleShuffle()
            "repeat" -> service.cycleRepeatMode()
            "sleep_15" -> service.setSleepTimer(15, false)
            "sleep_30" -> service.setSleepTimer(30, false)
            "sleep_60" -> service.setSleepTimer(60, false)
            "sleep_off" -> service.setSleepTimer(0, false)
            "sleep_track" -> service.setSleepTimer(0, true)
        }
    }
}
