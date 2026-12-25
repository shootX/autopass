package ge.autopass.app.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.EditNote
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.QrCode2
import androidx.compose.material.icons.outlined.QrCodeScanner
import androidx.compose.material.icons.outlined.Verified
import androidx.compose.material.icons.outlined.ViewWeek
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.google.mlkit.vision.barcode.BarcodeScannerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import ge.autopass.app.AppModel
import ge.autopass.app.data.CarCatalog
import ge.autopass.app.data.CatalogRow
import ge.autopass.app.data.PassportMatch
import ge.autopass.app.data.PassportParser
import ge.autopass.app.data.PassportScan
import ge.autopass.app.data.PlateInput
import ge.autopass.app.data.VinCode
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.min
import kotlin.math.roundToInt

/** The two scan steps, both on the back side of the card. */
private enum class PassportStep { Qr, Vin }

/**
 * The tech passport scanner, full screen, in two steps: 1) the QR code → plate, make and model; 2) the VIN line in
 * a narrow strip, which the driver confirms with Use. ML Kit reads the live camera frames on the phone; nothing is
 * recorded, saved or sent.
 */
@androidx.annotation.OptIn(androidx.camera.core.ExperimentalGetImage::class)
@Composable
fun PassportScannerDialog(app: AppModel, onDone: (PassportScan) -> Unit, onClose: () -> Unit) {
    val w = app.words
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    var step by remember { mutableStateOf(PassportStep.Qr) }
    var scan by remember { mutableStateOf(PassportScan()) }
    var foundVin by remember { mutableStateOf<String?>(null) }
    var wrongCode by remember { mutableStateOf(false) }
    var flash by remember { mutableStateOf(false) }
    var finished by remember { mutableStateOf(false) }

    val barcodes = remember { BarcodeScanning.getClient(BarcodeScannerOptions.Builder().setBarcodeFormats(Barcode.FORMAT_QR_CODE).build()) }
    // The Latin model: Georgian is not needed, the VIN is Latin letters and digits.
    val texts = remember { TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) }
    DisposableEffect(Unit) { onDispose { barcodes.close(); texts.close() } }
    val stepNow by rememberUpdatedState(step)
    val paused by rememberUpdatedState(flash || finished)

    fun complete() {
        if (finished) return
        finished = true
        onDone(scan)
    }
    /** A green check and a haptic, then the next step. */
    fun succeed(next: () -> Unit) {
        flash = true
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        scope.launch {
            delay(900)
            flash = false
            next()
        }
    }
    fun qrRead(read: PassportScan) {
        if (flash || finished) return
        scan = read
        wrongCode = false
        succeed { foundVin = null; step = PassportStep.Vin }
    }
    fun useVin() {
        val vin = foundVin ?: return
        if (flash) return
        scan = scan.copy(vin = vin)
        succeed { complete() }
    }
    fun close() {
        // Closed during the green check: the pending step must not hand this scan over after all.
        finished = true
        onClose()
    }

    Dialog(onDismissRequest = ::close, properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
        BoxWithConstraints(Modifier.fillMaxSize().background(Color.Black)) {
            val density = LocalDensity.current
            val hole = with(density) { holeRect(step, maxWidth.toPx(), maxHeight.toPx(), 16.dp.toPx(), 80.dp.toPx(), 280.dp.toPx(), 84.dp.toPx()) }
            CameraFeed(
                app.text(CopyKey.cameraDenied),
                app.text(CopyKey.settings),
                sharp = true,
                deniedExtra = { LinkButton(w.fillByHand, color = Color.White) { close() } },
            ) { proxy, _ ->
                val media = proxy.image
                if (media == null || paused) { proxy.close(); return@CameraFeed }
                val rotation = proxy.imageInfo.rotationDegrees
                val image = InputImage.fromMediaImage(media, rotation)
                if (stepNow == PassportStep.Qr) {
                    barcodes.process(image)
                        .addOnSuccessListener { codes ->
                            val payloads = codes.mapNotNull { it.rawValue }
                            if (payloads.isEmpty() || stepNow != PassportStep.Qr) return@addOnSuccessListener
                            val read = payloads.firstNotNullOfOrNull { PassportParser.qr(it) }
                            if (read != null) qrRead(read) else wrongCode = true
                        }
                        .addOnCompleteListener { proxy.close() }
                } else {
                    // The strip sits in the middle of the screen; the preview fills the screen, so that is the
                    // middle band of the upright frame too.
                    val height = if (rotation % 180 == 0) proxy.height else proxy.width
                    texts.process(image)
                        .addOnSuccessListener { result ->
                            if (stepNow != PassportStep.Vin || flash) return@addOnSuccessListener
                            val lines = result.textBlocks.flatMap { it.lines }.filter { line ->
                                val box = line.boundingBox ?: return@filter true
                                box.centerY() in (height * 0.3).toInt()..(height * 0.7).toInt()
                            }.map { it.text }
                            // The last VIN seen stays on screen until another one is read.
                            VinCode.find(lines)?.let { foundVin = it }
                        }
                        .addOnCompleteListener { proxy.close() }
                }
            }
            ScanVeil(hole, flash)
            Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().padding(top = Space.s8, bottom = Space.s22), verticalArrangement = Arrangement.spacedBy(Space.s14)) {
                Row(Modifier.fillMaxWidth().padding(horizontal = Space.s14), verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        Modifier.size(44.dp).background(Color.White.copy(alpha = 0.18f), CircleShape).clickable(role = Role.Button, onClick = ::close),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(Icons.Outlined.Close, contentDescription = app.text(CopyKey.cancel), tint = Color.White, modifier = Modifier.size(22.dp))
                    }
                    AppText(
                        w.stepOf(if (step == PassportStep.Qr) 1 else 2, 2),
                        appFont(TextRole.Body, FontWeight.SemiBold), color = Color.White, align = TextAlign.Center,
                        modifier = Modifier.weight(1f),
                    )
                    Spacer(Modifier.size(44.dp))
                }
                Instructions(
                    if (step == PassportStep.Qr) Icons.Outlined.QrCode2 else Icons.Outlined.ViewWeek,
                    if (step == PassportStep.Qr) w.qrTitle else w.vinTitle,
                    if (step == PassportStep.Qr) w.qrWhy else w.vinWhy,
                )
                Spacer(Modifier.weight(1f))
                Column(Modifier.fillMaxWidth().padding(horizontal = Space.s14), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(Space.s10)) {
                    val makeModel = scan.makeModel
                    if (step == PassportStep.Vin && makeModel != null) {
                        // What the QR gave, so the driver sees step 1 worked.
                        Row(
                            Modifier.background(Color.Black.copy(alpha = 0.6f), CircleShape).heightIn(min = 32.dp).padding(horizontal = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(Space.s6),
                        ) {
                            Icon(Icons.Filled.CheckCircle, contentDescription = null, tint = AppColors.Mint, modifier = Modifier.size(16.dp))
                            AppText(makeModel, appFont(TextRole.Footnote, FontWeight.SemiBold), color = AppColors.Mint, maxLines = 1)
                        }
                    }
                    val vin = foundVin
                    if (step == PassportStep.Vin && vin != null) {
                        VinCard(vin, w.vinChecked, w.vinCompare, w.useVin, ::useVin)
                    } else if (!flash) {
                        Row(Modifier.padding(horizontal = Space.s14), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                            CircularProgressIndicator(color = Color.White, strokeWidth = 2.dp, modifier = Modifier.size(18.dp))
                            AppText(
                                if (step == PassportStep.Qr) (if (wrongCode) w.notPassportCode else w.lookingForQR) else w.lookingForVin,
                                appFont(TextRole.Subheadline, FontWeight.SemiBold), color = Color.White, align = TextAlign.Center,
                            )
                        }
                    }
                    if (step == PassportStep.Vin) {
                        Box(
                            Modifier.heightIn(min = 44.dp).background(Color.White.copy(alpha = 0.18f), CircleShape)
                                .clickable(enabled = !flash, role = Role.Button) { complete() }.padding(horizontal = Space.s14),
                            contentAlignment = Alignment.Center,
                        ) {
                            AppText(w.skipVin, appFont(TextRole.Subheadline, FontWeight.SemiBold), color = Color.White)
                        }
                    }
                }
            }
            AnimatedVisibility(
                flash,
                enter = scaleIn(spring(dampingRatio = 0.6f, stiffness = Spring.StiffnessMediumLow)) + fadeIn(),
                exit = scaleOut() + fadeOut(),
                modifier = Modifier.offset { IntOffset((hole.center.x - 36.dp.toPx()).roundToInt(), (hole.center.y - 36.dp.toPx()).roundToInt()) },
            ) {
                Box(Modifier.size(72.dp).background(Color.White, CircleShape), contentAlignment = Alignment.Center) {
                    Icon(Icons.Filled.CheckCircle, contentDescription = w.scanRead, tint = AppColors.Success, modifier = Modifier.size(72.dp))
                }
            }
        }
    }
}

