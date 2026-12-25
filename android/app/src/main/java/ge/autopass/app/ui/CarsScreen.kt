package ge.autopass.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.automirrored.outlined.List
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.DirectionsCar
import androidx.compose.material.icons.outlined.MoreVert
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import ge.autopass.app.AppModel
import ge.autopass.app.addCar
import ge.autopass.app.bestPass
import ge.autopass.app.data.BodyLabel
import ge.autopass.app.data.BodyStatus
import ge.autopass.app.data.Car
import ge.autopass.app.data.CarCatalog
import ge.autopass.app.data.CatalogRow
import ge.autopass.app.data.FuelType
import ge.autopass.app.data.PassportMatch
import ge.autopass.app.data.PassportScan
import ge.autopass.app.data.PlateInput
import ge.autopass.app.data.Server
import ge.autopass.app.data.displayPlate
import ge.autopass.app.editCar
import ge.autopass.app.i18n.Copy
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.loadCars
import ge.autopass.app.removeCar
import ge.autopass.app.selectedCar
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.LocalLang
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import ge.autopass.app.ui.theme.card
import kotlinx.coroutines.launch

/** The user's cars: each with its line (year, body, package), edit and remove; add a car. */
@Composable
fun CarsScreen(app: AppModel) {
    val nav = LocalNav.current
    val w = app.words
    val scope = rememberCoroutineScope()
    var error by remember { mutableStateOf("") }
    var removing by remember { mutableStateOf<Int?>(null) }
    var editing by remember { mutableStateOf<Car?>(null) }

    LaunchedEffect(Unit) { error = app.loadCars() ?: "" }

    PushedScreen(title = app.text(CopyKey.cars), actions = {
        LinkButton("+ ${app.text(CopyKey.add)}", modifier = Modifier.padding(end = Space.s12)) { nav.push(Route.CarAdd) }
    }) {
        AppText(app.text(CopyKey.cars), Type.largeTitle())
        if (error.isNotEmpty()) Note(error, bad = true)
        if (app.cars.isEmpty()) {
            Box(Modifier.padding(top = Space.s28)) {
                EmptyState(Icons.Outlined.DirectionsCar, app.text(CopyKey.noCars), actionTitle = app.text(CopyKey.addCar)) { nav.push(Route.CarAdd) }
            }
        } else {
            app.cars.forEach { car -> key(car.id) { CarCard(app, car, onEdit = { editing = car }, onRemove = { removing = car.id }) } }
            GhostButton(app.text(CopyKey.addCar), Modifier.padding(top = Space.s8)) { nav.push(Route.CarAdd) }
        }
    }

    editing?.let { car -> CarEditSheet(app, car) { editing = null } }
    removing?.let { id ->
        ConfirmDialog(
            title = app.text(CopyKey.removeCarConfirm),
            confirm = app.text(CopyKey.remove),
            cancel = app.text(CopyKey.cancel),
            destructive = true,
            onConfirm = {
                removing = null
                scope.launch { try { app.removeCar(id) } catch (e: Exception) { error = app.describe(e) } }
            },
            onDismiss = { removing = null },
        )
    }
}

