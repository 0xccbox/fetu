package com.fetu.app.tunnel

import android.os.ParcelFileDescriptor

/**
 * Ядро sing-box (libbox) за пределами сервиса.
 *
 * Сервис не обращается к библиотеке напрямую: общение идёт через этот интерфейс
 * и обезличенные колбэки.
 */
internal interface SingBoxEngine {
    /** События ядра, которые обрабатывает сервис. */
    interface Callbacks {
        /** Ядро открыло TUN — сервис забирает дескриптор под своё управление. */
        fun onTunOpened(pfd: ParcelFileDescriptor)

        /** Срез счётчиков ядра: скорость и накопленный объём в байтах. */
        fun onTraffic(uplink: Long, downlink: Long, uplinkTotal: Long, downlinkTotal: Long)

        /** Строка лога ядра; сервис сам решает, что обезличенно уйдёт наружу. */
        fun onLogLine(message: String)

        /** Ядро остановилось само (фатальная ошибка). */
        fun onCoreStopped()
    }

    /** Создан ли сервер команд ядра. */
    val isRunning: Boolean

    /** Создаёт сервер команд и подписку на метрики; повторный вызов безопасен. */
    fun ensureStarted()

    /** Проверяет конфиг до запуска; бросает исключение, если конфиг невалиден. */
    @Throws(Exception::class)
    fun validate(config: String)

    /** Запускает конфиг или перезагружает его без разрыва сессии ядра. */
    @Throws(Exception::class)
    fun startOrReload(config: String)

    /**
     * Лёгкий сброс сетевого пути внутри ядра без перезагрузки конфига и пересоздания TUN:
     * закрывает устаревшие соединения, сбрасывает кэш DNS и перепривязывает транспорты.
     */
    fun resetNetwork()

    /** Будит сетевые циклы ядра (выход из потери сети или сна экрана). */
    fun wake()

    /** Перебиндить только доказуемо протухшие UDP/WG-эндпоинты в ядре (без разрыва здоровых). */
    fun rebindStaleEndpoints()

    /** Останавливает ядро и подписку, не трогая TUN. */
    fun close()
}
