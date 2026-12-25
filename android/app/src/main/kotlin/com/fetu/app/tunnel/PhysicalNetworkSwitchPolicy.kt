package com.fetu.app.tunnel

/**
 * Какое лёгкое восстановление ядра нужно после обновления физического интерфейса.
 */
enum class PhysicalRecoveryKind {
    /** Физический путь не менялся (шум RSSI/скорости) — ничего не делаем. */
    NONE,

    /** Первая сеть в сессии монитора: интерфейс уже передан ядру, старых сокетов этой сессии нет. */
    INITIAL_APPLY,

    /** Новый путь при живой сети: перебиндить протухшие endpoint'ы и закрыть старые сокеты. */
    REBIND_AND_RESET,

    /** Сеть вернулась после полной потери (авиарежим, сон радиомодуля): разбудить ядро и сбросить сеть. */
    WAKE_REBIND_AND_RESET,
}

/**
 * Чистая политика реакции моста на изменения физической сети.
 *
 * Различает реальную смену сетевого пути (Wi-Fi ↔ сотовая, другой `Network`)
 * от частых штатных колбэков `onCapabilitiesChanged` на той же сети. Только
 * реальная смена пути или выход из потери сети дают сброс устаревших соединений
 * ядра (`resetNetwork`).
 */
internal class PhysicalNetworkSwitchPolicy {
    private var lastNetworkKey: String? = null
    private var lastInterfaceName: String? = null
    private var lastTransport: String? = null
    private var networkLost: Boolean = false
    private var lastSnapshot: PhysicalNetworkSnapshotData? = null
    private var monitorEpochs: Int = 0

    /** Сбрасывает историю для новой сессии монитора, сохраняя флаг потери сети при необходимости. */
    fun onSessionReset(preserveLostState: Boolean = false) {
        lastNetworkKey = null
        lastInterfaceName = null
        lastTransport = null
        lastSnapshot = null
        networkLost = preserveLostState
        monitorEpochs++
    }

    /** Отмечает полную потерю физических сетей. */
    fun onNetworkLost() {
        networkLost = true
        lastSnapshot = null
    }

    /**
     * Фиксирует, что физическая сеть стала дефолтным интерфейсом ядра.
     *
     * [networkKey] — обезличенный ключ сети без адресов и SSID, [interfaceName] —
     * имя сетевого интерфейса (`wlan0`, `rmnet_data*`), [transport] — вид сети.
     */
    fun onInterfaceApplied(
        networkKey: String,
        interfaceName: String,
        transport: String,
    ): PhysicalRecoveryKind {
        val previousKey = lastNetworkKey
        val previousIf = lastInterfaceName
        val wasLost = networkLost
        lastNetworkKey = networkKey
        lastInterfaceName = interfaceName
        lastTransport = transport
        networkLost = false
        lastSnapshot = PhysicalNetworkSnapshotData(kind = transport, networkKey = networkKey)

        if (wasLost) return PhysicalRecoveryKind.WAKE_REBIND_AND_RESET
        if (previousKey == networkKey && previousIf == interfaceName) {
            return PhysicalRecoveryKind.NONE
        }
        return if (previousKey == null && monitorEpochs <= 1) {
            PhysicalRecoveryKind.INITIAL_APPLY
        } else {
            // previousKey == null, а сеть не пропадала (wasLost == false): это просто
            // перезапуск монитора при live-reload на ТОЙ ЖЕ сети. Сбрасывать свежие
            // сокеты нельзя — иначе каждый reloadConfig порождает новую смену сети.
            if (previousKey == null) PhysicalRecoveryKind.INITIAL_APPLY
            else PhysicalRecoveryKind.REBIND_AND_RESET
        }
    }

    /** Обезличенный снимок текущей физической сети для передачи в Dart. */
    fun currentSnapshot(): PhysicalNetworkSnapshotData? = if (networkLost) null else lastSnapshot
}

/**
 * Обезличенный снимок физической сети для Dart-слоя (без SSID и IP).
 */
data class PhysicalNetworkSnapshotData(
    val kind: String,
    val networkKey: String,
) {
    fun toMap(): Map<String, Any> = mapOf(
        "kind" to kind,
        "networkKey" to networkKey,
    )
}
