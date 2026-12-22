package ge.autopass.app.data

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_STRONG
import androidx.biometric.BiometricPrompt
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import java.security.KeyStore
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey

/**
 * Quick unlock (2026-12-18), the twin of the iOS AppLock. After signing in with an SMS code the driver may set a
 * 4-digit PIN and turn on the fingerprint. It all stays on this phone: the PIN never goes to the server. The app
 * locks when it starts and when it comes back after 5 minutes or more in the background. Five wrong PINs sign
 * out, and signing out forgets the PIN.
 */
object AppLock {
    const val PIN_LENGTH = 4
    const val MAX_TRIES = 5
    private const val BACKGROUND_LIMIT_MS = 5 * 60 * 1000L
    private const val PIN_KEY = "app_pin"

    var locked by mutableStateOf(false)
        private set
    var hasPin by mutableStateOf(false)
        private set
    var biometricsOn by mutableStateOf(false)
        private set
    var failures by mutableIntStateOf(0)
        private set
    private fun storeFailures(value: Int) {
        failures = value
        Prefs.lockFailures = value
    }
    private var backgroundedAt: Long? = null

    val offered: Boolean get() = Prefs.lockOffered
    val exhausted: Boolean get() = failures >= MAX_TRIES

    fun init() {
        hasPin = SecureStore.get(PIN_KEY) != null
        biometricsOn = Prefs.biometrics && hasPin
        failures = Prefs.lockFailures
    }

    fun markOffered() { Prefs.lockOffered = true }

    /** At launch, with a saved session. */
    fun lockIfSet() {
        if (!hasPin) return
        locked = true
    }

    fun enteredBackground() { backgroundedAt = System.currentTimeMillis() }

    fun becameActive() {
        val since = backgroundedAt ?: return
        backgroundedAt = null
        if (hasPin && System.currentTimeMillis() - since >= BACKGROUND_LIMIT_MS) {
            locked = true
        }
    }

    fun setPin(pin: String) {
        SecureStore.put(PIN_KEY, PinHash.make(pin))
        hasPin = true
        markOffered()
    }

    /** true when the PIN is right; a wrong one counts towards the five tries. */
    fun check(pin: String): Boolean {
        if (PinHash.matches(SecureStore.get(PIN_KEY), pin)) {
            locked = false
            storeFailures(0)
            return true
        }
        storeFailures(failures + 1)
        return false
    }

    fun biometricsAvailable(context: Context): Boolean = try {
        BiometricManager.from(context).canAuthenticate(BIOMETRIC_STRONG) == BiometricManager.BIOMETRIC_SUCCESS
    } catch (_: Throwable) {
        false // previews and screenshot tests have no biometric service
    }

    fun enableBiometrics(activity: FragmentActivity, title: String, cancel: String) {
        BiometricKey.create()
        val cipher = BiometricKey.cipher() ?: return
        prompt(activity, title, cancel, cipher) {
            Prefs.biometrics = true
            biometricsOn = true
        }
    }

    fun disableBiometrics() {
        Prefs.biometrics = false
        biometricsOn = false
        BiometricKey.delete()
    }

    /**
     * The key behind the fingerprint stops working when a finger is added to the phone: then the fingerprint is
     * switched off and only the PIN opens the app.
     */
    fun unlockWithBiometrics(activity: FragmentActivity, title: String, cancel: String) {
        if (!biometricsOn || !locked) return
        val cipher = BiometricKey.cipher()
        if (cipher == null) {
            disableBiometrics()
            return
        }
        prompt(activity, title, cancel, cipher) {
            locked = false
            storeFailures(0)
        }
    }

    /** The driver turned quick unlock off in the profile. */
    fun turnOff() {
        SecureStore.remove(PIN_KEY)
        hasPin = false
        locked = false
        storeFailures(0)
        disableBiometrics()
    }

    /** Signing out: the PIN belongs to the session, and the next sign-in offers it again. */
    fun reset() {
        turnOff()
        Prefs.lockOffered = false
    }

    private fun prompt(activity: FragmentActivity, title: String, cancel: String, cipher: Cipher, onSuccess: () -> Unit) {
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                onSuccess()
            }
        }
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setNegativeButtonText(cancel)
            .setAllowedAuthenticators(BIOMETRIC_STRONG)
            .build()
        try {
            BiometricPrompt(activity, ContextCompat.getMainExecutor(activity), callback)
                .authenticate(info, BiometricPrompt.CryptoObject(cipher))
        } catch (_: Exception) {
            // No prompt (the activity is going away): the PIN pad stays.
        }
    }
}

/** The PIN as salted SHA-256 ("salt:hash", Base64 salt), kept in the encrypted [SecureStore]. */
object PinHash {
    fun make(pin: String, salt: ByteArray = ByteArray(16).also { SecureRandom().nextBytes(it) }): String =
        Base64.getEncoder().encodeToString(salt) + ":" + digest(pin, salt)

    fun matches(stored: String?, pin: String): Boolean {
        val parts = stored?.split(":", limit = 2) ?: return false
        if (parts.size != 2) return false
        val salt = try { Base64.getDecoder().decode(parts[0]) } catch (_: IllegalArgumentException) { return false }
        return MessageDigest.isEqual(digest(pin, salt).toByteArray(), parts[1].toByteArray())
    }

    private fun digest(pin: String, salt: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(salt + pin.toByteArray()).joinToString("") { "%02x".format(it) }
}

/** An Android Keystore key usable only right after a fingerprint; a newly added finger invalidates it. */
private object BiometricKey {
    private const val ALIAS = "autopass_unlock"

    fun create() {
        try {
            val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
            generator.init(
                KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setUserAuthenticationRequired(true)
                    .setInvalidatedByBiometricEnrollment(true)
                    .build(),
            )
            generator.generateKey()
        } catch (_: Exception) {
        }
    }

    fun cipher(): Cipher? = try {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val key = store.getKey(ALIAS, null) as? SecretKey
        key?.let { Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, it) } }
    } catch (_: KeyPermanentlyInvalidatedException) {
        delete()
        null
    } catch (_: Exception) {
        null
    }

    fun delete() {
        try {
            KeyStore.getInstance("AndroidKeyStore").apply { load(null) }.deleteEntry(ALIAS)
        } catch (_: Exception) {
        }
    }
}

/** The one-time sign-in link of a company invite SMS: https://autopass.ge/i/<token> or autopass://login?t=<token>. */
object InviteLink {
    private val allowed = Regex("^[A-Za-z0-9_-]{16,64}$")

    fun token(url: String): String? {
        val uri = try { java.net.URI(url) } catch (_: Exception) { return null }
        val raw = when {
            uri.scheme == "autopass" && uri.host == "login" ->
                uri.rawQuery?.split("&")?.firstOrNull { it.startsWith("t=") }?.removePrefix("t=")
            uri.scheme == "https" && uri.host == "autopass.ge" ->
                uri.path?.split("/")?.filter { it.isNotEmpty() }?.takeIf { it.size == 2 && it[0] == "i" }?.get(1)
            else -> null
        }
        return raw?.takeIf { allowed.matches(it) }
    }
}
