package ge.autopass.app.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.snapshots.SnapshotStateList
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import ge.autopass.app.data.CompanyCar
import ge.autopass.app.data.PackagePlan
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.Type

/** Screens pushed on top of a tab, like the iOS NavigationStack destinations. */
sealed interface Route {
    data object Packages : Route
    data class PackageDetail(val plan: PackagePlan) : Route
    /** The Packages tile of a company car: what the company gave it; nothing is sold for it. */
    data class CompanyPackage(val company: CompanyCar) : Route
    data object Cars : Route
    data object CarAdd : Route
    data object Points : Route
    data object Vouchers : Route
    data object ProfileEdit : Route
    data object Notifications : Route
    data object ChangePhone : Route
    data object Email : Route
    data object Password : Route
    data object QuickUnlock : Route
    data object Help : Route
    data class ShopDetail(val productID: Int, val ownedID: Int? = null) : Route
    data object ShopCatalog : Route
    data class BranchDetail(val id: Int) : Route
    data object ManagerStats : Route
}

class Nav(private val stack: SnapshotStateList<Route>) {
    val top: Route? get() = stack.lastOrNull()
    fun push(route: Route) { stack.add(route) }
    fun pop() { if (stack.isNotEmpty()) stack.removeAt(stack.lastIndex) }
    fun popToRoot() { stack.clear() }
}

val LocalNav = compositionLocalOf<Nav> { error("No Nav") }

/** Shows the tab's root, or the screen on top of its stack; system back pops it. */
@Composable
fun StackHost(nav: Nav, root: @Composable () -> Unit, screen: @Composable (Route) -> Unit) {
    val top = nav.top
    BackHandler(enabled = top != null) { nav.pop() }
    if (top == null) root() else screen(top)
}

/** A pushed screen: Android top bar with a back arrow and the title, then scrolling content. */
@Composable
fun PushedScreen(
    title: String,
    scroll: Boolean = true,
    bottom: (@Composable () -> Unit)? = null,
    actions: (@Composable () -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    val nav = LocalNav.current
    val w = words()
    Column(Modifier.fillMaxSize().background(AppColors.Background).imePadding()) {
        Row(Modifier.fillMaxWidth().heightIn(min = 56.dp).padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = { nav.pop() }, modifier = Modifier.semantics { contentDescription = w.back }) {
                Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = null, tint = AppColors.Ink)
            }
            AppText(title, Type.bodyStrong().copy(fontSize = Type.hero().fontSize), maxLines = 1, modifier = Modifier.weight(1f).semantics { heading() })
            actions?.invoke()
        }
        Box(Modifier.weight(1f)) {
            if (scroll) {
                Column(
                    Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = Space.screen).padding(top = Space.s8, bottom = Space.s28),
                    verticalArrangement = Arrangement.spacedBy(Space.s14),
                    content = content,
                )
            } else {
                Column(Modifier.fillMaxSize(), content = content)
            }
        }
        if (bottom != null) {
            Box(Modifier.fillMaxWidth().background(AppColors.Background).padding(horizontal = Space.screen, vertical = Space.s12)) { bottom() }
        }
    }
}
