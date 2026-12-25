package ge.autopass.app.ui

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import android.util.Size
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.DatePickerDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.SelectableDates
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimePicker
import androidx.compose.material3.TimePickerDefaults
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import com.google.mlkit.vision.barcode.BarcodeScannerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import ge.autopass.app.AppModel
import ge.autopass.app.ManagerQrWash
import ge.autopass.app.ManagerReport
import ge.autopass.app.approve
import ge.autopass.app.data.CompanyScan
import ge.autopass.app.data.ScanHit
import ge.autopass.app.data.ServiceDay
import ge.autopass.app.data.Visit
import ge.autopass.app.data.displayPlate
import ge.autopass.app.data.lariLabel
import ge.autopass.app.data.spokenDate
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.i18n.companyFullPrice
import ge.autopass.app.i18n.driverPays
import ge.autopass.app.loadAgenda
import ge.autopass.app.loadManagerReport
import ge.autopass.app.readQR
import ge.autopass.app.updateVisit
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import ge.autopass.app.ui.theme.card
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneOffset
import java.util.concurrent.Executors

fun visitStatusKind(code: Int): TagKind = when (code) {
    1 -> TagKind.Ok
    2, 4 -> TagKind.Bad
    3 -> TagKind.Neutral
    5 -> TagKind.Accent
    else -> TagKind.Warn
}

