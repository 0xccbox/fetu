package com.fetu.app

import android.content.Context
import android.content.BroadcastReceiver
import android.content.IntentFilter
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import com.fetu.app.notification.TrafficAccumulator
import com.fetu.app.notification.TunnelNotificationFactory
import com.fetu.app.notification.TunnelNotificationPresenter
import com.fetu.app.tunnel.singbox.LibboxSingBoxEngine
import com.fetu.app.tunnel.SingBoxEngine
import com.fetu.app.tunnel.singbox.SingBoxEngineFactory
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference

/**
 * Android VpnService с интегрированным нативным ядром sing-box (libbox 1.14+).
 *
 * С libbox 1.14 жизненным циклом ядра управляет CommandServer:
 * `startOrReloadService` запускает конфиг или перезагружает его без
 * отдельного BoxService-объекта, `closeService` останавливает ядро.
 *
 * Инварианты надёжности:
 * - неудачный reload НЕ останавливает туннель: сначала пробуем вернуть
 *   последний рабочий конфиг, и только при полном отказе гасим сервис;
 * - результат reload сообщается Flutter через [onReloadResult], чтобы
 *   Dart-откат (Zero-Drop Live Reload) срабатывал по факту, а не мгновенно;
 * - последний рабочий конфиг сохраняется в зашифрованном [TunnelConfigVault]
 *   и переживает смерть процесса (START_STICKY), Always-on и reboot;
 * - после самоостановки ядра сервис остаётся живым со статусом «error»,
 *   чтобы failover мог переключить канал через reload без UI.
 */
class FetuVpnService : VpnService() {

    private var singBoxEngine: SingBoxEngine? = null
    private var tunPfd: ParcelFileDescriptor? = null
    private var configVault: TunnelConfigVault? = null
    private var receivedStartCommand = false

    @Volatile
    private var restoreStartId: Int = 0

    @Volatile
    private var activeReloadId: String? = null

    // Сервис владеет дескриптором. Запоминаем MTU только для полного TUN Kill Switch.
    private var fullTunMtu: Int? = null
    @Volatile
    private var killSwitchHolding = false
    /** Объём трафика за сессию: переживает live-reload, когда счётчики ядра обнуляются. */
    private val traffic = TrafficAccumulator()

    /** Постоянное уведомление: что показывать и когда перерисовывать. */
    private val notifications = TunnelNotificationPresenter(
        context = this,
        metrics = { currentMetricsMap() },
        connectedAt = { connectedAtElapsedMs },
        status = { displayStatus },
    )
    /** Последний успешно применённый конфиг (для отката при неудачном reload). */
    private var lastGoodConfig: String? = null

    /** Антиспам троттлинга предупреждений из потока логов ядра. */
    @Volatile
    private var lastCoreWarnAt = 0L

    /** События ядра sing-box: TUN, счётчики, логи и самоостановка. */
    private val singBoxCallbacks = object : SingBoxEngine.Callbacks {
        override fun onTunOpened(pfd: ParcelFileDescriptor) {
            replaceTunLocked(pfd, mtu = null)
        }

        override fun onTraffic(uplink: Long, downlink: Long, uplinkTotal: Long, downlinkTotal: Long) {
            // Счётчики ядра обнуляются при live-reload — копим объём за сессию сами.
            traffic.update(uplinkTotal, downlinkTotal)
            val map = mapOf<String, Any>(
                "uploadBytes" to traffic.uploadTotal,
                "downloadBytes" to traffic.downloadTotal,
                "uploadSpeed" to uplink.coerceAtLeast(0L),
                "downloadSpeed" to downlink.coerceAtLeast(0L),
                "ping" to 0,
                "durationSeconds" to currentDurationSeconds(),
            )
            latestMetrics.set(map)
            onMetricsUpdated?.invoke(map)
            notifications.refreshThrottled()
        }

        override fun onLogLine(message: String) {
            val code = classifyCoreLogLine(message)
            recordDiagnosticCode(code ?: "core_event:unclassified_warning")
            if (code == null) return
            val now = SystemClock.elapsedRealtime()
            if (now - lastCoreWarnAt < CORE_WARN_THROTTLE_MS) return
            lastCoreWarnAt = now
            onError?.invoke(code)
        }

        override fun onCoreStopped() {
            // Ядро остановилось само (фатальная ошибка). При включённом Kill Switch
            // ставим чистую чёрную дыру TUN, чтобы не протекло ни одного пакета.
            val seq = commandSeq.get()
            serviceExecutor.execute {
                if (commandSeq.get() != seq || singBoxEngine?.isRunning != true) {
                    return@execute
                }
                handleCoreStoppedLocked()
            }
        }
    }