/** A square for the QR, a narrow strip for the one VIN line, in the middle of the screen. */
private fun holeRect(step: PassportStep, width: Float, height: Float, gutter: Float, margin: Float, maxSide: Float, strip: Float): Rect {
    val centerY = height * 0.5f
    return when (step) {
        PassportStep.Qr -> {
            val side = min(width - margin, maxSide)
            Rect(Offset((width - side) / 2, centerY - side / 2), androidx.compose.ui.geometry.Size(side, side))
        }
        PassportStep.Vin -> Rect(gutter, centerY - strip / 2, width - gutter, centerY + strip / 2)
    }
}

/** Dark veil over the camera with a hole for the QR or the VIN strip, and its corner brackets. */
@Composable
private fun ScanVeil(hole: Rect, flash: Boolean) {
    val corners by animateColorAsState(if (flash) AppColors.Success else Color.White, label = "corners")
    Canvas(Modifier.fillMaxSize()) {
        val radius = 14.dp.toPx()
        val veil = Path().apply {
            fillType = PathFillType.EvenOdd
            addRect(Rect(Offset.Zero, size))
            addRoundRect(RoundRect(hole, CornerRadius(radius, radius)))
        }
        drawPath(veil, Color.Black.copy(alpha = 0.55f))
        val arm = min(30.dp.toPx(), hole.height / 3)
        val f = hole
        val brackets = Path().apply {
            moveTo(f.left, f.top + arm); lineTo(f.left, f.top); lineTo(f.left + arm, f.top)
            moveTo(f.right - arm, f.top); lineTo(f.right, f.top); lineTo(f.right, f.top + arm)
            moveTo(f.right, f.bottom - arm); lineTo(f.right, f.bottom); lineTo(f.right - arm, f.bottom)
            moveTo(f.left + arm, f.bottom); lineTo(f.left, f.bottom); lineTo(f.left, f.bottom - arm)
        }
        drawPath(brackets, corners, style = Stroke(width = 4.dp.toPx(), cap = StrokeCap.Round))
    }
}

