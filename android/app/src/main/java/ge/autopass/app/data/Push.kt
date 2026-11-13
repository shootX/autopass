package ge.autopass.app.data

/**
 * Push on Android is switched off for now (owner's decision, 2026-11-13): there is no Firebase project, the server
 * pushes to iPhones only (APNs), and this phone registers nothing. The notification switches in Settings still save
 * the account's choices on the server. To turn push on later: add Firebase Cloud Messaging, fill [deviceToken] from
 * it, send it to the server, and teach the server's PushService to send through FCM.
 */
object PushRegistration {
    /** This phone's push token; none while push is off. */
    val deviceToken: String? = null

    /** Would ask Firebase for a token and send it to the server. Does nothing for now. */
    fun register() = Unit

    /** What sign-out sends so this phone stops getting the account's pushes; nothing while push is off. */
    fun signOutBody(): Map<String, Any?>? = deviceToken?.let { mapOf("fcm_token" to it) }
}
