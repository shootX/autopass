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
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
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
import androidx.compose.material.icons.outlined.Place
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
import android.view.Gravity
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.layout.layout
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.LifecycleStartEffect
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.location.LocationComponentActivationOptions
import org.maplibre.android.location.modes.CameraMode
import org.maplibre.android.location.modes.RenderMode
import android.Manifest
import android.annotation.SuppressLint
import android.content.pm.PackageManager
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material.icons.outlined.MyLocation
import androidx.core.content.ContextCompat
import org.maplibre.android.maps.MapView
import org.maplibre.android.maps.Style
import org.maplibre.android.style.expressions.Expression.coalesce
import org.maplibre.android.style.expressions.Expression.get
import org.maplibre.android.style.layers.FillLayer
import org.maplibre.android.style.layers.LineLayer
import org.maplibre.android.style.layers.PropertyFactory.fillColor
import org.maplibre.android.style.layers.PropertyFactory.lineColor
import org.maplibre.android.style.layers.PropertyFactory.textField
import org.maplibre.android.style.layers.SymbolLayer
import ge.autopass.app.ui.theme.LocalLang
import kotlin.math.roundToInt
import ge.autopass.app.AppModel
import ge.autopass.app.R
import ge.autopass.app.addReview
import ge.autopass.app.data.Branch
import ge.autopass.app.data.isOpen
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.i18n.Words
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
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material.icons.outlined.SearchOff
import androidx.compose.material3.BottomSheetScaffold
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.SheetValue
import androidx.compose.material3.rememberBottomSheetScaffoldState
import androidx.compose.runtime.key
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import ge.autopass.app.data.clockLabel

/** Branches tab: the map on the whole screen with search and filters over it, the list in a sheet below. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BranchesScreen(app: AppModel) {
    val nav = LocalNav.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val w = app.words
    var query by rememberSaveable { mutableStateOf("") }
    var error by remember { mutableStateOf("") }
    var services by rememberSaveable { mutableStateOf(setOf<String>()) }
    var openOnly by rememberSaveable { mutableStateOf(false) }
    var selectedID by rememberSaveable { mutableStateOf<Int?>(null) }

    LaunchedEffect(Unit) { error = app.loadBranches() ?: "" }

    val needle = query.trim().lowercase()
    // Open branches first, then those with unknown hours, then closed ones.
    val shown = app.branches.filter { b ->
        val names = b.services.map { it.name }.toSet()
        names.containsAll(services) && (!openOnly || b.isOpen() == true) &&
            (needle.isEmpty() || b.name.lowercase().contains(needle) || b.address.lowercase().contains(needle))
    }.sortedBy { when (it.isOpen()) { true -> 0; null -> 1; false -> 2 } }
    // Every service some branch offers, so the driver can look for one that does all they need.
    val serviceNames = app.branches.flatMap { b -> b.services.map { it.name } }.filter { it.isNotEmpty() }.distinct().sorted()
    val filtered = needle.isNotEmpty() || services.isNotEmpty() || openOnly
    val subtitle = if (filtered) w.results(shown.size) else w.branchCount(app.branches.size, app.branches.count { it.isOpen() == true })
    val clear = { query = ""; services = emptySet(); openOnly = false }

    val sheet = rememberBottomSheetScaffoldState()
    val expanded = sheet.bottomSheetState.targetValue == SheetValue.Expanded
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val peek = 300.dp
        // A raised sheet stops under the search and the filters.
        val sheetMax = maxHeight - 136.dp
        val mapHeight = maxHeight - peek
        BottomSheetScaffold(
            scaffoldState = sheet,
            sheetPeekHeight = peek,
            sheetShape = RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp),
            sheetContainerColor = AppColors.Surface,
            sheetShadowElevation = 12.dp,
            containerColor = AppColors.Background,
            sheetDragHandle = { Box(Modifier.padding(top = Space.s8, bottom = Space.s4).size(36.dp, 4.dp).background(AppColors.FieldStroke, CircleShape)) },
            sheetContent = {
                Column(
                    Modifier.fillMaxWidth().heightIn(max = sheetMax).verticalScroll(rememberScrollState()).padding(horizontal = Space.s16).padding(bottom = Space.s16),
                    verticalArrangement = Arrangement.spacedBy(Space.s12),
                ) {
                    val action = when {
                        filtered -> w.clearFilters
                        expanded -> app.text(CopyKey.branches)
                        else -> app.text(CopyKey.list)
                    }
                    SheetHeader(w.branchesTitle, subtitle, action) {
                        if (filtered) clear() else scope.launch { if (expanded) sheet.bottomSheetState.partialExpand() else sheet.bottomSheetState.expand() }
                    }
                    BranchResults(
                        app, shown, shown.firstOrNull { it.id == selectedID }, services, filtered, error, clear,
                        onDetail = { nav.push(Route.BranchDetail(it.id)) },
                        onDirections = { openMaps(context, it, app.text(CopyKey.chooseMap)) },
                    )
                }
            },
        ) {
            Box(Modifier.fillMaxSize()) {
                // The map ends where the lowered sheet starts, so the attribution and the pins stay in sight.
                BranchMap(shown, selectedID, Modifier.fillMaxWidth().height(mapHeight)) { id ->
                    selectedID = id
                    scope.launch { sheet.bottomSheetState.partialExpand() }
                }
                Box(Modifier.fillMaxWidth().padding(Space.s16)) {
                    BranchFilters(
                        query, { query = it }, serviceNames, services,
                        { name -> services = if (name in services) services - name else services + name },
                        openOnly, { openOnly = !openOnly },
                    )
                }
            }
        }
    }
}

/** Search and the filters: open now, then every service. The field floats over the map on a shadow. */
@Composable
private fun BranchFilters(
    query: String,
    onQuery: (String) -> Unit,
    serviceNames: List<String>,
    services: Set<String>,
    onService: (String) -> Unit,
    openOnly: Boolean,
    onOpenOnly: () -> Unit,
) {
    val w = words()
    Column(verticalArrangement = Arrangement.spacedBy(Space.s6)) {
        AppField(
            query, onQuery,
            modifier = Modifier.shadow(12.dp, RoundedCornerShape(Radius.field)),
            placeholder = w.searchBranches,
            textStyle = appFont(TextRole.Body),
            keyboard = KeyboardOptions(autoCorrectEnabled = false),
            leading = { Icon(Icons.Outlined.Search, contentDescription = null, tint = AppColors.Ink2) },
        )
        Row(
            Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).semantics { contentDescription = w.filterServices },
            horizontalArrangement = Arrangement.spacedBy(Space.s8),
        ) {
            Chip(w.openOnly, selected = openOnly, dot = AppColors.Success, onClick = onOpenOnly)
            serviceNames.forEach { name -> Chip(name, selected = name in services) { onService(name) } }
        }
    }
}

