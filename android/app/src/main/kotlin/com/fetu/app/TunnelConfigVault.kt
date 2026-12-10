package com.fetu.app

import android.content.Context
import android.os.UserManager
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import android.util.Log
import com.fetu.app.tunnel.TunnelEngine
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

    /** Читает предыдущую запись, сохраняя её при временном отказе ОС или хранилища. */
    internal fun load(): VaultLoad = synchronized(vaultLock) {
        removeLegacyTempLocked()
        if (!isUserUnlocked()) return@synchronized VaultLoad.Unavailable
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
        if (result == VaultLoad.Corrupt || result == VaultLoad.KeyLost) {
            Log.w(TAG, if (result == VaultLoad.Corrupt) "VAULT_CORRUPT" else "VAULT_KEY_LOST")
            clearLocked()
        }
        result
    }

    /** Сохраняет конфиг и сессию, оставляя предыдущую запись при отказе записи. */
    fun save(
        config: String,
        session: String?,
        core: String = TunnelEngine.CORE_SING_BOX,
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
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
            val plain = encode(config, core, session, includePackages, excludePackages)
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
        if (file.exists() || backup.exists() || pending.exists()) Log.w(TAG, "VAULT_CLEAR_FAILED")
    }

    /** Проверяет наличие завершённой записи, включая резервный файл старого Android. */
    fun isPresent(): Boolean = synchronized(vaultLock) { file.isFile || backup.isFile }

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
        private const val ANDROID_KEYSTORE = "AndroidKeyStore"
        private const val TRANSFORMATION = "AES/GCM/NoPadding"
        private const val IV_LENGTH = 12
        private const val TAG_BITS = 128
        private const val KEY_BITS = 256
        private const val SEPARATOR: Byte = 0
        private const val PACKAGE_SEPARATOR = '\u001f'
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
                    parse(plain)?.let { VaultLoad.Ready(it) } ?: VaultLoad.Corrupt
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

        private fun encode(
            config: String,
            core: String,
            session: String?,
            include: List<String>,
            exclude: List<String>,
        ): ByteArray {
            val fields = listOf(
                config,
                core,
                session.orEmpty(),
                include.joinToString("$PACKAGE_SEPARATOR"),
                exclude.joinToString("$PACKAGE_SEPARATOR"),
            ).map { it.toByteArray(Charsets.UTF_8) }
            val plain = ByteArray(fields.sumOf { it.size } + fields.size - 1)
            var offset = 0
            for (field in fields) {
                field.copyInto(plain, offset)
                offset += field.size + 1 // The next byte remains the NUL separator.
                field.fill(0)
            }
            return plain
        }

        private fun parse(plain: ByteArray): TunnelConfigRecord? {
            fun separator(start: Int): Int = (start until plain.size).firstOrNull { plain[it] == SEPARATOR }
                ?: plain.size
            fun text(start: Int, end: Int): String = String(plain, start, end - start, Charsets.UTF_8)
            fun packages(start: Int, end: Int): List<String> =
                text(start, end).split(PACKAGE_SEPARATOR).filter { it.isNotBlank() }

            val configEnd = separator(0)
            if (configEnd == plain.size) return null
            val config = text(0, configEnd).takeUnless { it.isBlank() } ?: return null
            val coreOrSessionStart = configEnd + 1
            val coreEnd = separator(coreOrSessionStart)
            // Before multiple cores, the first separator was followed directly by the session.
            if (coreEnd == plain.size) {
                return TunnelConfigRecord(config, text(coreOrSessionStart, coreEnd).ifEmpty { null })
            }
            val core = text(coreOrSessionStart, coreEnd).ifBlank { TunnelEngine.CORE_SING_BOX }
            val sessionStart = coreEnd + 1
            val sessionEnd = separator(sessionStart)
            val session = text(sessionStart, sessionEnd).ifBlank { null }
            if (sessionEnd == plain.size) return TunnelConfigRecord(config, session, core)
            val includeStart = sessionEnd + 1
            val includeEnd = separator(includeStart)
            val include = packages(includeStart, includeEnd)
            val exclude = if (includeEnd == plain.size) emptyList() else packages(includeEnd + 1, plain.size)
            return TunnelConfigRecord(config, session, core, include, exclude)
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

/** Конфиг ядра и данные восстановления уведомления и фильтров приложений. */
data class TunnelConfigRecord(
    val configJson: String,
    val sessionJson: String?,
    val core: String = TunnelEngine.CORE_SING_BOX,
    val includePackages: List<String> = emptyList(),
    val excludePackages: List<String> = emptyList(),
)