/** Manager's first tab: bookings at the branch, by day, each with its actions; stats from the top. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ManagerAgendaScreen(app: AppModel) {
    val nav = LocalNav.current
    val w = app.words
    val scope = rememberCoroutineScope()
    var error by remember { mutableStateOf("") }
    var day by remember { mutableStateOf<String?>(null) }
    var picked by remember { mutableStateOf<Visit?>(null) }
    var refreshing by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { error = app.loadAgenda() ?: "" }

    val days = app.agenda.map { it.date }.distinct().sorted()
    val shownDay = day?.takeIf { it in days } ?: days.firstOrNull()
    val visits = app.agenda.filter { it.date == shownDay }.sortedBy { it.time }
    fun dayTitle(raw: String): String {
        val today = ServiceDay.today
        return when (raw) {
            ServiceDay.string(today) -> w.today
            ServiceDay.string(today.plusDays(1)) -> w.tomorrow
            else -> spokenDate(raw, app.lang)
        }
    }

    PullToRefreshBox(
        isRefreshing = refreshing,
        onRefresh = { scope.launch { refreshing = true; error = app.loadAgenda() ?: ""; refreshing = false } },
        modifier = Modifier.fillMaxSize(),
    ) {
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = Space.screen).padding(top = Space.s16, bottom = Space.s16),
            verticalArrangement = Arrangement.spacedBy(Space.s14),
        ) {
            Row(Modifier.padding(top = Space.s16), verticalAlignment = Alignment.CenterVertically) {
                AppText(app.text(CopyKey.agenda), Type.largeTitle(), modifier = Modifier.weight(1f))
                LinkButton(w.stats) { nav.push(Route.ManagerStats) }
            }
            if (error.isNotEmpty()) Note(error, bad = true)
            if (app.agenda.isEmpty() && error.isEmpty()) {
                Box(Modifier.padding(top = Space.s28)) { EmptyState(Icons.Outlined.CalendarMonth, app.text(CopyKey.empty)) }
            } else {
                Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(vertical = Space.s4), horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                    days.forEach { item ->
                        Chip("${dayTitle(item)} · ${app.agenda.count { it.date == item }}", selected = item == shownDay) { day = item }
                    }
                }
                ListGroup {
                    visits.forEachIndexed { index, visit ->
                        Row(
                            Modifier.fillMaxWidth().clickable(role = Role.Button) { picked = visit }.heightIn(min = Space.row)
                                .padding(horizontal = Space.s16, vertical = Space.s12).semantics(mergeDescendants = true) {},
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(Space.s12),
                        ) {
                            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                AppText(listOf(visit.time, displayPlate(visit.plate)).filter { it.isNotEmpty() }.joinToString(" · "), Type.bodyStrong())
                                val detail = listOf(visit.person, visit.service).filter { it.isNotEmpty() }.joinToString(" · ")
                                if (detail.isNotEmpty()) AppText(detail, Type.secondary(), color = AppColors.Ink2)
                            }
                            Tag(app.statusText(visit.status), visitStatusKind(visit.status))
                        }
                        if (index < visits.lastIndex) HorizontalDivider(Modifier.padding(horizontal = Space.s16), color = AppColors.Hairline)
                    }
                }
            }
        }
    }

    picked?.let { visit -> VisitActionsSheet(app, visit) { picked = null } }
}

/** What a manager can do with one booking: confirm, cancel, mark done, or move it. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun VisitActionsSheet(app: AppModel, visit: Visit, onClose: () -> Unit) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var moving by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    // Cancelled, done and expired bookings are closed; nothing more to change.
    val closed = visit.status in listOf(2, 3, 4)
    val startDay = maxOf(ServiceDay.date(visit.date) ?: ServiceDay.today, ServiceDay.today)
    var newDay by remember { mutableStateOf(startDay) }
    var newTime by remember {
        val parts = visit.time.split(":").mapNotNull { it.toIntOrNull() }
        mutableStateOf(LocalTime.of((parts.getOrNull(0) ?: 10).coerceIn(0, 23), (parts.getOrNull(1) ?: 0).coerceIn(0, 59)))
    }
    var pickingDay by remember { mutableStateOf(false) }
    var pickingTime by remember { mutableStateOf(false) }

    fun run(work: suspend () -> Unit) {
        // Done, Cancel and Move must not send a second, contradicting change.
        if (busy) return
        busy = true
        scope.launch {
            try { work(); onClose() } catch (e: Exception) { error = app.describe(e) }
            busy = false
        }
    }

    ModalBottomSheet(onDismissRequest = onClose, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = AppColors.Surface) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Space.s22).padding(bottom = Space.s22).navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(Space.s16),
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                AppText(listOf(spokenDate(visit.date, app.lang), visit.time).filter { it.isNotEmpty() }.joinToString(" · "), Type.hero())
                AppText(listOf(displayPlate(visit.plate), visit.person, visit.service).filter { it.isNotEmpty() }.joinToString(" · "), Type.secondary(), color = AppColors.Ink2)
                Box(Modifier.padding(top = Space.s4)) { Tag(app.statusText(visit.status), visitStatusKind(visit.status)) }
            }
            if (error.isNotEmpty()) Note(error, bad = true)
            when {
                closed -> AppText(w.visitClosed, Type.secondary(), color = AppColors.Muted)
                moving -> {
                    AppText(w.newTime, Type.badge(), color = AppColors.Muted)
                    Row(horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
                        GhostButton(ServiceDay.spoken(newDay, app.lang), Modifier.weight(1f)) { pickingDay = true }
                        GhostButton("%02d:%02d".format(newTime.hour, newTime.minute), Modifier.weight(1f)) { pickingTime = true }
                    }
                    PrimaryButton(w.moveVisit, loading = busy) {
                        run { app.updateVisit(visit.id, date = ServiceDay.string(newDay), time = "%02d:%02d".format(newTime.hour, newTime.minute)) }
                    }
                    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { LinkButton(app.text(CopyKey.cancel)) { moving = false } }
                }
                else -> {
                    if (visit.status != 1) PrimaryButton(w.confirmVisit, icon = Icons.Outlined.Check, loading = busy) { run { app.updateVisit(visit.id, status = 1) } }
                    GhostButton(w.completeVisit) { run { app.updateVisit(visit.id, status = 3) } }
                    GhostButton(w.moveVisit) { moving = true }
                    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { LinkButton(w.cancelVisit) { run { app.updateVisit(visit.id, status = 2) } } }
                }
            }
        }
    }

    if (pickingDay) {
        DayPickerDialog(newDay, min = ServiceDay.today, max = null, onPick = { newDay = it; pickingDay = false }) { pickingDay = false }
    }
    if (pickingTime) {
        val state = rememberTimePickerState(newTime.hour, newTime.minute, is24Hour = true)
        androidx.compose.material3.AlertDialog(
            onDismissRequest = { pickingTime = false },
            confirmButton = { TextButton(onClick = { newTime = LocalTime.of(state.hour, state.minute); pickingTime = false }) { AppText(app.words.gotIt, Type.bodyStrong(), color = AppColors.Navy) } },
            dismissButton = { TextButton(onClick = { pickingTime = false }) { AppText(app.text(CopyKey.cancel), Type.bodyStrong(), color = AppColors.Navy) } },
            text = { TimePicker(state, colors = TimePickerDefaults.colors(selectorColor = AppColors.Navy, timeSelectorSelectedContainerColor = AppColors.SageTint)) },
            containerColor = AppColors.Surface,
        )
    }
}


/** A calendar day picker in Tbilisi days, limited to [min]..[max]. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DayPickerDialog(day: LocalDate, min: LocalDate?, max: LocalDate?, onPick: (LocalDate) -> Unit, onDismiss: () -> Unit) {
    fun millis(d: LocalDate) = d.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
    val state = rememberDatePickerState(
        initialSelectedDateMillis = millis(day),
        selectableDates = object : SelectableDates {
            override fun isSelectableDate(utcTimeMillis: Long): Boolean {
                val d = Instant.ofEpochMilli(utcTimeMillis).atZone(ZoneOffset.UTC).toLocalDate()
                return (min == null || !d.isBefore(min)) && (max == null || !d.isAfter(max))
            }
        },
    )
    val w = words()
    DatePickerDialog(
        onDismissRequest = onDismiss,
        confirmButton = {
            TextButton(onClick = {
                state.selectedDateMillis?.let { onPick(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate()) } ?: onDismiss()
            }) { AppText(w.gotIt, Type.bodyStrong(), color = AppColors.Navy) }
        },
        dismissButton = { TextButton(onClick = onDismiss) { AppText(w.key(CopyKey.cancel), Type.bodyStrong(), color = AppColors.Navy) } },
        colors = DatePickerDefaults.colors(containerColor = AppColors.Surface),
    ) {
        DatePicker(state, colors = DatePickerDefaults.colors(containerColor = AppColors.Surface, selectedDayContainerColor = AppColors.Navy, todayDateBorderColor = AppColors.Navy))
    }
}

/** Manager's QR tab: the camera reads a driver's code, then the package or company car with Approve. */
@Composable
fun ScannerScreen(app: AppModel) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var hit by remember { mutableStateOf<ScanHit?>(null) }
    var error by remember { mutableStateOf("") }
    var notice by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var approved by remember { mutableStateOf(false) }
    var generation by remember { mutableIntStateOf(0) }

    fun reset() { hit = null; approved = false; notice = ""; error = ""; generation++ }
    fun approve(h: ScanHit) {
        if (busy || approved) return
        busy = true
        scope.launch {
            try { app.approve(h); approved = true; notice = app.text(CopyKey.approved); error = "" } catch (e: Exception) { error = app.describe(e) }
            busy = false
        }
    }

    val current = hit
    when {
        current != null -> {
            val company = current.company
            if (company != null) CompanyScanResult(current, company, approved, busy, notice, error, { approve(current) }, ::reset)
            else PackageScanResult(app, current, approved, busy, notice, error, { approve(current) }, ::reset)
        }
        // The camera stays stopped after a failed code, so the same QR is not re-read in a loop.
        error.isNotEmpty() -> Column(
            Modifier.fillMaxSize().background(AppColors.Background).padding(horizontal = Space.screen),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(Space.s12, Alignment.CenterVertically),
        ) {
            Box(Modifier.size(96.dp).background(AppColors.DangerTint, CircleShape), contentAlignment = Alignment.Center) {
                Icon(Icons.Outlined.Close, contentDescription = null, tint = AppColors.Danger, modifier = Modifier.size(44.dp))
            }
            AppText(w.qrFailed, Type.hero(), align = TextAlign.Center, modifier = Modifier.padding(top = Space.s8))
            AppText(error, appFont(TextRole.Callout), color = AppColors.Ink2, align = TextAlign.Center)
            PrimaryButton(app.text(CopyKey.rescan), Modifier.padding(top = Space.s22)) { reset() }
        }
        else -> Box(Modifier.fillMaxSize().background(AppColors.Ink), contentAlignment = Alignment.Center) {
            androidx.compose.runtime.key(generation) {
                QrCamera(app.text(CopyKey.cameraDenied), app.text(CopyKey.settings)) { code ->
                    if (hit == null && !busy) {
                        busy = true
                        scope.launch {
                            try { hit = app.readQR(code); error = "" } catch (e: Exception) { error = app.describe(e) }
                            busy = false
                        }
                    }
                }
            }
            Box(Modifier.size(230.dp).border(3.dp, AppColors.Mint, RoundedCornerShape(24.dp)))
            if (busy) CircularProgressIndicator(color = AppColors.Mint)
        }
    }
}

