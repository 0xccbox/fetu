package com.fetu.app

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.provider.Settings

/**
 * Быстрые действия вне приложения: плитка шторки, ярлыки иконки, виджет
 * рабочего стола и чипы выбора протокола в уведомлении.
 *
 * Остановка VPN работает напрямую в сервисе, переключение протокола при
 * живом движке Flutter идёт через [QuickActionReceiver] без всплытия UI,
 * а при холодном старте — через прозрачную [QuickActionActivity].
 */
object QuickActions {

    /** Переключить: включено → выключить, выключено → подключить. */
    const val ACTION_TOGGLE = "com.fetu.app.quick.TOGGLE"

    /** Подключиться к последнему выбранному серверу. */
    const val ACTION_CONNECT = "com.fetu.app.quick.CONNECT"

    /** Отключить VPN. */
    const val ACTION_DISCONNECT = "com.fetu.app.quick.DISCONNECT"

    /** Вернуть автоматический выбор канала у активного сервера. */
    const val ACTION_AUTO = "com.fetu.app.quick.AUTO"

    /** Переключить протокол активного сервера на указанный в [EXTRA_PROTOCOL]. */
    const val ACTION_PROTOCOL = "com.fetu.app.quick.PROTOCOL"

    /** Действие, с которым приложение будится быстрым действием. */
    const val ACTION_OPEN_QUICK = "com.fetu.app.quick.OPEN"

    private const val EXTRA_QUICK_TICKET = "quick_action_ticket"
    private val handoff = QuickActionHandoff(SystemClock::elapsedRealtime)

    /** Идентификатор протокола (`auto`, `hysteria2`, `anytls`, …). */
    const val EXTRA_PROTOCOL = "protocol"

    const val QUICK_CONNECT = "connect"
    const val QUICK_AUTO = "auto"
    const val QUICK_PROTOCOL_PREFIX = "protocol:"

    private const val REQUEST_TOGGLE = 4200
    private const val REQUEST_PROTOCOL_BASE = 4300

    /** Сколько ждём подъёма VPN после быстрого «Подключить», прежде чем снять индикацию. */
    private const val PENDING_CONNECT_TIMEOUT_MS = 20_000L

    @Volatile
    private var pendingConnectAt = 0L

    /** Помечает быстрое подключение как начатое и сразу перерисовывает плитку/виджет. */
    fun beginPendingConnect(context: Context): Boolean {
        val now = SystemClock.elapsedRealtime()
        if (isPendingConnect(now)) return false
        pendingConnectAt = now
        QuickAccess.onStateChanged(context)
        return true
    }

    /** Идёт ли сейчас быстрое подключение (включая холодный старт Flutter). */
    fun isPendingConnect(now: Long = SystemClock.elapsedRealtime()): Boolean {
        val startedAt = pendingConnectAt
        if (startedAt == 0L) return false
        val elapsed = now - startedAt
        return elapsed in 0 until PENDING_CONNECT_TIMEOUT_MS
    }

    /** Снимает индикацию быстрого подключения. */
    fun clearPendingConnect() {
        pendingConnectAt = 0L
    }

    /** Интент в [QuickActionActivity] для действия [action]. */
    fun intent(context: Context, action: String): Intent =
        Intent(context, QuickActionActivity::class.java).apply {
            this.action = action
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        }

    /** Действие виджета выполняется от имени Fetu. */
    fun pendingToggle(context: Context): PendingIntent = PendingIntent.getActivity(
        context,
        REQUEST_TOGGLE,
        intent(context, ACTION_TOGGLE),
        immutableFlags(),
    )

    /**
     * PendingIntent для чипа протокола в уведомлении.
     *
     * Когда Flutter-движок жив в памяти (`ShellChannelHandler.isAttached`),
     * используем BroadcastReceiver, чтобы шторка не закрывалась и UI не мигал;
     * иначе — прозрачную [QuickActionActivity] как фолбэк.
     */
    fun pendingProtocol(context: Context, slot: Int, protocolId: String): PendingIntent {
        val requestCode = REQUEST_PROTOCOL_BASE + slot
        if (ShellChannelHandler.isAttached) {
            val broadcastIntent = Intent(context, QuickActionReceiver::class.java).apply {
                action = ACTION_PROTOCOL
                putExtra(EXTRA_PROTOCOL, protocolId)
            }
            return PendingIntent.getBroadcast(context, requestCode, broadcastIntent, immutableFlags())
        }
        val activityIntent = intent(context, ACTION_PROTOCOL).apply {
            putExtra(EXTRA_PROTOCOL, protocolId)
        }
        return PendingIntent.getActivity(context, requestCode, activityIntent, immutableFlags())
    }

    /** Активен ли туннель (подключён или подключается). */
    fun isTunnelOn(): Boolean {
        val status = FetuVpnService.currentStatus
        return status == "connected" || status == "connecting"
    }

    /** Делегирует отключение Android при системной блокировке. */
    fun stopTunnel(context: Context) {
        clearPendingConnect()
        try {
            if (FetuVpnService.isSystemLockdownActive(context)) {
                val settings = Intent(Settings.ACTION_VPN_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(settings)
            } else {
                val stop = Intent(context, FetuVpnService::class.java).apply {
                    action = FetuVpnService.ACTION_DISCONNECT
                }
                context.startService(stop)
            }
        } catch (_: Exception) {
            // Сервис уже остановлен или экран VPN недоступен на устройстве.
        }
    }

    /** Запускает скрытый Flutter-хост для [quick] (`connect` / `auto` / `protocol:<id>`). */
    fun openApp(context: Context, quick: String) {
        val intent = Intent(context, QuickConnectActivity::class.java).apply {
            action = ACTION_OPEN_QUICK
            putExtra(EXTRA_QUICK_TICKET, handoff.issue(quick))
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        context.startActivity(intent)
    }

    /** Принимает только билет, выданный закрытым компонентом этого процесса. */
    fun consumeFrom(intent: Intent?): String? {
        if (intent?.action != ACTION_OPEN_QUICK) return null
        val ticket = runCatching { intent.getStringExtra(EXTRA_QUICK_TICKET) }.getOrNull()
        return handoff.take(ticket)
    }

    private fun immutableFlags(): Int = PendingIntent.FLAG_UPDATE_CURRENT or
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
}
