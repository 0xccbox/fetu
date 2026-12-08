package com.fetu.app

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Log
import com.fetu.app.tunnel.TunnelEngine
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Зашифрованное хранилище последней рабочей конфигурации туннеля.
 *
 * Конфиг sing-box содержит креденшелы серверов (ключи, пароли, UUID),
 * поэтому на диск он попадает только в AES-256-GCM через Android Keystore
 * (AGENTS.md, правило 17). Нужно для переживания смерти процесса:
 * START_STICKY-перезапуск, Always-on VPN и запуск после reboot
 * поднимают туннель из сохранённого конфига без участия UI.
 */
class TunnelConfigVault(context: Context, fileName: String = VAULT_FILE) {

    private val file = File(File(context.filesDir, "tunnel"), fileName)
    private val keystoreAlias = VAULT_KEY_ALIAS

    /** Последний рабочий конфиг и данные уведомления либо null. */
    fun load(): TunnelConfigRecord? = synchronized(vaultLock) {
        val bytes = try {
            if (file.isFile) file.readBytes() else return@synchronized null
        } catch (e: Exception) {
            Log.w(TAG, "Vault read failed: ${e.javaClass.simpleName}")
            return@synchronized null
        }
        if (bytes.size <= IV_LENGTH) {
            Log.w(TAG, "Vault payload truncated")
            clearLocked()
            return@synchronized null
        }
        return@synchronized try {
            val cipher = Cipher.getInstance(TRANSFORMATION)
            val iv = bytes.copyOfRange(0, IV_LENGTH)
            val encrypted = bytes.copyOfRange(IV_LENGTH, bytes.size)
            cipher.init(Cipher.DECRYPT_MODE, obtainKey(), GCMParameterSpec(TAG_BITS, iv))
            val plain = cipher.doFinal(encrypted)
            val separator = plain.indexOf(SEPARATOR)
            if (separator < 0) return@synchronized null
            val config = String(plain, 0, separator, Charsets.UTF_8)
            // Формат: config SEP core SEP session. Записи без второго SEP
            // (старые, до появления второго ядра) — это sing-box.
            val rest = plain.copyOfRange(separator + 1, plain.size)
            val secondSeparator = rest.indexOf(SEPARATOR)
            val (core, sessionBytes) = if (secondSeparator < 0) {
                TunnelEngine.CORE_SING_BOX to rest
            } else {
                val coreName = String(rest, 0, secondSeparator, Charsets.UTF_8)
                    .ifBlank { TunnelEngine.CORE_SING_BOX }
                coreName to rest.copyOfRange(secondSeparator + 1, rest.size)
            }
            val session = if (sessionBytes.isNotEmpty()) {
                String(sessionBytes, Charsets.UTF_8)
            } else {
                null
            }
            if (config.isBlank()) null else TunnelConfigRecord(config, session, core)
        } catch (e: Exception) {
            // Ключ Keystore мог быть инвалидирован системой — чистим и живём дальше.
            Log.w(TAG, "Vault decrypt failed: ${e.javaClass.simpleName}")
            clearLocked()
            null
        }
    }

    /**
     * Сохраняет [config], [core] и опциональный [session] атомарной записью.
     *
     * Returns: `true`, если запись дошла до диска.
     */
    fun save(config: String, session: String?, core: String = TunnelEngine.CORE_SING_BOX): Boolean =
        synchronized(vaultLock) {
        try {
            val configBytes = config.toByteArray(Charsets.UTF_8)
            val coreBytes = core.toByteArray(Charsets.UTF_8)
            val sessionBytes = session?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
            val plain = configBytes + SEPARATOR + coreBytes + SEPARATOR + sessionBytes
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.ENCRYPT_MODE, obtainKey())
            val encrypted = cipher.doFinal(plain)
            val output = cipher.iv + encrypted
            file.parentFile?.mkdirs()
            val tmp = File(file.parentFile, file.name + ".tmp")
            tmp.writeBytes(output)
            if (!tmp.renameTo(file)) {
                file.delete()
                if (!tmp.renameTo(file)) {
                    tmp.delete()
                    Log.w(TAG, "Vault rename failed")
                    return@synchronized false
                }
            }
            true
        } catch (e: Exception) {
            Log.w(TAG, "Vault save failed: ${e.javaClass.simpleName}")
            false
        }
    }

    /** Читает запись и сразу удаляет файл (одноразовая передача конфига сервису). */
    fun consume(): TunnelConfigRecord? = synchronized(vaultLock) {
        val record = load()
        clearLocked()
        record
    }

    /** Удаляет сохранённый конфиг (после явного отключения пользователем). */
    fun clear() = synchronized(vaultLock) {
        clearLocked()
    }

    private fun clearLocked() {
        try {
            file.delete()
        } catch (e: Exception) {
            Log.w(TAG, "Vault clear failed: ${e.javaClass.simpleName}")
        }
    }

    /** Есть ли сохранённая конфигурация. */
    fun isPresent(): Boolean = synchronized(vaultLock) { file.isFile }

    private fun obtainKey(): SecretKey {
        val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        (keyStore.getKey(keystoreAlias, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(
                keystoreAlias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(KEY_BITS)
                .build(),
        )
        return generator.generateKey()
    }

    companion object {
        private const val TAG = "TunnelConfigVault"
        private const val VAULT_FILE = "tunnel-config.bin"

        /** Файл «в пути»: большой конфиг от Activity к сервису, минуя Binder (L-2). */
        private const val STAGING_FILE = "tunnel-config.staged.bin"

        /** Хранилище одноразовой передачи конфига Activity → сервис (тот же ключ Keystore). */
        fun staging(context: Context): TunnelConfigVault = TunnelConfigVault(context, STAGING_FILE)
        private const val VAULT_KEY_ALIAS = "fetu_tunnel_config_key"
        private const val ANDROID_KEYSTORE = "AndroidKeyStore"
        private const val TRANSFORMATION = "AES/GCM/NoPadding"
        private const val IV_LENGTH = 12
        private const val TAG_BITS = 128
        private const val KEY_BITS = 256
        private const val SEPARATOR: Byte = 0
        private val vaultLock = Any()
    }
}

/** Запись хранилища: конфиг ядра (JSON sing-box или YAML shoes) + JSON-сессия уведомления. */
data class TunnelConfigRecord(
    val configJson: String,
    val sessionJson: String?,
    /** Ядро, для которого собран [configJson] (`singBox` по умолчанию для старых записей). */
    val core: String = TunnelEngine.CORE_SING_BOX,
)
