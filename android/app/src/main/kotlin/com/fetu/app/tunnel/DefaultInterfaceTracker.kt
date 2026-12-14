package com.fetu.app.tunnel

/**
 * Снимок параметров дефолтного физического интерфейса для libbox.
 */
internal data class DefaultInterfaceState(
    val ifName: String,
    val ifIndex: Int,
    val isExpensive: Boolean,
    val isConstrained: Boolean,
) {
    companion object {
        val LOST = DefaultInterfaceState(
            ifName = "",
            ifIndex = -1,
            isExpensive = false,
            isConstrained = false,
        )
    }
}

/**
 * Потокобезопасный трекер состояния базовой сети и дефолтного интерфейса.
 *
 * Отсекает повторяющиеся события `onCapabilitiesChanged` (RSSI, оценка скорости),
 * когда сама сеть [N] и параметры интерфейса не менялись. Привязывает каждую
 * подписку к уникальному токену сессии [monitorToken] и поколению TUN, не давая
 * запоздалым коллбэкам записаться после `closeDefaultInterfaceMonitor`/`shutdown`
 * или перекрыть состояние новой сессии, без удержания блокировки на вызовах JNI.
 */
internal class DefaultInterfaceTracker<N : Any> {

    private val lock = Any()
    private var isShutdown = false
    private var monitorActive = false
    private var monitorToken: Long = 0L
    private var tunGeneration: Long = 0L

    private var appliedUnderlyingNetwork: N? = null
    private var appliedTunGeneration: Long = -1L

    private var reportedInterface: DefaultInterfaceState? = null
    private var reportedMonitorToken: Long = 0L

    /** Сбрасывает привязку сети при создании нового TUN (`establish()` её обнуляет). */
    fun onTunEstablished() {
        synchronized(lock) {
            tunGeneration++
            appliedUnderlyingNetwork = null
            appliedTunGeneration = -1L
        }
    }

    /**
     * Запускает новую сессию монитора и возвращает её уникальный токен,
     * либо `0L`, если мост уже остановлен (`shutdown`).
     */
    fun onMonitorStarted(): Long {
        synchronized(lock) {
            if (isShutdown) return 0L
            monitorActive = true
            monitorToken++
            reportedInterface = null
            reportedMonitorToken = 0L
            return monitorToken
        }
    }

    /** Проверяет, активен ли ещё монитор с указанным токеном [expectedMonitorToken]. */
    fun isMonitorActive(expectedMonitorToken: Long): Boolean {
        synchronized(lock) {
            return !isShutdown &&
                monitorActive &&
                expectedMonitorToken > 0L &&
                monitorToken == expectedMonitorToken
        }
    }

    /** Сбрасывает состояние при закрытии монитора (запоздалые коллбэки отклоняются). */
    fun onMonitorClosed() {
        synchronized(lock) {
            monitorActive = false
            monitorToken++
            tunGeneration++
            appliedUnderlyingNetwork = null
            appliedTunGeneration = -1L
            reportedInterface = null
            reportedMonitorToken = 0L
        }
    }

    /** Навсегда останавливает трекер при `shutdown()` моста. */
    fun onShutdown() {
        synchronized(lock) {
            isShutdown = true
            monitorActive = false
            monitorToken++
            tunGeneration++
            appliedUnderlyingNetwork = null
            appliedTunGeneration = -1L
            reportedInterface = null
            reportedMonitorToken = 0L
        }
    }

    /**
     * Возвращает токен поколения, если [network] нужно передать в
     * `VpnService.setUnderlyingNetworks`, либо `null`, если она уже применена
     * или переданный [expectedMonitorToken] устарел.
     */
    fun beginUnderlyingUpdate(
        network: N,
        expectedMonitorToken: Long? = null,
    ): Long? {
        synchronized(lock) {
            if (isShutdown) return null
            if (expectedMonitorToken != null &&
                (!monitorActive || monitorToken != expectedMonitorToken)
            ) {
                return null
            }
            if (appliedUnderlyingNetwork == network &&
                appliedTunGeneration == tunGeneration
            ) {
                return null
            }
            return tunGeneration
        }
    }

    /** Фиксирует успешное применение [network], если не было сброса/остановки. */
    fun commitUnderlyingUpdate(
        network: N,
        generation: Long,
        expectedMonitorToken: Long? = null,
    ) {
        synchronized(lock) {
            if (isShutdown || generation != tunGeneration) return
            if (expectedMonitorToken != null &&
                (!monitorActive || monitorToken != expectedMonitorToken)
            ) {
                return
            }
            appliedUnderlyingNetwork = network
            appliedTunGeneration = generation
        }
    }

    /**
     * Возвращает [expectedMonitorToken], если [state] отличается от последнего
     * переданного в активной сессии, либо `null` при повторе/устаревшем токене.
     */
    fun beginInterfaceUpdate(
        expectedMonitorToken: Long,
        state: DefaultInterfaceState,
    ): Long? {
        synchronized(lock) {
            if (!isMonitorActiveLocked(expectedMonitorToken)) return null
            if (reportedInterface == state &&
                reportedMonitorToken == expectedMonitorToken
            ) {
                return null
            }
            return expectedMonitorToken
        }
    }

    /**
     * Сбрасывает привязанную сеть при полной потере физических сетей и
     * возвращает [expectedMonitorToken] для однократной отправки [DefaultInterfaceState.LOST].
     */
    fun beginNetworkLost(expectedMonitorToken: Long): Long? {
        synchronized(lock) {
            if (!isMonitorActiveLocked(expectedMonitorToken)) return null
            tunGeneration++
            appliedUnderlyingNetwork = null
            appliedTunGeneration = -1L
            if (reportedInterface == DefaultInterfaceState.LOST &&
                reportedMonitorToken == expectedMonitorToken
            ) {
                return null
            }
            return expectedMonitorToken
        }
    }

    /** Фиксирует успешную отправку [state], если сессия с [token] всё ещё активна. */
    fun commitInterfaceUpdate(state: DefaultInterfaceState, token: Long) {
        synchronized(lock) {
            if (!isMonitorActiveLocked(token)) return
            reportedInterface = state
            reportedMonitorToken = token
        }
    }

    private fun isMonitorActiveLocked(expectedToken: Long): Boolean =
        !isShutdown && monitorActive && expectedToken > 0L && monitorToken == expectedToken
}
