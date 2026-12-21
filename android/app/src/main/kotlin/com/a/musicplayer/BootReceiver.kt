package com.a.musicplayer

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Optional: start the player and resume the last queue after a reboot. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED &&
            intent.action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) return
        val prefs = context.getSharedPreferences("a_settings", Context.MODE_PRIVATE)
        if (!prefs.getBoolean("start_on_boot", false)) return
        val service = Intent(context, PlaybackService::class.java)
            .setAction(PlaybackService.ACTION_RESUME_LAST)
        try {
            context.startForegroundService(service)
        } catch (_: Exception) {
            try {
                context.startService(service)
            } catch (_: Exception) {
            }
        }
    }
}
