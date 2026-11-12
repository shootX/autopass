package ge.autopass.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import ge.autopass.app.data.Account
import ge.autopass.app.ui.AuthScreen
import ge.autopass.app.ui.MainScreen
import ge.autopass.app.ui.Step
import ge.autopass.app.ui.theme.LocalLang
import org.junit.Rule
import org.junit.Test

/** Renders the main screens on the JVM, so layout changes can be looked at without a phone. */
class ScreensTest {
    @get:Rule
    val paparazzi = Paparazzi(deviceConfig = DeviceConfig.PIXEL_6, showSystemUi = false, maxPercentDifference = 0.1)

    init { TestFonts.install() }

    private fun shot(lang: String = "ka", content: @Composable (AppModel) -> Unit) {
        val app = AppModel()
        app.setLanguage(lang)
        paparazzi.snapshot {
            CompositionLocalProvider(LocalLang provides lang) { content(app) }
        }
    }

    private val driver = Account(
        id = 1, name = "გიორგი", surname = "ბერიძე", phone = "995599123456", email = "", sex = "male", role = 0,
        points = 120, testPoints = 0, hasTestPoints = false, referralsCount = 0, emailVerified = false,
        pushBooking = true, pushRenewal = true, pushPromo = true,
    )

    @Test fun loginKa() = shot { AuthScreen(it, null) }
    @Test fun loginEn() = shot("en") { AuthScreen(it, null) }
    @Test fun registerPhone() = shot { AuthScreen(it, null, Step.RegisterPhone) }
    @Test fun registerCode() = shot { AuthScreen(it, null, Step.RegisterCode) }
    @Test fun resetPassword() = shot("ru") { AuthScreen(it, null, Step.ResetPassword) }
    @Test fun profile() = shot { app ->
        app.showForPreview(driver)
        app.tab = 4
        MainScreen(app)
    }
}