@Composable
private fun SheetHeader(title: String, subtitle: String, action: String?, onAction: () -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
        Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
            AppText(title, appFont(22, FontWeight.Bold), maxLines = 1)
            AppText(subtitle, Type.secondary(), color = AppColors.Muted, maxLines = 1)
        }
        if (action != null) LinkButton(action, onClick = onAction)
    }
}

/** The picked branch on top, then the rest; a search or filter that finds nothing says so and offers a reset. */
@Composable
private fun BranchResults(
    app: AppModel,
    shown: List<Branch>,
    selected: Branch?,
    picked: Set<String>,
    filtered: Boolean,
    error: String,
    onClear: () -> Unit,
    onDetail: (Branch) -> Unit,
    onDirections: (Branch) -> Unit,
) {
    val w = app.words
    if (error.isNotEmpty()) Note(error, bad = true)
    selected?.let { branch -> key(branch.id) { SelectedBranchCard(branch, { onDirections(branch) }, { onDetail(branch) }) } }
    shown.filter { it.id != selected?.id }.forEach { branch ->
        key(branch.id) { BranchCard(branch, picked, { onDetail(branch) }, { onDirections(branch) }) }
    }
    if (shown.isEmpty() && error.isEmpty()) {
        if (filtered) {
            Box(Modifier.padding(top = Space.s16)) { EmptyState(Icons.Outlined.SearchOff, w.noMatch, w.noMatchHint) }
            GhostButton(w.clearAll, onClick = onClear)
        } else {
            Box(Modifier.padding(top = Space.s16)) { EmptyState(Icons.Outlined.Place, app.text(CopyKey.empty)) }
        }
    }
}

@Composable
private fun SelectedBranchCard(branch: Branch, onDirections: () -> Unit, onDetails: () -> Unit) {
    val w = words()
    val shape = RoundedCornerShape(Radius.card)
    Column(
        Modifier.fillMaxWidth().background(AppColors.Surface, shape).border(2.dp, AppColors.Navy, shape).padding(Space.s16),
        verticalArrangement = Arrangement.spacedBy(Space.s12),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            AppText(branch.name, Type.bodyStrong())
            if (branch.address.isNotEmpty()) AppText(branch.address, Type.secondary(), color = AppColors.Muted)
        }
        BranchHoursLine(branch)
        Row(horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
            if (branch.hasPoint) PrimaryButton(w.directions, Modifier.weight(1f), icon = Icons.Outlined.Navigation, onClick = onDirections)
            GhostButton(w.details, Modifier.weight(1f), onClick = onDetails)
        }
    }
}