/**
 * The back camera with ML Kit reading QR codes. The first code read stops the reading, like the iOS scanner; a
 * new scanner (new key) starts again. Without camera permission: the reason and a button to Settings.
 */
@androidx.annotation.OptIn(androidx.camera.core.ExperimentalGetImage::class)
@Composable
fun QrCamera(denied: String, settings: String, onCode: (String) -> Unit) {
    val deliver by rememberUpdatedState(onCode)
    val scanner = remember {
        BarcodeScanning.getClient(BarcodeScannerOptions.Builder().setBarcodeFormats(Barcode.FORMAT_QR_CODE).build())
    }
    val locked = remember { java.util.concurrent.atomic.AtomicBoolean(false) }
    DisposableEffect(Unit) { onDispose { scanner.close() } }
    CameraFeed(denied, settings) { proxy, stop ->
        val media = proxy.image
        if (media == null || locked.get()) { proxy.close(); return@CameraFeed }
        scanner.process(InputImage.fromMediaImage(media, proxy.imageInfo.rotationDegrees))
            .addOnSuccessListener { codes ->
                val value = codes.firstNotNullOfOrNull { it.rawValue?.takeIf { v -> v.isNotEmpty() } }
                if (value != null && locked.compareAndSet(false, true)) {
                    stop()
                    deliver(value)
                }
            }
            .addOnCompleteListener { proxy.close() }
    }
}

