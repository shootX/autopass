package ge.autopass.app.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import java.io.IOException
import java.util.concurrent.TimeUnit

sealed class ApiError(message: String = "") : Exception(message) {
    object Network : ApiError()
    object Unauthorized : ApiError()
    object Conflict : ApiError()
    object ResetRequired : ApiError()
    class Server(val text: String) : ApiError(text)
    class InviteUnavailable(val text: String) : ApiError(text)
    /** 401 on a call made without a session, such as a wrong phone or password at sign-in. */
    class Rejected(val text: String) : ApiError(text)
    /** 429: the server's rate limit (sign-in allows 5 tries a minute per phone). */
    object TooManyAttempts : ApiError()
}

class RawResponse(val code: Int, val bytes: ByteArray, val contentType: String?, val headers: Map<String, String> = emptyMap())

/**
 * Talks to the Autopass API the way the iOS `APIClient` does: a short-lived bearer token in memory,
 * the `ap_refresh` cookie kept only in [SecureStore] and sent by hand to `refresh` and `refresh/logout`.
 */
object ApiClient {
    private val json = "application/json".toMediaType()
    private val http = OkHttpClient.Builder()
        .connectTimeout(30, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS)
        .writeTimeout(30, TimeUnit.SECONDS)
        .build()

    @Volatile private var accessToken: String? = null
    private val refreshLock = Mutex()
    @Volatile private var refreshGeneration = 0

    /** The language the server answers in: the one picked in the app, not the phone's. */
    var lang: String = "ka"

    /** Called on sign-out so this phone stops getting the account's pushes; push is off on Android for now. */
    var deviceTokenBody: () -> Map<String, Any?>? = { PushRegistration.signOutBody() }

    fun adopt(token: String) { accessToken = token }

    suspend fun send(
        path: String,
        method: String = "GET",
        body: Map<String, Any?>? = null,
        authorized: Boolean = true,
        didRefresh: Boolean = false,
    ): Json {
        val generation = refreshGeneration
        val (code, text) = raw(path, method, body, authorized, cookie = false).let { it.code to String(it.bytes) }
        if (code == 401 && authorized && !didRefresh) {
            refresh(generation)
            return send(path, method, body, authorized = true, didRefresh = true)
        }
        val parsed = Json.parse(text)
        if (parsed.bool("password_reset_required") == true) throw ApiError.ResetRequired
        if (code == 401) {
            if (!authorized) throw ApiError.Rejected(parsed.failureText ?: "")
            throw ApiError.Unauthorized
        }
        if (code == 429) throw ApiError.TooManyAttempts
        if (code == 409) throw ApiError.Conflict
        if (path.startsWith("fleet-invites/")) {
            val errorCode = parsed.string("error_code")
            if ((code == 404 && errorCode == "invite_gone") ||
                (code == 422 && errorCode in listOf("body_conflict", "plate_taken", "model_missing"))
            ) throw ApiError.InviteUnavailable(parsed.failureText ?: "")
        }
        if (code >= 400 || parsed.bool("success") == false) throw ApiError.Server(parsed.failureText ?: "")
        parsed.string("access_token")?.takeIf { it.isNotEmpty() }?.let { accessToken = it }
        return parsed
    }

    /** A GET that returns bytes (QR images, photos), with the same session handling. */
    suspend fun bytes(path: String, didRefresh: Boolean = false): RawResponse {
        val generation = refreshGeneration
        val response = raw(path, "GET", null, authorized = true, cookie = false)
        if (response.code == 401 && !didRefresh) {
            refresh(generation)
            return bytes(path, didRefresh = true)
        }
        if (response.code >= 400) {
            if (response.code == 401) throw ApiError.Unauthorized
            if (response.code == 409) throw ApiError.Conflict
            throw ApiError.Server(Json.parse(String(response.bytes)).failureText ?: "")
        }
        return response
    }

    suspend fun endSession() {
        if (accessToken != null || SecureStore.read() != null) {
            try {
                raw("refresh/logout", "POST", deviceTokenBody(), authorized = accessToken != null, cookie = true)
            } catch (_: Exception) {
            }
        }
        accessToken = null
        SecureStore.clear()
    }

    private suspend fun refresh(seenGeneration: Int) {
        refreshLock.withLock {
            // Another call already rotated the token while this one waited: reuse it.
            if (refreshGeneration != seenGeneration) return
            rotate()
            refreshGeneration++
        }
    }

    private suspend fun rotate() {
        var response = raw("refresh", "POST", null, authorized = false, cookie = true)
        if (response.code == 409) response = raw("refresh", "POST", null, authorized = false, cookie = true)
        // Only the server saying the session is over (401) signs out. A busy server (429), a server error (5xx)
        // or a refresh still racing another one (409) keeps the saved session for the next try.
        // 403 here: the company took the car away or blocked it (2026-12-18), so the session is over too.
        if (response.code == 401 || response.code == 403) {
            accessToken = null
            SecureStore.clear()
            throw ApiError.Unauthorized
        }
        val parsed = Json.parse(String(response.bytes))
        val token = parsed.string("access_token")
        if (response.code !in 200..299 || parsed.bool("success") == false || token.isNullOrEmpty()) throw ApiError.Network
        accessToken = token
    }

    private suspend fun raw(
        path: String,
        method: String,
        body: Map<String, Any?>?,
        authorized: Boolean,
        cookie: Boolean,
    ): RawResponse = withContext(Dispatchers.IO) {
        val appLang = if (lang in listOf("ka", "en", "ru")) lang else "ka"
        val builder = Request.Builder()
            .url(Server.api(path))
            .header("Accept", "application/json")
            .header("X-App-Lang", appLang)
            .header("Accept-Language", appLang)
        val requestBody = body?.let { jsonBody(it).toRequestBody(json) }
        when {
            requestBody != null -> builder.method(method, requestBody)
            method == "GET" -> builder.get()
            else -> builder.method(method, ByteArray(0).toRequestBody(null))
        }
        val token = accessToken
        if (authorized && !token.isNullOrEmpty()) builder.header("Authorization", "Bearer $token")
        if (cookie) SecureStore.read()?.let { builder.header("Cookie", "ap_refresh=$it") }
        try {
            http.newCall(builder.build()).execute().use { response ->
                capture(response)
                RawResponse(
                    response.code,
                    response.body?.bytes() ?: ByteArray(0),
                    response.header("Content-Type"),
                    listOf("X-QR-Expires", "X-QR-Id", "Date").mapNotNull { name -> response.header(name)?.let { name to it } }.toMap(),
                )
            }
        } catch (_: IOException) {
            throw ApiError.Network
        } catch (_: IllegalArgumentException) {
            throw ApiError.Server("")
        }
    }

    private fun capture(response: Response) {
        for (header in response.headers("Set-Cookie")) {
            val start = header.indexOf("ap_refresh=")
            if (start < 0) continue
            val value = header.substring(start + "ap_refresh=".length).takeWhile { it != ';' && it != ',' && !it.isWhitespace() }
            if (value.isEmpty()) SecureStore.clear() else SecureStore.save(value)
        }
    }
}