@Composable
private fun BranchCard(branch: Branch, picked: Set<String>, onOpen: () -> Unit, onDirections: () -> Unit) {
    val w = words()
    Column(
        Modifier.fillMaxWidth().card().clip(RoundedCornerShape(Radius.card)).clickable(role = Role.Button, onClick = onOpen).padding(Space.s16),
        verticalArrangement = Arrangement.spacedBy(Space.s12),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
            Box(
                Modifier.size(48.dp).background(if (branch.isOpen() == false) AppColors.NeutralFill else AppColors.SageTint, RoundedCornerShape(14.dp)),
                contentAlignment = Alignment.Center,
            ) { WashBoxMark(28.dp) }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                AppText(branch.name, Type.bodyStrong())
                if (branch.address.isNotEmpty()) AppText(branch.address, Type.secondary(), color = AppColors.Muted)
            }
            if (branch.hasPoint) {
                Box(
                    Modifier.size(44.dp).clip(CircleShape).background(AppColors.NeutralFill).clickable(role = Role.Button, onClick = onDirections)
                        .semantics { contentDescription = w.directionsTo(branch.name) },
                    contentAlignment = Alignment.Center,
                ) { Icon(Icons.Outlined.Navigation, contentDescription = null, tint = AppColors.Navy, modifier = Modifier.size(20.dp)) }
            }
        }
        BranchHoursLine(branch)
        ServiceTags(branch, picked)
    }
}

/** Open or closed now, with when that changes: "Open · 09:00–22:00 · Closes at 22:00", "Closed · Opens at 10:00". */
@Composable
private fun BranchHoursLine(branch: Branch) {
    val w = words()
    val open = branch.isOpen()
    val detail = when {
        branch.hours == "24/7" -> "24/7"
        open == true -> "${branch.hours} · ${w.closesAt(clockLabel(branch.workEnd))}"
        open == false -> w.opensAt(clockLabel(branch.workStart))
        else -> branch.hours
    }
    if (open == null && detail.isEmpty()) return
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
        open?.let { Tag(if (it) w.openNow else w.closedNow, if (it) TagKind.Ok else TagKind.Bad) }
        if (detail.isNotEmpty()) AppText(detail, Type.secondary(), color = AppColors.Ink2, maxLines = 1)
    }
}

/** The branch's services, the ones the driver filtered by first and ticked; three at most, then "+N". */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ServiceTags(branch: Branch, picked: Set<String>) {
    val names = branch.services.map { it.name }.filter { it.isNotEmpty() }.distinct().sortedBy { it !in picked }
    if (names.isEmpty()) return
    val limit = maxOf(3, picked.size)
    HorizontalDivider(color = AppColors.Hairline)
    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        names.take(limit).forEach { name -> if (name in picked) Tag("✓ $name", TagKind.Accent) else Tag(name) }
        if (names.size > limit) Tag("+${names.size - limit}")
    }
}

/** True in screenshot tests, which have no GL surface for the map. */
val LocalNoMap = androidx.compose.runtime.staticCompositionLocalOf { false }

