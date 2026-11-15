package ge.autopass.app.ui

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.Navigation
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.outlined.StarOutline
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.mapbox.geojson.Point
import com.mapbox.maps.ViewAnnotationAnchor
import com.mapbox.maps.extension.compose.MapboxMap
import com.mapbox.maps.extension.compose.animation.viewport.rememberMapViewportState
import com.mapbox.maps.extension.compose.annotation.ViewAnnotation
import com.mapbox.maps.viewannotation.annotationAnchor
import com.mapbox.maps.viewannotation.geometry
import com.mapbox.maps.viewannotation.viewAnnotationOptions
import ge.autopass.app.AppModel
import ge.autopass.app.BuildConfig
import ge.autopass.app.R
import ge.autopass.app.addReview
import ge.autopass.app.data.Branch
import ge.autopass.app.data.isOpen
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.loadBranches
import ge.autopass.app.reviewedBranches
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import ge.autopass.app.ui.theme.card
import kotlinx.coroutines.launch

/** Branches tab: search, service filter, map or list, and a branch's page. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun BranchesScreen(app: AppModel) {
    val nav = LocalNav.current
    val w = app.words
    var query by rememberSaveable { mutableStateOf("") }
    var error by remember { mutableStateOf("") }
    // Without a Maps key the map can't draw: the list is all there is.
    var showList by rememberSaveable { mutableStateOf(!BuildConfig.HAS_MAPS) }
    var services by rememberSaveable { mutableStateOf(setOf<String>()) }

    LaunchedEffect(Unit) { error = app.loadBranches() ?: "" }

    val needle = query.trim().lowercase()
    val shown = app.branches.filter { b ->
        val names = b.services.map { it.name }.toSet()
        names.containsAll(services) && (needle.isEmpty() || b.name.lowercase().contains(needle) || b.address.lowercase().contains(needle))
    }
    // Every service some branch offers, so the driver can look for one that does all they need.
    val serviceNames = app.branches.flatMap { b -> b.services.map { it.name } }.filter { it.isNotEmpty() }.distinct().sorted()

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = Space.screen).padding(top = Space.s16, bottom = Space.s16),
        verticalArrangement = Arrangement.spacedBy(Space.s14),
    ) {
        AppText(w.branchesTitle, Type.largeTitle(), modifier = Modifier.padding(top = Space.s16))
        AppField(
            query, { query = it },
            placeholder = app.text(CopyKey.search),
            textStyle = appFont(TextRole.Body),
            keyboard = KeyboardOptions(autoCorrectEnabled = false),
            leading = { Icon(Icons.Outlined.Search, contentDescription = null, tint = AppColors.Ink2) },
        )
        if (serviceNames.isNotEmpty()) {
            Row(
                Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(vertical = Space.s4).semantics { contentDescription = w.filterServices },
                horizontalArrangement = Arrangement.spacedBy(Space.s8),
            ) {
                serviceNames.forEach { name ->
                    Chip(name, selected = name in services) { services = if (name in services) services - name else services + name }
                }
            }
        }
        if (BuildConfig.HAS_MAPS) {
            Row(Modifier.fillMaxWidth().height(48.dp).background(AppColors.NeutralFill, CircleShape).padding(Space.s4)) {
                ModeButton(app.text(CopyKey.branches), !showList, Modifier.weight(1f)) { showList = false }
                ModeButton(app.text(CopyKey.list), showList, Modifier.weight(1f)) { showList = true }
            }
        }
        if (error.isNotEmpty()) Note(error, bad = true)
        if (!showList) BranchMap(shown) { nav.push(Route.BranchDetail(it)) }
        if (shown.isEmpty() && error.isEmpty()) Note(app.text(CopyKey.empty))
        shown.forEach { branch -> BranchRow(branch) { nav.push(Route.BranchDetail(branch.id)) } }
    }
}

@Composable
private fun ModeButton(title: String, on: Boolean, modifier: Modifier, onClick: () -> Unit) {
    Box(
        modifier
            .fillMaxHeight()
            .then(if (on) Modifier.shadow(2.dp, CircleShape).background(AppColors.Surface, CircleShape) else Modifier)
            .clip(CircleShape)
            .clickable(role = Role.Tab, onClick = onClick)
            .semantics { selected = on },
        contentAlignment = Alignment.Center,
    ) {
        AppText(title, appFont(TextRole.Subheadline, FontWeight.SemiBold), color = if (on) AppColors.Ink else AppColors.Ink2)
    }
}

/** True in screenshot tests, which have no GL surface for the map. */
val LocalNoMap = androidx.compose.runtime.staticCompositionLocalOf { false }