@Composable
private fun CarCard(app: AppModel, car: Car, onEdit: () -> Unit, onRemove: () -> Unit) {
    val w = app.words
    val lang = app.lang
    var menu by remember { mutableStateOf(false) }
    val name = listOf(car.brand, car.model).filter { it.isNotEmpty() }.joinToString(" ").ifEmpty { displayPlate(car.plate) }
    val active = app.bestPass(car.plate)?.let { !it.isOver && it.hasWashes } ?: false
    val state = car.companyCar?.let { w.companyCar(it.company) } ?: if (active) app.text(CopyKey.activePackage) else w.noCarPackage
    val body = if (car.carType.isEmpty()) "" else BodyLabel.title(car.carType, lang)
    val line = (listOf(car.year?.toString() ?: "", body, car.generation).filter { it.isNotEmpty() } + state).joinToString(" · ")

    Column(
        Modifier.fillMaxWidth().card().padding(start = Space.s18, end = Space.s8, top = Space.s18, bottom = Space.s18),
        verticalArrangement = Arrangement.spacedBy(Space.s12),
    ) {
        if (car.id == app.selectedCar?.id) {
            AsyncImage(
                model = car.image ?: Server.sedan,
                contentDescription = null,
                contentScale = ContentScale.Fit,
                modifier = Modifier.fillMaxWidth().height(130.dp),
            )
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                AppText(name, Type.hero(), maxLines = 2)
                AppText(line, Type.secondary(), color = AppColors.Muted)
            }
            PlateView(displayPlate(car.plate))
            Box {
                IconButton(onClick = { menu = true }, modifier = Modifier.semantics { contentDescription = w.carActions }) {
                    Icon(Icons.Outlined.MoreVert, contentDescription = null, tint = AppColors.Muted)
                }
                DropdownMenu(expanded = menu, onDismissRequest = { menu = false }, containerColor = AppColors.Surface) {
                    DropdownMenuItem(text = { AppText(w.editCar, Type.bodyStrong()) }, onClick = { menu = false; onEdit() })
                    // The company removes its own cars; the backend refuses it from the driver.
                    if (car.companyCar == null) {
                        DropdownMenuItem(text = { AppText(app.text(CopyKey.remove), Type.bodyStrong(), color = AppColors.Danger) }, onClick = { menu = false; onRemove() })
                    }
                }
            }
        }
        if (car.bodyStatus != BodyStatus.Confirmed) {
            Box(Modifier.padding(end = Space.s10)) { CarBodyCard(app, car) }
        }
    }
}

private enum class AddMode { Choose, Scan, Manual }

private enum class PickStep { Brand, Model, Year, Generation, Modification, Fuel }

/**
 * Add a car by hand: plate, then brand → model → year (→ generation → modification in the geoapi.ge catalog), fuel,
 * VIN and colour. Each pick opens the next list. Scanning the tech passport comes in a later stage.
 */