/**
 * The back camera's preview with each frame handed to [analyze] on a background thread; [analyze] must close the
 * frame, and its `stop` (main thread only) ends the camera. Asks for the camera permission; without it: the reason,
 * a button to Settings and [deniedExtra]. [sharp] asks for 1280×720 frames, enough to read small printed text.
 */
@Composable
fun CameraFeed(
    denied: String,
    settings: String,
    sharp: Boolean = false,
    deniedExtra: @Composable () -> Unit = {},
    analyze: (ImageProxy, stop: () -> Unit) -> Unit,
) {
    val context = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current
    val current by rememberUpdatedState(analyze)
    var allowed by remember { mutableStateOf(ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) }
    var asked by remember { mutableStateOf(false) }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { allowed = it; asked = true }
    LaunchedEffect(Unit) { if (!allowed) launcher.launch(Manifest.permission.CAMERA) }
    // Back from Settings with the camera now allowed: show the camera instead of the denied text.
    LifecycleResumeEffect(Unit) {
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) allowed = true
        onPauseOrDispose {}
    }

    if (!allowed) {
        if (asked) {
            Column(Modifier.fillMaxSize().padding(24.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp, Alignment.CenterVertically)) {
                AppText(denied, appFont(TextRole.Body), color = Color.White, align = TextAlign.Center)
                LinkButton(settings, color = AppColors.Mint) {
                    context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
                }
                deniedExtra()
            }
        }
        return
    }

    val executor = remember { Executors.newSingleThreadExecutor() }
    DisposableEffect(Unit) { onDispose { executor.shutdown() } }
    AndroidView(
        modifier = Modifier.fillMaxSize(),
        factory = { ctx ->
            val view = PreviewView(ctx).apply { scaleType = PreviewView.ScaleType.FILL_CENTER }
            val future = ProcessCameraProvider.getInstance(ctx)
            future.addListener({
                val provider = future.get()
                val main = ContextCompat.getMainExecutor(ctx)
                val stop = { main.execute { provider.unbindAll() } }
                val preview = Preview.Builder().build().also { it.surfaceProvider = view.surfaceProvider }
                val builder = ImageAnalysis.Builder().setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                if (sharp) {
                    builder.setResolutionSelector(
                        ResolutionSelector.Builder()
                            .setResolutionStrategy(ResolutionStrategy(Size(1280, 720), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER))
                            .build(),
                    )
                }
                val analysis = builder.build()
                analysis.setAnalyzer(executor) { proxy ->
                    // Results come back on the main thread, where screen state may be changed.
                    current(proxy) { stop() }
                }
                try {
                    provider.unbindAll()
                    provider.bindToLifecycle(lifecycle, CameraSelector.DEFAULT_BACK_CAMERA, preview, analysis)
                } catch (_: Exception) {}
            }, ContextCompat.getMainExecutor(ctx))
            view
        },
        onRelease = { view ->
            try { ProcessCameraProvider.getInstance(view.context).get().unbindAll() } catch (_: Exception) {}
        },
    )
}