/** The Mapbox map with a wash-box pin per branch; Tbilisi until the branches load. */
@Composable
private fun BranchMap(branches: List<Branch>, onPick: (Int) -> Unit) {
    val viewport = rememberMapViewportState {
        setCameraOptions { center(Point.fromLngLat(44.8271, 41.7151)); zoom(10.0) }
    }
    val first = branches.firstOrNull { it.hasPoint }
    LaunchedEffect(first?.id) {
        first?.let { viewport.setCameraOptions { center(Point.fromLngLat(it.longitude, it.latitude)); zoom(11.0) } }
    }
    val shape = RoundedCornerShape(Radius.card)
    Box(Modifier.fillMaxWidth().height(300.dp).shadow(2.dp, shape).clip(shape).border(1.dp, AppColors.Hairline, shape)) {
        // Screenshot tests have no GL surface: a plain tile stands in for the map.
        if (LocalInspectionMode.current || LocalNoMap.current) {
            Box(Modifier.fillMaxSize().background(AppColors.SageTint), contentAlignment = Alignment.Center) { BranchPin() }
            return@Box
        }
        MapboxMap(Modifier.fillMaxSize(), mapViewportState = viewport, scaleBar = {}, compass = {}) {
            branches.filter { it.hasPoint }.forEach { branch ->
                ViewAnnotation(
                    options = viewAnnotationOptions {
                        geometry(Point.fromLngLat(branch.longitude, branch.latitude))
                        annotationAnchor { anchor(ViewAnnotationAnchor.BOTTOM) }
                        allowOverlap(true)
                    },
                ) {
                    Box(
                        Modifier.clickable(role = Role.Button) { onPick(branch.id) }.semantics { contentDescription = branch.name },
                    ) { BranchPin() }
                }
            }
        }
    }
}

@Composable
private fun BranchRow(branch: Branch, onClick: () -> Unit) {
    val w = words()
    Row(
        Modifier.fillMaxWidth().card().clip(RoundedCornerShape(Radius.card)).clickable(role = Role.Button, onClick = onClick).padding(Space.s14)
            .semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Space.s14),
    ) {
        Box(Modifier.size(64.dp).background(AppColors.SageTint, RoundedCornerShape(Radius.field)), contentAlignment = Alignment.Center) { WashBoxMark(36.dp) }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            AppText(branch.name, Type.bodyStrong())
            if (branch.address.isNotEmpty()) AppText(branch.address, Type.secondary(), color = AppColors.Muted)
            branch.isOpen()?.let { open ->
                AppText("${if (open) w.openNow else w.closedNow} · ${branch.hours}", appFont(TextRole.Subheadline, FontWeight.SemiBold), color = if (open) AppColors.Success else AppColors.Danger)
            }
        }
        ChevronMark()
    }
}

/** The map pin: the wash box with the Autopass ring in its bay, on a white tile with a pointer. */
@Composable
fun BranchPin() {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Box(
            Modifier.background(AppColors.Surface, RoundedCornerShape(12.dp)).border(2.dp, AppColors.Navy, RoundedCornerShape(12.dp)).padding(5.dp),
        ) { WashBoxMark(30.dp) }
        Canvas(Modifier.size(14.dp, 8.dp).offset(y = (-1).dp)) {
            val path = Path().apply { moveTo(0f, 0f); lineTo(size.width, 0f); lineTo(size.width / 2, size.height); close() }
            drawPath(path, AppColors.Navy)
        }
    }
}

