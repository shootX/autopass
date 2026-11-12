package ge.autopass.app.ui

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Map
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.QrCode
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.material.icons.filled.ShoppingBag
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.Construction
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Map
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.QrCode
import androidx.compose.material.icons.outlined.QrCodeScanner
import androidx.compose.material.icons.outlined.ShoppingBag
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import ge.autopass.app.AppModel
import ge.autopass.app.Phase
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.appFont

@Composable
fun RootScreen(app: AppModel, pendingInvite: String?, onDarkChrome: (Boolean) -> Unit) {
    var animationDone by remember { mutableStateOf(false) }
    val splashVisible = !animationDone || app.phase == Phase.Restoring
    // The splash and the sign-in screen sit on navy, so their status bar icons are white.
    onDarkChrome(splashVisible || app.phase == Phase.SignedOut)

    Box(Modifier.fillMaxSize().background(AppColors.Background)) {
        when (app.phase) {
            Phase.Restoring -> Box(Modifier.fillMaxSize().background(AppColors.Navy))
            Phase.SignedOut -> AuthScreen(app, pendingInvite)
            Phase.Ready -> MainScreen(app)
            Phase.Offline -> OfflineScreen(app)
        }
        AnimatedVisibility(visible = splashVisible, exit = fadeOut(tween(250))) {
            SplashScreen { animationDone = true }
        }
    }
}

@Composable
private fun OfflineScreen(app: AppModel) {
    Column(
        Modifier.fillMaxSize().background(AppColors.Background).padding(horizontal = 22.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp, Alignment.CenterVertically),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        AppText(app.text(CopyKey.offline), appFont(20, FontWeight.Bold), align = TextAlign.Center)
        AppText(app.text(CopyKey.network), appFont(TextRole.Body), color = AppColors.Muted, align = TextAlign.Center)
        PrimaryButton(app.text(CopyKey.retry)) { app.restore(force = true) }
    }
}

@Composable
fun MainScreen(app: AppModel) {
    val manager = app.user?.isManager == true
    val items = if (manager) {
        listOf(
            TabItem(Icons.Outlined.CalendarMonth, Icons.Filled.CalendarMonth, app.text(CopyKey.agenda)),
            TabItem(Icons.Outlined.QrCodeScanner, Icons.Filled.QrCodeScanner, app.text(CopyKey.scan)),
            TabItem(Icons.Outlined.Person, Icons.Filled.Person, app.text(CopyKey.profile)),
        )
    } else {
        listOf(
            TabItem(Icons.Outlined.Home, Icons.Filled.Home, app.text(CopyKey.home)),
            TabItem(Icons.Outlined.Map, Icons.Filled.Map, app.words.branchesTitle),
            TabItem(Icons.Outlined.QrCode, Icons.Filled.QrCode, "QR"),
            TabItem(Icons.Outlined.ShoppingBag, Icons.Filled.ShoppingBag, app.text(CopyKey.shop)),
            TabItem(Icons.Outlined.Person, Icons.Filled.Person, app.text(CopyKey.profile)),
        )
    }
    val profileTab = items.lastIndex
    if (app.tab > profileTab) app.tab = 0

    // Android back from any tab goes to the first tab, then leaves the app.
    BackHandler(enabled = app.tab != 0) { app.tab = 0 }

    Column(Modifier.fillMaxSize().background(AppColors.Background)) {
        Box(Modifier.weight(1f).fillMaxWidth().windowInsetsPadding(WindowInsets.statusBars)) {
            if (app.tab == profileTab) {
                ProfileScreen(app)
            } else {
                ComingSoon(items[app.tab].title)
            }
        }
        AppTabBar(items, app.tab) { app.tab = it }
    }

    if (app.accountRestored) {
        AlertDialog(
            onDismissRequest = { app.accountRestored = false },
            confirmButton = { TextButton(onClick = { app.accountRestored = false }) { Text("OK", color = AppColors.Navy) } },
            text = { Text(app.words.accountRestored, style = appFont(TextRole.Body), color = AppColors.Ink) },
            containerColor = AppColors.Surface,
        )
    }
}

/** Placeholder for tabs that the next stages fill in. */
@Composable
private fun ComingSoon(title: String) {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
        EmptyState(Icons.Outlined.Construction, title)
    }
}