@Composable
private fun PackageScanResult(app: AppModel, hit: ScanHit, approved: Boolean, busy: Boolean, notice: String, error: String, onApprove: () -> Unit, onRescan: () -> Unit) {
    val w = app.words
    val left = maxOf(0, hit.total - hit.used - if (approved) 1 else 0)
    Column(
        Modifier.fillMaxSize().background(AppColors.Background).verticalScroll(rememberScrollState()).padding(horizontal = Space.screen).padding(top = Space.s28, bottom = Space.s16),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Space.s16),
    ) {
        if (hit.person.isNotEmpty()) AppText(hit.person, Type.secondary(), color = AppColors.Ink2)
        if (hit.plate.isNotEmpty()) PlateView(displayPlate(hit.plate), large = true)
        if (hit.unlimited) {
            Row(Modifier.padding(vertical = Space.s8), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                InfinityMark(AppColors.Ink, 44)
                AppText(w.unlimited, Type.largeTitle())
            }
        } else {
            Box(Modifier.padding(vertical = Space.s8)) {
                SegmentedRing(left, maxOf(hit.total, 1), size = 180.dp, lineWidth = 16.dp, remainingColor = AppColors.Navy, usedColor = AppColors.RingTrack, labelColor = AppColors.Ink, captionColor = AppColors.Muted)
            }
            AppText(
                if (approved) w.washesLeftOf(left, hit.total) else "${w.washesLeftOf(left, hit.total)} · ${w.afterApproval(maxOf(0, left - 1))}",
                Type.bodyStrong(), align = TextAlign.Center,
            )
        }
        // A discount package: the manager sees only what to take from the driver.
        hit.toPay?.let { AppText(w.driverPays(it), Type.hero(), align = TextAlign.Center) }
        if (notice.isNotEmpty()) Tag(notice, TagKind.Ok)
        if (error.isNotEmpty()) Note(error, bad = true)
        if (!approved && (hit.unlimited || left > 0)) {
            PrimaryButton(app.text(CopyKey.approve), Modifier.padding(top = Space.s8), icon = Icons.Outlined.Check, loading = busy, onClick = onApprove)
        }
        LinkButton(app.text(CopyKey.rescan), onClick = onRescan)
    }
}