/** A car-wash box (gabled bay) with the Autopass symbol where the car drives in. */
@Composable
fun WashBoxMark(size: Dp) {
    Box(Modifier.size(size, size * 0.92f), contentAlignment = Alignment.BottomCenter) {
        Canvas(Modifier.fillMaxSize()) {
            val wd = this.size.width
            val ht = this.size.height
            val path = Path().apply {
                moveTo(0f, ht * 0.36f); lineTo(wd / 2, 0f); lineTo(wd, ht * 0.36f); lineTo(wd, ht); lineTo(0f, ht); close()
            }
            drawPath(path, AppColors.Navy)
            drawPath(path, AppColors.Navy, style = Stroke(width = wd * 0.08f, join = androidx.compose.ui.graphics.StrokeJoin.Round))
            // Mint eave line under the roof.
            val eaveW = wd * 0.62f
            val eaveH = wd * 0.06f
            drawRoundRect(AppColors.Mint, Offset((wd - eaveW) / 2, ht - wd * 0.6f - eaveH), Size(eaveW, eaveH), CornerRadius(eaveH / 2))
            val bayW = wd * 0.66f
            val bayH = wd * 0.5f
            drawRoundRect(AppColors.Surface, Offset((wd - bayW) / 2, ht - bayH), Size(bayW, bayH), CornerRadius(wd * 0.08f))
        }
        Image(
            painterResource(R.drawable.logo_symbol),
            contentDescription = null,
            modifier = Modifier.size(size * 0.62f, size * 0.5f),
        )
    }
}

/** A branch: hours, open now, directions, call, services, phone and a review. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun BranchDetailScreen(app: AppModel, branch: Branch) {
    val w = app.words
    val context = LocalContext.current
    var canReview by remember { mutableStateOf(false) }
    var reviewing by remember { mutableStateOf(false) }
    var reviewNotice by remember { mutableStateOf("") }
    val digits = branch.phone.filter { it.isDigit() || it == '+' }

    LaunchedEffect(branch.id) { canReview = branch.id !in app.reviewedBranches() }

    PushedScreen(title = branch.name) {
        Column(verticalArrangement = Arrangement.spacedBy(Space.s4)) {
            AppText(branch.name, Type.largeTitle())
            if (branch.address.isNotEmpty()) AppText(branch.address, Type.secondary(), color = AppColors.Ink2)
        }
        if (branch.hours.isNotEmpty()) {
            Row(Modifier.fillMaxWidth().card().padding(Space.s18), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                    AppText(w.openingHours, Type.secondary(), color = AppColors.Ink2)
                    AppText(branch.hours, Type.display())
                }
                branch.isOpen()?.let { Tag(if (it) w.openNow else w.closedNow, if (it) TagKind.Ok else TagKind.Bad) }
            }
        }
        Row(Modifier.padding(top = Space.s4), horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
            if (branch.hasPoint) {
                PrimaryButton(app.text(CopyKey.openMaps), Modifier.weight(1f), icon = Icons.Outlined.Navigation) { openMaps(context, branch, app.text(CopyKey.chooseMap)) }
            }
            if (digits.length >= 9) {
                GhostButton(app.text(CopyKey.call), Modifier.weight(1f)) {
                    try { context.startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$digits"))) } catch (_: ActivityNotFoundException) {}
                }
            }
        }
        if (branch.services.isNotEmpty()) {
            SectionHeader(w.services, Modifier.padding(top = Space.s16))
            FlowRow(horizontalArrangement = Arrangement.spacedBy(Space.s8), verticalArrangement = Arrangement.spacedBy(Space.s8)) {
                branch.services.forEach { service ->
                    Box(
                        Modifier.heightIn(min = Space.chip).shadow(1.dp, CircleShape).background(AppColors.Surface, CircleShape).border(1.dp, AppColors.Hairline, CircleShape).padding(horizontal = Space.s16),
                        contentAlignment = Alignment.Center,
                    ) { AppText(service.name, appFont(TextRole.Subheadline, FontWeight.SemiBold)) }
                }
            }
        }
        if (branch.phone.isNotEmpty()) {
            SectionHeader(app.text(CopyKey.phone), Modifier.padding(top = Space.s16))
            SelectionContainer { AppText(branch.phone, Type.bodyStrong()) }
        }
        if (reviewNotice.isNotEmpty()) Note(reviewNotice)
        if (canReview && app.user?.isManager != true) {
            GhostButton(w.rateBranch, Modifier.padding(top = Space.s16)) { reviewing = true }
        }
    }

    if (reviewing) {
        ReviewSheet(app, branch, onSent = { canReview = false; reviewNotice = w.reviewThanks }) { reviewing = false }
    }
}

/** Directions: the system offers every installed map app (geo: link); the web map when there is none. */
private fun openMaps(context: Context, branch: Branch, title: String) {
    val lat = branch.latitude
    val lng = branch.longitude
    val geo = Intent(Intent.ACTION_VIEW, Uri.parse("geo:$lat,$lng?q=$lat,$lng(${Uri.encode(branch.name)})"))
    val web = Intent(Intent.ACTION_VIEW, Uri.parse("https://www.google.com/maps/dir/?api=1&destination=$lat,$lng"))
    // A chooser always opens, even empty: ask first whether any app takes geo: (declared in <queries>).
    try {
        context.startActivity(if (geo.resolveActivity(context.packageManager) != null) Intent.createChooser(geo, title) else web)
    } catch (_: ActivityNotFoundException) {}
}

