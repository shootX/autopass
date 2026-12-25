package ge.autopass.app

import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.fragment.app.FragmentActivity
import ge.autopass.app.data.AppLock
import ge.autopass.app.data.InviteLink
import ge.autopass.app.data.Referral
import ge.autopass.app.ui.RootScreen
import ge.autopass.app.ui.theme.LocalLang

/** A FragmentActivity because the fingerprint prompt (BiometricPrompt) needs one. */
class MainActivity : FragmentActivity() {
    private val app: AppModel by viewModels()
    private var darkChrome: Boolean? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        applyChrome(dark = true)
        handle(intent)
        setContent {
            CompositionLocalProvider(LocalLang provides app.lang) {
                LaunchedEffect(Unit) { app.restore() }
                RootScreen(app) { dark -> applyChrome(dark) }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handle(intent)
    }

    override fun onStart() {
        super.onStart()
        AppLock.becameActive()
    }

    override fun onStop() {
        super.onStop()
        if (!isChangingConfigurations) AppLock.enteredBackground()
    }

    /**
     * A company invite's one-time sign-in link (autopass.ge/i/…, autopass://login?t=…) signs in. A referral link
     * (`geocar://ref?code=…`, `/ref/XXXXX`) is kept as before.
     */
    private fun handle(intent: Intent?) {
        val url = intent?.data?.toString() ?: return
        InviteLink.token(url)?.let {
            app.openInviteLink(it)
            return
        }
        Referral.remember(url)
    }

    /** White status/navigation icons on navy screens, dark icons on white ones. */
    private fun applyChrome(dark: Boolean) {
        if (darkChrome == dark) return
        darkChrome = dark
        val style = if (dark) SystemBarStyle.dark(Color.TRANSPARENT) else SystemBarStyle.light(Color.TRANSPARENT, Color.TRANSPARENT)
        enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
    }
}