@Composable
private fun CompanyScanResult(hit: ScanHit, company: CompanyScan, approved: Boolean, busy: Boolean, notice: String, error: String, onApprove: () -> Unit, onRescan: () -> Unit) {
    val w = words()
    val carLeft = maxOf(0, hit.total - if (approved) 1 else 0)
    val companyLeft = maxOf(0, company.companyLeft - if (approved) 1 else 0)
    Column(
        Modifier.fillMaxSize().background(AppColors.Background).verticalScroll(rememberScrollState()).padding(horizontal = Space.screen).padding(top = Space.s28, bottom = Space.s16),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Space.s16),
    ) {
        AppText(w.companyCar(company.name), Type.bodyStrong(), align = TextAlign.Center)
        if (hit.person.isNotEmpty()) AppText(hit.person, Type.secondary(), color = AppColors.Ink2)
        if (hit.plate.isNotEmpty()) PlateView(displayPlate(hit.plate), large = true)
        Tag(if (company.discount) w.companyModeDiscount else w.companyModeWashes, if (company.discount) TagKind.Warn else TagKind.Accent)
        if (!company.discount) {
            Column(Modifier.padding(vertical = Space.s8).semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                AppText("$carLeft", Type.display())
                AppText(w.washesLeft(carLeft), Type.bodyStrong())
                AppText(w.companyLeft(companyLeft), Type.secondary(), color = AppColors.Muted)
            }
        } else company.price?.let { price ->
            Column(Modifier.padding(vertical = Space.s8).semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                AppText(lariLabel(price.toPay), Type.display())
                AppText(w.companyPaysOnSite, Type.bodyStrong())
                AppText(w.companyFullPrice(price), Type.secondary(), color = AppColors.Muted)
            }
        }
        if (notice.isNotEmpty()) Tag(notice, TagKind.Ok)
        if (!company.canApprove) Note(w.companyReason(company.reason, company.reasonText), bad = true)
        if (error.isNotEmpty()) Note(error, bad = true)
        if (company.canApprove && !approved) {
            PrimaryButton(w.key(CopyKey.approve), Modifier.padding(top = Space.s8), icon = Icons.Outlined.Check, loading = busy, onClick = onApprove)
        }
        LinkButton(w.key(CopyKey.rescan), onClick = onRescan)
    }
}

private val reportOrder = listOf("completed", "confirmed", "pending", "rescheduled", "cancelled", "expired")

private fun statusCode(status: String): Int = when (status) {
    "confirmed" -> 1
    "cancelled" -> 2
    "completed" -> 3
    "expired" -> 4
    "rescheduled" -> 5
    else -> 0
}