@Composable
private fun Instructions(icon: ImageVector, title: String, why: String) {
    Row(
        Modifier.padding(horizontal = Space.s14).fillMaxWidth().background(Color.Black.copy(alpha = 0.6f), RoundedCornerShape(16.dp)).padding(Space.s14),
        horizontalArrangement = Arrangement.spacedBy(Space.s10),
    ) {
        Box(Modifier.size(44.dp).background(Color.White, RoundedCornerShape(12.dp)), contentAlignment = Alignment.Center) {
            Icon(icon, contentDescription = null, tint = AppColors.Navy, modifier = Modifier.size(26.dp))
        }
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            AppText(title, appFont(TextRole.Body, FontWeight.Bold), color = Color.White)
            AppText(why, appFont(TextRole.Footnote), color = Color.White.copy(alpha = 0.85f))
        }
    }
}

@Composable
private fun VinCard(vin: String, checkedText: String, compareText: String, use: String, onUse: () -> Unit) {
    val checked = VinCode.checkDigitOK(vin)
    Column(
        Modifier.fillMaxWidth().background(AppColors.Surface, RoundedCornerShape(18.dp)).padding(Space.s14),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Space.s10),
    ) {
        AppText(vin, appFont(TextRole.Title3, FontWeight.Bold).copy(fontFamily = FontFamily.Monospace, fontSize = 20.sp), maxLines = 1)
        VinState(if (checked) checkedText else compareText, ok = checked, bad = false)
        PrimaryButton(use, onClick = onUse)
    }
}