/** One review per branch: stars and an optional comment. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ReviewSheet(app: AppModel, branch: Branch, onSent: () -> Unit, onClose: () -> Unit) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var stars by remember { mutableStateOf(0) }
    var text by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    ModalBottomSheet(onDismissRequest = onClose, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = AppColors.Surface) {
        Column(
            Modifier.fillMaxWidth().padding(horizontal = Space.s22).padding(bottom = Space.s22).navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(Space.s16),
        ) {
            AppText(w.rateBranch, Type.hero())
            AppText(branch.name, Type.secondary(), color = AppColors.Ink2)
            Row(horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                (1..5).forEach { value ->
                    Box(
                        Modifier.size(44.dp).clip(CircleShape).clickable(role = Role.RadioButton) { stars = value }
                            .semantics { contentDescription = w.starsSpoken(value); selected = value == stars },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(if (value <= stars) Icons.Filled.Star else Icons.Outlined.StarOutline, contentDescription = null, tint = if (value <= stars) AppColors.Navy else AppColors.Muted, modifier = Modifier.size(32.dp))
                    }
                }
            }
            Labeled(w.reviewComment) {
                androidx.compose.foundation.text.BasicTextField(
                    value = text,
                    onValueChange = { text = it },
                    textStyle = appFont(TextRole.Body).copy(color = AppColors.Ink),
                    minLines = 3,
                    maxLines = 6,
                    cursorBrush = androidx.compose.ui.graphics.SolidColor(AppColors.Navy),
                    modifier = Modifier.fillMaxWidth().fieldShell(false).padding(Space.s14),
                )
            }
            if (error.isNotEmpty()) Note(error, bad = true)
            PrimaryButton(w.sendReview, loading = busy) {
                if (stars == 0) { error = w.pickStars; return@PrimaryButton }
                busy = true
                scope.launch {
                    try {
                        app.addReview(branch.id, stars, text.trim())
                        onSent()
                        onClose()
                    } catch (e: Exception) {
                        error = app.describe(e)
                    }
                    busy = false
                }
            }
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { LinkButton(app.text(CopyKey.cancel), onClick = onClose) }
        }
    }
}