@Composable
fun CarAddScreen(app: AppModel) {
    val nav = LocalNav.current
    val w = app.words
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    var plate by remember { mutableStateOf("") }
    var brand by remember { mutableStateOf<CatalogRow?>(null) }
    var model by remember { mutableStateOf<CatalogRow?>(null) }
    var year by remember { mutableStateOf<CatalogRow?>(null) }
    var generation by remember { mutableStateOf<CatalogRow?>(null) }
    var modification by remember { mutableStateOf<CatalogRow?>(null) }
    var fuel by remember { mutableStateOf<FuelType?>(null) }
    var step by remember { mutableStateOf<PickStep?>(null) }
    var skipped by remember { mutableStateOf(setOf<PickStep>()) }
    var rows by remember { mutableStateOf<List<CatalogRow>>(emptyList()) }
    var rowsError by remember { mutableStateOf("") }
    var rowsLoading by remember { mutableStateOf(false) }
    var loadID by remember { mutableIntStateOf(0) }
    var error by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var vin by remember { mutableStateOf("") }
    var color by remember { mutableStateOf("") }
    // Scan or type: chosen first, the form follows.
    var mode by remember { mutableStateOf(AddMode.Choose) }
    var camera by remember { mutableStateOf(false) }
    var review by remember { mutableStateOf<PassportScan?>(null) }
    var matching by remember { mutableStateOf(false) }
    var scanNote by remember { mutableStateOf("") }

    fun title(s: PickStep) = when (s) {
        PickStep.Brand -> app.text(CopyKey.brand)
        PickStep.Model -> app.text(CopyKey.model)
        PickStep.Year -> app.text(CopyKey.year)
        PickStep.Generation -> w.generation
        PickStep.Modification -> w.modification
        PickStep.Fuel -> w.fuel
    }
    // Generation and modification exist only in the geoapi.ge catalog, and a step whose list came back empty is not asked.
    fun shows(s: PickStep): Boolean = when (s) {
        PickStep.Generation -> model?.source == "carapi" && PickStep.Generation !in skipped
        PickStep.Modification -> shows(PickStep.Generation) && PickStep.Modification !in skipped
        else -> true
    }
    fun canOpen(s: PickStep): Boolean = !matching && when (s) {
        PickStep.Brand, PickStep.Fuel -> true
        PickStep.Model -> brand != null
        PickStep.Year -> model != null
        PickStep.Generation -> year != null
        PickStep.Modification -> generation != null
    }
    fun value(s: PickStep): Any? = when (s) {
        PickStep.Brand -> brand
        PickStep.Model -> model
        PickStep.Year -> year
        PickStep.Generation -> generation
        PickStep.Modification -> modification
        PickStep.Fuel -> fuel
    }
    fun following(s: PickStep): PickStep? = PickStep.entries.drop(s.ordinal + 1).firstOrNull { shows(it) }
    suspend fun fetch(s: PickStep): List<CatalogRow> {
        val b = brand
        val m = model
        val y = year
        val g = generation
        return when (s) {
            PickStep.Brand -> CarCatalog.brands()
            PickStep.Model -> if (b != null) CarCatalog.models(b) else emptyList()
            PickStep.Year -> if (b != null && m != null) CarCatalog.years(b, m) else emptyList()
            PickStep.Generation -> if (b != null && m != null && y != null) CarCatalog.generations(b, m, y.id) else emptyList()
            PickStep.Modification -> if (m != null && g != null && y != null) CarCatalog.modifications(m, g, y.id) else emptyList()
            PickStep.Fuel -> FuelType.entries.mapIndexed { i, f -> CatalogRow(i, f.title(w), f.raw, if (f.isPetrol) w.petrol else "") }
        }
    }
    fun open(next: PickStep) {
        if (!canOpen(next)) return
        focus.clearFocus()
        step = next
        rows = emptyList()
        rowsError = ""
        rowsLoading = true
        val token = ++loadID
        scope.launch {
            try {
                val loaded = fetch(next)
                if (token != loadID) return@launch
                rows = loaded
                if (loaded.isEmpty() && (next == PickStep.Generation || next == PickStep.Modification)) {
                    // Nothing in the catalog for this car in that year: the step is not asked.
                    skipped = skipped + next + (if (next == PickStep.Generation) setOf(PickStep.Modification) else emptySet())
                    step = null
                    following(next)?.let { open(it) }
                }
            } catch (e: Exception) {
                if (token != loadID) return@launch
                rowsError = app.describe(e)
            }
            if (token == loadID) rowsLoading = false
        }
    }
    fun clearTrim() { generation = null; modification = null; skipped = emptySet() }
    fun select(row: CatalogRow, s: PickStep) {
        when (s) {
            PickStep.Brand -> { brand = row; model = null; year = null; clearTrim() }
            PickStep.Model -> { model = row; year = null; clearTrim() }
            PickStep.Year -> { year = row; clearTrim() }
            PickStep.Generation -> { generation = row; modification = null; skipped = skipped - PickStep.Modification }
            PickStep.Modification -> modification = row
            PickStep.Fuel -> fuel = FuelType.of(row.source)
        }
        error = ""
        step = null
        following(s)?.let { open(it) }
    }
    fun save() {
        val normalized = PlateInput.normalize(plate)
        if (!PlateInput.valid(normalized)) { error = app.text(CopyKey.invalidPlate); return }
        PickStep.entries.firstOrNull { shows(it) && value(it) == null }?.let {
            error = "${app.text(CopyKey.choose)}: ${title(it)}"
            open(it)
            return
        }
        val b = brand ?: return
        val m = model ?: return
        busy = true
        scope.launch {
            try {
                app.addCar(normalized, b.id, m.id, m.source, year?.id, generation?.id, modification?.id, fuel, vin, color)
                nav.pop()
            } catch (e: Exception) {
                error = app.describe(e)
            }
            busy = false
        }
    }

    /**
     * Fills the form from the tech passport: plate and VIN, and the catalog make and model when the catalog has a
     * clear match. The year and the rest are picked from the lists; the year list opens by itself.
     */
    suspend fun apply(scan: PassportScan) {
        scan.plate?.let { plate = PlateInput.formatted(it) }
        scan.vin?.let { vin = it }
        error = ""
        scanNote = ""
        matching = true
        try {
            val (foundBrand, foundModel) = PassportMatch.brandModel(scan)
            // No make found: whatever the driver already picked stays.
            if (foundBrand != null) {
                brand = foundBrand
                model = foundModel
                year = null
                clearTrim()
            }
        } catch (e: Exception) {
            error = app.describe(e)
        }
        matching = false
        val missing = PickStep.entries.filter { shows(it) && value(it) == null }.map { title(it) }.toMutableList()
        if (!PlateInput.valid(PlateInput.normalize(plate))) missing.add(0, app.text(CopyKey.plate))
        scanNote = if (missing.isEmpty()) w.passportDone else w.passportCheck + " " + missing.joinToString(", ")
        if (model != null && year == null) open(PickStep.Year)
    }

    PushedScreen(title = app.text(CopyKey.addCar)) {
        Column(verticalArrangement = Arrangement.spacedBy(Space.s4)) {
            AppText(app.text(CopyKey.addCar), Type.largeTitle())
            AppText(if (mode == AddMode.Choose) w.scanPassportHint else w.plateHint, Type.secondary(), color = AppColors.Ink2)
        }
        if (mode == AddMode.Choose) {
            AddModeCards(onScan = { camera = true }, onManual = { mode = AddMode.Manual })
            return@PushedScreen
        }
        if (matching) Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = AppColors.Navy) }
        if (scanNote.isNotEmpty()) Note(scanNote, tone = NoteTone.Info)
        LinkButton(if (mode == AddMode.Scan) w.scanAgain else w.scanPassport, enabled = !matching) { camera = true }
        Box(Modifier.padding(vertical = Space.s8)) { PlateField(plate, { plate = it }, app.text(CopyKey.plate)) }
        PickField(title(PickStep.Brand), brand?.name, canOpen(PickStep.Brand), app) { open(PickStep.Brand) }
        PickField(title(PickStep.Model), model?.name, canOpen(PickStep.Model), app) { open(PickStep.Model) }
        PickField(title(PickStep.Year), year?.name, canOpen(PickStep.Year), app) { open(PickStep.Year) }
        if (shows(PickStep.Generation)) PickField(title(PickStep.Generation), generation?.name, canOpen(PickStep.Generation), app) { open(PickStep.Generation) }
        if (shows(PickStep.Modification)) PickField(title(PickStep.Modification), modification?.name, canOpen(PickStep.Modification), app) { open(PickStep.Modification) }
        // The photo comes on its own once the configuration is picked.
        val photo = generation?.image
        if (photo != null && (modification != null || !shows(PickStep.Modification))) {
            AsyncImage(model = photo, contentDescription = null, contentScale = ContentScale.Fit, modifier = Modifier.fillMaxWidth().height(140.dp))
        }
        PickField(title(PickStep.Fuel), fuel?.title(w), true, app) { open(PickStep.Fuel) }
        CarTextField(w.vin, vin, capitals = true) { vin = it }
        ColorField(w.carColor, color) { color = it }
        if (error.isNotEmpty()) Note(error, bad = true)
        // While the scan is matched to the catalog, a save would send the picks it is about to replace.
        PrimaryButton(app.text(CopyKey.save), Modifier.padding(top = Space.s8), loading = busy, enabled = !matching) { save() }
    }

    if (camera) {
        PassportScannerDialog(app, onDone = { camera = false; review = it }, onClose = { camera = false })
    }
    review?.let { scanned ->
        // A new scan, a new card: the fields start from that scan.
        androidx.compose.runtime.key(scanned) {
            PassportReviewDialog(
                app,
                scanned,
                onRescan = { review = null; camera = true },
                onDone = { out -> review = null; mode = AddMode.Scan; scope.launch { apply(out) } },
                onClose = { review = null },
            )
        }
    }

    step?.let { current ->
        CatalogSheet(
            title = title(current),
            rows = rows,
            loading = rowsLoading,
            error = rowsError,
            search = app.text(CopyKey.search),
            empty = app.text(CopyKey.empty),
            onPick = { select(it, current) },
            onClose = { step = null; loadID++ },
        )
    }
}

