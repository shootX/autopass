package ge.autopass.app.ui

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.view.WindowManager
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.QrCode
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import coil.ImageLoader
import coil.compose.SubcomposeAsyncImage
import coil.decode.SvgDecoder
import coil.request.ImageRequest
import ge.autopass.app.ui.theme.AppColors
import java.nio.ByteBuffer

fun Context.findActivity(): Activity? {
    var c: Context? = this
    while (c is ContextWrapper) {
        if (c is Activity) return c
        c = c.baseContext
    }
    return null
}

/**
 * While a code is on screen: screenshots and screen recordings show black (FLAG_SECURE, the Android form of the
 * iOS shield), and the screen goes to full brightness so the branch scanner reads it. Both end when it leaves.
 */
@Composable
fun SecureBrightScreen(bright: Boolean = true) {
    val activity = LocalContext.current.findActivity()
    DisposableEffect(activity) {
        val window = activity?.window
        window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        val before = window?.attributes?.screenBrightness
        if (bright && window != null) {
            window.attributes = window.attributes.apply { screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_FULL }
        }
        onDispose {
            window?.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            if (bright && window != null && before != null) {
                window.attributes = window.attributes.apply { screenBrightness = before }
            }
        }
    }
}

/** The QR the backend sends as SVG, drawn on white; a spinner while loading, a faint glyph when there is none. */
@Composable
fun SvgCode(svg: String?, blocked: Boolean = false, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val loader = remember(context) { ImageLoader.Builder(context).components { add(SvgDecoder.Factory()) }.build() }
    Box(modifier.background(Color.White).padding(8.dp), contentAlignment = Alignment.Center) {
        when {
            svg != null && svg.contains("<svg") -> SubcomposeAsyncImage(
                model = ImageRequest.Builder(context).data(ByteBuffer.wrap(svg.toByteArray())).memoryCacheKey(svg.hashCode().toString()).build(),
                imageLoader = loader,
                contentDescription = null,
                contentScale = ContentScale.Fit,
                modifier = Modifier.fillMaxSize(),
            )
            blocked -> Icon(Icons.Outlined.QrCode, contentDescription = null, tint = AppColors.Hairline, modifier = Modifier.size(64.dp))
            else -> CircularProgressIndicator(color = AppColors.Navy)
        }
    }
}
