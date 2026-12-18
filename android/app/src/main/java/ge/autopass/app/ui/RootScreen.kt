package ge.autopass.app.ui

import ge.autopass.app.Features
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
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import ge.autopass.app.AppModel
import ge.autopass.app.Phase
import ge.autopass.app.data.AppLock
import kotlinx.coroutines.delay
import androidx.compose.runtime.LaunchedEffect
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.appFont

@Composable
fun RootScreen(app: AppModel, onDarkChrome: (Boolean) -> Unit) {
    var animationDone by remember { mutableStateOf(false) }
    val splashVisible = !animationDone || app.phase == Phase.Restoring
    val locked = app.phase == Phase.Ready && AppLock.locked
    // Quick unlock is offered once, a moment after the first sign-in on this phone.
    var offering by remember { mutableStateOf(false) }
    LaunchedEffect(app.phase) {
        if (app.phase == Phase.Ready && !AppLock.hasPin && !AppLock.offered) {
            delay(600)
            offering = true
        } else if (app.phase != Phase.Ready) {
            offering = false
        }
    }
    // The splash, the sign-in screen and the lock sit on navy, so their status bar icons are white.
    onDarkChrome(splashVisible || app.phase == Phase.SignedOut || locked || offering)

    Box(Modifier.fillMaxSize().background(AppColors.Background)) {
        when (app.phase) {
            Phase.Restoring -> Box(Modifier.fillMaxSize().background(AppColors.Navy))
            Phase.SignedOut -> AuthScreen(app)
            Phase.Ready -> MainScreen(app)
            Phase.Offline -> OfflineScreen(app)
        }
        if (offering && !locked) QuickUnlockSetup(app) { offering = false }
        if (locked) LockScreen(app)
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
        listOfNotNull(
            TabItem(Icons.Outlined.Home, Icons.Filled.Home, app.text(CopyKey.home)),
            TabItem(Icons.Outlined.Map, Icons.Filled.Map, app.words.branchesTitle),
            TabItem(Icons.Outlined.QrCode, Icons.Filled.QrCode, "QR"),
            TabItem(Icons.Outlined.ShoppingBag, Icons.Filled.ShoppingBag, app.text(CopyKey.shop)).takeIf { Features.SHOP },
            TabItem(Icons.Outlined.Person, Icons.Filled.Person, app.text(CopyKey.profile)),
        )
    }
    val profileTab = items.lastIndex
    if (app.tab > profileTab) app.tab = 0

    // Android back from any tab goes to the first tab, then leaves the app.
    BackHandler(enabled = app.tab != 0) { app.tab = 0 }

    // One stack per tab, kept while the user switches tabs, like the iOS NavigationStacks.
    val stacks = remember(manager) { List(items.size) { mutableStateListOf<Route>() } }
    val nav = remember(app.tab, manager) { Nav(stacks[app.tab.coerceIn(0, stacks.lastIndex)]) }
    // Company invites the driver swiped away; the next app start asks again.
    var postponed by remember { mutableStateOf(setOf<Int>()) }
    val invite = if (manager) null else app.fleetInvites.firstOrNull { it.id !in postponed }

    Column(Modifier.fillMaxSize().background(AppColors.Background)) {
        Box(Modifier.weight(1f).fillMaxWidth().windowInsetsPadding(WindowInsets.statusBars)) {
            CompositionLocalProvider(LocalNav provides nav) {
                StackHost(nav, root = {
                    when {
                        app.tab == profileTab -> ProfileScreen(app)
                        manager && app.tab == 0 -> ManagerAgendaScreen(app)
                        manager -> ScannerScreen(app)
                        app.tab == 0 -> HomeScreen(app)
                        app.tab == 1 -> BranchesScreen(app)
                        app.tab == 2 -> QRTabScreen(app)
                        else -> ShopScreen(app)
                    }
                }) { route -> RouteScreen(app, route) }
            }
        }
        AppTabBar(items, app.tab) { tab ->
            // Tapping the open tab again goes back to its first screen.
            if (tab == app.tab) stacks[tab].clear()
            app.tab = tab
        }
    }

    invite?.let { item -> key(item.id) { FleetInviteSheet(app, item) { postponed = postponed + item.id } } }

    if (app.accountRestored) {
        AlertDialog(
            onDismissRequest = { app.accountRestored = false },
            confirmButton = { TextButton(onClick = { app.accountRestored = false }) { Text("OK", color = AppColors.Navy) } },
            text = { Text(app.words.accountRestored, style = appFont(TextRole.Body), color = AppColors.Ink) },
            containerColor = AppColors.Surface,
        )
    }
}

/** A screen pushed on a tab's stack. */
@Composable
private fun RouteScreen(app: AppModel, route: Route) {
    val nav = LocalNav.current
    when (route) {
        Route.Packages -> PackagesScreen(app)
        is Route.CompanyPackage -> CompanyPackageScreen(route.company)
        is Route.PackageDetail -> PackageDetailScreen(route.plan) { nav.popToRoot(); app.tab = 2 }
        Route.Cars -> CarsScreen(app)
        Route.CarAdd -> CarAddScreen(app)
        Route.Points -> PointsScreen(app)
        Route.Vouchers -> VoucherHistoryScreen(app)
        Route.ProfileEdit -> ProfileEditScreen(app)
        Route.Notifications -> NotificationSettingsScreen(app)
        Route.ChangePhone -> ChangePhoneScreen(app)
        Route.Email -> EmailScreen(app)
        Route.QuickUnlock -> QuickUnlockSettingsScreen(app)
        Route.Help -> HelpScreen(app)
        is Route.ShopDetail -> ShopDetailScreen(app, route.productID, route.ownedID)
        Route.ShopCatalog -> ShopCatalogScreen(app)
        is Route.BranchDetail -> app.branches.firstOrNull { it.id == route.id }?.let { BranchDetailScreen(app, it) } ?: run { nav.pop() }
        Route.ManagerStats -> ManagerStatsScreen(app)
    }
}