@Composable
private fun PickField(title: String, value: String?, enabled: Boolean, app: AppModel, onClick: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(Space.s6), modifier = Modifier.alpha(if (enabled) 1f else 0.45f)) {
        AppText(title, Type.badge(), color = AppColors.Muted)
        Row(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(ge.autopass.app.ui.theme.Radius.field))
                .clickable(enabled = enabled, role = Role.Button, onClick = onClick)
                .fieldShell(false)
                .padding(horizontal = Space.s16),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            AppText(value ?: app.text(CopyKey.choose), appFont(TextRole.Body, FontWeight.SemiBold), color = if (value == null) AppColors.Muted else AppColors.Ink, maxLines = 1, modifier = Modifier.weight(1f))
            ChevronMark()
        }
    }
}

/** A plain optional text field of the car form (VIN, colour). A VIN: 17 Latin letters and digits, upper-case. */
@Composable
fun CarTextField(title: String, value: String, capitals: Boolean, onChange: (String) -> Unit) {
    val w = words()
    Labeled(title) {
        AppField(
            value,
            { raw -> onChange(if (capitals) raw.uppercase().filter { it.code < 128 && it.isLetterOrDigit() }.take(17) else raw) },
            placeholder = w.optional,
            keyboard = KeyboardOptions(
                capitalization = if (capitals) KeyboardCapitalization.Characters else KeyboardCapitalization.Sentences,
                autoCorrectEnabled = false,
                keyboardType = if (capitals) KeyboardType.Ascii else KeyboardType.Text,
                imeAction = ImeAction.Done,
            ),
        )
    }
}

