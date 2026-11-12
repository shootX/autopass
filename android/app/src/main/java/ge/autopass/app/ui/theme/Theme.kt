package ge.autopass.app.ui.theme

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import ge.autopass.app.R

/** Colour tokens from docs/DESIGN.md, the same values as the iOS asset catalog. */
object AppColors {
    val Background = Color(0xFFFFFFFF)
    val Surface = Color(0xFFFFFFFF)
    val Ink = Color(0xFF0B1626)
    val Ink2 = Color(0xFF26324A)
    val Muted = Color(0xFF45505F)
    val Hairline = Color(0xFFEEF1F4)
    val FieldFill = Color(0xFFF8FAFB)
    val FieldStroke = Color(0xFFE4E8EE)
    val Navy = Color(0xFF133A6B)
    val NavyDeep = Color(0xFF0B2545)
    val SageTint = Color(0xFFDCEBE4)
    val Mint = Color(0xFF9CCBB8)
    val Champagne = Color(0xFFB89B6A)
    val Success = Color(0xFF2F7A66)
    val SuccessTint = Color(0xFFEAF5F0)
    val Warning = Color(0xFF8A5300)
    val WarningTint = Color(0xFFF8EDD6)
    val Danger = Color(0xFFA8322A)
    val DangerTint = Color(0xFFFAE8E4)
    val OnNavyMuted = Color(0xFFC3D2E3)
    val RingTrack = Color(0xFFDDE5E1)

    val HeroStart = Color(0xFF17457E)
    val GhostStroke = Color(0xFFD5DBE2)
    val NeutralFill = Color(0xFFF1F4F7)
    val Chevron = Color(0xFFB4BCC4)
    /** Hint text inside a field: lighter than typed text so an empty field does not read as filled. */
    val Placeholder = Color(0xFF6B7480)
}

object Space {
    val s4 = 4.dp
    val s6 = 6.dp
    val s8 = 8.dp
    val s10 = 10.dp
    val s12 = 12.dp
    val s14 = 14.dp
    val s16 = 16.dp
    val s18 = 18.dp
    val s22 = 22.dp
    val s28 = 28.dp
    val screen = 20.dp
    val sectionTop = 30.dp
    val headerGap = 12.dp
    val row = 64.dp
    val button = 56.dp
    val chip = 40.dp
    val tag = 28.dp
}

object Radius {
    val card = 20.dp
    val list = 18.dp
    val option = 18.dp
    val field = 14.dp
    val photo = 18.dp
    val chip = 20.dp
    val button = 28.dp
    val tag = 14.dp
    val plate = 6.dp
}

private val FiraGO = FontFamily(
    Font(R.font.firago_regular, FontWeight.Normal),
    Font(R.font.firago_medium, FontWeight.Medium),
    Font(R.font.firago_semibold, FontWeight.SemiBold),
    Font(R.font.firago_bold, FontWeight.Bold),
)

private val Montserrat = FontFamily(
    Font(R.font.montserrat_regular, FontWeight.Normal),
    Font(R.font.montserrat_medium, FontWeight.Medium),
    Font(R.font.montserrat_semibold, FontWeight.SemiBold),
    Font(R.font.montserrat_bold, FontWeight.Bold),
)

/** The language picked in the app; it also picks the font (Montserrat for English, FiraGO otherwise), as on iOS. */
val LocalLang = staticCompositionLocalOf { "ka" }

/** Screenshot tests swap the fonts in, because the JVM renderer cannot read font resources. */
internal var fontOverride: ((String) -> FontFamily)? = null

fun fontFor(lang: String): FontFamily = fontOverride?.invoke(lang) ?: if (lang == "en") Montserrat else FiraGO

/** iOS text styles by their default point size, kept so screens read the same on both platforms. */
enum class TextRole(val size: Int) {
    LargeTitle(34), Title(28), Title2(22), Title3(20), Body(17), Callout(16), Subheadline(15), Footnote(13), Caption(12), Caption2(11)
}

@Composable
@ReadOnlyComposable
fun appFont(size: Int, weight: FontWeight = FontWeight.Normal): TextStyle =
    TextStyle(fontFamily = fontFor(LocalLang.current), fontWeight = weight, fontSize = size.sp)

@Composable
@ReadOnlyComposable
fun appFont(role: TextRole, weight: FontWeight = FontWeight.Normal): TextStyle = appFont(role.size, weight)

object Type {
    @Composable @ReadOnlyComposable fun display() = appFont(34, FontWeight.Bold).copy(letterSpacing = (-0.5).sp)
    @Composable @ReadOnlyComposable fun largeTitle() = appFont(TextRole.LargeTitle, FontWeight.Bold).copy(letterSpacing = (-0.6).sp)
    @Composable @ReadOnlyComposable fun hero() = appFont(TextRole.Title3, FontWeight.Bold)
    @Composable @ReadOnlyComposable fun section() = appFont(TextRole.Title3, FontWeight.Bold)
    @Composable @ReadOnlyComposable fun bodyStrong() = appFont(TextRole.Body, FontWeight.SemiBold)
    @Composable @ReadOnlyComposable fun secondary() = appFont(TextRole.Subheadline)
    @Composable @ReadOnlyComposable fun badge() = appFont(TextRole.Footnote, FontWeight.SemiBold)
    @Composable @ReadOnlyComposable fun plate() = appFont(14, FontWeight.Bold).copy(letterSpacing = 1.5.sp)
}

/** Hero gradient #17457E → #0B2545 with a mint glow from the top-left corner. */
fun Modifier.heroBackground(shape: Shape? = null): Modifier {
    val linear = Brush.linearGradient(listOf(AppColors.HeroStart, AppColors.NavyDeep), start = Offset.Zero, end = Offset.Infinite)
    val glow = Brush.radialGradient(listOf(AppColors.Mint.copy(alpha = 0.30f), Color.Transparent), center = Offset.Zero, radius = 280f * 2.75f)
    return if (shape != null) background(linear, shape).background(glow, shape) else background(linear).background(glow)
}

/** sh-1 card: surface, 1dp hairline, soft shadow. */
fun Modifier.card(radius: Dp = Radius.card): Modifier {
    val shape = RoundedCornerShape(radius)
    return shadow(10.dp, shape, ambientColor = AppColors.Ink.copy(alpha = 0.05f), spotColor = AppColors.Ink.copy(alpha = 0.10f))
        .background(AppColors.Surface, shape)
        .border(1.dp, AppColors.Hairline, shape)
}

/** sh-2 floating shadow for primary buttons and the hero card. */
fun Modifier.floating(shape: Shape): Modifier =
    shadow(14.dp, shape, ambientColor = AppColors.Ink.copy(alpha = 0.06f), spotColor = AppColors.Ink.copy(alpha = 0.18f))

fun Modifier.hairline(radius: Dp): Modifier = border(1.dp, AppColors.Hairline, RoundedCornerShape(radius))
