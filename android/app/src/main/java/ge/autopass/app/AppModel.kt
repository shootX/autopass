package ge.autopass.app

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import ge.autopass.app.data.Account
import ge.autopass.app.data.Branch
import ge.autopass.app.data.Car
import ge.autopass.app.data.CatalogOffer
import ge.autopass.app.data.OwnedVoucher
import ge.autopass.app.data.ShopProduct
import ge.autopass.app.data.Visit
import ge.autopass.app.data.WashPass
import ge.autopass.app.data.ApiClient
import ge.autopass.app.data.ApiError
import ge.autopass.app.data.AppLock
import ge.autopass.app.data.FleetInvite
import ge.autopass.app.data.Json
import ge.autopass.app.data.Prefs
import ge.autopass.app.data.SecureStore
import ge.autopass.app.i18n.Copy
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.i18n.Words
import kotlinx.coroutines.launch

enum class Phase { Restoring, SignedOut, Ready, Offline }

/** App-wide state, the Android twin of the iOS `AppModel`. */
class AppModel : ViewModel() {
    var lang by mutableStateOf(Prefs.lang)
        private set
    var phase by mutableStateOf(Phase.Restoring)
        private set
    var user by mutableStateOf<Account?>(null)
        private set
    var tab by mutableIntStateOf(0)

    var draftBranchID by mutableStateOf<Int?>(null)
    var selectedCarID by mutableStateOf<Int?>(null)
    var branches by mutableStateOf<List<Branch>>(emptyList())
    var cars by mutableStateOf<List<Car>>(emptyList())
    var visits by mutableStateOf<List<Visit>>(emptyList())
    var passes by mutableStateOf<List<WashPass>>(emptyList())
    var offers by mutableStateOf<List<CatalogOffer>>(emptyList())
    var offersCarID by mutableStateOf<Int?>(null)
    var vouchers by mutableStateOf<List<ShopProduct>>(emptyList())
    var ownedVouchers by mutableStateOf<List<OwnedVoucher>>(emptyList())
    var agenda by mutableStateOf<List<Visit>>(emptyList())

    /** Company cars waiting for the driver's yes; the main screen asks about the first one. */
    var fleetInvites by mutableStateOf<List<FleetInvite>>(emptyList())

    /** The sign-in brought back an account deleted less than 90 days ago; the main screen says so once. */
    var accountRestored by mutableStateOf(false)

    /** Why the last invite link didn't sign in; the sign-in screen shows it. */
    var linkError by mutableStateOf("")

    private var started = false

    init {
        ApiClient.lang = lang
    }

    val words: Words get() = Words(lang)

    fun text(key: CopyKey): String = Copy.text(lang, key)

    fun setLanguage(code: String) {
        lang = code
        Prefs.lang = code
        ApiClient.lang = code
    }

    fun describe(error: Throwable): String = when (error) {
        ApiError.Network -> text(CopyKey.network)
        ApiError.Unauthorized -> {
            if (phase != Phase.Ready) {
                text(CopyKey.errorGeneric)
            } else {
                viewModelScope.launch { forceSignOut() }
                text(CopyKey.sessionExpired)
            }
        }
        ApiError.Conflict -> text(CopyKey.conflict)
        ApiError.ResetRequired -> text(CopyKey.resetRequired)
        ApiError.TooManyAttempts -> words.tooManyAttempts
        is ApiError.Server -> serverText(error.text)
        is ApiError.InviteUnavailable -> serverText(error.text)
        is ApiError.Rejected -> serverText(error.text)
        else -> text(CopyKey.errorGeneric)
    }

    private fun serverText(message: String): String = when {
        message == "expired" -> text(CopyKey.qrExpired)
        message.isEmpty() -> text(CopyKey.errorGeneric)
        else -> message
    }

    fun statusText(code: Int): String = when (code) {
        1 -> text(CopyKey.confirmed)
        2 -> text(CopyKey.cancelled)
        3 -> text(CopyKey.done)
        4 -> text(CopyKey.expired)
        5 -> text(CopyKey.moved)
        else -> text(CopyKey.pending)
    }

    fun restore(force: Boolean = false) {
        if (started && !force) return
        started = true
        if (SecureStore.read() == null) {
            phase = Phase.SignedOut
            return
        }
        phase = Phase.Restoring
        viewModelScope.launch {
            try {
                val json = ApiClient.send("me")
                take(json)
            } catch (e: ApiError) {
                if (e == ApiError.Unauthorized || e == ApiError.ResetRequired) {
                    forceSignOut()
                } else {
                    phase = Phase.Offline
                }
                return@launch
            }
            if (user != null && !force) AppLock.lockIfSet()
            phase = if (user == null) Phase.SignedOut else Phase.Ready
        }
    }

    /** Sign-in step 2 (no password since 2026-12-18): the one-time SMS code. */
    suspend fun signIn(tempCode: String, code: String) {
        val json = ApiClient.send("auth/verify", "POST", mapOf("temp_code" to tempCode, "code" to code), authorized = false)
        adopt(json)
        accountRestored = json.bool("restored") == true
    }

    /** Optional password sign-in (2026-12-26), next to the SMS code. */
    suspend fun signInWithPassword(phone: String, password: String) {
        val json = ApiClient.send("login", "POST", mapOf("phone" to phone, "password" to password), authorized = false)
        adopt(json)
        accountRestored = json.bool("restored") == true
    }

    /** The profile set a password: the server signed the other devices out and handed this one a fresh session. */
    fun passwordSet(json: Json) {
        Account.from(json["user"])?.let { user = it }
    }

    /**
     * The one-time link from a company invite SMS (autopass.ge/i/<token>). A phone that is already signed in keeps
     * its session and ignores the link.
     */
    fun openInviteLink(token: String) {
        if (phase == Phase.Ready) return
        linkError = ""
        viewModelScope.launch {
            try {
                val json = ApiClient.send("auth/link", "POST", mapOf("token" to token), authorized = false)
                adopt(json)
                accountRestored = json.bool("restored") == true
            } catch (e: Exception) {
                linkError = describe(e)
                if (phase == Phase.Restoring) phase = Phase.SignedOut
            }
        }
    }

    fun logout() {
        viewModelScope.launch { forceSignOut() }
    }

    suspend fun forceSignOut() {
        ApiClient.endSession()
        AppLock.reset()
        clearLists()
        user = null
        tab = 0
        phase = Phase.SignedOut
    }

    suspend fun reloadMe() {
        try {
            take(ApiClient.send("me"))
        } catch (e: Exception) {
            describe(e)
        }
    }

    private fun take(json: Json) {
        user = Account.from(json["user"])
        fleetInvites = json["fleet_invites"]?.array?.mapNotNull { FleetInvite.from(it) } ?: emptyList()
    }

    private suspend fun adopt(json: Json) {
        val account = Account.from(json["user"])
        if (account != null) {
            user = account
        } else {
            user = Account.from(ApiClient.send("me")["user"])
        }
        if (user == null) throw ApiError.Server(text(CopyKey.errorGeneric))
        tab = 0
        started = true
        phase = Phase.Ready
    }

    /** Screenshot tests show signed-in screens without a server. */
    internal fun showForPreview(account: Account) {
        user = account
        phase = Phase.Ready
    }

    private fun clearLists() {
        branches = emptyList()
        cars = emptyList()
        visits = emptyList()
        passes = emptyList()
        offers = emptyList()
        vouchers = emptyList()
        ownedVouchers = emptyList()
        agenda = emptyList()
        fleetInvites = emptyList()
        draftBranchID = null
        selectedCarID = null
    }
}