/** The OpenStreetMap map with a pin per branch; Tbilisi until the branches load. */
@Composable
private fun BranchMap(branches: List<Branch>, selectedID: Int?, modifier: Modifier, onPick: (Int) -> Unit) {
    val first = branches.firstOrNull { it.hasPoint }
    val w = words()
    Box(modifier.clipToBounds()) {
        // Screenshot tests have no GL surface: a plain tile stands in for the map.
        if (LocalInspectionMode.current || LocalNoMap.current) {
            Box(Modifier.fillMaxSize().background(AppColors.SageTint), contentAlignment = Alignment.Center) { BranchPin(selected = true, label = first?.name ?: "") }
            return@Box
        }
        val context = LocalContext.current
        val lang = LocalLang.current
        val view = remember { MapLibre.getInstance(context); MapView(context).apply { onCreate(null) } }
        var map by remember { mutableStateOf<MapLibreMap?>(null) }
        // Bumped on every camera move, so the pins follow the map.
        var moves by remember { mutableIntStateOf(0) }
        DisposableEffect(view) {
            view.getMapAsync { m ->
                m.uiSettings.apply {
                    isLogoEnabled = false
                    isCompassEnabled = false
                    isRotateGesturesEnabled = false
                    isTiltGesturesEnabled = false
                    attributionGravity = Gravity.BOTTOM or Gravity.END
                    val margin = (8 * context.resources.displayMetrics.density).roundToInt()
                    setAttributionMargins(margin, margin, margin, margin)
                }
                // Tbilisi until the branches load.
                m.cameraPosition = CameraPosition.Builder().target(LatLng(41.7151, 44.8271)).zoom(10.0).build()
                m.addOnCameraMoveListener { moves++ }
                m.addOnCameraIdleListener { moves++ }
                // The pins are placed from the map's projection: place them again once the map has its size.
                view.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> moves++ }
                // The blue dot from the start when the driver already allowed location.
                m.setStyle(MAP_STYLE) { style -> if (hasLocation(context)) showUser(context, m, style, follow = false) }
                map = m
            }
            onDispose { view.onDestroy() }
        }
        LifecycleStartEffect(view) { view.onStart(); onStopOrDispose { view.onStop() } }
        LifecycleResumeEffect(view) { view.onResume(); onPauseOrDispose { view.onPause() } }
        LaunchedEffect(map, lang) { map?.getStyle { it.restyle(lang) } }
        LaunchedEffect(map, first?.id) {
            first?.let { map?.cameraPosition = CameraPosition.Builder().target(LatLng(it.latitude, it.longitude)).zoom(11.0).build() }
            moves++
        }
        AndroidView({ view }, Modifier.fillMaxSize())
        val m = map ?: return@Box
        // "Where am I": asks for location the first time, then shows the blue dot and moves the map to it (2026-12-29).
        val noLocation = w.pick("მდებარეობა ვერ დადგინდა. ჩართეთ ლოკაცია ტელეფონში.", "Couldn't find your location. Turn on location on the phone.", "Не удалось определить местоположение. Включите геолокацию.")
        val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { granted ->
            if (granted.values.any { it }) m.style?.let { if (!showUser(context, m, it, follow = true)) Toast.makeText(context, noLocation, Toast.LENGTH_LONG).show() }
            else Toast.makeText(context, w.pick("ლოკაციის ნებართვა გამორთულია. ჩართეთ ის აპის პარამეტრებში.", "Location is not allowed. Turn it on in the app's settings.", "Доступ к геолокации запрещён. Включите его в настройках приложения."), Toast.LENGTH_LONG).show()
        }
        branches.filter { it.hasPoint }.forEach { branch ->
            key(branch.id) {
                Box(
                    Modifier
                        .layout { measurable, constraints ->
                            val pin = measurable.measure(constraints.copy(minWidth = 0, minHeight = 0))
                            // Reading moves lays the pin out again whenever the camera moves; its bottom sits on the branch.
                            val at = moves.let { m.projection.toScreenLocation(LatLng(branch.latitude, branch.longitude)) }
                            layout(pin.width, pin.height) { pin.place(at.x.roundToInt() - pin.width / 2, at.y.roundToInt() - pin.height) }
                        }
                        .clickable(role = Role.Button) { onPick(branch.id) }
                        .semantics { contentDescription = branch.name },
                ) { BranchPin(selected = branch.id == selectedID, closed = branch.isOpen() == false, label = branch.name) }
            }
        }
        val me = w.pick("ჩემი მდებარეობა", "My location", "Моё местоположение")
        Box(
            Modifier
                .align(Alignment.BottomEnd)
                .padding(end = Space.s12, bottom = 40.dp)
                .size(48.dp)
                .shadow(6.dp, CircleShape)
                .background(AppColors.Surface, CircleShape)
                .clip(CircleShape)
                .clickable(role = Role.Button) {
                    val style = m.style ?: return@clickable
                    if (hasLocation(context)) {
                        if (!showUser(context, m, style, follow = true)) Toast.makeText(context, noLocation, Toast.LENGTH_LONG).show()
                    } else {
                        ask.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
                    }
                }
                .semantics { contentDescription = me },
            contentAlignment = Alignment.Center,
        ) { Icon(Icons.Outlined.MyLocation, contentDescription = null, tint = AppColors.Navy, modifier = Modifier.size(24.dp)) }
    }
}

private fun hasLocation(context: Context): Boolean =
    listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
        .any { ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED }

/**
 * The driver's blue dot on the map; with [follow] the map also moves to it. False when the phone has no fix yet
 * and location is off (the dot then appears by itself once a fix comes).
 */
