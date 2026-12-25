package com.fetu.app

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_STRONG
import androidx.biometric.BiometricManager.Authenticators.DEVICE_CREDENTIAL
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Системная проверка отпечатка (только сильная биометрия Class 3) и
 * блокировки устройства (PIN/пароль/графический ключ телефона).
 *
 * Слабая 2D-биометрия лица не допускается: используется `BIOMETRIC_STRONG`.
 * На Android 7–10 сочетание `BIOMETRIC_STRONG | DEVICE_CREDENTIAL` не
 * поддерживается AndroidX Biometric 1.1.0 — поэтому там сначала показывается
 * строгий `BiometricPrompt`, а по кнопке перехода или при отсутствии датчика
 * открывается `KeyguardManager.createConfirmDeviceCredentialIntent`.
 */
internal class BiometricAuthHelper(
    private val activity: FragmentActivity,
    private val isSilentHost: () -> Boolean,
) {
    private var channel: MethodChannel? = null
    private var pendingResult: MethodChannel.Result? = null
    private var activePrompt: BiometricPrompt? = null
    private var awaitingCredentialActivity = false

    fun attach(engine: FlutterEngine) {
        val biometricChannel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel = biometricChannel
        biometricChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getCapabilities" -> result.success(capabilities())
                "authenticate" -> {
                    val args = call.arguments as? Map<*, *>
                    val allowDeviceCredential = args?.get("allowDeviceCredential") == true
                    val title = (args?.get("title") as? String)?.takeIf { it.isNotBlank() } ?: "Fetu"
                    val subtitle = (args?.get("subtitle") as? String)?.takeIf { it.isNotBlank() }
                    val negativeButton =
                        (args?.get("negativeButton") as? String)?.takeIf { it.isNotBlank() } ?: "Cancel"
                    authenticate(
                        allowDeviceCredential = allowDeviceCredential,
                        title = title,
                        subtitle = subtitle,
                        negativeButton = negativeButton,
                        result = result,
                    )
                }
                else -> result.notImplemented()
            }
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != REQUEST_DEVICE_CREDENTIAL) return false
        awaitingCredentialActivity = false
        finishPending(if (resultCode == Activity.RESULT_OK) OUTCOME_SUCCESS else OUTCOME_CANCELLED)
        return true
    }

    fun detach() {
        runCatching { activePrompt?.cancelAuthentication() }
        activePrompt = null
        awaitingCredentialActivity = false
        finishPending(OUTCOME_CANCELLED)
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun capabilities(): Map<String, Boolean> {
        val biometric = queryStrongBiometric()
        val credential = queryDeviceSecure()
        val statusKnown = biometric != null && credential != null
        val bioAvailable = biometric == true
        val credAvailable = credential == true
        val combined = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            queryCanAuthenticate(BIOMETRIC_STRONG or DEVICE_CREDENTIAL)
        } else {
            false
        }
        val deviceAuth = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            bioAvailable || credAvailable || (combined == true)
        } else {
            bioAvailable || credAvailable
        }
        return mapOf(
            "statusKnown" to statusKnown,
            "biometricAvailable" to bioAvailable,
            "deviceCredentialAvailable" to credAvailable,
            "deviceAuthAvailable" to deviceAuth,
        )
    }

    private fun authenticate(
        allowDeviceCredential: Boolean,
        title: String,
        subtitle: String?,
        negativeButton: String,
        result: MethodChannel.Result,
    ) {
        if (isSilentHost() || activity.isFinishing || activity.isDestroyed) {
            result.success(OUTCOME_UNAVAILABLE)
            return
        }
        if (pendingResult != null || awaitingCredentialActivity) {
            result.success(OUTCOME_BUSY)
            return
        }
        pendingResult = result

        val strongAvailable = queryStrongBiometric() == true
        val secure = queryDeviceSecure() == true

        if (!allowDeviceCredential) {
            if (!strongAvailable) {
                finishPending(OUTCOME_UNAVAILABLE)
                return
            }
            showPrompt(
                title = title,
                subtitle = subtitle,
                authenticators = BIOMETRIC_STRONG,
                negativeButton = negativeButton,
                fallbackToCredential = false,
            )
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val combined = BIOMETRIC_STRONG or DEVICE_CREDENTIAL
            val authenticators = when {
                queryCanAuthenticate(combined) == true -> combined
                secure -> DEVICE_CREDENTIAL
                else -> {
                    finishPending(OUTCOME_UNAVAILABLE)
                    return
                }
            }
            showPrompt(
                title = title,
                subtitle = subtitle,
                authenticators = authenticators,
                negativeButton = null,
                fallbackToCredential = secure,
            )
            return
        }

        when {
            strongAvailable -> showPrompt(
                title = title,
                subtitle = subtitle,
                authenticators = BIOMETRIC_STRONG,
                negativeButton = negativeButton,
                fallbackToCredential = secure,
            )
            secure -> launchDeviceCredentialFallback(title, subtitle)
            else -> finishPending(OUTCOME_UNAVAILABLE)
        }
    }

    private fun showPrompt(
        title: String,
        subtitle: String?,
        authenticators: Int,
        negativeButton: String?,
        fallbackToCredential: Boolean,
    ) {
        val executor = ContextCompat.getMainExecutor(activity)
        val prompt = BiometricPrompt(
            activity,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    activePrompt = null
                    finishPending(OUTCOME_SUCCESS)
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    activePrompt = null
                    val shouldFallback = fallbackToCredential && when (errorCode) {
                        BiometricPrompt.ERROR_NEGATIVE_BUTTON,
                        BiometricPrompt.ERROR_LOCKOUT,
                        BiometricPrompt.ERROR_LOCKOUT_PERMANENT,
                        BiometricPrompt.ERROR_HW_UNAVAILABLE,
                        BiometricPrompt.ERROR_HW_NOT_PRESENT,
                        BiometricPrompt.ERROR_NO_BIOMETRICS,
                        -> true
                        else -> false
                    }
                    if (shouldFallback) {
                        launchDeviceCredentialFallback(title, subtitle)
                        return
                    }
                    val outcome = when (errorCode) {
                        BiometricPrompt.ERROR_USER_CANCELED,
                        BiometricPrompt.ERROR_NEGATIVE_BUTTON,
                        BiometricPrompt.ERROR_CANCELED,
                        -> OUTCOME_CANCELLED
                        BiometricPrompt.ERROR_LOCKOUT,
                        BiometricPrompt.ERROR_LOCKOUT_PERMANENT,
                        -> OUTCOME_LOCKOUT
                        BiometricPrompt.ERROR_NO_BIOMETRICS,
                        BiometricPrompt.ERROR_HW_NOT_PRESENT,
                        BiometricPrompt.ERROR_HW_UNAVAILABLE,
                        BiometricPrompt.ERROR_NO_DEVICE_CREDENTIAL,
                        -> OUTCOME_UNAVAILABLE
                        else -> OUTCOME_ERROR
                    }
                    finishPending(outcome)
                }
            },
        )
        val builder = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setAllowedAuthenticators(authenticators)
            .setConfirmationRequired(false)
        if (!subtitle.isNullOrBlank()) {
            builder.setSubtitle(subtitle)
        }
        if (negativeButton != null) {
            builder.setNegativeButtonText(negativeButton)
        }
        activePrompt = prompt
        try {
            prompt.authenticate(builder.build())
        } catch (e: Exception) {
            activePrompt = null
            Log.w(TAG, "BiometricPrompt failed: ${e.javaClass.simpleName}")
            if (fallbackToCredential) {
                launchDeviceCredentialFallback(title, subtitle)
            } else {
                finishPending(OUTCOME_ERROR)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun launchDeviceCredentialFallback(title: String, subtitle: String?) {
        val keyguard = activity.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val intent: Intent? = keyguard?.createConfirmDeviceCredentialIntent(title, subtitle)
        if (intent == null) {
            finishPending(OUTCOME_UNAVAILABLE)
            return
        }
        try {
            awaitingCredentialActivity = true
            activity.startActivityForResult(intent, REQUEST_DEVICE_CREDENTIAL)
        } catch (e: Exception) {
            awaitingCredentialActivity = false
            Log.w(TAG, "Device credential prompt failed: ${e.javaClass.simpleName}")
            finishPending(OUTCOME_UNAVAILABLE)
        }
    }

    private fun queryStrongBiometric(): Boolean? = queryCanAuthenticate(BIOMETRIC_STRONG)

    private fun queryCanAuthenticate(authenticators: Int): Boolean? =
        try {
            BiometricManager.from(activity).canAuthenticate(authenticators) ==
                BiometricManager.BIOMETRIC_SUCCESS
        } catch (_: Exception) {
            null
        }

    private fun queryDeviceSecure(): Boolean? =
        try {
            (activity.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager)?.isDeviceSecure
        } catch (_: Exception) {
            null
        }

    private fun finishPending(outcome: String) {
        val pending = pendingResult ?: return
        pendingResult = null
        runCatching { pending.success(outcome) }
    }

    companion object {
        private const val TAG = "BiometricAuthHelper"
        private const val CHANNEL = "com.fetu.app/biometric"
        internal const val REQUEST_DEVICE_CREDENTIAL = 4103

        private const val OUTCOME_SUCCESS = "success"
        private const val OUTCOME_CANCELLED = "cancelled"
        private const val OUTCOME_LOCKOUT = "lockout"
        private const val OUTCOME_UNAVAILABLE = "unavailable"
        private const val OUTCOME_BUSY = "busy"
        private const val OUTCOME_ERROR = "error"
    }
}
