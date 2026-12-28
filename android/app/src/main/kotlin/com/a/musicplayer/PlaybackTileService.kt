package com.a.musicplayer

import android.graphics.drawable.Icon
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** Quick Settings tile: play/pause without opening the app. */
class PlaybackTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        updateTile()
    }

    override fun onClick() {
        super.onClick()
        val service = PlaybackService.instance
        if (service != null) {
            service.togglePlay()
        } else {
            // Service not running: start it and ask it to resume/toggle.
            val intent = android.content.Intent(this, PlaybackService::class.java)
                .setAction(PlaybackService.ACTION_TOGGLE_PLAY)
            try {
                androidx.core.content.ContextCompat.startForegroundService(this, intent)
            } catch (_: Exception) {
                try { startService(intent) } catch (_: Exception) {}
            }
        }
        updateTile()
    }

    private fun updateTile() {
        val tile = qsTile ?: return
        val playing = PlaybackService.instance?.player?.isPlaying == true
        tile.state = if (playing) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.icon = Icon.createWithResource(this, R.drawable.ic_stat_a)
        tile.label = getString(R.string.app_name) + " · " + if (playing) "Playing" else "Paused"
        tile.updateTile()
    }
}
