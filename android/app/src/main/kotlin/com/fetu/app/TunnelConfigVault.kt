package com.fetu.app

import android.content.Context
import android.os.UserManager
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import android.util.Log
import java.io.File
import java.io.FileNotFoundException
import java.io.IOException
import java.security.KeyStore
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Зашифрованная последняя рабочая конфигурация для служебных перезапусков без UI. */
class TunnelConfigVault(context: Context, fileName: String = VAULT_FILE) {
    private val context = context.applicationContext
    private val file = File(File(context.filesDir, "tunnel"), fileName)
    private val legacyTemp = File(file.path + ".tmp")
    private val backup = File(file.path + ".bak")
    private val pending = File(file.path + ".new")
    private val atomicFile = AtomicFile(file)
    private val usesBootMeta = fileName == VAULT_FILE
    private val metaPrefs by lazy {
        context.getSharedPreferences(META_PREFS, Context.MODE_PRIVATE)
    }

    /** Читает предыдущую запись, сохраняя её при временном отказе ОС или хранилища. */
    internal fun load(): VaultLoad = synchronized(vaultLock) {
        removeLegacyTempLocked()
        if (!isUserUnlocked()) return@synchronized VaultLoad.Unavailable
        val hadFile = file.exists() || backup.exists()
        val result = decode(
            read = {
                try {
                    atomicFile.readFully()
                } catch (e: FileNotFoundException) {
                    // FileNotFoundException also covers permission and I/O failures.
                    if (file.exists() || backup.exists()) throw IOException(e)
                    throw e
                }
            },
            readKey = { keyStore().getKey(VAULT_KEY_ALIAS, null) as? SecretKey },
        )
        if (result == VaultLoad.Corrupt || result == VaultLoad.KeyLost ||
            (result == VaultLoad.Missing && hadFile)
        ) {
            when (result) {
                VaultLoad.Corrupt -> Log.w(TAG, "VAULT_CORRUPT")
                VaultLoad.KeyLost -> Log.w(TAG, "VAULT_KEY_LOST")
                VaultLoad.Missing -> Log.i(TAG, "VAULT_OBSOLETE_CLEARED")
                else -> {}
            }
            clearLocked()
        }
        result
    }

    /** Сохраняет конфиг и сессию, оставляя предыдущую запись при отказе записи. */
    fun save(
        config: String,
        session: String?,
    ): Boolean = synchronized(vaultLock) {
        removeLegacyTempLocked()
        try {
            val cipher = Cipher.getInstance(TRANSFORMATION)
            check(isUserUnlocked())
            val keyStore = keyStore()
            try {
                val key = keyStore.getKey(VAULT_KEY_ALIAS, null) as? SecretKey ?: generateKey()
                cipher.init(Cipher.ENCRYPT_MODE, key)
            } catch (_: KeyPermanentlyInvalidatedException) {
                cipher.init(Cipher.ENCRYPT_MODE, generateKey())
            }
            val plain = encode(config, session)
            val encrypted = try {
                cipher.doFinal(plain)
            } finally {
                plain.fill(0)
            }
            val iv = cipher.iv
            check(iv.size == IV_LENGTH)
            val output = atomicFile.startWrite()
            try {
                output.write(iv)
                output.write(encrypted)
                // AtomicFile logs sync failures internally. Detect them before committing.
                output.fd.sync()
            } catch (e: Exception) {
                atomicFile.failWrite(output)
                throw e
            }
            atomicFile.finishWrite(output)
            // finishWrite has no result and may log a rename/delete failure without throwing.
            if (!file.isFile || pending.exists() || backup.exists()) throw IOException()
            if (usesBootMeta) writeCurrentBootLocked()
            true
        } catch (e: Exception) {
            Log.w(TAG, "VAULT_SAVE_FAILED ${e.javaClass.simpleName}")
            false
        }
    }

