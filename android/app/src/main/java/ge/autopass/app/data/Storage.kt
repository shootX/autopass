package ge.autopass.app.data

import android.content.Context
import android.content.SharedPreferences
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey

/**
 * The refresh cookie (`ap_refresh`) lives only here, encrypted with a key from the Android Keystore.
 * It is the Android twin of the iOS Keychain store; the backup rules keep it off cloud backups.
 */
object SecureStore {
    private const val KEY = "ap_refresh"
    private var prefs: SharedPreferences? = null

    fun init(context: Context) {
        if (prefs != null) return
        prefs = try {
            open(context)
        } catch (_: Exception) {
            // A keystore that lost its key (restored phone): start clean instead of crashing.
            context.deleteSharedPreferences("autopass.secure")
            open(context)
        }
    }

    private fun open(context: Context): SharedPreferences {
        val key = MasterKey.Builder(context).setKeyScheme(MasterKey.KeyScheme.AES256_GCM).build()
        return EncryptedSharedPreferences.create(
            context,
            "autopass.secure",
            key,
            EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
            EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM,
        )
    }

    fun read(): String? = prefs?.getString(KEY, null)?.takeIf { it.isNotEmpty() }
    fun save(value: String) { prefs?.edit()?.putString(KEY, value)?.apply() }
    fun clear() { prefs?.edit()?.remove(KEY)?.apply() }

    /** Other secrets of this phone (the quick-unlock PIN hash). */
    fun get(key: String): String? = prefs?.getString(key, null)?.takeIf { it.isNotEmpty() }
    fun put(key: String, value: String) { prefs?.edit()?.putString(key, value)?.apply() }
    fun remove(key: String) { prefs?.edit()?.remove(key)?.apply() }
}

/** Plain settings: the app language and an invite code waiting for registration. */
object Prefs {
    private var prefs: SharedPreferences? = null

    fun init(context: Context) {
        prefs = context.getSharedPreferences("autopass", Context.MODE_PRIVATE)
    }

    var lang: String
        get() = prefs?.getString("autopass.lang", "ka")?.takeIf { it in listOf("ka", "en", "ru") } ?: "ka"
        set(value) { prefs?.edit()?.putString("autopass.lang", value)?.apply() }

    /** Quick unlock: Face ID's twin (fingerprint) is on, and the PIN offer was shown once. */
    var biometrics: Boolean
        get() = prefs?.getBoolean("autopass.lock.biometrics", false) ?: false
        set(value) { prefs?.edit()?.putBoolean("autopass.lock.biometrics", value)?.apply() }

    var lockOffered: Boolean
        get() = prefs?.getBoolean("autopass.lock.offered", false) ?: false
        set(value) { prefs?.edit()?.putBoolean("autopass.lock.offered", value)?.apply() }

    /** Wrong PINs in a row, kept so that closing and reopening the app gives no new tries. */
    var lockFailures: Int
        get() = prefs?.getInt("autopass.lock.failures", 0) ?: 0
        set(value) { prefs?.edit()?.putInt("autopass.lock.failures", value)?.apply() }

    var referralCode: String?
        get() = prefs?.getString("autopass.referralCode", null)
        set(value) {
            prefs?.edit()?.apply { if (value == null) remove("autopass.referralCode") else putString("autopass.referralCode", value) }?.apply()
        }
}

/** The inviter's code from a referral link (`geocar://ref?code=XXXXX`, or the web link `/ref/XXXXX`). */
object Referral {
    val code: String? get() = Prefs.referralCode

    fun remember(url: String) {
        parse(url)?.let { Prefs.referralCode = it }
    }

    fun clear() { Prefs.referralCode = null }

    fun parse(url: String): String? {
        val uri = try { android.net.Uri.parse(url) } catch (_: Exception) { return null }
        var raw = try { uri.getQueryParameter("code") } catch (_: Exception) { null }
        if (raw == null) {
            val parts = uri.pathSegments ?: emptyList()
            val all = if (uri.host == "ref") listOf("ref") + parts else parts
            val index = all.indexOf("ref")
            if (index >= 0 && index + 1 < all.size) raw = all[index + 1]
        }
        val code = (raw ?: "").uppercase().filter { it.isLetterOrDigit() }
        return if (code.length == 5) code else null
    }
}
