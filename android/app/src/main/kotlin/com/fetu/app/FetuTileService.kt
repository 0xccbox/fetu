package com.fetu.app

import android.app.PendingIntent
import android.content.Context
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Handler
import android.os.Looper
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

    /** Плитка сейчас слушает панель быстрых настроек. */
    private var listening = false

    /** Нажатие до готовности панели: запускаем, как только придёт onStartListening. */
    private var pendingAction: String? = null

    override fun onTileAdded() {
        super.onTileAdded()
        markTileAdded(this, true)
    }

    override fun onTileRemoved() {
        super.onTileRemoved()
        pendingAction = null
        markTileAdded(this, false)
    }

    override fun onStartListening() {
        super.onStartListening()
        listening = true
        activeTile = this
        markTileAdded(this, true)
        pendingAction?.let { action ->
            pendingAction = null
            openAction(action)
        }
        refreshTile()
    }

    override fun onStopListening() {
        listening = false
        if (activeTile === this) activeTile = null
        super.onStopListening()
    }

    override fun onClick() {
        super.onClick()
        val active = QuickActions.isTunnelOn()
        if (active && !FetuVpnService.isSystemLockdownActive(this)) {
            pendingAction = null
            QuickActions.stopTunnel(this)
            refreshTile()
        } else {
            val action = if (active) QuickActions.ACTION_DISCONNECT else QuickActions.ACTION_CONNECT
            if (listening) {
                openAction(action)
            } else {
                // На холодном старте SystemUI может вызвать onClick до onStartListening.
                pendingAction = action
            }
        }
    }

    private fun openAction(action: String) {
        val intent = QuickActions.intent(this, action)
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
        val connecting = status == "connecting" || QuickActions.isPendingConnect()
        if (!listening) return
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

    companion object {
        private const val PREFS = "fetu_shell_prefs"
        private const val KEY_TILE_ADDED = "quick_tile_added"

        @Volatile
        private var activeTile: FetuTileService? = null
        private val mainHandler = Handler(Looper.getMainLooper())

        /** Обновляет уже видимую плитку: requestListeningState не будит слушающую плитку. */
        fun refreshActiveTile() {
            if (activeTile == null) return
            mainHandler.post {
                activeTile?.takeIf { it.listening }?.refreshTile()
            }
        }

        /** Была ли плитка добавлена в быстрые настройки. */
        fun isTileAdded(context: Context): Boolean {
            return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getBoolean(KEY_TILE_ADDED, false)
        }

        /** Сохраняет факт добавления или удаления плитки быстрых настроек. */
        fun markTileAdded(context: Context, added: Boolean) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_TILE_ADDED, added)
                .apply()
        }
    }
}