    /** Удаляет сохранённый конфиг после явного отключения или отзыва доступа. */
    fun clear() = synchronized(vaultLock) { clearLocked() }

    /** Удаляет остаток старого формата атомарной записи, включая обновление приложения. */
    internal fun removeLegacyTemp() = synchronized(vaultLock) { removeLegacyTempLocked() }

    private fun removeLegacyTempLocked() {
        if (legacyTemp.exists() && !legacyTemp.delete()) Log.w(TAG, "VAULT_TEMP_CLEANUP_FAILED")
    }

    private fun clearLocked() {
        atomicFile.delete()
        removeLegacyTempLocked()
        if (usesBootMeta && metaPrefs.getInt(KEY_BOOT_COUNT, -1) != -1) {
            metaPrefs.edit().remove(KEY_BOOT_COUNT).commit()
        }
        if (file.exists() || backup.exists() || pending.exists()) Log.w(TAG, "VAULT_CLEAR_FAILED")
    }

    /** Проверяет наличие завершённой записи, включая резервный файл старого Android. */
    fun isPresent(): Boolean = synchronized(vaultLock) { file.isFile || backup.isFile }

    /** Номер загрузки устройства, при которой была сохранена запись (-1, если неизвестен). */
    fun savedBootCount(): Int = synchronized(vaultLock) {
        if (!usesBootMeta) return@synchronized -1
        metaPrefs.getInt(KEY_BOOT_COUNT, -1)
    }

    /** Отмечает уже сохранённый конфиг как используемый в текущей загрузке (после восстановления). */
    fun markCurrentBoot() = synchronized(vaultLock) {
        if (usesBootMeta && isPresent()) writeCurrentBootLocked()
    }

    private fun writeCurrentBootLocked() {
        val bootCount = currentBootCount()
        if (bootCount < 0 || metaPrefs.getInt(KEY_BOOT_COUNT, -1) == bootCount) return
        metaPrefs.edit().putInt(KEY_BOOT_COUNT, bootCount).commit()
    }

    /** Сохранена ли запись в текущей загрузке устройства (а не до перезагрузки). */
    fun savedInCurrentBoot(context: Context): Boolean {
        val saved = savedBootCount()
        val current = currentBootCount(context)
        return saved >= 0 && current >= 0 && saved == current
    }

