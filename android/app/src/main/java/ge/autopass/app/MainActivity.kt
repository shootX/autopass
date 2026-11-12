package ge.autopass.app

import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import ge.autopass.app.data.Referral
import ge.autopass.app.ui.RootScreen
import ge.autopass.app.ui.theme.LocalLang

class MainActivity : ComponentActivity() {
    private val app: AppModel by viewModels()
    private var pendingInvite by mutableStateOf<String?>(null)
    private var darkChrome: Boolean? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        applyChrome(dark = true)
        handle(intent)
        setContent {
            CompositionLocalProvider(LocalLang provides app.lang) {
                LaunchedEffect(Unit) { app.restore() }
                RootScreen(app, pendingInvite) { dark -> applyChrome(dark) }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handle(intent)
    }

    /** An invite link (`geocar://ref?code=…`, `/ref/XXXXX`) is kept until the new driver registers. */
    private fun handle(intent: Intent?) {
        val url = intent?.data?.toString() ?: return
        val code = Referral.parse(url) ?: return
        Referral.remember(url)
        pendingInvite = code
    }

    /** White status/navigation icons on navy screens, dark icons on white ones. */
    private fun applyChrome(dark: Boolean) {
        if (darkChrome == dark) return
        darkChrome = dark
        val style = if (dark) SystemBarStyle.dark(Color.TRANSPARENT) else SystemBarStyle.light(Color.TRANSPARENT, Color.TRANSPARENT)
        enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
    }
}