/**
 * The big Georgian plate the user types the number into: digits keyboard for the digit slots, letters otherwise;
 * the keyboard closes once the plate is complete.
 */
@Composable
fun PlateField(text: String, onChange: (String) -> Unit, label: String) {
    val focus = LocalFocusManager.current
    var focused by remember { mutableStateOf(false) }
    var field by remember { mutableStateOf(TextFieldValue(text, TextRange(text.length))) }
    if (field.text != text) field = TextFieldValue(text, TextRange(text.length))
    val slot = PlateInput.normalize(text).length
    val digits = slot in 2..4
    val shape = RoundedCornerShape(10.dp)
    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
        Row(
            Modifier
                .widthIn(max = 300.dp)
                .fillMaxWidth()
                .height(64.dp)
                .clip(shape)
                .background(Color.White)
                .border(2.5.dp, if (focused) AppColors.Navy else AppColors.Ink, shape),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.width(52.dp).fillMaxSize().background(AppColors.Navy), contentAlignment = Alignment.Center) {
                AppText("GE", appFont(17, FontWeight.Bold), color = Color.White)
            }
            BasicTextField(
                value = field,
                onValueChange = { next ->
                    var raw = next.text
                    // Deleting a dash means deleting the character in front of it.
                    if (raw.length < field.text.length && field.text.endsWith("-") && raw == field.text.dropLast(1)) raw = raw.dropLast(1)
                    val formatted = PlateInput.formatted(PlateInput.normalize(raw))
                    field = TextFieldValue(formatted, TextRange(formatted.length))
                    onChange(formatted)
                    if (PlateInput.valid(PlateInput.normalize(formatted))) focus.clearFocus()
                },
                singleLine = true,
                textStyle = appFont(28, FontWeight.Bold).copy(color = AppColors.Ink, textAlign = TextAlign.Center, letterSpacing = 1.sp),
                cursorBrush = SolidColor(AppColors.Navy),
                keyboardOptions = KeyboardOptions(
                    capitalization = KeyboardCapitalization.Characters,
                    autoCorrectEnabled = false,
                    keyboardType = if (digits) KeyboardType.Number else KeyboardType.Ascii,
                    imeAction = ImeAction.Done,
                ),
                keyboardActions = KeyboardActions(onDone = { focus.clearFocus() }),
                modifier = Modifier
                    .weight(1f)
                    .padding(horizontal = Space.s12)
                    .onFocusChanged { focused = it.isFocused }
                    .semantics { contentDescription = label },
                decorationBox = { inner ->
                    Box(contentAlignment = Alignment.Center) {
                        if (field.text.isEmpty()) AppText("XX-777-XX", appFont(28, FontWeight.Bold), color = AppColors.Muted, align = TextAlign.Center)
                        inner()
                    }
                },
            )
        }
    }
}