/** Bookings at the manager's branch over a period, with a count per status, and the washes approved by QR. */
@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
fun ManagerStatsScreen(app: AppModel) {
    val w = app.words
    var from by remember { mutableStateOf(ServiceDay.today.minusDays(30)) }
    var to by remember { mutableStateOf(ServiceDay.today) }
    var report by remember { mutableStateOf<ManagerReport?>(null) }
    var error by remember { mutableStateOf("") }
    var picking by remember { mutableStateOf<Int?>(null) }

    LaunchedEffect(from, to) {
        try { report = app.loadManagerReport(ServiceDay.string(from), ServiceDay.string(to)); error = "" } catch (e: Exception) { error = app.describe(e) }
    }

    PushedScreen(title = w.stats) {
        report?.branch?.takeIf { it.isNotEmpty() }?.let { AppText(it, Type.bodyStrong(), color = AppColors.Ink2) }
        Column(Modifier.fillMaxWidth().card(Radius.list)) {
            DateRow(w.from, ServiceDay.spoken(from, app.lang)) { picking = 0 }
            HorizontalDivider(Modifier.padding(start = Space.s16), color = AppColors.Hairline)
            DateRow(w.to, ServiceDay.spoken(to, app.lang)) { picking = 1 }
        }
        if (error.isNotEmpty()) Note(error, bad = true)
        val r = report
        if (r != null) {
            val counts = r.rows.groupingBy { it.status }.eachCount()
            // Walk-ins included: what the branch really washed.
            val tiles = listOf(w.qrWashes to r.qrTotal, w.allBookings to r.total) +
                reportOrder.filter { counts[it] != null }.map { app.statusText(statusCode(it)) to (counts[it] ?: 0) }
            tiles.chunked(2).forEach { pair ->
                Row(horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
                    pair.forEach { (title, value) ->
                        Column(Modifier.weight(1f).card().padding(Space.s16).semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                            AppText(title, Type.badge(), color = AppColors.Muted)
                            AppText("$value", Type.display())
                        }
                    }
                    if (pair.size == 1) Spacer(Modifier.weight(1f))
                }
            }
            if (r.qrWashes.isNotEmpty()) {
                SectionHeader(w.qrWashes, Modifier.padding(top = Space.s8))
                ListGroup {
                    r.qrWashes.forEachIndexed { index, wash ->
                        ReportRow(
                            listOf(wash.date, wash.time, displayPlate(wash.plate)).filter { it.isNotEmpty() }.joinToString(" · "),
                            wash.client,
                            if (wash.corporate) w.companyCar else if (wash.walkIn) w.walkIn else w.booked,
                            if (wash.corporate) TagKind.Accent else TagKind.Neutral,
                            index < r.qrWashes.lastIndex,
                        )
                    }
                }
            }
            if (r.rows.isNotEmpty()) {
                SectionHeader(w.bookings, Modifier.padding(top = Space.s8))
                ListGroup {
                    r.rows.forEachIndexed { index, row ->
                        ReportRow(
                            listOf(row.date, row.time, displayPlate(row.plate)).filter { it.isNotEmpty() }.joinToString(" · "),
                            listOf(row.client, row.car).filter { it.isNotEmpty() }.joinToString(" · "),
                            app.statusText(statusCode(row.status)),
                            visitStatusKind(statusCode(row.status)),
                            index < r.rows.lastIndex,
                        )
                    }
                }
            }
        } else if (error.isEmpty()) {
            Box(Modifier.fillMaxWidth().padding(top = Space.s28), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = AppColors.Navy) }
        }
    }

    when (picking) {
        0 -> DayPickerDialog(from, min = null, max = to, onPick = { from = it; picking = null }) { picking = null }
        1 -> DayPickerDialog(to, min = from, max = null, onPick = { to = it; picking = null }) { picking = null }
    }
}

@Composable
private fun DateRow(title: String, value: String, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onClick).heightIn(min = Space.row).padding(horizontal = Space.s16),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppText(title, Type.bodyStrong(), modifier = Modifier.weight(1f))
        AppText(value, Type.bodyStrong(), color = AppColors.Navy, modifier = Modifier.background(AppColors.NeutralFill, RoundedCornerShape(8.dp)).padding(horizontal = 10.dp, vertical = 6.dp))
    }
}

@Composable
private fun ReportRow(title: String, detail: String, tag: String, kind: TagKind, divider: Boolean) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = Space.row).padding(horizontal = Space.s16, vertical = Space.s12).semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Space.s12),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            AppText(title, Type.bodyStrong())
            if (detail.isNotEmpty()) AppText(detail, Type.secondary(), color = AppColors.Ink2)
        }
        Tag(tag, kind)
    }
    if (divider) HorizontalDivider(Modifier.padding(horizontal = Space.s16), color = AppColors.Hairline)
}
