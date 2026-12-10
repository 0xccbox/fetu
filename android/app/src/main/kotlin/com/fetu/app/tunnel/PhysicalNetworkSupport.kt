package com.fetu.app.tunnel

/**
 * Чистые правила выбора физической сети, общие для всех ядер.
 *
 * Вынесены из моста платформы sing-box, чтобы зонды и мониторинг здоровья
 * канала работали в сборке без библиотеки sing-box.
 */
internal object PhysicalNetworkSupport {

    /**
     * Пригодна ли сеть для обхода VPN: нужен интернет и отсутствие VPN.
     *
     * Флаги [validated]/[notMetered] учитываются только когда их требует
     * вызывающий: при поиске запасной сети подходит и неподтверждённая.
     */
    fun hasPhysicalInternetCapabilities(
        hasInternet: Boolean,
        notVpn: Boolean,
        validated: Boolean = false,
        notMetered: Boolean = false,
        requireValidated: Boolean = false,
        requireNotMetered: Boolean = false,
    ): Boolean {
        if (!hasInternet || !notVpn) return false
        if (requireValidated && !validated) return false
        if (requireNotMetered && !notMetered) return false
        return true
    }

    /**
     * Состояние интернета на физической сети по флагам ОС (слой 2 проверки
     * «жив ли интернет»). Пакетов в сеть не отправляет — только читает флаги.
     *
     * `true` — ОС подтвердила выход в интернет на не-VPN сети;
     * `false` — физической сети с интернетом нет вовсе (авиарежим, нет Wi-Fi и
     * сотовой связи): утечки невозможны, туннель рвать нельзя;
     * `null` — сеть есть, но выход не подтверждён (портал, оборванный роутер,
     * заблокирован проверочный узел самой ОС) — вывода нет, решают сетевые точки.
     */
    fun resolveSystemInternetState(
        anyPhysicalNetwork: Boolean,
        anyValidatedNetwork: Boolean,
    ): Boolean? = when {
        anyValidatedNetwork -> true
        anyPhysicalNetwork -> null
        else -> false
    }

    /**
     * Перебирает интерфейсы, не роняя вызывающий код.
     *
     * Android может отказать в перечислении (netlink/SELinux) или на отдельном
     * элементе — тогда возвращается всё, что удалось собрать.
     */
    fun <T, R> safeMapInterfaces(
        provider: () -> java.util.Enumeration<T>?,
        mapper: (T) -> R?,
    ): List<R> {
        val list = mutableListOf<R>()
        val interfaces = try {
            provider()
        } catch (_: Exception) {
            return emptyList()
        } ?: return emptyList()

        while (true) {
            val item = try {
                if (!interfaces.hasMoreElements()) break
                interfaces.nextElement()
            } catch (_: Exception) {
                break
            }
            try {
                mapper(item)?.let(list::add)
            } catch (_: Exception) {
            }
        }
        return list
    }
}