@Composable
private fun VinState(text: String, ok: Boolean, bad: Boolean) {
    val color = if (ok) AppColors.Success else if (bad) AppColors.Danger else AppColors.Muted
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s6)) {
        Icon(if (ok) Icons.Outlined.Verified else Icons.Outlined.ErrorOutline, contentDescription = null, tint = color, modifier = Modifier.size(16.dp))
        AppText(text, appFont(TextRole.Footnote, FontWeight.SemiBold), color = color)
    }
}

/** The two ways to add a car: scanning the tech passport (first, recommended) or picking by hand. */
@Composable
fun AddModeCards(onScan: () -> Unit, onManual: () -> Unit) {
    val w = words()
    Column(Modifier.padding(top = Space.s8), verticalArrangement = Arrangement.spacedBy(Space.s14)) {
        ModeCard(Icons.Outlined.QrCodeScanner, w.scanPassport, w.scanPassportHint, w.recommended, strong = true, onScan)
        ModeCard(Icons.Outlined.EditNote, w.fillByHand, w.fillByHandHint, null, strong = false, onManual)
    }
}

@Composable
private fun ModeCard(icon: ImageVector, title: String, hint: String, badge: String?, strong: Boolean, onClick: () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    Row(
        Modifier
            .fillMaxWidth()
            .background(AppColors.Surface, shape)
            .border(if (strong) 2.dp else 1.dp, if (strong) AppColors.Navy else AppColors.GhostStroke, shape)
            .clip(shape)
            .clickable(role = Role.Button, onClick = onClick)
            .padding(Space.s14),
        horizontalArrangement = Arrangement.spacedBy(Space.s14),
    ) {
        Box(
            Modifier.size(52.dp).background(if (strong) AppColors.Navy else AppColors.NeutralFill, RoundedCornerShape(14.dp)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, contentDescription = null, tint = if (strong) Color.White else AppColors.Navy, modifier = Modifier.size(28.dp))
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Space.s6)) {
            if (badge != null) AppText(badge, Type.badge(), color = AppColors.Success)
            AppText(title, appFont(TextRole.Body, FontWeight.SemiBold))
            AppText(hint, Type.secondary(), color = AppColors.Ink2)
        }
        Box(Modifier.align(Alignment.CenterVertically)) { ChevronMark() }
    }
}

/**
 * The summary card after a scan: plate, make, model and VIN are text fields, the catalog match shows under the make
 * and model, and the VIN says whether its check digit passed. The year is picked from the catalog list afterwards.
 * The plate is typed by the driver (owner's rule, 2026-11-02); the QR's plate only proves it was a tech passport.
 */
