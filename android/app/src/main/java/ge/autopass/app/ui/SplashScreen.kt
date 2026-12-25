package ge.autopass.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import com.airbnb.lottie.compose.LottieAnimation
import com.airbnb.lottie.compose.LottieCompositionSpec
import com.airbnb.lottie.compose.animateLottieCompositionAsState
import com.airbnb.lottie.compose.rememberLottieComposition
import ge.autopass.app.R
import ge.autopass.app.ui.theme.AppColors
import kotlinx.coroutines.delay

/** The same Lottie splash as iOS (`splash.json`), played once on navy and filling the screen. */
@Composable
fun SplashScreen(onFinished: () -> Unit) {
    val composition by rememberLottieComposition(LottieCompositionSpec.RawRes(R.raw.splash))
    val progress by animateLottieCompositionAsState(composition, iterations = 1)
    LaunchedEffect(composition, progress) {
        if (composition != null && progress >= 1f) onFinished()
    }
    // Never hold the app if the animation cannot load.
    LaunchedEffect(Unit) {
        delay(6000)
        onFinished()
    }
    Box(Modifier.fillMaxSize().background(AppColors.Navy).semantics { contentDescription = "autopass" }) {
        LottieAnimation(composition, { progress }, modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
    }
}
