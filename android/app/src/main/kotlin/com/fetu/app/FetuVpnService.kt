package com.fetu.app

import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.util.Log
import com.fetu.app.notification.TrafficAccumulator
import com.fetu.app.notification.TunnelNotificationFactory
import com.fetu.app.notification.TunnelNotificationPresenter
import com.fetu.app.tunnel.ShoesTrafficStats
import com.fetu.app.tunnel.ShoesTunnelEngine
import com.fetu.app.tunnel.TunnelEngine
import io.nekohasekai.libbox.CommandClient
import io.nekohasekai.libbox.CommandClientHandler
import io.nekohasekai.libbox.CommandClientOptions
import io.nekohasekai.libbox.CommandServer
import io.nekohasekai.libbox.CommandServerHandler
import io.nekohasekai.libbox.ConnectionEvents
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.LogIterator
import io.nekohasekai.libbox.OutboundGroupIterator
import io.nekohasekai.libbox.OutboundGroupItemIterator
import io.nekohasekai.libbox.OverrideOptions
import io.nekohasekai.libbox.StatusMessage
import io.nekohasekai.libbox.StringIterator
import io.nekohasekai.libbox.SystemProxyStatus
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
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

    private var platformBridge: FetuPlatformBridge? = null
    private var commandServer: CommandServer? = null
    private var commandClient: CommandClient? = null
    private var tunPfd: ParcelFileDescriptor? = null
    private var configVault: TunnelConfigVault? = null

    /** Одноразовая передача большого конфига от Activity (мимо лимита Binder). */
    private var stagingVault: TunnelConfigVault? = null

    // Сервис владеет дескриптором. Запоминаем MTU только для полного TUN shoes / Kill Switch.
    private var fullTunMtu: Int? = null

    /** Фильтры приложений текущего полного TUN (shoes); пустые — TUN без фильтров. */
    private var fullTunInclude: List<String> = emptyList()
    private var fullTunExclude: List<String> = emptyList()
    @Volatile
    private var killSwitchHolding = false
    /** Объём трафика за сессию: переживает live-reload, когда счётчики ядра обнуляются. */
    private val traffic = TrafficAccumulator()

    /** Постоянное уведомление: что показывать и когда перерисовывать. */
    private val notifications = TunnelNotificationPresenter(
        context = this,
        metrics = { currentMetricsMap() },
        connectedAt = { connectedAtElapsedMs },
        status = { currentStatus },
    )
    /** Последний успешно применённый конфиг (для отката при неудачном reload). */
    private var lastGoodConfig: String? = null

    /** Формат конфигурации текущей сессии, в том числе при восстановлении после сбоя. */
    @Volatile
    private var activeCore: String? = null

    private var shoesEngine: ShoesTunnelEngine? = null
    private var shoesProfile: ShoesTunnelEngine.Profile? = null
    private var shoesWatchdog: ScheduledFuture<*>? = null
    private var shoesWatchdogGeneration = 0L

    /** Опрос TrafficStats для метрик shoes (у ядра нет FFI-счётчиков). */
    private var shoesMetricsPoller: ScheduledFuture<*>? = null
    private var shoesMetricsGeneration = 0L
    private var shoesTrafficStats: ShoesTrafficStats? = null

    /** Антиспам троттлинга предупреждений из потока логов ядра. */
    @Volatile
    private var lastCoreWarnAt = 0L

    /** Обработчик команд ядра: системный прокси не поддерживается, stop — полная остановка. */
    private val commandServerHandler = object : CommandServerHandler {
        override fun getSystemProxyStatus(): SystemProxyStatus = SystemProxyStatus()

        override fun serviceReload() {
            // Перегрузка конфига инициируется Flutter через ACTION_RELOAD.
        }

        override fun serviceStop() {
            // Ядро остановилось само (фатальная ошибка). При включённом Kill Switch
            // ставим чистую чёрную дыру TUN, чтобы не протекло ни одного пакета.
            val seq = commandSeq.get()
            serviceExecutor.execute {
                if (commandSeq.get() != seq || activeCore == TunnelEngine.CORE_SHOES || commandServer == null) {
                    return@execute
                }
                handleCoreStoppedLocked()
            }
        }

        override fun setSystemProxyEnabled(isEnabled: Boolean) {}

        override fun connectSSHAgent(): Int = -1

        override fun triggerNativeCrash() {}

        override fun writeDebugMessage(message: String) {
            // Правило 16: подробные отладочные строки ядра с IP/доменами в logcat не пишем.
        }
    }

    /** Подписка на метрики ядра через CommandClient (только Status). */
    private val metricsClientHandler = object : CommandClientHandler {
        override fun clearLogs() {}

        override fun connected() {}

        override fun disconnected(message: String?) {}

        override fun initializeClashMode(modeList: StringIterator?, currentMode: String?) {}

        override fun setDefaultLogLevel(level: Int) {}

        override fun updateClashMode(newMode: String?) {}

        override fun writeConnectionEvents(message: ConnectionEvents?) {}

        override fun writeGroups(message: OutboundGroupIterator?) {}

        override fun writeLogs(messageList: LogIterator?) {
            // Правило 16: логи ядра с адресами пользователей не дублируем в logcat;
            // наружу уходит только обезличенный код и санитизированная строка без IP/доменов.
            if (messageList == null) return
            val now = SystemClock.elapsedRealtime()
            var throttledDispatched = false
            while (messageList.hasNext()) {
                val entry = messageList.next() ?: continue
                recordCoreLog(entry.message)
                val code = classifyCoreLogLine(entry.message) ?: continue
                if (!throttledDispatched && now - lastCoreWarnAt >= CORE_WARN_THROTTLE_MS) {
                    lastCoreWarnAt = now
                    throttledDispatched = true
                    onError?.invoke(code)
                }
            }
        }

        override fun writeOutbounds(message: OutboundGroupItemIterator?) {}

        override fun writeStatus(message: StatusMessage?) {
            if (message == null || !message.trafficAvailable) return
            // Счётчики ядра обнуляются при live-reload — копим объём за сессию сами.
            traffic.update(message.uplinkTotal, message.downlinkTotal)
            val map = mapOf<String, Any>(
                "uploadBytes" to traffic.uploadTotal,
                "downloadBytes" to traffic.downloadTotal,
                "uploadSpeed" to message.uplink.coerceAtLeast(0L),
                "downloadSpeed" to message.downlink.coerceAtLeast(0L),
                "ping" to 0,
                "durationSeconds" to currentDurationSeconds(),
            )
            latestMetrics.set(map)
            onMetricsUpdated?.invoke(map)
            notifications.refreshThrottled()
        }
    }

    override fun onCreate() {
        super.onCreate()
        activeInstance = this
        serviceRunning.set(true)
        ensureLibboxSetup(applicationContext)
        TunnelNotificationFactory.ensureChannel(this)
        configVault = TunnelConfigVault(applicationContext)
        stagingVault = TunnelConfigVault.staging(applicationContext)
        appContext = applicationContext
        notifications.start()
        notifications.applySession(pendingSessionJson)
        // Предыдущий экземпляр мог оставить blackhole-TUN (Kill Switch): принимаем его,
        // чтобы сеть не открывалась в паузе между destroy и новым стартом.
        serviceExecutor.execute {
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
        val action = intent?.action
        // Конфиг приходит либо в extra, либо (если большой, L-2) через staging-хранилище.
        val inlineConfig = intent?.getStringExtra(EXTRA_CONFIG)
        val configStaged = intent?.getBooleanExtra(EXTRA_CONFIG_STAGED, false) == true
        val hasConfig = !inlineConfig.isNullOrBlank() || configStaged
        /** Достаёт конфиг команды; вызывается строго на [serviceExecutor] (Keystore/I/O). */
        fun resolveConfig(): String? =
            inlineConfig?.takeIf { it.isNotBlank() }
                ?: if (configStaged) stagingVault?.consume()?.configJson else null
        val hasKillSwitchExtra = intent?.hasExtra(EXTRA_KILL_SWITCH) == true
        val killSwitchExtra = if (hasKillSwitchExtra) {
            intent!!.getBooleanExtra(EXTRA_KILL_SWITCH, false)
        } else {
            null
        }
        if (killSwitchExtra != null && action != ACTION_RELOAD) {
            setKillSwitchEnabled(applicationContext, killSwitchExtra)
        }
        // Ядро передаётся с каждым connect/reload; отсутствует — прежнее или sing-box.
        val coreExtra = intent?.getStringExtra(EXTRA_CORE)?.takeIf { it.isNotBlank() }
        // Фильтры приложений: правила «по приложениям» для shoes применяет ОС,
        // поэтому списки идут рядом с конфигом, а не внутри YAML.
        val tunIncludeExtra = intent?.getStringArrayListExtra(EXTRA_TUN_INCLUDE).orEmpty()
        val tunExcludeExtra = intent?.getStringArrayListExtra(EXTRA_TUN_EXCLUDE).orEmpty()
        applySessionFrom(intent)

        when (action) {
            ACTION_SET_KILL_SWITCH -> {
                val enabled = intent?.getBooleanExtra(EXTRA_KILL_SWITCH, false) ?: false
                setKillSwitchEnabled(applicationContext, enabled)
                if (!enabled) {
                    serviceExecutor.execute {
                        if (!isKillSwitchEnabled(applicationContext) && currentStatus == "error") {
                            stopTunnelLocked(updateToDisconnected = true)
                            configVault?.clear()
                            lastGoodConfig = null
                            stopForegroundSafely(startId)
                        }
                    }
                    return if (currentStatus == "disconnected") START_NOT_STICKY else START_STICKY
                }
                promoteToForeground()
                serviceExecutor.execute {
                    if (currentStatus == "error" && !killSwitchHolding) {
                        if (enterBlackholeHoldLocked()) {
                            notifyKillSwitchHeld()
                        } else {
                            stopTunnelLocked(updateToDisconnected = false)
                            onError?.invoke("VPN_PERMISSION_DENIED")
                            stopForegroundSafely(startId)
                        }
                        notifications.refresh(force = true)
                    }
                }
                return START_STICKY
            }

            ACTION_ENTER_KILL_SWITCH_HOLD -> {
                val seq = commandSeq.incrementAndGet()
                setKillSwitchEnabled(applicationContext, true)
                promoteToForeground()
                serviceExecutor.execute {
                    if (commandSeq.get() != seq) return@execute
                    if (enterBlackholeHoldLocked()) {
                        updateStatus("error")
                        notifyKillSwitchHeld()
                        notifications.refresh(force = true)
                    } else {
                        stopTunnelLocked(updateToDisconnected = false)
                        updateStatus("error")
                        onError?.invoke("VPN_PERMISSION_DENIED")
                        stopForegroundSafely(startId)
                    }
                }
                return START_STICKY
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
                if (!hasConfig) {
                    notifyReloadOutcome(success = false, error = "empty config")
                    return if (currentStatus == "disconnected") START_NOT_STICKY else START_STICKY
                }
                serviceExecutor.execute {
                    // Staging-файл читаем до проверки seq, чтобы он не остался на диске.
                    val config = resolveConfig()
                    if (commandSeq.get() != seq) {
                        notifyReloadOutcome(success = false, error = "superseded")
                        return@execute
                    }
                    if (config.isNullOrBlank()) {
                        notifyReloadOutcome(success = false, error = "empty config")
                        return@execute
                    }
                    performReloadLocked(
                        config,
                        killSwitchExtra,
                        coreExtra,
                        seq,
                        tunIncludeExtra,
                        tunExcludeExtra,
                    )
                }
            }

            // Перезапуск после смерти процесса (START_STICKY, intent == null),
            // запуск системным Always-on (action android.net.VpnService) или
            // boot-ресивером (Android < 15): поднимаем последний рабочий конфиг
            // из хранилища строго на serviceExecutor (без KeyStore/I/O на main-потоке).
            ACTION_RESTART, SERVICE_INTERFACE, null -> {
                val seq = commandSeq.get()
                if (action == ACTION_RESTART) {
                    promoteToForeground()
                }
                serviceExecutor.execute {
                    if (commandSeq.get() != seq) return@execute
                    // Always-on также может прислать команду сразу после ручного connect.
                    if (!hasConfig && currentStatus == "connected" && hasActiveCoreLocked()) return@execute
                    // Рестарт после смерти процесса: ядро берём из хранилища
                    // (иначе YAML shoes попал бы в libbox и наоборот).
                    val inlineRestart = resolveConfig()
                    val persisted = if (inlineRestart == null) vault()?.load() else null
                    val restartConfig = inlineRestart ?: persisted?.configJson
                    val restartCore = persisted?.core ?: coreExtra ?: activeCore
                    val restartInclude = persisted?.includePackages ?: tunIncludeExtra
                    val restartExclude = persisted?.excludePackages ?: tunExcludeExtra
                    if (restartConfig.isNullOrBlank()) {
                        if (action == ACTION_RESTART) {
                            stopForegroundSafely(startId)
                        } else {
                            stopSelf(startId)
                        }
                        return@execute
                    }
                    Log.i(TAG, "Restarting tunnel from persisted config")
                    applySessionFromVault()
                    promoteToForeground()
                    if (currentStatus == "disconnected") updateStatus("connecting")
                    startTunnelLocked(
                        restartConfig,
                        core = restartCore,
                        seq = seq,
                        includePackages = restartInclude,
                        excludePackages = restartExclude,
                    )
                }
            }

            ACTION_CONNECT -> {
                val seq = commandSeq.incrementAndGet()
                if (!hasConfig) {
                    Log.w(TAG, "VPN start ignored: config missing")
                    promoteToForeground()
                    // L-6: при включённом Kill Switch пустой connect не должен открывать сеть —
                    // держим blackhole вместо остановки сервиса.
                    val hold = isKillSwitchEnabled(applicationContext)
                    serviceExecutor.execute {
                        if (commandSeq.get() != seq) return@execute
                        if (hold) {
                            holdKillSwitchLocked(startId)
                        } else {
                            updateStatus("error")
                            stopForegroundSafely(startId)
                        }
                    }
                    return if (hold) START_STICKY else START_NOT_STICKY
                }
                promoteToForeground()
                serviceExecutor.execute {
                    val config = resolveConfig()
                    if (commandSeq.get() != seq) return@execute
                    if (config.isNullOrBlank()) {
                        // Staging-файл исчез/не расшифровался: честная ошибка, а не молчаливый старт.
                        if (isKillSwitchEnabled(applicationContext)) {
                            holdKillSwitchLocked(startId)
                        } else {
                            updateStatus("error")
                            stopForegroundSafely(startId)
                        }
                        return@execute
                    }
                    updateStatus("connecting")
                    startTunnelLocked(
                        config,
                        core = coreExtra,
                        seq = seq,
                        includePackages = tunIncludeExtra,
                        excludePackages = tunExcludeExtra,
                    )
                }
            }

            else -> {
                stopSelf(startId)
            }
        }
        // Пока туннель запущен — просим ОС перезапустить сервис при смерти процесса.
        return START_STICKY
    }

    private fun stopForegroundSafely(startId: Int) {
        // Если сервис поднят через startForegroundService, Android 8+ требует
        // startForeground() до stopSelf(), иначе падает ForegroundServiceDidNotStartInTimeException.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            runCatching { promoteToForeground() }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            }
        }
        stopSelf(startId)
    }

    private fun promoteToForeground() {
        FetuVpnSupport.promoteToForeground(
            service = this,
            notificationId = NOTIFICATION_ID,
            notification = notifications.initialNotification(),
        )
    }

    /** Создаёт CommandServer с PlatformInterface и подписку на метрики (однократно). */
    private fun ensureCommandServerLocked() {
        if (commandServer != null) return

        val bridge = FetuPlatformBridge(this) { newPfd ->
            replaceTunLocked(newPfd, mtu = null)
        }
        platformBridge = bridge

        val server = CommandServer(commandServerHandler, bridge)
        server.start()
        commandServer = server

        val options = CommandClientOptions().apply {
            addCommand(Libbox.CommandStatus)
            addCommand(Libbox.CommandLog)
            // В libbox (v1.14+) StatusInterval — Go time.Duration (наносекунды), не миллисекунды.
            statusInterval = STATUS_INTERVAL_NS
        }
        val client = Libbox.newCommandClient(metricsClientHandler, options)
        try {
            client.connect()
            commandClient = client
        } catch (e: Exception) {
            Log.w(TAG, "CommandClient metrics subscription unavailable: ${e.javaClass.simpleName}")
        }
    }

    /** Запускает туннель с нуля; возвращает успех. */
    private fun startTunnelLocked(
        configJson: String,
        core: String? = null,
        seq: Long = commandSeq.get(),
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
    ): Boolean {
        val requestedCore = core ?: activeCore ?: TunnelEngine.CORE_SING_BOX
        if (requestedCore == TunnelEngine.CORE_SHOES) {
            return startShoesTunnelLocked(configJson, seq, includePackages, excludePackages)
        }
        return try {
            Libbox.checkConfig(configJson)
            activeCore = TunnelEngine.CORE_SING_BOX
            val killSwitch = isKillSwitchEnabled(applicationContext)
            // При переподключении с активным Kill Switch не отпускаем старый tunPfd до открытия нового.
            if (killSwitch && tunPfd != null) {
                clearCoreOnlyLocked()
            } else {
                clearTunnelLocked()
                if (killSwitch && !enterBlackholeHoldLocked()) {
                    // Холодный старт: сеть блокируем ДО запуска ядра, иначе от нажатия
                    // «Подключить» до первого establish() трафик идёт напрямую (H-1).
                    // Если blackhole не поднялся — не срываем подключение, но сообщаем в лог.
                    Log.w(TAG, "Pre-start blackhole unavailable, continuing without it")
                }
            }

            ensureCommandServerLocked()
            commandServer?.startOrReloadService(configJson, OverrideOptions())
            FetuVpnSupport.purgePlaintextConfig(applicationContext)
            lastGoodConfig = configJson
            persistConfigLocked(configJson)

            connectedAtElapsedMs = SystemClock.elapsedRealtime()
            killSwitchHolding = false
            updateStatus("connected")
            notifications.refresh(force = true)
            true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to start sing-box tunnel: ${e.javaClass.simpleName}")
            recordCoreLog("error: tunnel start failed (${e.javaClass.simpleName})")
            if (isKillSwitchEnabled(applicationContext) && enterBlackholeHoldLocked()) {
                updateStatus("error")
                notifyKillSwitchHeld()
                notifications.refresh(force = true)
            } else {
                stopTunnelLocked(updateToDisconnected = false)
                updateStatus("error")
                onError?.invoke(e.javaClass.simpleName)
                stopSelf()
            }
            false
        }
    }

    /**
     * Готовит первый адрес через сеть до старта shoes и удерживает маршрут при сбое JNI.
     *
     * [includePackages]/[excludePackages] — фильтры приложений TUN: правила
     * «по приложениям» для shoes применяет `VpnService.Builder`.
     */
    private fun startShoesTunnelLocked(
        configYaml: String,
        seq: Long,
        includePackages: List<String>,
        excludePackages: List<String>,
    ): Boolean {
        val killSwitch = isKillSwitchEnabled(applicationContext)
        if (killSwitch && fullTunMtu == null && !enterBlackholeHoldLocked()) {
            Log.w(TAG, "Pre-start blackhole unavailable")
        }
        val engine = ShoesTunnelEngine(this)
        val profile = engine.prepare(configYaml, includePackages, excludePackages)
        Log.i(TAG, "shoes start: filters=${includePackages.size}+${excludePackages.size}")
        if (commandSeq.get() != seq) return false
        activeCore = TunnelEngine.CORE_SHOES
        if (profile != null) {
            clearCoreOnlyLocked()
            val tun = ensureFullTunLocked(
                profile.mtu,
                profile.includePackages,
                profile.excludePackages,
            )
            if (tun != null && engine.start(profile, tun)) {
                shoesEngine = engine
                shoesProfile = profile
                killSwitchHolding = false
                connectedAtElapsedMs = SystemClock.elapsedRealtime()
                publishShoesConfigLocked(configYaml)
                startShoesMetricsLocked()
                return true
            }
        }
        recordCoreLog("error: shoes tunnel start failed")
        finishShoesFailureLocked("SHOES_START_FAILED")
        return false
    }

    /** Публикует принятый конфиг. Прохождение трафика подтверждает HTTP-зонд в Dart. */
    private fun publishShoesConfigLocked(configYaml: String) {
        lastGoodConfig = configYaml
        persistConfigLocked(configYaml)
        updateStatus("connected")
        notifications.refresh(force = true)
        scheduleShoesWatchdog()
    }

    /**
     * Метрики shoes: опрос TrafficStats раз в секунду.
     *
     * Отсчёт публикуется на `serviceExecutor`, чтобы не состязаться с
     * сбросом сессии в [clearCoreOnlyLocked].
     */
    private fun startShoesMetricsLocked() {
        stopShoesMetricsLocked()
        val stats = ShoesTrafficStats()
        shoesTrafficStats = stats
        val generation = ++shoesMetricsGeneration
        shoesMetricsPoller = watchdogExecutor.scheduleAtFixedRate(
            {
                val sample = stats.sample() ?: return@scheduleAtFixedRate
                serviceExecutor.execute {
                    if (shoesMetricsGeneration != generation) return@execute
                    if (activeCore != TunnelEngine.CORE_SHOES) return@execute
                    traffic.update(sample.uploadBytes, sample.downloadBytes)
                    val map = mapOf<String, Any>(
                        "uploadBytes" to traffic.uploadTotal,
                        "downloadBytes" to traffic.downloadTotal,
                        "uploadSpeed" to sample.uploadSpeed,
                        "downloadSpeed" to sample.downloadSpeed,
                        "ping" to 0,
                        "durationSeconds" to currentDurationSeconds(),
                    )
                    latestMetrics.set(map)
                    onMetricsUpdated?.invoke(map)
                    notifications.refreshThrottled()
                }
            },
            SHOES_METRICS_INTERVAL_MS,
            SHOES_METRICS_INTERVAL_MS,
            TimeUnit.MILLISECONDS,
        )
    }

    private fun stopShoesMetricsLocked() {
        shoesMetricsGeneration++
        shoesMetricsPoller?.cancel(false)
        shoesMetricsPoller = null
        shoesTrafficStats = null
    }

    private fun hasActiveCoreLocked(): Boolean = commandServer != null || shoesEngine?.isRunning() == true

    /** Останавливает ядро, сохраняя TUN для переключения или Kill Switch. */
    private fun stopShoesEngineLocked() {
        shoesWatchdogGeneration++
        shoesWatchdog?.cancel(false)
        shoesWatchdog = null
        shoesEngine?.stop()
        shoesEngine = null
        shoesProfile = null
    }

    private fun ensureFullTunLocked(
        mtu: Int,
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
    ): ParcelFileDescriptor? {
        tunPfd?.takeIf {
            fullTunMtu == mtu &&
                fullTunInclude == includePackages &&
                fullTunExclude == excludePackages
        }?.let { return it }
        val fullTun = TunConfigurator.establishFullTunnel(
            vpnService = this,
            mtu = mtu,
            logWarn = { msg -> Log.w(TAG, msg) },
            logError = { msg, err -> Log.e(TAG, "$msg: ${err.javaClass.simpleName}") },
            includePackages = includePackages,
            excludePackages = excludePackages,
        ) ?: return null
        replaceTunLocked(fullTun, mtu, includePackages, excludePackages)
        return fullTun
    }

    private fun replaceTunLocked(
        newPfd: ParcelFileDescriptor,
        mtu: Int?,
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
    ) {
        val previous = tunPfd
        tunPfd = newPfd
        fullTunMtu = mtu
        fullTunInclude = includePackages
        fullTunExclude = excludePackages
        runCatching { previous?.close() }
    }

    private fun finishShoesFailureLocked(code: String) {
        val killSwitch = isKillSwitchEnabled(applicationContext)
        val held = killSwitch && enterBlackholeHoldLocked()
        if (!killSwitch) stopTunnelLocked(updateToDisconnected = false)
        updateStatus("error")
        if (held) {
            notifyKillSwitchHeld()
        } else {
            onError?.invoke(if (killSwitch) "kill_switch_unavailable" else code)
            if (!killSwitch) stopSelf()
        }
        notifications.refresh(force = true)
    }

    /**
     * Ядро умерло само (фатальная ошибка). При включённом Kill Switch ставим
     * чистую чёрную дыру TUN, чтобы не протекло ни одного пакета; иначе
     * честно гасим туннель и сообщаем об ошибке.
     *
     * Для sing-box это вызывает `CommandServerHandler.serviceStop`, для shoes —
     * [scheduleShoesWatchdog]: у shoes нет колбэка «ядро остановилось».
     * Вызывать строго на [serviceExecutor].
     */
    private fun handleCoreStoppedLocked() {
        notifyReloadOutcome(success = false, error = "core stopped")
        recordCoreLog("warn: core stopped unexpectedly")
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

    /** Поколение привязано к shoes, поэтому обычные команды сервиса не сбивают наблюдение. */
    private fun scheduleShoesWatchdog() {
        shoesWatchdog?.cancel(false)
        val generation = ++shoesWatchdogGeneration
        shoesWatchdog = watchdogExecutor.schedule({
            serviceExecutor.execute {
                if (activeInstance !== this || shoesWatchdogGeneration != generation) return@execute
                val engine = shoesEngine ?: return@execute
                if (!engine.isRunning()) {
                    stopShoesEngineLocked()
                    handleCoreStoppedLocked()
                    return@execute
                }
                scheduleShoesWatchdog()
            }
        }, SHOES_WATCHDOG_INTERVAL_MS, TimeUnit.MILLISECONDS)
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
        nextKillSwitch: Boolean? = null,
        core: String? = null,
        seq: Long = commandSeq.get(),
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
    ) {
        val requestedCore = core ?: activeCore ?: TunnelEngine.CORE_SING_BOX
        if (activeCore != null && requestedCore != activeCore && currentStatus != "disconnected") {
            notifyReloadOutcome(success = false, error = "reconnect to change tunnel core")
            return
        }
        if (requestedCore == TunnelEngine.CORE_SHOES && shoesEngine != null && currentStatus == "connected") {
            performShoesReloadLocked(configJson, nextKillSwitch, seq, includePackages, excludePackages)
            return
        }
        if (commandServer == null || currentStatus != "connected") {
            // Ядро ещё не работает: восстанавливаем сессию полным стартом.
            val prevKS = isKillSwitchEnabled(applicationContext)
            if (nextKillSwitch != null) {
                setKillSwitchEnabled(applicationContext, prevKS || nextKillSwitch)
            }
            if (currentStatus == "disconnected") updateStatus("connecting")
            val started = startTunnelLocked(
                configJson,
                core = requestedCore,
                seq = seq,
                includePackages = includePackages,
                excludePackages = excludePackages,
            )
            if (nextKillSwitch != null) {
                setKillSwitchEnabled(applicationContext, if (started) nextKillSwitch else prevKS)
            }
            notifyReloadOutcome(started, if (started) null else "tunnel start failed")
            return
        }

        // 1. Валидация нового конфига: при ошибке старый туннель не тронут —
        //    рестарт ядра не нужен (Zero-Drop), просто откатываем отказ в Dart.
        try {
            Libbox.checkConfig(configJson)
        } catch (e: Exception) {
            val code = e.javaClass.simpleName
            Log.w(TAG, "Live reload rejected (invalid config): $code")
            notifyReloadOutcome(success = false, error = code)
            return
        }

        // 2. Живой reload: ядро само закроет старый инстанс и переоткроет TUN
        //    через PlatformInterface.openTun (смена tunPfd в коллбэке моста).
        val error: String?
        try {
            commandServer?.startOrReloadService(configJson, OverrideOptions())
            FetuVpnSupport.purgePlaintextConfig(applicationContext)
            if (nextKillSwitch != null) {
                setKillSwitchEnabled(applicationContext, nextKillSwitch)
            }
            lastGoodConfig = configJson
            persistConfigLocked(configJson)
            updateStatus("connected")
            notifyReloadOutcome(success = true, error = null)
            return
        } catch (e: Exception) {
            error = e.javaClass.simpleName
            Log.e(TAG, "Live reload failed: $error")
            recordCoreLog("error: live reload failed ($error)")
        }

        // Неудачный reload: туннель обязан остаться рабочим (Zero-Drop).
        val restored = try {
            val fallback = lastGoodConfig ?: vault()?.load()?.configJson
            if (fallback.isNullOrBlank()) {
                false
            } else {
                commandServer?.startOrReloadService(fallback, OverrideOptions())
                true
            }
        } catch (e: Exception) {
            Log.e(TAG, "Rollback to last good config failed: ${e.javaClass.simpleName}")
            false
        }

        if (restored) {
            // Старый конфиг снова работает — туннель жив, сообщаем об отказе reload.
            updateStatus("connected")
            notifyReloadOutcome(success = false, error = error)
        } else if (isKillSwitchEnabled(applicationContext) && enterBlackholeHoldLocked()) {
            updateStatus("error")
            notifyKillSwitchHeld()
            notifyReloadOutcome(success = false, error = error)
            notifications.refresh(force = true)
        } else {
            // Восстановить не удалось: честный статус ошибки и остановка.
            stopTunnelLocked(updateToDisconnected = false)
            updateStatus("error")
            onError?.invoke("reload_failed")
            notifyReloadOutcome(success = false, error = error)
            stopSelf()
        }
    }

    /**
     * Shoes меняет профиль перезапуском Rust-задачи. При прежнем MTU и прежних
     * фильтрах приложений сохраняем один TUN; иначе (в т.ч. при смене правил
     * «по приложениям») TUN переустанавливается с новыми фильтрами. Новый TUN
     * (другой MTU) сразу берём под управление сервиса, чтобы отказ JNI оставил
     * маршрут закрытым. Откат использует уже готовый профиль с его фильтрами.
     */
    private fun performShoesReloadLocked(
        configYaml: String,
        nextKillSwitch: Boolean?,
        seq: Long,
        includePackages: List<String>,
        excludePackages: List<String>,
    ) {
        val engine = checkNotNull(shoesEngine)
        val previous = checkNotNull(shoesProfile)
        val replacement = engine.prepare(configYaml, includePackages, excludePackages)
        if (replacement == null || commandSeq.get() != seq) {
            notifyReloadOutcome(success = false, error = "shoes reload rejected before restart")
            return
        }

        engine.stop()
        val tun = ensureFullTunLocked(
            replacement.mtu,
            replacement.includePackages,
            replacement.excludePackages,
        )
        if (tun != null && engine.start(replacement, tun)) {
            shoesProfile = replacement
            if (nextKillSwitch != null) setKillSwitchEnabled(applicationContext, nextKillSwitch)
            publishShoesConfigLocked(configYaml)
            notifyReloadOutcome(success = true, error = null)
            return
        }

        val fallbackTun = ensureFullTunLocked(
            previous.mtu,
            previous.includePackages,
            previous.excludePackages,
        )
        if (fallbackTun != null && engine.start(previous, fallbackTun)) {
            scheduleShoesWatchdog()
        } else {
            finishShoesFailureLocked("reload_failed")
        }
        recordCoreLog("error: shoes reload rejected")
        notifyReloadOutcome(success = false, error = "shoes reload rejected")
    }

    /** Сохраняет конфиг в зашифрованное хранилище (правило 17) + сессию уведомления. */
    private fun persistConfigLocked(configJson: String) {
        val core = activeCore ?: return
        val include = if (core == TunnelEngine.CORE_SHOES) fullTunInclude else emptyList()
        val exclude = if (core == TunnelEngine.CORE_SHOES) fullTunExclude else emptyList()
        vault()?.save(
            configJson,
            notifications.session.toJson(),
            core = core,
            includePackages = include,
            excludePackages = exclude,
        )
    }

    private fun vault(): TunnelConfigVault? = configVault

    /** Останавливает только ядро (любое), сохраняя текущий `tunPfd` как защиту Kill Switch. */
    private fun clearCoreOnlyLocked() {
        stopShoesMetricsLocked()
        stopShoesEngineLocked()
        try {
            commandClient?.disconnect()
        } catch (_: Exception) {
        }
        commandClient = null

        try {
            commandServer?.closeService()
        } catch (_: Exception) {
        }
        try {
            commandServer?.close()
        } catch (_: Exception) {
        }
        commandServer = null

        platformBridge?.shutdown()
        platformBridge = null

        latestMetrics.set(emptyMetrics())
        connectedAtElapsedMs = 0L
        traffic.reset()
        notifications.reset()
    }

    /** Удерживает полный Android-маршрут без читающего его ядра. */
    private fun enterBlackholeHoldLocked(): Boolean {
        // Полный TUN без фильтров покрывает все приложения и оба семейства.
        // TUN с фильтрами приложений (правила shoes) исключённые приложения
        // не блокирует — переоткрываем интерфейс без фильтров, чтобы при сбое
        // ядра не протекло ни одного пакета (инвариант Kill Switch).
        val reusable = tunPfd != null &&
            (fullTunMtu != null || killSwitchHolding) &&
            fullTunInclude.isEmpty() &&
            fullTunExclude.isEmpty()
        val held = reusable ||
            ensureFullTunLocked(TunConfigurator.DEFAULT_MTU) != null
        clearCoreOnlyLocked()
        killSwitchHolding = held
        return held
    }

    /** Уведомляет Flutter только после установки маршрута блокировки. */
    private fun notifyKillSwitchHeld() {
        onError?.invoke("kill_switch_active")
    }

    /**
     * Переводит сервис в удержание Kill Switch без конфига (L-6): blackhole вместо остановки.
     * Если blackhole не поднялся — `kill_switch_unavailable` и остановка сервиса.
     */
    private fun holdKillSwitchLocked(startId: Int) {
        val held = enterBlackholeHoldLocked()
        updateStatus("error")
        if (held) {
            notifyKillSwitchHeld()
            notifications.refresh(force = true)
        } else {
            onError?.invoke("kill_switch_unavailable")
            stopForegroundSafely(startId)
        }
    }

    private fun clearTunnelLocked() {
        clearCoreOnlyLocked()
        try {
            tunPfd?.close()
        } catch (_: Exception) {
        }
        tunPfd = null
        fullTunMtu = null
        fullTunInclude = emptyList()
        fullTunExclude = emptyList()
        killSwitchHolding = false
    }

    private fun stopTunnelLocked(updateToDisconnected: Boolean) {
        clearTunnelLocked()
        if (updateToDisconnected) {
            activeCore = null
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

    /** Восстанавливает данные уведомления из хранилища (перезапуск без UI). */
    private fun applySessionFromVault() {
        val record = vault()?.load() ?: return
        val session = record.sessionJson ?: return
        if (notifications.applySession(session)) publishNodeName()
    }

    /** Публикует имя сервера для плитки и виджета и просит их перерисоваться. */
    private fun publishNodeName() {
        activeNodeName = notifications.session.nodeName
        QuickAccess.onStateChanged(applicationContext)
    }

    /** Сообщает Flutter итог live-reload (успех или отказ с причиной). */
    private fun notifyReloadOutcome(success: Boolean, error: String?) {
        onReloadResult?.invoke(success, error)
    }

    companion object {
        private const val TAG = "FetuVpnService"
        private const val NOTIFICATION_ID = TunnelNotificationFactory.NOTIFICATION_ID
        internal const val STATUS_INTERVAL_NS = 1_000_000_000L

        const val ACTION_CONNECT = "com.fetu.app.ACTION_CONNECT"
        const val ACTION_DISCONNECT = "com.fetu.app.ACTION_DISCONNECT"
        const val ACTION_RELOAD = "com.fetu.app.ACTION_RELOAD"
        const val ACTION_RESTART = "com.fetu.app.ACTION_RESTART"
        const val ACTION_UPDATE_SESSION = "com.fetu.app.ACTION_UPDATE_SESSION"
        const val ACTION_SET_KILL_SWITCH = "com.fetu.app.ACTION_SET_KILL_SWITCH"
        const val ACTION_ENTER_KILL_SWITCH_HOLD = "com.fetu.app.ACTION_ENTER_KILL_SWITCH_HOLD"
        const val EXTRA_CONFIG = "config"
        const val EXTRA_SESSION = "session"
        const val EXTRA_LIVE = "live"
        const val EXTRA_KILL_SWITCH = "killSwitch"
        /** Ядро туннеля: `singBox` (по умолчанию) или `shoes` (флаг разработчика). */
        const val EXTRA_CORE = "core"

        /** Фильтры приложений TUN для shoes: список имён пакетов. */
        const val EXTRA_TUN_INCLUDE = "tunInclude"
        const val EXTRA_TUN_EXCLUDE = "tunExclude"

        /** Конфиг лежит в staging-хранилище (слишком большой для Binder-extra, L-2). */
        const val EXTRA_CONFIG_STAGED = "configStaged"

        private const val CORE_WARN_THROTTLE_MS = 2_000L

        /** Период проверки «живо ли ядро shoes» (у него нет колбэка остановки). */
        private const val SHOES_WATCHDOG_INTERVAL_MS = 3_000L

        /** Период опроса TrafficStats для метрик shoes (не чаще раза в секунду). */
        private const val SHOES_METRICS_INTERVAL_MS = 1_000L

        /** Планировщик пауз watchdog (только sleep; работа — на serviceExecutor). */
        private val watchdogExecutor = Executors.newSingleThreadScheduledExecutor { runnable ->
            Thread(runnable, "FetuShoesWatchdog").apply { isDaemon = true }
        }

        /** Blackhole-TUN, пережившее destroy сервиса при включённом Kill Switch. */
        private val retainedBlackhole = AtomicReference<ParcelFileDescriptor?>(null)

        fun isKillSwitchEnabled(context: Context): Boolean =
            FetuVpnSupport.isKillSwitchEnabled(context)

        fun setKillSwitchEnabled(context: Context, enabled: Boolean) =
            FetuVpnSupport.setKillSwitchEnabled(context, enabled)

        internal fun classifyCoreLogLine(raw: String?): String? =
            FetuVpnSupport.classifyCoreLogLine(raw)

        internal fun recordCoreLog(raw: String?) {
            val clean = FetuVpnSupport.sanitizeCoreLogLine(raw) ?: return
            synchronized(coreLogsLock) {
                coreLogs.addLast(clean)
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
        var onReloadResult: ((Boolean, String?) -> Unit)? = null

        private val serviceExecutor = Executors.newSingleThreadExecutor { runnable ->
            Thread(runnable, "FetuVpnWorker").apply { isDaemon = true }
        }
        private val commandSeq = AtomicLong(0L)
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

        /** Ядро текущей сессии, чтобы Flutter применял её формат после восстановления. */
        val currentTunnelCore: String?
            get() = activeInstance?.activeCore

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
            statusRef.set(status)
            if (status == "disconnected") activeNodeName = ""
            onStatusChanged?.invoke(status)
            appContext?.let { QuickAccess.onStateChanged(it) }
        }

        private fun emptyMetrics(): Map<String, Any> = FetuVpnSupport.emptyMetrics()

        fun ensureLibboxSetup(context: Context) = FetuVpnSupport.ensureLibboxSetup(context)
    }
}