@Composable
fun PassportReviewDialog(app: AppModel, scan: PassportScan, onRescan: () -> Unit, onDone: (PassportScan) -> Unit, onClose: () -> Unit) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var plate by remember { mutableStateOf("") }
    var make by remember { mutableStateOf(scan.make ?: scan.makeModel ?: "") }
    var model by remember { mutableStateOf(scan.model ?: "") }
    var vin by remember { mutableStateOf(scan.vin ?: "") }
    var match by remember { mutableStateOf("") }
    var matched by remember { mutableStateOf(false) }
    var brandFound by remember { mutableStateOf(false) }
    var pickingBrand by remember { mutableStateOf(false) }
    var brands by remember { mutableStateOf<List<CatalogRow>>(emptyList()) }
    var brandsLoading by remember { mutableStateOf(false) }
    var brandsError by remember { mutableStateOf("") }

    LaunchedEffect(make, model) {
        // Typing settles first.
        delay(400)
        val probe = PassportScan(
            make = make.ifEmpty { null },
            model = model.ifEmpty { null },
            makeModel = if (model.isEmpty() && make.isNotEmpty()) make else null,
            // No make at all: look for a catalog make anywhere in the QR text.
            text = if (make.isEmpty()) scan.text else emptyList(),
        )
        val (brand, found) = try { PassportMatch.brandModel(probe) } catch (_: Exception) { return@LaunchedEffect }
        if (brand != null && model.isEmpty()) {
            PassportMatch.remainder(make.uppercase(), brand.name)?.let { rest ->
                // The QR's "SUBARU CROSSTREK SPORT" splits into its two fields.
                make = brand.name.uppercase()
                model = rest
            }
        }
        if (brand != null && make.isEmpty()) {
            make = brand.name.uppercase()
            if (model.isEmpty() && found != null) model = found.name.uppercase()
        }
        brandFound = brand != null
        matched = brand != null && found != null
        match = if (matched) "${w.inCatalog}: ${brand?.name ?: ""} ${found?.name ?: ""}" else w.notInCatalog
    }

    fun openBrands() {
        pickingBrand = true
        if (brands.isNotEmpty()) return
        brandsLoading = true
        brandsError = ""
        scope.launch {
            try { brands = CarCatalog.brands() } catch (e: Exception) { brandsError = app.describe(e) }
            brandsLoading = false
        }
    }
    fun done() {
        val normalized = PlateInput.normalize(plate)
        onDone(
            scan.copy(
                plate = normalized.takeIf { PlateInput.valid(it) },
                make = make.ifEmpty { null },
                model = model.ifEmpty { null },
                makeModel = null,
                vin = vin.ifEmpty { null },
            ),
        )
    }

    Dialog(onDismissRequest = onClose, properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
        Column(
            Modifier.fillMaxSize().background(AppColors.Background).statusBarsPadding().navigationBarsPadding().imePadding()
                .verticalScroll(rememberScrollState()).padding(Space.s22),
            verticalArrangement = Arrangement.spacedBy(Space.s14),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                Icon(Icons.Filled.CheckCircle, contentDescription = null, tint = AppColors.Success, modifier = Modifier.size(26.dp))
                AppText(w.checkScan, Type.hero(), modifier = Modifier.weight(1f))
                Box(Modifier.size(44.dp).clip(CircleShape).clickable(role = Role.Button, onClick = onClose), contentAlignment = Alignment.Center) {
                    Icon(Icons.Outlined.Close, contentDescription = app.text(CopyKey.cancel), tint = AppColors.Muted)
                }
            }
            AppText(w.checkScanHint, Type.secondary(), color = AppColors.Ink2)
            Column(
                Modifier.fillMaxWidth().border(1.dp, AppColors.Hairline, RoundedCornerShape(18.dp)).background(AppColors.Surface, RoundedCornerShape(18.dp)).padding(Space.s14),
                verticalArrangement = Arrangement.spacedBy(Space.s14),
            ) {
                Labeled(app.text(CopyKey.plate)) {
                    // Letters, then the number pad, then letters again (AA-123-AA).
                    PlateField(plate, { plate = PlateInput.formatted(PlateInput.normalize(it)) }, app.text(CopyKey.plate))
                }
                ScanField(w.make, make) { make = it.uppercase() }
                ScanField(app.text(CopyKey.model), model) { model = it.uppercase() }
                if (match.isNotEmpty()) VinState(match, ok = matched, bad = false)
                // Unsure about the make: the driver picks it from the catalog list.
                if (!brandFound) LinkButton(w.pickBrand) { openBrands() }
                ScanField(w.vin, vin, vin = true) { raw -> vin = raw.uppercase().filter { it.code < 128 && it.isLetterOrDigit() }.take(17) }
                if (vin.isNotEmpty()) {
                    val ok = VinCode.checkDigitOK(vin)
                    val valid = VinCode.valid(vin)
                    VinState(if (!valid) w.vinLength else if (ok) w.vinChecked else w.vinCompare, ok = ok, bad = !valid)
                }
            }
            PrimaryButton(w.continueTitle) { done() }
            LinkButton(w.scanAgain, Modifier.align(Alignment.CenterHorizontally), onClick = onRescan)
        }
        if (pickingBrand) {
            CatalogSheet(
                title = w.make,
                rows = brands,
                loading = brandsLoading,
                error = brandsError,
                search = app.text(CopyKey.search),
                empty = app.text(CopyKey.empty),
                onPick = { make = it.name.uppercase(); pickingBrand = false },
                onClose = { pickingBrand = false },
            )
        }
    }
}

@Composable
private fun ScanField(title: String, value: String, vin: Boolean = false, onChange: (String) -> Unit) {
    Labeled(title) {
        AppField(
            value,
            onChange,
            placeholder = "—",
            keyboard = KeyboardOptions(
                capitalization = KeyboardCapitalization.Characters,
                autoCorrectEnabled = false,
                keyboardType = if (vin) KeyboardType.Ascii else KeyboardType.Text,
                imeAction = ImeAction.Next,
            ),
        )
    }
}
