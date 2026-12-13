package com.promptjang.jodjang

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.hardware.biometrics.BiometricManager.Authenticators
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.os.SystemClock
import android.view.WindowManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Asks for the screen lock of the device: fingerprint, face, PIN, pattern or
 * password, whatever the user has. The app never sees any of it. See
 * device_lock.dart.
 */
class DeviceLock(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private var waiting: MethodChannel.Result? = null

    /** When a yes came that nobody was waiting for, see [answer]. */
    private var early: Long? = null

    private val keyguard
        get() = activity.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "available" -> result.success(keyguard.isDeviceSecure)
            "ask" -> ask(call.argument("title")!!, result)
            "cover" -> {
                cover(call.argument("on")!!)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun ask(title: String, result: MethodChannel.Result) {
        if (waiting != null) return result.success("no")
        if (!keyguard.isDeviceSecure) return result.success("none")
        val before = early
        early = null
        if (before != null && SystemClock.elapsedRealtime() - before < EARLY) return result.success("yes")
        waiting = result
        try {
            if (Build.VERSION.SDK_INT >= 30) prompt(title) else confirm(title)
        } catch (e: RuntimeException) {
            waiting = null
            result.error("lock", e.message, null)
        }
    }

    private fun prompt(title: String) {
        if (Build.VERSION.SDK_INT < 30) return
        BiometricPrompt.Builder(activity)
            .setTitle(title)
            .setAllowedAuthenticators(Authenticators.BIOMETRIC_WEAK or Authenticators.DEVICE_CREDENTIAL)
            .build()
            .authenticate(
                CancellationSignal(),
                activity.mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult?) =
                        answer(true)

                    // Also when the user goes back. A finger that does not
                    // fit is no error: Android lets them try again.
                    override fun onAuthenticationError(code: Int, message: CharSequence?) =
                        answer(false)
                },
            )
    }

    @Suppress("DEPRECATION")
    private fun confirm(title: String) {
        val intent: Intent? = keyguard.createConfirmDeviceCredentialIntent(title, null)
        if (intent == null) answer(false) else activity.startActivityForResult(intent, REQUEST)
    }

    /** True when the result was for this. */
    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != REQUEST) return false
        answer(resultCode == Activity.RESULT_OK)
        return true
    }

    /**
     * Android may throw the app away while its own page for the PIN is in
     * front, and start it again with the answer before Flutter runs. Without
     * keeping that yes, the app would ask again and again.
     */
    private fun answer(yes: Boolean) {
        val result = waiting
        waiting = null
        when {
            result == null -> if (yes) early = SystemClock.elapsedRealtime()
            yes -> result.success("yes")
            // Also when the screen lock was removed meanwhile.
            else -> result.success(if (keyguard.isDeviceSecure) "no" else "none")
        }
    }

    /**
     * Keeps the app out of the pictures in the list of recent apps. Before
     * Android 13 that is only possible together with screenshots.
     */
    private fun cover(on: Boolean) {
        if (Build.VERSION.SDK_INT >= 33) {
            activity.setRecentsScreenshotEnabled(!on)
        } else if (on) {
            activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private companion object {
        const val REQUEST = 7004

        /** In milliseconds, enough for a slow start. */
        const val EARLY = 20_000L
    }
}