@SuppressLint("MissingPermission")
private fun showUser(context: Context, map: MapLibreMap, style: Style, follow: Boolean): Boolean {
    if (!hasLocation(context)) return false
    val component = map.locationComponent
    if (!component.isLocationComponentActivated) {
        component.activateLocationComponent(LocationComponentActivationOptions.builder(context, style).useDefaultLocationEngine(true).build())
    }
    component.isLocationComponentEnabled = true
    component.renderMode = RenderMode.NORMAL
    if (!follow) return true
    val last = component.lastKnownLocation
    if (last != null) {
        map.animateCamera(CameraUpdateFactory.newLatLngZoom(LatLng(last.latitude, last.longitude), 14.0))
        return true
    }
    // No fix yet: follow the first one that comes; moving the map by hand stops following.
    component.cameraMode = CameraMode.TRACKING
    val manager = context.getSystemService(Context.LOCATION_SERVICE) as? android.location.LocationManager
    return manager?.let { androidx.core.location.LocationManagerCompat.isLocationEnabled(it) } ?: true
}

/** OpenStreetMap data in OpenFreeMap's style: free, no key or account. */
private const val MAP_STYLE = "https://tiles.openfreemap.org/styles/positron"

/** Names in the app's language (the style writes Latin and local names side by side), water and parks in the app's tints. */
private fun Style.restyle(lang: String) {
    val name = if (lang == "ka") coalesce(get("name:ka"), get("name")) else coalesce(get("name:$lang"), get("name:latin"), get("name"))
    layers.filterIsInstance<SymbolLayer>()
        .filter { it.textField.expression?.toString()?.contains("name") == true }
        .forEach { it.setProperties(textField(name)) }
    mapOf("water" to "#CFE2EC", "park" to "#DCEBDF", "landcover_wood" to "#E3EEE5").forEach { (id, tint) ->
        (getLayer(id) as? FillLayer)?.setProperties(fillColor(tint))
    }
    (getLayer("waterway") as? LineLayer)?.setProperties(lineColor("#BFD8E6"))
}

/** A map pin: the wash box on a white tile with the branch's name under it; the picked one larger, a closed one grey. */
@Composable
fun BranchPin(selected: Boolean = false, closed: Boolean = false, label: String = "") {
    val shape = RoundedCornerShape(if (selected) 16.dp else 12.dp)
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Box(
            Modifier.size(if (selected) 52.dp else 40.dp).shadow(if (selected) 8.dp else 4.dp, shape).background(AppColors.Surface, shape)
                .border(if (selected) 3.dp else 2.dp, if (closed && !selected) AppColors.Muted else AppColors.Navy, shape),
            contentAlignment = Alignment.Center,
        ) { Box(Modifier.alpha(if (closed) 0.45f else 1f)) { WashBoxMark(if (selected) 30.dp else 24.dp) } }
        if (label.isNotEmpty()) {
            AppText(
                label, appFont(13, FontWeight.SemiBold),
                modifier = Modifier.widthIn(max = 140.dp).shadow(2.dp, CircleShape).background(if (selected) AppColors.Navy else AppColors.Surface, CircleShape)
                    .padding(horizontal = 8.dp, vertical = 2.dp),
                color = if (selected) Color.White else if (closed) AppColors.Muted else AppColors.Ink,
                maxLines = 1,
            )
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
        Toast(reviewNotice) { reviewNotice = "" }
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

private val Words.openOnly: String get() = pick("ღიაა ახლა", "Open now", "Открыто сейчас")
private val Words.searchBranches: String get() = pick("ფილიალის ძებნა", "Search branches", "Поиск филиала")
private fun Words.results(count: Int): String = pick("$count შედეგი", if (count == 1) "1 result" else "$count results", "Найдено: $count")
private fun Words.branchCount(total: Int, open: Int): String = pick("$total · $open ღიაა", "$total · $open open", "$total · открыто $open")
private val Words.clearFilters: String get() = pick("გასუფთავება", "Clear", "Сбросить")
private fun Words.closesAt(time: String): String = pick("იკეტება $time-ზე", "Closes at $time", "Закроется в $time")
private fun Words.opensAt(time: String): String = pick("გაიხსნება $time-ზე", "Opens at $time", "Откроется в $time")
private val Words.directions: String get() = pick("მარშრუტი", "Directions", "Маршрут")
private fun Words.directionsTo(name: String): String = pick("მარშრუტი: $name", "Directions to $name", "Маршрут: $name")
private val Words.noMatch: String get() = pick("შესაბამისი ფილიალი ვერ მოიძებნა", "No branch matches", "Подходящий филиал не найден")
private val Words.noMatchHint: String get() = pick("შეცვალე ძებნა ან ფილტრი.", "Try another search or filter.", "Измените поиск или фильтр.")
private val Words.clearAll: String get() = pick("ფილტრის გასუფთავება", "Clear filters", "Сбросить фильтры")
