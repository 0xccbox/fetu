package com.shoesproxy

/**
 * JNI-объявления ядра shoes (`libshoes.so`, v0.3.8 + патч `validateConfig`).
 *
 * Пакет и имена жёстко привязаны к JNI-символам Rust
 * (`Java_com_shoesproxy_ShoesNative_init`, `_start`, `_validateConfig`, `_stop`,
 * `_isRunning`, `_getVersion`),
 * поэтому класс обязан лежать именно в `com.shoesproxy`, а методы — называться
 * точно так же. Kotlin-объект с `@JvmStatic external` даёт нужные имена.
 *
 * Загрузка библиотеки — ленивая: в обычной сборке (флаг разработчика выключен)
 * `libshoes.so` отсутствует, и [load] честно возвращает `false`, не роняя приложение.
 */
object ShoesNative {
    @Volatile
    private var loaded = false

    /** `true`, если `libshoes.so` загружена. */
    val isLoaded: Boolean get() = loaded

    /** Подгружает `libshoes.so`; безопасно вызывать с потока UI и сервиса. */
    @Synchronized
    fun load(): Boolean {
        if (loaded) return true
        loaded = try {
            System.loadLibrary("shoes")
            true
        } catch (_: Throwable) {
            false
        }
        return loaded
    }

    /** Rust пишет свои сообщения напрямую в logcat, включая адреса трафика. Выключаем этот поток. */
    fun initialize(): Boolean = load() && runCatching { init("off") == 0 }.getOrDefault(false)

    /** Версия ядра (из Cargo.toml) или пустая строка, если библиотека не загружена. */
    fun versionOrNull(): String = if (loaded) runCatching { getVersion() ?: "" }.getOrDefault("") else ""

    /** `true`, если служба ядра сейчас работает. */
    fun isRunningOrNull(): Boolean = loaded && runCatching { isRunning() }.getOrDefault(false)

    /**
     * Запускает ядро с YAML-конфигом [configYaml] (в памяти, без файла).
     *
     * [protect] — объект с методом `protect(int): Boolean`; JNI-мост ядра зовёт
     * его для каждого исходящего сокета, чтобы тот шёл мимо TUN (`VpnService.protect`).
     * Возвращает `true` при успехе. Вызов отклоняется, если предыдущая служба
     * не остановлена — вызывающий обязан сначала вызвать [stop].
     */
    fun startOrNull(configYaml: String, protect: Any): Boolean =
        loaded && runCatching { start(configYaml, protect) > 0 }.getOrDefault(false)

    /**
     * Проверяет YAML-конфиг в ядре, не запуская и не останавливая службу.
     *
     * Позволяет отклонить плохой конфиг до остановки работающего ядра, поэтому
     * неудачная перезагрузка не трогает живой туннель. Требует нашу сборку
     * `libshoes.so` с JNI-функцией `validateConfig`.
     */
    fun validateConfigOrNull(configYaml: String): Boolean =
        loaded && runCatching { validateConfig(configYaml) }.getOrDefault(false)

    /** Останавливает ядро (ядро само ждёт завершения до 5 секунд). */
    fun stopOrNull() {
        if (loaded) runCatching { stop(0L) }
    }

    // --- JNI (имена и сигнатуры совпадают с src/ffi/android.rs shoes v0.3.8) ----------

    @JvmStatic
    external fun init(logLevel: String): Int

    @JvmStatic
    external fun getVersion(): String?

    @JvmStatic
    external fun isRunning(): Boolean

    @JvmStatic
    external fun start(configYaml: String, protect: Any): Long

    @JvmStatic
    external fun validateConfig(configYaml: String): Boolean

    @JvmStatic
    external fun stop(handle: Long)
}