/** A searchable list from the catalog in a bottom sheet. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CatalogSheet(
    title: String,
    rows: List<CatalogRow>,
    loading: Boolean,
    error: String,
    search: String,
    empty: String,
    onPick: (CatalogRow) -> Unit,
    onClose: () -> Unit,
) {
    var query by remember { mutableStateOf("") }
    val text = query.trim()
    val filtered = if (text.isEmpty()) rows else rows.filter { it.name.contains(text, ignoreCase = true) }
    ModalBottomSheet(onDismissRequest = onClose, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = AppColors.Surface) {
        Column(Modifier.fillMaxWidth().padding(horizontal = Space.screen), verticalArrangement = Arrangement.spacedBy(Space.s12)) {
            AppText(title, Type.hero())
            AppField(query, { query = it }, placeholder = search, keyboard = KeyboardOptions(autoCorrectEnabled = false, imeAction = ImeAction.Search))
            if (loading) Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = AppColors.Navy) }
            if (error.isNotEmpty()) Note(error, bad = true)
            if (!loading && error.isEmpty() && filtered.isEmpty()) Box(Modifier.padding(top = Space.s16)) { EmptyState(Icons.Outlined.Search, empty) }
            LazyColumn(Modifier.fillMaxWidth().heightIn(max = 520.dp).navigationBarsPadding()) {
                items(filtered, key = { "${it.source}-${it.id}" }) { row ->
                    Row(
                        Modifier.fillMaxWidth().clickable(role = Role.Button) { onPick(row) }.heightIn(min = 52.dp).padding(vertical = Space.s8),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(Space.s12),
                    ) {
                        row.image?.let { AsyncImage(model = it, contentDescription = null, contentScale = ContentScale.Fit, modifier = Modifier.size(56.dp, 40.dp)) }
                        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            AppText(row.name, appFont(TextRole.Body, FontWeight.SemiBold))
                            if (row.detail.isNotEmpty()) AppText(row.detail, Type.secondary(), color = AppColors.Muted)
                        }
                    }
                }
            }
        }
    }
}

/** Plate, fuel, VIN and colour of a saved car. A fleet car keeps the plate the company gave it. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun CarEditSheet(app: AppModel, car: Car, onClose: () -> Unit) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var plate by remember { mutableStateOf(PlateInput.formatted(PlateInput.normalize(car.plate))) }
    var fuel by remember { mutableStateOf(car.fuel) }
    var vin by remember { mutableStateOf(car.vin) }
    var color by remember { mutableStateOf(car.color) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    var fuelMenu by remember { mutableStateOf(false) }

    ModalBottomSheet(onDismissRequest = onClose, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = AppColors.Surface) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Space.s22).padding(bottom = Space.s22).navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(Space.s16),
        ) {
            AppText(w.editCar, Type.hero())
            if (car.companyCar == null) PlateField(plate, { plate = it }, app.text(CopyKey.plate))
            else Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { PlateView(displayPlate(car.plate)) }
            Labeled(w.fuel) {
                Box {
                    Row(
                        Modifier.fillMaxWidth().clip(RoundedCornerShape(ge.autopass.app.ui.theme.Radius.field)).clickable { fuelMenu = true }.fieldShell(false).padding(horizontal = Space.s16),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        AppText(fuel?.title(w) ?: "—", appFont(TextRole.Body, FontWeight.SemiBold), color = AppColors.Navy, modifier = Modifier.weight(1f))
                        ChevronMark()
                    }
                    DropdownMenu(expanded = fuelMenu, onDismissRequest = { fuelMenu = false }, containerColor = AppColors.Surface) {
                        DropdownMenuItem(text = { AppText("—", Type.bodyStrong()) }, onClick = { fuel = null; fuelMenu = false })
                        FuelType.entries.forEach { item ->
                            DropdownMenuItem(text = { AppText(item.title(w), Type.bodyStrong()) }, onClick = { fuel = item; fuelMenu = false })
                        }
                    }
                }
            }
            CarTextField(w.vin, vin, capitals = true) { vin = it }
            ColorField(w.carColor, color) { color = it }
            if (error.isNotEmpty()) Note(error, bad = true)
            PrimaryButton(app.text(CopyKey.save), loading = busy) {
                val value = PlateInput.normalize(plate)
                if (car.companyCar == null && !PlateInput.valid(value)) { error = app.text(CopyKey.invalidPlate); return@PrimaryButton }
                busy = true
                scope.launch {
                    try {
                        app.editCar(car.id, if (car.companyCar == null) value else car.plate, fuel, vin, color)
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

/** A common car colour. `id` is the English name and is what the server stores; the app shows its own language. */
data class CarColor(val id: String, val ka: String, val ru: String, val rgb: Long) {
    fun name(lang: String): String = Copy.pick(lang, ka, id, ru)
    val swatch: Color get() = Color(0xFF000000 or rgb)
}

