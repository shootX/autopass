package ge.autopass.app

import androidx.compose.ui.text.font.FontFamily
import ge.autopass.app.ui.theme.fontOverride

/**
 * The JVM renderer (layoutlib) stops laying out text set in the app's font resources, so screenshots use
 * the system face. Sizes and layout stay true; only the letter shapes differ from the phone.
 */
object TestFonts {
    fun install() {
        fontOverride = { FontFamily.Default }
    }
}