    private val screenWakeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != Intent.ACTION_SCREEN_ON) return
            serviceExecutor.execute {
                if (activeInstance !== this@FetuVpnService) return@execute
                val engine = singBoxEngine ?: return@execute
                // Только неразрушающее пробуждение: resetNetwork закрывает живые
                // соединения и остаётся за мостом при реальной смене пути сети.
                runCatching { engine.wake() }
                runCatching { engine.rebindStaleEndpoints() }
            }
        }
    }
    private var screenWakeRegistered = false

    private val onNativePhysicalNetwork: (String, Map<String, Any>?) -> Unit = { action, snapshot ->
        if (action == "lost") {
            latestPhysicalSnapshot.set(null)
        } else if (snapshot != null) {
            latestPhysicalSnapshot.set(snapshot)
        }
        onPhysicalNetworkChanged?.invoke(
            action,
            mapOf<String, Any>(
                "action" to action,
                "snapshot" to (snapshot ?: emptyMap<String, Any>()),
            ),
        )
    }

    private val onNativePhysicalMonitorState: (Boolean) -> Unit = { active ->
        physicalMonitorActiveFlag.set(active)
        onPhysicalNetworkChanged?.invoke(
            "monitorState",
            mapOf<String, Any>("action" to "monitorState", "monitorActive" to active),
        )
    }

    override fun onCreate() {
        super.onCreate()
        activeInstance = this
        serviceRunning.set(true)
        TunnelNotificationFactory.ensureChannel(this)
        configVault = TunnelConfigVault(applicationContext)
        appContext = applicationContext
        notifications.start()
        notifications.applySession(pendingSessionJson)
        registerScreenWakeReceiver()
        // Предыдущий экземпляр мог оставить blackhole-TUN (Kill Switch): принимаем его,
        // чтобы сеть не открывалась в паузе между destroy и новым стартом.
        serviceExecutor.execute {
            configVault?.removeLegacyTemp()
            TunnelConfigVault.clearLegacyStaging(applicationContext)
            val retained = retainedBlackhole.getAndSet(null) ?: return@execute
            if (tunPfd == null) {
                tunPfd = retained
                killSwitchHolding = true
            } else {
                try {
                    retained.close()
                } catch (_: Exception) {
                }
            }
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val initialStart = !receivedStartCommand
        receivedStartCommand = true
        val action = intent?.action
        // Сервис и Activity живут в одном процессе. Binder несёт только одноразовый билет.
        val config = if (action == ACTION_CONNECT || action == ACTION_RELOAD) {
            intent?.getStringExtra(EXTRA_CONFIG_TICKET)?.let { TunnelConfigHandoff.consume(it) }
        } else {
            null
        }
        val hasKillSwitchExtra = intent?.hasExtra(EXTRA_KILL_SWITCH) == true
        val killSwitchExtra = if (hasKillSwitchExtra) {
            intent!!.getBooleanExtra(EXTRA_KILL_SWITCH, false)
        } else {
            null
        }
        if (action != ACTION_CONNECT || config != null) applySessionFrom(intent)

        when (action) {
            ACTION_SET_KILL_SWITCH, ACTION_ENTER_KILL_SWITCH_HOLD -> {
                val operation = when (action) {
                    ACTION_ENTER_KILL_SWITCH_HOLD -> KillSwitchRequests.Operation.HOLD
                    else -> when (killSwitchExtra) {
                        true -> KillSwitchRequests.Operation.ENABLE
                        false -> KillSwitchRequests.Operation.DISABLE
                        null -> return killSwitchStartMode()
                    }
                }
                return handleKillSwitchCommand(
                    intent?.getStringExtra(EXTRA_KILL_SWITCH_REQUEST),
                    operation,
                    startId,
                )
            }

            ACTION_DISCONNECT -> {
                val seq = commandSeq.incrementAndGet()
                serviceExecutor.execute {
                    if (commandSeq.get() != seq) return@execute
                    notifyReloadOutcome(success = false, error = "tunnel stopped")
                    stopTunnelLocked(updateToDisconnected = true)
                    configVault?.clear()
                    lastGoodConfig = null
                    stopSelf(startId)
                }
                return START_NOT_STICKY
            }

            ACTION_UPDATE_SESSION -> {
                // Данные пришли от Flutter: перерисовываем уведомление на едином потоке состояния.
                notifications.applyLive(intent?.getStringExtra(EXTRA_LIVE))
                serviceExecutor.execute {
                    if (currentStatus != "disconnected") notifications.refresh(force = true)
                }
            }

            ACTION_RELOAD -> {
                val seq = commandSeq.incrementAndGet()
                val reloadId = intent?.getStringExtra(EXTRA_RELOAD_ID)
                activeReloadId = reloadId
                if (config == null) {
                    notifyReloadOutcome(success = false, error = "empty config", reloadId = reloadId)
                    return if (currentStatus == "disconnected") START_NOT_STICKY else START_STICKY
                }
                serviceExecutor.execute {
                    if (commandSeq.get() != seq) {
                        notifyReloadOutcome(success = false, error = "superseded", reloadId = reloadId)
                        return@execute
                    }
                    performReloadLocked(config, killSwitchExtra, seq, startId, reloadId)
                }
            }

            // Перезапуск после смерти процесса (START_STICKY, intent == null),
            // запуск системным Always-on (action android.net.VpnService) или
            // boot-ресивером после BOOT_COMPLETED: читаем последнее рабочее
            // состояние на serviceExecutor (без KeyStore/I/O на main-потоке).
            ACTION_RESTART, SERVICE_INTERFACE, null -> {
                val seq = commandSeq.get()
                if (!requireForeground(startId)) return START_NOT_STICKY
                restoreStartId = startId
                serviceExecutor.execute {
                    if (commandSeq.get() != seq || restoreStartId != startId) return@execute
                    // A second system start can arrive after the tunnel is already up.
                    if (currentStatus == "connected" && hasActiveCoreLocked()) {
                        notifications.refresh(force = true)
                        return@execute
                    }
                    restartFromVaultLocked(startId, seq, RESTORE_RETRIES)
                }
            }

            ACTION_CONNECT -> {
                if (config == null) return rejectConnectWithoutConfig(startId, initialStart)
                val seq = commandSeq.incrementAndGet()
                if (!requireForeground(startId)) return START_NOT_STICKY
                serviceExecutor.execute {
                    if (commandSeq.get() != seq) return@execute
                    if (killSwitchExtra != null && !setKillSwitchEnabled(applicationContext, killSwitchExtra)) {
                        onError?.invoke("KILL_SWITCH_SAVE_FAILED")
                        stopIdleKillSwitchStart(startId)
                        return@execute
                    }
                    updateStatus("connecting")
                    startTunnelLocked(config, seq = seq)
                }
            }

            else -> {
                stopSelf(startId)
            }
        }
        // Пока туннель запущен — просим ОС перезапустить сервис при смерти процесса.
        return START_STICKY
    }

    private fun rejectConnectWithoutConfig(startId: Int, initialStart: Boolean): Int {
        recordDiagnosticCode("VPN_START_CONFIG_MISSING")
        if (initialStart || currentStatus == "disconnected") {
            FetuVpnSupport.promoteToForeground(this, NOTIFICATION_ID, notifications.initialNotification())
            serviceExecutor.execute {
                if (activeInstance !== this || tunPfd != null || hasActiveCoreLocked()) return@execute
                if (stopSelfResult(startId)) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                    updateStatus("error")
                    onError?.invoke("VPN_START_CONFIG_MISSING")
                }
            }
        }
        return killSwitchStartMode()
    }

    private fun handleKillSwitchCommand(
        id: String?,
        operation: KillSwitchRequests.Operation,
        startId: Int,
    ): Int {
        val needsForeground = operation != KillSwitchRequests.Operation.DISABLE
        if (id == null) return killSwitchStartMode()
        if (!killSwitchRequests.accept(id, operation)) {
            // Android may deliver a startForegroundService intent after its caller timed out.
            // Acknowledge the platform start while leaving the tunnel and setting alone.
            if (needsForeground && currentStatus == "disconnected") {
                requireForeground(startId)
                serviceExecutor.execute { stopIdleKillSwitchStart(startId) }
            }
            return killSwitchStartMode()
        }
        if (needsForeground && !requireForeground(startId)) {
            killSwitchRequests.cancel(id)
            return START_NOT_STICKY
        }
        val seq = commandSeq.get()
        serviceExecutor.execute {
            val applied = runKillSwitchRequest(id) {
                if (activeInstance !== this) return@runKillSwitchRequest false
                if (operation == KillSwitchRequests.Operation.HOLD) {
                    if (!commandSeq.compareAndSet(seq, seq + 1)) return@runKillSwitchRequest false
                    enterRequestedHoldLocked(id, seq + 1, startId)
                } else {
                    applyKillSwitchSettingLocked(operation == KillSwitchRequests.Operation.ENABLE, startId)
                }
            }
            if (!applied) stopIdleKillSwitchStart(startId)
        }
        return if (needsForeground) START_STICKY else killSwitchStartMode()
    }

    private fun killSwitchStartMode(): Int =
        if (currentStatus == "disconnected") START_NOT_STICKY else START_STICKY

    private fun stopIdleKillSwitchStart(startId: Int) {
        if (activeInstance === this && currentStatus == "disconnected" && tunPfd == null) {
            stopForegroundSafely(startId)
        }
    }

    private fun enterRequestedHoldLocked(id: String, seq: Long, startId: Int): Boolean {
        val wasEnabled = isKillSwitchEnabled(applicationContext)
        if (!isCurrentHoldRequest(id, seq)) return false
        if (!wasEnabled && !setKillSwitchEnabled(applicationContext, true)) return false
        if (!isCurrentHoldRequest(id, seq)) {
            if (!wasEnabled) setKillSwitchEnabled(applicationContext, false)
            return false
        }
        val held = enterBlackholeHoldLocked(preserveOnFailure = true)
        updateStatus("error")
        if (held) {
            notifyKillSwitchHeld()
            notifications.refresh(force = true)
        } else {
            reportRequestedHoldFailureLocked(startId)
        }
        return held
    }

    private fun isCurrentHoldRequest(id: String, seq: Long): Boolean =
        activeInstance === this && commandSeq.get() == seq && killSwitchRequests.isRunning(id)

    private fun reportRequestedHoldFailureLocked(startId: Int) {
        onError?.invoke("kill_switch_unavailable")
        if (tunPfd == null) {
            stopTunnelLocked(updateToDisconnected = false)
            stopForegroundSafely(startId)
        } else {
            notifications.refresh(force = true)
        }
    }

    private fun applyKillSwitchSettingLocked(enabled: Boolean, startId: Int): Boolean {
        val previous = isKillSwitchEnabled(applicationContext)
        if (!setKillSwitchEnabled(applicationContext, enabled)) return false

        if (!enabled) {
            if (!killSwitchHolding && (currentStatus != "error" || hasActiveCoreLocked())) return true
            configVault?.clear()
            lastGoodConfig = null
            stopTunnelLocked(updateToDisconnected = true)
            stopForegroundSafely(startId)
            return true
        }
        if (currentStatus != "error" || killSwitchHolding) return true
        if (enterBlackholeHoldLocked(preserveOnFailure = true)) {
            notifyKillSwitchHeld()
            notifications.refresh(force = true)
            return true
        }

        if (!previous) setKillSwitchEnabled(applicationContext, false)
        reportRequestedHoldFailureLocked(startId)
        return false
    }

    private fun stopForegroundSafely(startId: Int) {
        if (stopSelfResult(startId)) stopForeground(STOP_FOREGROUND_REMOVE)
    }

    private fun requireForeground(startId: Int): Boolean {
        if (FetuVpnSupport.promoteToForeground(this, NOTIFICATION_ID, notifications.initialNotification())) {
            return true
        }
        recordDiagnosticCode("VPN_FOREGROUND_START_DENIED")
        if (currentStatus != "connected") {
            updateStatus("error")
            onError?.invoke("VPN_FOREGROUND_START_DENIED")
            stopSelf(startId)
        }
        return false
    }

    private fun restartFromVaultLocked(startId: Int, seq: Long, retriesLeft: Int) {
        if (activeInstance !== this || commandSeq.get() != seq || restoreStartId != startId) return
        if (currentStatus == "connected" && hasActiveCoreLocked()) return
        val result = vault()?.load() ?: VaultLoad.Unavailable
        if (activeInstance !== this || commandSeq.get() != seq || restoreStartId != startId) return
        if (result == VaultLoad.Unavailable && retriesLeft > 0) {
            updateStatus("connecting")
            notifications.refresh(force = true)
            watchdogExecutor.schedule({
                serviceExecutor.execute { restartFromVaultLocked(startId, seq, retriesLeft - 1) }
            }, RESTORE_RETRY_DELAY_MS, TimeUnit.MILLISECONDS)
            return
        }
        if (result !is VaultLoad.Ready) {
            handleVaultRestoreFailureLocked(FetuVpnSupport.vaultBootFailureCode(result), startId)
            return
        }
        val record = result.record
        if (TunnelConfigVault.requiresExternalModuleRuntime(record.configJson)) {
            // Sidecar-процессы OlcRTC/StormDNS запускает только Flutter-супервизор.
            // Честно сообщаем об ошибке, а не поднимаем TUN с мёртвым loopback SOCKS5.
            handleVaultRestoreFailureLocked(FetuVpnSupport.RESTORE_MODULE_REQUIRED, startId)
            return
        }
        if (notifications.applySession(record.sessionJson)) publishNodeName()
        updateStatus("connecting")
        startTunnelLocked(
            record.configJson,
            seq = seq,
            persist = false,
        )
    }

    private fun handleVaultRestoreFailureLocked(code: String, startId: Int) {
        updateStatus("error")
        recordDiagnosticCode(code)
        onError?.invoke(code)
        // System lockdown remains enforced by Android even when no tunnel can start.
        if (killSwitchHolding && isKillSwitchEnabled(applicationContext)) {
            notifications.refresh(force = true)
        } else {
            stopForegroundSafely(startId)
        }
    }

    /** Создаёт ядро sing-box с мостом платформы и подпиской на метрики (однократно). */
    private fun ensureSingBoxEngineLocked(): SingBoxEngine {
        singBoxEngine?.let { return it }
        val engine = createSingBoxEngine()
        engine.ensureStarted()
        singBoxEngine = engine
        return engine
    }

    private fun createSingBoxEngine(): SingBoxEngine =
        SingBoxEngineFactory.create(
            this,
            singBoxCallbacks,
            onNativePhysicalNetwork,
            onNativePhysicalMonitorState,
        )

    private fun registerScreenWakeReceiver() {
        if (screenWakeRegistered) return
        try {
            registerReceiver(screenWakeReceiver, IntentFilter(Intent.ACTION_SCREEN_ON))
            screenWakeRegistered = true
        } catch (_: Exception) {
            Log.w(TAG, "Screen wake receiver unavailable")
        }
    }

    private fun unregisterScreenWakeReceiver() {
        if (!screenWakeRegistered) return
        runCatching { unregisterReceiver(screenWakeReceiver) }
        screenWakeRegistered = false
    }

    /** Запускает туннель с нуля; возвращает успех. */
    private fun startTunnelLocked(
        configJson: String,
        seq: Long = commandSeq.get(),
        persist: Boolean = true,
        confirmStart: (() -> Boolean)? = null,
    ): Boolean {
        return try {
        val engine = singBoxEngine
            ?: createSingBoxEngine().also { singBoxEngine = it }
            engine.validate(configJson)
            val killSwitch = isKillSwitchEnabled(applicationContext)
            // При переподключении с активным Kill Switch не отпускаем старый tunPfd до открытия нового.
            if (killSwitch && tunPfd != null) {
                clearCoreOnlyLocked()
            } else {
                clearTunnelLocked()
                if (killSwitch && !preparePreStartProtectionLocked()) return false
            }

            ensureSingBoxEngineLocked().startOrReload(configJson)
            killSwitchHolding = false
            if (confirmStart?.invoke() == false) {
                if (killSwitch) clearCoreOnlyLocked() else clearTunnelLocked()
                return false
            }
            lastGoodConfig = configJson
            if (persist) {
                persistConfigLocked(configJson)
            } else {
                vault()?.markCurrentBoot()
            }

            connectedAtElapsedMs = SystemClock.elapsedRealtime()
            updateStatus("connected")
            notifications.refresh(force = true)
            true
        } catch (e: Exception) {
            Log.e(
                TAG,
                "Failed to start sing-box tunnel: ${e.javaClass.simpleName} " +
                    FetuVpnSupport.sanitizeCoreErrorDetail(e.message),
            )
            recordDiagnosticCode("CORE_START_FAILED")
            if (isKillSwitchEnabled(applicationContext) && enterBlackholeHoldLocked()) {
                updateStatus("error")
                notifyKillSwitchHeld()
                notifications.refresh(force = true)
            } else {
                stopTunnelLocked(updateToDisconnected = false)
                updateStatus("error")
                onError?.invoke("CORE_START_FAILED")
                stopSelf()
            }
            false
        }
    }

    private fun hasActiveCoreLocked(): Boolean = singBoxEngine?.isRunning == true

    private fun ensureFullTunLocked(mtu: Int): ParcelFileDescriptor? {
        tunPfd?.takeIf { fullTunMtu == mtu }?.let { return it }
        val fullTun = TunConfigurator.establishFullTunnel(
            vpnService = this,
            mtu = mtu,
            logWarn = { msg -> Log.w(TAG, msg) },
            logError = { msg, err -> Log.e(TAG, "$msg: ${err.javaClass.simpleName}") },
        ) ?: return null
        replaceTunLocked(fullTun, mtu)
        return fullTun
    }

    private fun replaceTunLocked(newPfd: ParcelFileDescriptor, mtu: Int?) {
        val previous = tunPfd
        tunPfd = newPfd
        fullTunMtu = mtu
        runCatching { previous?.close() }
    }

    /**
     * Ядро умерло само (фатальная ошибка). При включённом Kill Switch ставим
     * чистую чёрную дыру TUN, чтобы не протекло ни одного пакета; иначе
     * честно гасим туннель и сообщаем об ошибке.
     *
     * Вызывается по `CommandServerHandler.serviceStop`. Вызывать строго на [serviceExecutor].
     */
    private fun handleCoreStoppedLocked() {
        notifyReloadOutcome(success = false, error = "core stopped")
        recordDiagnosticCode("CORE_STOPPED")
        if (isKillSwitchEnabled(applicationContext)) {
            // Результат проверяем: если blackhole не поднялся, интерфейса нет
            // и нельзя утверждать, что сеть заблокирована (иначе UI врёт).
            val held = enterBlackholeHoldLocked()
            updateStatus("error")
            if (held) notifyKillSwitchHeld() else onError?.invoke("kill_switch_unavailable")
        } else {
            clearTunnelLocked()
            updateStatus("error")
            onError?.invoke("core_stopped")
        }
        notifications.refresh(force = true)
    }

    /**
     * Живой reload по запросу Flutter.
     *
     * Любая ошибка НЕ останавливает работающий туннель: сначала пробуем
     * вернуть [lastGoodConfig], и только если и это не удалось — гасим всё.
     * Результат уходит в Dart через [onReloadResult].
     */
    private fun performReloadLocked(
        configJson: String,
        nextKillSwitch: Boolean?,
        seq: Long,
        startId: Int,
        reloadId: String? = activeReloadId,
    ) {
        val engine = singBoxEngine
        if (engine == null || !engine.isRunning) {
            restartForReloadLocked(configJson, nextKillSwitch, seq, startId, reloadId)
            return
        }

        // 1. Валидация нового конфига: при ошибке старый туннель не тронут —
        //    рестарт ядра не нужен (Zero-Drop), просто откатываем отказ в Dart.
        try {
            engine.validate(configJson)
        } catch (e: Exception) {
            Log.w(TAG, "Live reload rejected (invalid config): ${e.javaClass.simpleName}")
            recordDiagnosticCode("CORE_CONFIG_REJECTED")
            notifyReloadOutcome(success = false, error = "CORE_CONFIG_REJECTED", reloadId = reloadId)
            return
        }

        // 2. Живой reload: ядро само закроет старый инстанс и переоткроет TUN
        //    через PlatformInterface.openTun (смена tunPfd в коллбэке моста).
        val error = try {
            engine.startOrReload(configJson)
            if (saveReloadKillSwitchLocked(nextKillSwitch)) {
                lastGoodConfig = configJson
                persistConfigLocked(configJson)
                updateStatus("connected")
                notifyReloadOutcome(success = true, error = null, reloadId = reloadId)
                return
            }
            "KILL_SWITCH_SAVE_FAILED"
        } catch (e: Exception) {
            Log.e(
                TAG,
                "Live reload failed: ${e.javaClass.simpleName} " +
                    FetuVpnSupport.sanitizeCoreErrorDetail(e.message),
            )
            "CORE_RELOAD_FAILED"
        }
        recordDiagnosticCode(error)

        // Неудачный reload: туннель обязан остаться рабочим (Zero-Drop).
        val restored = try {
            val fallback = lastGoodConfig
            if (fallback.isNullOrBlank()) {
                false
            } else {
                engine.startOrReload(fallback)
                true
            }
        } catch (e: Exception) {
            Log.e(TAG, "Rollback to last good config failed: ${e.javaClass.simpleName}")
            false
        }

        if (restored) {
            // Старый конфиг снова работает — туннель жив, сообщаем об отказе reload.
            updateStatus("connected")
            notifyReloadOutcome(success = false, error = error, reloadId = reloadId, restored = true)
        } else if (isKillSwitchEnabled(applicationContext) && enterBlackholeHoldLocked()) {
            updateStatus("error")
            notifyKillSwitchHeld()
            notifyReloadOutcome(success = false, error = error, reloadId = reloadId)
            notifications.refresh(force = true)
        } else {
            // Восстановить не удалось: честный статус ошибки и остановка.
            stopTunnelLocked(updateToDisconnected = false)
            updateStatus("error")
            onError?.invoke("reload_failed")
            notifyReloadOutcome(success = false, error = error, reloadId = reloadId)
            stopSelf()
        }
    }

    /** Keeps the previous protection until a replacement core has started successfully. */
    private fun restartForReloadLocked(
        config: String,
        nextKillSwitch: Boolean?,
        seq: Long,
        startId: Int,
        reloadId: String? = activeReloadId,
    ) {
        if (!requireForeground(startId)) {
            notifyReloadOutcome(success = false, error = "VPN_FOREGROUND_START_DENIED", reloadId = reloadId)
            return
        }
        if (activeInstance !== this || commandSeq.get() != seq) {
            notifyReloadOutcome(success = false, error = "superseded", reloadId = reloadId)
            return
        }
        val previousConfig = lastGoodConfig?.takeIf { hasActiveCoreLocked() }
        val enabledBeforeStart = nextKillSwitch == true && !isKillSwitchEnabled(applicationContext)
        if (enabledBeforeStart && !setKillSwitchEnabled(applicationContext, true)) {
            notifyReloadOutcome(success = false, error = "KILL_SWITCH_SAVE_FAILED", reloadId = reloadId)
            return
        }

        if (currentStatus == "disconnected") updateStatus("connecting")
        var saved = true
        val started = startTunnelLocked(
            config,
            seq = seq,
            confirmStart = {
                saved = saveReloadKillSwitchLocked(nextKillSwitch)
                saved
            },
        )
        if (started) {
            notifyReloadOutcome(success = true, error = null, reloadId = reloadId)
            return
        }
        if (!saved) {
            val restored = previousConfig != null && startTunnelLocked(
                previousConfig,
                seq = seq,
                persist = false,
            )
            if (!restored) {
                if (isKillSwitchEnabled(applicationContext) && enterBlackholeHoldLocked()) {
                    updateStatus("error")
                    notifyKillSwitchHeld()
                    notifications.refresh(force = true)
                } else {
                    stopTunnelLocked(updateToDisconnected = false)
                    updateStatus("error")
                    onError?.invoke("kill_switch_unavailable")
                    stopForegroundSafely(startId)
                }
            }
        } else if (enabledBeforeStart) {
            saved = setKillSwitchEnabled(applicationContext, false)
        }
        notifyReloadOutcome(
            success = false,
            error = if (saved) "tunnel start failed" else "KILL_SWITCH_SAVE_FAILED",
            reloadId = reloadId,
            restored = saved && currentStatus == "connected",
        )
    }

    private fun saveReloadKillSwitchLocked(enabled: Boolean?): Boolean =
        enabled == null || enabled == isKillSwitchEnabled(applicationContext) ||
            setKillSwitchEnabled(applicationContext, enabled)

    /** Сохраняет конфиг в зашифрованное хранилище + сессию уведомления. */
    private fun persistConfigLocked(configJson: String) {
        val saved = vault()?.save(
            configJson,
            notifications.session.toJson(),
        ) == true
        if (!saved) recordDiagnosticCode("VAULT_SAVE_FAILED")
    }

    private fun vault(): TunnelConfigVault? = configVault

    /** Останавливает только ядро, сохраняя текущий `tunPfd` как защиту Kill Switch. */
    private fun clearCoreOnlyLocked() {
        singBoxEngine?.close()
        singBoxEngine = null

        latestMetrics.set(emptyMetrics())
        connectedAtElapsedMs = 0L
        traffic.reset()
        notifications.reset()
    }

    /** Проверяет защиту до старта ядра, если пользователь включил Kill Switch. */
    private fun preparePreStartProtectionLocked(): Boolean {
        if (enterBlackholeHoldLocked() || isSystemLockdownActive(applicationContext)) return true
        recordDiagnosticCode("KILL_SWITCH_UNAVAILABLE")
        updateStatus("error")
        onError?.invoke("kill_switch_unavailable")
        stopSelf()
        return false
    }

    /** Удерживает полный Android-маршрут без читающего его ядра. */
    private fun enterBlackholeHoldLocked(preserveOnFailure: Boolean = false): Boolean {
        val reusable = tunPfd != null && (fullTunMtu != null || killSwitchHolding)
        val held = reusable ||
            ensureFullTunLocked(TunConfigurator.DEFAULT_MTU) != null
        if (held || !preserveOnFailure) clearCoreOnlyLocked()
        killSwitchHolding = held
        return held
    }

    /** Уведомляет Flutter только после установки маршрута блокировки. */
    private fun notifyKillSwitchHeld() {
        onError?.invoke("kill_switch_active")
    }

    private fun clearTunnelLocked() {
        clearCoreOnlyLocked()
        try {
            tunPfd?.close()
        } catch (_: Exception) {
        }
        tunPfd = null
        fullTunMtu = null
        killSwitchHolding = false
    }

    private fun stopTunnelLocked(updateToDisconnected: Boolean) {
        clearTunnelLocked()
        if (updateToDisconnected) {
            updateStatus("disconnected")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    override fun onRevoke() {
        // Инвариант #4: при отзыве VPN-разрешения останавливаем туннель и
        // чистим хранилище — автозапуск не должен воевать за отозванное право.
        val seq = commandSeq.incrementAndGet()
        serviceExecutor.execute {
            if (commandSeq.get() != seq) return@execute
            notifyReloadOutcome(success = false, error = "vpn permission revoked")
            stopTunnelLocked(updateToDisconnected = true)
            configVault?.clear()
            lastGoodConfig = null
            stopSelf()
        }
        super.onRevoke()
    }

    override fun onDestroy() {
        val isCurrent = activeInstance === this
        if (isCurrent) {
            serviceRunning.set(false)
            activeInstance = null
        }
        notifications.stop()
        unregisterScreenWakeReceiver()
        // Не блокируем main-поток: закрываем ядро и TUN в фоне на общем однопоточном
        // executor'е, чтобы следующий экземпляр сервиса запускался строго после очистки.
        serviceExecutor.execute {
            val shouldMarkDisconnected = activeInstance == null &&
                currentStatus != "error" &&
                currentStatus != "disconnected"
            // Путь ошибки при включённом Kill Switch: blackhole-TUN — единственная защита,
            // его нельзя закрывать вместе с сервисом. Передаём следующему экземпляру
            // (или держим до смерти процесса, когда система сама закроет fd).
            val keepBlackhole = isCurrent &&
                currentStatus == "error" &&
                killSwitchHolding &&
                tunPfd != null &&
                isKillSwitchEnabled(applicationContext)
            if (keepBlackhole) {
                clearCoreOnlyLocked()
                val held = tunPfd
                tunPfd = null
                try {
                    retainedBlackhole.getAndSet(held)?.close()
                } catch (_: Exception) {
                }
            } else {
                clearTunnelLocked()
            }
            if (shouldMarkDisconnected) {
                updateStatus("disconnected")
            }
        }
        super.onDestroy()
    }

    /** Забирает данные узла из интента или из общего «почтового ящика». */
    private fun applySessionFrom(intent: Intent?) {
        val raw = intent?.getStringExtra(EXTRA_SESSION) ?: pendingSessionJson
        if (raw.isNullOrBlank()) return
        if (notifications.applySession(raw)) publishNodeName()
        pendingSessionJson = null
    }

    /** Публикует имя сервера для плитки и виджета и просит их перерисоваться. */
    private fun publishNodeName() {
        activeNodeName = notifications.session.nodeName
        QuickAccess.onStateChanged(applicationContext)
    }

    /** Сообщает Flutter итог live-reload (успех или отказ с причиной). */
    private fun notifyReloadOutcome(
        success: Boolean,
        error: String?,
        reloadId: String? = activeReloadId,
        restored: Boolean = false,
    ) {
        val isRestored = restored || (error == "CORE_CONFIG_REJECTED" && currentStatus == "connected")
        onReloadResult?.invoke(success, error, reloadId, isRestored)
    }

    companion object {
        private const val TAG = "FetuVpnService"
        private const val NOTIFICATION_ID = TunnelNotificationFactory.NOTIFICATION_ID

        const val ACTION_CONNECT = "com.fetu.app.ACTION_CONNECT"
        const val ACTION_DISCONNECT = "com.fetu.app.ACTION_DISCONNECT"
        const val ACTION_RELOAD = "com.fetu.app.ACTION_RELOAD"
        const val ACTION_RESTART = "com.fetu.app.ACTION_RESTART"
        const val ACTION_UPDATE_SESSION = "com.fetu.app.ACTION_UPDATE_SESSION"
        const val ACTION_SET_KILL_SWITCH = "com.fetu.app.ACTION_SET_KILL_SWITCH"
        const val ACTION_ENTER_KILL_SWITCH_HOLD = "com.fetu.app.ACTION_ENTER_KILL_SWITCH_HOLD"
        const val EXTRA_CONFIG_TICKET = "configTicket"
        const val EXTRA_SESSION = "session"
        const val EXTRA_LIVE = "live"
        const val EXTRA_RELOAD_ID = "reloadId"
        const val EXTRA_KILL_SWITCH = "killSwitch"
        internal const val EXTRA_KILL_SWITCH_REQUEST = "killSwitchRequest"

        private const val CORE_WARN_THROTTLE_MS = 2_000L
        private const val RESTORE_RETRIES = 2
        private const val RESTORE_RETRY_DELAY_MS = 1_000L

        /** Планировщик отложенного восстановления конфигурации из vault (работа — на serviceExecutor). */
        private val watchdogExecutor = Executors.newSingleThreadScheduledExecutor { runnable ->
            Thread(runnable, "FetuVaultWatchdog").apply { isDaemon = true }
        }

        /** Blackhole-TUN, пережившее destroy сервиса при включённом Kill Switch. */
        private val retainedBlackhole = AtomicReference<ParcelFileDescriptor?>(null)

        fun isKillSwitchEnabled(context: Context): Boolean =
            FetuVpnSupport.isKillSwitchEnabled(context)

        private fun setKillSwitchEnabled(context: Context, enabled: Boolean): Boolean =
            FetuVpnSupport.setKillSwitchEnabled(context, enabled)

        internal fun setIdleKillSwitch(
            context: Context,
            id: String,
            operation: KillSwitchRequests.Operation,
        ): Boolean {
            if (operation == KillSwitchRequests.Operation.HOLD ||
                !killSwitchRequests.accept(id, operation)
            ) return false
            serviceExecutor.execute {
                runKillSwitchRequest(id) {
                    val enabled = operation == KillSwitchRequests.Operation.ENABLE
                    if (!setKillSwitchEnabled(context, enabled)) return@runKillSwitchRequest false
                    if (!enabled) retainedBlackhole.getAndSet(null)?.close()
                    true
                }
            }
            return true
        }

        /** Runs accepted requests serially, then posts exactly one outcome to the activity. */
        private fun runKillSwitchRequest(id: String, work: () -> Boolean): Boolean {
            if (!killSwitchRequests.begin(id)) return false
            var applied = false
            try {
                applied = work()
            } catch (error: Exception) {
                Log.w(TAG, "Kill Switch request failed: ${error.javaClass.simpleName}")
                onError?.invoke("kill_switch_unavailable")
            } finally {
                killSwitchRequests.finish(id, applied)
            }
            return applied
        }

        /**
         * Статус системного Always-on VPN для Flutter (`getSystemVpnLockdown`).
         *
         * Живой сервис (API 29+) опрашивает систему напрямую; когда сервиса
         * нет — читаем настройки ОС (скрытые константы AOSP `Vpn.java`:
         * `always_on_vpn_app` / `always_on_vpn_lockdown`).
         */
        fun currentSystemVpnLockdown(context: Context): Map<String, Boolean>? {
            val fromService = runCatching {
                activeInstance?.takeIf { Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q }
                    ?.let { it.isAlwaysOn to it.isLockdownEnabled }
            }.getOrNull()
            val fromSettings = if (fromService == null) runCatching {
                val resolver = context.contentResolver
                Settings.Secure.getString(resolver, "always_on_vpn_app") to
                    (Settings.Secure.getInt(resolver, "always_on_vpn_lockdown", 0) == 1)
            }.getOrNull() else null
            return FetuVpnSupport.systemVpnLockdownState(
                ownPackage = context.packageName,
                serviceState = fromService,
                settingsState = fromSettings,
            )
        }

        /** Активна ли системная блокировка для Fetu в текущем профиле Android. */
        fun isSystemLockdownActive(context: Context): Boolean =
            currentSystemVpnLockdown(context)?.get(FetuVpnSupport.KEY_SYSTEM_LOCKDOWN) == true

        internal fun classifyCoreLogLine(raw: String?): String? =
            FetuVpnSupport.classifyCoreLogLine(raw)

        private fun recordDiagnosticCode(code: String) {
            synchronized(coreLogsLock) {
                coreLogs.addLast(code)
                while (coreLogs.size > MAX_CORE_LOGS) {
                    coreLogs.removeFirst()
                }
            }
        }

        fun recentCoreLogs(): List<String> = synchronized(coreLogsLock) {
            coreLogs.toList()
        }

        private const val MAX_CORE_LOGS = 60
        private val coreLogsLock = Any()
        private val coreLogs = ArrayDeque<String>()

        /** Контекст приложения для плитки и виджета (обновляются при смене статуса). */
        @Volatile
        var appContext: Context? = null

        /** Имя сервера для плитки и виджета; пусто, пока туннель не поднят. */
        @Volatile
        var activeNodeName: String = ""

        /** Данные уведомления, присланные до старта сервиса. */
        @Volatile
        var pendingSessionJson: String? = null

        /** Итог live-reload для Flutter: (успех, причина отказа). */
        @Volatile
        var onReloadResult: ((Boolean, String?, String?, Boolean) -> Unit)? = null

        /** Подписка Flutter на события физической сети (без адресов и SSID). */
        @Volatile
        var onPhysicalNetworkChanged: ((String, Map<String, Any>) -> Unit)? = null

        private val latestPhysicalSnapshot = AtomicReference<Map<String, Any>?>(null)
        private val physicalMonitorActiveFlag = java.util.concurrent.atomic.AtomicBoolean(false)

        fun isPhysicalMonitorActive(): Boolean =
            activeInstance?.singBoxEngine?.let {
                (it as? LibboxSingBoxEngine)?.isPhysicalMonitorActive() == true
            } ?: physicalMonitorActiveFlag.get()

        /** Сообщает новому Flutter-слою текущее состояние физического монитора. */
        fun publishCurrentPhysicalMonitorState() {
            val active = isPhysicalMonitorActive()
            val cb = activeInstance?.onNativePhysicalMonitorState
            if (cb != null) {
                cb(active)
            } else {
                onPhysicalNetworkChanged?.invoke(
                    "monitorState",
                    mapOf("action" to "monitorState", "monitorActive" to active),
                )
            }
        }

        /** Снимок физической сети для Dart (переживает пересоздание Activity). */
        fun physicalStateForChannel(): Map<String, Any> = mapOf(
            "monitorActive" to isPhysicalMonitorActive(),
            "snapshot" to (
                (activeInstance?.singBoxEngine as? LibboxSingBoxEngine)?.currentPhysicalSnapshot()
                    ?: latestPhysicalSnapshot.get()
                    ?: emptyMap<String, Any>()
            ),
        )

        private val serviceExecutor = Executors.newSingleThreadExecutor { runnable ->
            Thread(runnable, "FetuVpnWorker").apply { isDaemon = true }
        }
        private val commandSeq = AtomicLong(0L)
        private val mainHandler by lazy { Handler(Looper.getMainLooper()) }
        internal val killSwitchRequests = KillSwitchRequests(SystemClock::elapsedRealtime) { reply ->
            mainHandler.post { reply() }
        }
        @Volatile
        private var activeInstance: FetuVpnService? = null

        private val serviceRunning = AtomicBoolean(false)
        private val statusRef = AtomicReference("disconnected")
        private val latestMetrics = AtomicReference(FetuVpnSupport.emptyMetrics())

        @Volatile
        private var connectedAtElapsedMs = 0L

        @Volatile
        var onStatusChanged: ((String) -> Unit)? = null

        @Volatile
        var onMetricsUpdated: ((Map<String, Any>) -> Unit)? = null

        @Volatile
        var onError: ((String) -> Unit)? = null

        val currentStatus: String
            get() = statusRef.get()

        /**
         * Трафик после поднятия TUN ещё проверяется Dart-слоем.
         *
         * Нативное ядро уже считает туннель connected, но показывать «VPN
         * активен» в шторке/плитке/виджете рано: проверка может не пройти.
         */
        @Volatile
        private var trafficVerificationPending = false

        /** Статус для системных поверхностей: connected + проверка = connecting. */
        val displayStatus: String
            get() = if (trafficVerificationPending && statusRef.get() == "connected") {
                "connecting"
            } else {
                statusRef.get()
            }

        /** Flutter сообщает, что трафик ещё проверяется (или проверка окончена). */
        fun setTrafficVerificationPending(pending: Boolean) {
            if (trafficVerificationPending == pending) return
            trafficVerificationPending = pending
            val instance = activeInstance ?: return
            instance.notifications.refresh(force = true)
            appContext?.let { QuickAccess.onStateChanged(it) }
        }

        /** Подтверждённая блокировка при ошибке, которую может показать Flutter. */
        val isKillSwitchHolding: Boolean
            get() = currentStatus == "error" && activeInstance?.killSwitchHolding == true

        fun isServiceOrTunnelActive(): Boolean =
            serviceRunning.get() || statusRef.get() != "disconnected"

        fun notifyDisconnectedIfIdle() {
            if (statusRef.get() == "disconnected") {
                activeNodeName = ""
                onStatusChanged?.invoke("disconnected")
                appContext?.let { QuickAccess.onStateChanged(it) }
            }
        }

        /** Сбрасывает застрявший статус «error», если сам сервис уже остановлен. */
        fun clearStaleErrorIfIdle() {
            if (!serviceRunning.get() && statusRef.compareAndSet("error", "disconnected")) {
                activeNodeName = ""
                appContext?.let { QuickAccess.onStateChanged(it) }
            }
        }

        /** Живая длительность подключённой сессии (секунды по `elapsedRealtime`). */
        fun currentDurationSeconds(nowElapsed: Long = SystemClock.elapsedRealtime()): Long {
            if (statusRef.get() != "connected") return 0L
            return FetuVpnSupport.durationSecondsSince(connectedAtElapsedMs, nowElapsed)
        }

        fun currentMetricsMap(): Map<String, Any> {
            val base = latestMetrics.get()
            val duration = currentDurationSeconds()
            return base.toMutableMap().apply {
                this["durationSeconds"] = duration
            }
        }

        private fun updateStatus(status: String) {
            QuickActions.clearPendingConnect()
            if (status == "disconnected" || status == "error") {
                trafficVerificationPending = false
            }
            statusRef.set(status)
            if (status == "disconnected") activeNodeName = ""
            onStatusChanged?.invoke(status)
            appContext?.let { QuickAccess.onStateChanged(it) }
        }

        private fun emptyMetrics(): Map<String, Any> = FetuVpnSupport.emptyMetrics()
    }
}