object CarColors {
    /** The owner's list (2026-11-03), in this order. */
    val all = listOf(
        CarColor("White", "თეთრი", "Белый", 0xFFFFFF),
        CarColor("Black", "შავი", "Чёрный", 0x111111),
        CarColor("Gray", "ნაცრისფერი", "Серый", 0x808080),
        CarColor("Silver", "ვერცხლისფერი", "Серебристый", 0xC0C0C0),
        CarColor("Blue", "ლურჯი", "Синий", 0x1E5BC6),
        CarColor("Dark blue", "მუქი ლურჯი", "Тёмно-синий", 0x0F2A5C),
        CarColor("Light blue", "ცისფერი", "Голубой", 0x7EC8F0),
        CarColor("Green", "მწვანე", "Зелёный", 0x2E9E4F),
        CarColor("Dark green", "მუქი მწვანე", "Тёмно-зелёный", 0x1B4D2E),
        CarColor("Yellow", "ყვითელი", "Жёлтый", 0xF5C518),
        CarColor("Red", "წითელი", "Красный", 0xD62828),
        CarColor("Burgundy", "შინდისფერი", "Бордовый", 0x7A1F2B),
        CarColor("Orange", "ნარინჯისფერი", "Оранжевый", 0xF2811D),
        CarColor("Brown", "ყავისფერი", "Коричневый", 0x6B4226),
        CarColor("Cream", "კრემისფერი", "Кремовый", 0xF3E5C0),
        CarColor("Beige", "ჩალისფერი", "Бежевый", 0xD8C59A),
        CarColor("Gold", "ოქროსფერი", "Золотистый", 0xC9A227),
        CarColor("Bronze", "ბრინჯაოსფერი", "Бронзовый", 0x8C6A3F),
        CarColor("Purple", "იასამნისფერი", "Сиреневый", 0x9B6FC6),
        CarColor("Pink", "ვარდისფერი", "Розовый", 0xF29BB8),
        CarColor("Turquoise", "ფირუზისფერი", "Бирюзовый", 0x2BB5B0),
    )

    private fun fold(raw: String) = raw.trim().lowercase().replace("ё", "е")

    /** The listed colour a stored or typed value names, in any language ("Grey" counts as Gray). */
    fun named(raw: String): CarColor? {
        val key = fold(raw)
        if (key.isEmpty()) return null
        if (key == "grey") return all.first { it.id == "Gray" }
        return all.firstOrNull { c -> listOf(c.id, c.ka, c.ru).map(::fold).contains(key) }
    }

    fun display(stored: String, lang: String): String = named(stored)?.name(lang) ?: stored

    /** Suggestions once three letters are typed: a word of the name (app language or English) starts with them. */
    fun suggestions(typed: String, lang: String): List<CarColor> {
        val query = fold(typed)
        if (query.length < 3 || named(typed) != null) return emptyList()
        return all.filter { c ->
            listOf(c.name(lang), c.id).any { n -> fold(n).startsWith(query) || fold(n).split(" ").any { it.startsWith(query) } }
        }
    }
}

