package com.fetu.app

import android.app.PendingIntent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.annotation.RequiresApi

/**
 * Плитка быстрых настроек: включить или выключить VPN одним нажатием.
 *
 * Включено — плитка активна и показывает имя сервера, нажатие отключает VPN
 * прямо в сервисе. Выключено — нажатие будит приложение, которое подключает
 * последний выбранный сервер и сразу сворачивается.
 */
@RequiresApi(Build.VERSION_CODES.N)
class FetuTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        refreshTile()
    }

    override fun onClick() {
        super.onClick()
        if (QuickActions.isTunnelOn()) {
            QuickActions.stopTunnel(this)
            refreshTile()
        } else {
            openApp()
        }
    }

    private fun openApp() {
        val intent = QuickActions.intent(this, QuickActions.ACTION_CONNECT)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val pending = PendingIntent.getActivity(
                this,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            startActivityAndCollapse(pending)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }

    private fun refreshTile() {
        val tile = qsTile ?: return
        val status = FetuVpnService.currentStatus
        val on = status == "connected"
        val connecting = status == "connecting"
        tile.state = if (on || connecting) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = getString(R.string.tile_label)
        tile.icon = Icon.createWithResource(this, R.drawable.ic_stat_vpn)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = when {
                on -> FetuVpnService.activeNodeName.ifBlank { getString(R.string.tile_state_on) }
                connecting -> getString(R.string.tile_state_connecting)
                else -> getString(R.string.tile_state_off)
            }
        }
        tile.updateTile()
    }
}