    private fun currentBootCount(context: Context = this.context): Int = runCatching {
        Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, -1)
    }.getOrDefault(-1)

    private fun isUserUnlocked(): Boolean = runCatching {
        context.getSystemService(UserManager::class.java)?.isUserUnlocked == true
    }.getOrDefault(false)

    private fun generateKey(): SecretKey =
        KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE).apply {
            init(
                KeyGenParameterSpec.Builder(
                    VAULT_KEY_ALIAS,
                    KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
                )
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(KEY_BITS)
                    .build(),
            )
        }.generateKey()

    companion object {
        private const val TAG = "TunnelConfigVault"
        private const val VAULT_FILE = "tunnel-config.bin"
        private const val STAGING_FILE = "tunnel-config.staged.bin"
        private const val VAULT_KEY_ALIAS = "fetu_tunnel_config_key"
        private const val META_PREFS = "fetu_vault_meta"
        private const val KEY_BOOT_COUNT = "boot_count"
        private const val ANDROID_KEYSTORE = "AndroidKeyStore"
        private const val TRANSFORMATION = "AES/GCM/NoPadding"
        private const val IV_LENGTH = 12
        private const val TAG_BITS = 128
        private const val KEY_BITS = 256
        private const val SEPARATOR: Byte = 0
        private const val LEGACY_SING_BOX_CORE = "singBox"
        private val vaultLock = Any()

        /** Removes the former staging files when upgrading an existing installation. */
        internal fun clearLegacyStaging(context: Context) = TunnelConfigVault(context, STAGING_FILE).clear()

        private fun keyStore(): KeyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }

        internal fun decode(read: () -> ByteArray, readKey: () -> SecretKey?): VaultLoad {
            val bytes = try {
                read()
            } catch (_: FileNotFoundException) {
                return VaultLoad.Missing
            } catch (_: Exception) {
                return VaultLoad.Unavailable
            }
            if (bytes.size <= IV_LENGTH + TAG_BITS / Byte.SIZE_BITS) return VaultLoad.Corrupt

            try {
                val key = readKey() ?: return VaultLoad.KeyLost
                val cipher = Cipher.getInstance(TRANSFORMATION)
                cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(TAG_BITS, bytes, 0, IV_LENGTH))
                val plain = cipher.doFinal(bytes, IV_LENGTH, bytes.size - IV_LENGTH)
                return try {
                    parse(plain)
                } finally {
                    plain.fill(0)
                }
            } catch (_: KeyPermanentlyInvalidatedException) {
                return VaultLoad.KeyLost
            } catch (_: AEADBadTagException) {
                return VaultLoad.Corrupt
            } catch (_: Exception) {
                return VaultLoad.Unavailable
            }
        }

        private fun encode(config: String, session: String?): ByteArray {
            val fields = listOf(config, session.orEmpty()).map { it.toByteArray(Charsets.UTF_8) }
            val plain = ByteArray(fields.sumOf { it.size } + fields.size - 1)
            var offset = 0
            for (field in fields) {
                field.copyInto(plain, offset)
                offset += field.size + 1 // The next byte remains the NUL separator.
                field.fill(0)
            }
            return plain
        }

        private fun parse(plain: ByteArray): VaultLoad {
            fun separator(start: Int): Int = (start until plain.size).firstOrNull { plain[it] == SEPARATOR }
                ?: plain.size
            fun text(start: Int, end: Int): String = String(plain, start, end - start, Charsets.UTF_8)

            val configEnd = separator(0)
            if (configEnd == plain.size) return VaultLoad.Corrupt
            val rawConfig = text(0, configEnd).takeUnless { it.isBlank() } ?: return VaultLoad.Corrupt
            val isJsonConfig = rawConfig.trimStart().startsWith("{")
            val coreOrSessionStart = configEnd + 1
            val coreEnd = separator(coreOrSessionStart)
            // Current format (and pre-multi-core legacy): `config\0session`.
            if (coreEnd == plain.size) {
                if (!isJsonConfig) return VaultLoad.Missing
                return VaultLoad.Ready(
                    TunnelConfigRecord(
                        stripLegacyClashApi(rawConfig),
                        text(coreOrSessionStart, coreEnd).ifBlank { null },
                    ),
                )
            }
            // Legacy multi-core format: `config\0core\0session[\0include\0exclude]`.
            val core = text(coreOrSessionStart, coreEnd)
            if (!isJsonConfig || (core.isNotEmpty() && core != LEGACY_SING_BOX_CORE)) {
                return VaultLoad.Missing
            }
            val sessionStart = coreEnd + 1
            val sessionEnd = separator(sessionStart)
            val session = text(sessionStart, sessionEnd).ifBlank { null }
            return VaultLoad.Ready(TunnelConfigRecord(stripLegacyClashApi(rawConfig), session))
        }

        /**
         * Нужен ли конфигу внешний sidecar-модуль (OlcRTC/StormDNS).
         *
         * После перезагрузки или смерти процесса Android восстанавливает только
         * `sing-box` из vault, без процессов модулей. Конфиг с loopback `socks`
         * outbound тогда указывает в мёртвый порт: туннель нельзя поднимать
         * автоматически, пока приложение не запустит модуль заново.
         */
        internal fun requiresExternalModuleRuntime(configJson: String): Boolean {
            val outbounds = findObjectEntry(configJson, 0, configJson.length, "outbounds") ?: return false
            val arrayStart = skipWs(configJson, outbounds.valueStart, outbounds.valueEnd)
            if (arrayStart >= outbounds.valueEnd || configJson[arrayStart] != '[') return false
            val elements = scanArrayElements(configJson, arrayStart, outbounds.valueEnd) ?: return false
            for ((start, end) in elements) {
                val valueStart = skipWs(configJson, start, end)
                if (valueStart >= end || configJson[valueStart] != '{') continue
                val entries = scanObjectEntries(configJson, valueStart, end) ?: continue
                val type = entries.firstOrNull { it.key == "type" }?.let { stringValue(configJson, it) }
                if (type != "socks") continue
                val server = entries.firstOrNull { it.key == "server" }?.let { stringValue(configJson, it) }
                if (server == "127.0.0.1" || server == "::1" || server == "localhost") return true
            }
            return false
        }

        private fun stringValue(s: String, entry: JsonObjectEntry): String? {
            val start = skipWs(s, entry.valueStart, entry.valueEnd)
            if (start >= entry.valueEnd || s[start] != '"') return null
            return parseJsonString(s, start, entry.valueEnd)?.first
        }

        private fun scanArrayElements(s: String, start: Int, end: Int): List<Pair<Int, Int>>? {
            if (start >= end || s[start] != '[') return null
            val elements = mutableListOf<Pair<Int, Int>>()
            var i = skipWs(s, start + 1, end)
            if (i < end && s[i] == ']') return elements
            while (i < end) {
                val valueStart = skipWs(s, i, end)
                val valueEnd = scanValueEnd(s, valueStart, end) ?: return null
                elements.add(valueStart to valueEnd)
                val delim = skipWs(s, valueEnd, end)
                if (delim >= end) return null
                when (s[delim]) {
                    ',' -> i = skipWs(s, delim + 1, end)
                    ']' -> return elements
                    else -> return null
                }
            }
            return null
        }

        /**
         * Удаляет `experimental.clash_api` из конфигов, сохранённых до перехода на `libbox` без `with_clash_api`.
         *
         * Без этого первый перезапуск после обновления (Always-on / BOOT_COMPLETED) падает в `Libbox.checkConfig`.
         */
        internal fun stripLegacyClashApi(configJson: String): String {
            val exp = findObjectEntry(configJson, 0, configJson.length, "experimental") ?: return configJson
            val valStart = skipWs(configJson, exp.valueStart, exp.valueEnd)
            if (valStart >= exp.valueEnd || configJson[valStart] != '{') return configJson
            val clash = findObjectEntry(configJson, valStart, exp.valueEnd, "clash_api") ?: return configJson
            return if (hasOtherObjectEntries(configJson, valStart, exp.valueEnd, "clash_api")) {
                removeObjectEntry(configJson, clash)
            } else {
                removeObjectEntry(configJson, exp)
            }
        }

        private data class JsonObjectEntry(
            val key: String,
            val entryStart: Int,
            val valueStart: Int,
            val valueEnd: Int,
            val prevCommaPos: Int,
            val afterCommaPos: Int,
        )

        private fun skipWs(s: String, start: Int, end: Int): Int {
            var i = start
            while (i < end && s[i] in charArrayOf(' ', '\t', '\r', '\n')) i++
            return i
        }

        private fun parseJsonString(s: String, start: Int, end: Int): Pair<String, Int>? {
            if (start >= end || s[start] != '"') return null
            val sb = StringBuilder()
            var i = start + 1
            while (i < end) {
                val ch = s[i]
                if (ch == '"') return sb.toString() to (i + 1)
                if (ch == '\\') {
                    i++
                    if (i >= end) return null
                    when (val esc = s[i]) {
                        '"', '\\', '/' -> sb.append(esc)
                        'b' -> sb.append('\b')
                        'f' -> sb.append('\u000C')
                        'n' -> sb.append('\n')
                        'r' -> sb.append('\r')
                        't' -> sb.append('\t')
                        'u' -> {
                            if (i + 4 >= end) return null
                            val hex = s.substring(i + 1, i + 5).toIntOrNull(16) ?: return null
                            sb.append(hex.toChar())
                            i += 4
                        }
                        else -> sb.append(esc)
                    }
                } else {
                    sb.append(ch)
                }
                i++
            }
            return null
        }

        private fun scanValueEnd(s: String, start: Int, end: Int): Int? {
            var i = skipWs(s, start, end)
            if (i >= end) return null
            return when (s[i]) {
                '"' -> parseJsonString(s, i, end)?.second
                '{', '[' -> {
                    var depth = 0
                    var inStr = false
                    while (i < end) {
                        val c = s[i]
                        if (inStr) {
                            if (c == '\\') i++ else if (c == '"') inStr = false
                        } else {
                            when (c) {
                                '"' -> inStr = true
                                '{', '[' -> depth++
                                '}', ']' -> {
                                    depth--
                                    if (depth == 0) return i + 1
                                }
                            }
                        }
                        i++
                    }
                    null
                }
                else -> {
                    while (i < end && s[i] !in charArrayOf(',', '}', ']', ' ', '\t', '\r', '\n')) i++
                    i
                }
            }
        }

        private fun scanObjectEntries(s: String, start: Int, end: Int): List<JsonObjectEntry>? {
            var i = skipWs(s, start, end)
            if (i >= end || s[i] != '{') return null
            i = skipWs(s, i + 1, end)
            if (i >= end) return null
            if (s[i] == '}') return emptyList()

            val entries = mutableListOf<JsonObjectEntry>()
            var prevComma = -1
            while (i < end) {
                val entryStart = i
                val (key, afterKey) = parseJsonString(s, i, end) ?: return null
                val colon = skipWs(s, afterKey, end)
                if (colon >= end || s[colon] != ':') return null
                val valStart = skipWs(s, colon + 1, end)
                val valEnd = scanValueEnd(s, valStart, end) ?: return null
                val delim = skipWs(s, valEnd, end)
                if (delim >= end) return null
                val afterComma = if (s[delim] == ',') delim + 1 else -1
                entries.add(JsonObjectEntry(key, entryStart, valStart, valEnd, prevComma, afterComma))
                when (s[delim]) {
                    ',' -> {
                        prevComma = delim
                        i = skipWs(s, delim + 1, end)
                    }
                    '}' -> return entries
                    else -> return null
                }
            }
            return null
        }

        private fun findObjectEntry(s: String, start: Int, end: Int, key: String): JsonObjectEntry? =
            scanObjectEntries(s, start, end)?.firstOrNull { it.key == key }

        private fun hasOtherObjectEntries(s: String, start: Int, end: Int, excludedKey: String): Boolean =
            scanObjectEntries(s, start, end)?.any { it.key != excludedKey } == true

        private fun removeObjectEntry(s: String, entry: JsonObjectEntry): String = when {
            entry.afterCommaPos != -1 -> {
                val nextStart = skipWs(s, entry.afterCommaPos, s.length)
                s.substring(0, entry.entryStart) + s.substring(nextStart)
            }
            entry.prevCommaPos != -1 -> s.substring(0, entry.prevCommaPos) + s.substring(entry.valueEnd)
            else -> s.substring(0, entry.entryStart) + s.substring(entry.valueEnd)
        }
    }
}

/** Результат чтения, позволяющий отличить временный отказ от повреждения записи. */
internal sealed interface VaultLoad {
    data class Ready(val record: TunnelConfigRecord) : VaultLoad
    data object Missing : VaultLoad
    data object Unavailable : VaultLoad
    data object Corrupt : VaultLoad
    data object KeyLost : VaultLoad
}

/** Конфиг sing-box и данные восстановления уведомления. */
data class TunnelConfigRecord(
    val configJson: String,
    val sessionJson: String?,
)