@Composable
private fun Swatch(color: CarColor) {
    Box(Modifier.size(22.dp).background(color.swatch, CircleShape).border(1.dp, AppColors.GhostStroke, CircleShape))
}

/**
 * The car colour: type it (three letters bring suggestions) or pick it from the list; "Other" lets the driver type
 * any colour. A listed colour is stored by its English name.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ColorField(title: String, value: String, onChange: (String) -> Unit) {
    val lang = LocalLang.current
    val w = words()
    val focus = LocalFocusManager.current
    var text by remember { mutableStateOf(CarColors.display(value, lang)) }
    var listing by remember { mutableStateOf(false) }
    var focused by remember { mutableStateOf(false) }
    LaunchedEffect(value) {
        // Filled from outside (the saved car): show it unless the field already says the same.
        val current = CarColors.named(text)?.id ?: text.trim()
        if (current != value) text = CarColors.display(value, lang)
    }
    fun type(next: String) {
        text = next
        onChange(CarColors.named(next)?.id ?: next.trim())
    }
    Labeled(title) {
        AppField(
            text,
            ::type,
            modifier = Modifier.onFocusChanged { focused = it.hasFocus },
            placeholder = w.colorPrompt,
            keyboard = KeyboardOptions(autoCorrectEnabled = false, imeAction = ImeAction.Done),
            leading = CarColors.named(text)?.let { c -> { Swatch(c) } },
            trailing = {
                IconButton(onClick = { focus.clearFocus(); listing = true }, modifier = Modifier.semantics { contentDescription = w.colorList }) {
                    Icon(Icons.AutoMirrored.Outlined.List, contentDescription = null, tint = AppColors.Navy)
                }
            },
        )
        val found = CarColors.suggestions(text, lang)
        if (focused && found.isNotEmpty()) {
            Column(Modifier.fillMaxWidth().background(AppColors.Surface, RoundedCornerShape(12.dp)).border(1.dp, AppColors.GhostStroke, RoundedCornerShape(12.dp))) {
                found.forEachIndexed { i, c ->
                    Row(
                        Modifier.fillMaxWidth().clickable { type(c.name(lang)); focus.clearFocus() }.heightIn(min = 44.dp).padding(horizontal = Space.s14),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(Space.s10),
                    ) {
                        Swatch(c)
                        AppText(c.name(lang), Type.bodyStrong())
                    }
                    if (i < found.lastIndex) HorizontalDivider(color = AppColors.Hairline)
                }
            }
        }
    }
    if (listing) {
        val selected = CarColors.named(text)
        ModalBottomSheet(onDismissRequest = { listing = false }, containerColor = AppColors.Surface) {
            AppText(w.carColor, Type.hero(), modifier = Modifier.padding(horizontal = Space.screen, vertical = Space.s8))
            LazyColumn(Modifier.fillMaxWidth().navigationBarsPadding()) {
                items(CarColors.all, key = { it.id }) { c ->
                    Row(
                        Modifier.fillMaxWidth().clickable { type(c.name(lang)); listing = false }.heightIn(min = 52.dp).padding(horizontal = Space.screen),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(Space.s10),
                    ) {
                        Swatch(c)
                        AppText(c.name(lang), Type.bodyStrong(), modifier = Modifier.weight(1f))
                        if (c == selected) Icon(Icons.Outlined.Check, contentDescription = null, tint = AppColors.Navy)
                    }
                }
                item {
                    Column(
                        Modifier.fillMaxWidth().clickable { type(""); listing = false }.padding(horizontal = Space.screen, vertical = Space.s12),
                        verticalArrangement = Arrangement.spacedBy(2.dp),
                    ) {
                        AppText(w.otherColor, Type.bodyStrong())
                        AppText(w.otherColorHint, appFont(TextRole.Footnote), color = AppColors.Muted)
                    }
                }
            }
        }
    }
}
