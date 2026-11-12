package ge.autopass.app.ui

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.QrCode2
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import ge.autopass.app.AppModel
import ge.autopass.app.CodeState
import ge.autopass.app.QRCodeImage
import ge.autopass.app.bestPass
import ge.autopass.app.companyCar
import ge.autopass.app.companyQRLive
import ge.autopass.app.companyQRSVG
import ge.autopass.app.data.CompanyCar
import ge.autopass.app.data.PackagePlan
import ge.autopass.app.data.displayPlate
import ge.autopass.app.loadCars
import ge.autopass.app.loadPasses
import ge.autopass.app.qrLive
import ge.autopass.app.qrSVG
import ge.autopass.app.selectedCar
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.Type
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/** What a code is fetched for: a package, or a company car by its app car id. */
sealed interface QrSource {
    data class Pass(val id: Int) : QrSource
    data class Company(val carID: Int) : QrSource
}

/**
 * The code on screen and its life: load, renew on expiry, and a 5-second check that takes a spent code off at once
 * (a wash) or stops when another phone opened the code. Shared by the QR tab and the packages sheet.
 */
class LiveCode(private val app: AppModel) {
    var svg by mutableStateOf("")
        private set
    var expiresAt by mutableLongStateOf(Long.MAX_VALUE)
        private set
    var error by mutableStateOf("")
    private var codeID: String? = null
    private var ticket = 0

    val shown: Boolean get() = svg.contains("<svg")

    fun clear() {
        ticket++
        svg = ""
        codeID = null
        error = ""
        expiresAt = Long.MAX_VALUE
    }

    /** True when a code is now on screen. A failure clears the old code, so a spent one is never left showing. */
    suspend fun load(source: QrSource): Boolean {
        val mark = ++ticket
        return try {
            val code: QRCodeImage = when (source) {
                is QrSource.Pass -> app.qrSVG(source.id)
                is QrSource.Company -> app.companyQRSVG(source.carID)
            }
            if (ticket != mark) return false
            svg = code.svg
            codeID = code.id
            error = ""
            expiresAt = code.expiresAt
            true
        } catch (e: Exception) {
            if (ticket != mark) return false
            svg = ""
            codeID = null
            error = app.describe(e)
            // The server gives no code for a package past its end or used up: show its real state.
            if (source is QrSource.Pass) app.loadPasses()
            expiresAt = Long.MAX_VALUE
            false
        }
    }

    /**
     * Runs while a code is shown. Returns when the code stops being live: Spent (a wash; the caller loads the new
     * count and the next code) or Replaced (another phone took it; the driver taps Try again). Null when it ends
     * for any other reason.
     */
    suspend fun watch(source: QrSource): CodeState? {
        val shownSvg = svg
        while (true) {
            delay(5_000)
            if (svg != shownSvg || !shown || System.currentTimeMillis() >= expiresAt) return null
            val state = when (source) {
                is QrSource.Pass -> app.qrLive(source.id, codeID)
                is QrSource.Company -> app.companyQRLive(source.carID, codeID)
            } ?: return null
            if (svg != shownSvg) return null
            if (state == CodeState.Live) continue
            svg = ""
            codeID = null
            if (state == CodeState.Replaced) {
                expiresAt = Long.MAX_VALUE
                error = app.words.qrOpenedElsewhere
            }
            return state
        }
    }
}

/** Seconds left on the code, ticking each second while it is shown. */
@Composable
fun secondsLeft(code: LiveCode): Int? {
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(code.expiresAt, code.shown) {
        while (isActive && code.shown) {
            now = System.currentTimeMillis()
            delay(1_000)
        }
    }
    if (!code.shown || code.expiresAt == Long.MAX_VALUE) return null
    return maxOf(0, ((code.expiresAt - now) / 1000).toInt())
}

fun clockText(seconds: Int): String = "%d:%02d".format(seconds / 60, seconds % 60)

/** The QR tab: the car (chips when more than one), its code with the countdown, and its package or company card. */
@Composable
fun QRTabScreen(app: AppModel) {
    val w = app.words
    val scope = rememberCoroutineScope()
    val code = remember { LiveCode(app) }
    var plate by remember { mutableStateOf<String?>(null) }
    var pageError by remember { mutableStateOf("") }
    var renewals by remember { mutableIntStateOf(0) }

    SecureBrightScreen()

    // Plates that have a package or are company cars, in the order of the user's cars, each once.
    val plates = (app.cars.map { it.plate } + app.passes.map { it.plate })
        .filter { it.isNotEmpty() && (app.bestPass(it) != null || app.companyCar(it) != null) }
        .distinct()
    val company: CompanyCar? = plate?.let { app.companyCar(it) }
    val pass = if (company == null) plate?.let { app.bestPass(it) } else null
    val plan = pass?.let { PackagePlan.of(it) }
    val shownPlate = if (company == null) pass?.plate ?: "" else plate ?: ""
    val shownCar = app.cars.firstOrNull { it.plate == shownPlate }
    val carName = shownCar?.takeIf { shownPlate.isNotEmpty() }?.let { listOf(it.brand, it.model).filter { s -> s.isNotEmpty() }.joinToString(" ") } ?: ""
    val usable: QrSource? = when {
        company != null -> if (!company.blocksQR && shownCar != null) QrSource.Company(shownCar.id) else null
        pass != null && plan?.blocksQR == false -> QrSource.Pass(pass.id)
        else -> null
    }

    LaunchedEffect(Unit) {
        pageError = app.loadPasses() ?: ""
        // Cars every time: a company car's washes change with each wash.
        app.loadCars()
        val preferred = app.selectedCar?.plate
        val list = (app.cars.map { it.plate } + app.passes.map { it.plate })
            .filter { it.isNotEmpty() && (app.bestPass(it) != null || app.companyCar(it) != null) }
            .distinct()
        plate = if (preferred != null && preferred in list) preferred else list.firstOrNull()
    }
    // A new source (car pick, or used up after a wash): drop the old code and load the right one.
    LaunchedEffect(usable, renewals) {
        code.clear()
        usable?.let { code.load(it) }
    }
    LaunchedEffect(code.expiresAt, usable) {
        val source = usable ?: return@LaunchedEffect
        if (code.expiresAt == Long.MAX_VALUE) return@LaunchedEffect
        delay(maxOf(1_000, code.expiresAt - System.currentTimeMillis()))
        code.load(source)
    }
    LaunchedEffect(code.svg) {
        val source = usable ?: return@LaunchedEffect
        if (!code.shown) return@LaunchedEffect
        if (code.watch(source) == CodeState.Spent) {
            scope.launch {
                when (source) {
                    is QrSource.Pass -> app.loadPasses()
                    is QrSource.Company -> app.loadCars()
                }
                // Still usable: the next code; used up: the screen shows that (usable changes).
                renewals++
            }
        }
    }

    val seconds = secondsLeft(code)
    val message = code.error.ifEmpty { pageError }
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = Space.screen).padding(top = Space.s28, bottom = Space.s8),
        verticalArrangement = Arrangement.spacedBy(Space.s16),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        if (plan == null && company == null) {
            Box(Modifier.padding(top = 80.dp)) {
                EmptyState(
                    Icons.Outlined.QrCode2,
                    w.pick("პაკეტი ჯერ არ არის", "No package yet", "Пакета пока нет"),
                    w.pick("შეარჩიე პაკეტი, რომ QR კოდი გამოჩნდეს.", "Pick a package to get a QR code.", "Выберите пакет, чтобы получить QR-код."),
                )
            }
            if (pageError.isNotEmpty()) Note(pageError, bad = true)
            return@Column
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(Space.s8)) {
            AppText(w.pick("თქვენი მანქანა", "Your car", "Ваша машина"), Type.secondary(), color = AppColors.Muted)
            AppText(carName.ifEmpty { displayPlate(shownPlate) }, Type.largeTitle(), align = TextAlign.Center)
            if (shownPlate.isNotEmpty()) PlateView(displayPlate(shownPlate))
        }
        if (plates.size > 1) {
            Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                plates.forEach { item -> Chip(displayPlate(item), selected = item == shownPlate) { plate = item } }
            }
        }
        SvgCode(
            if (code.shown) code.svg else null,
            blocked = plan?.blocksQR == true || company?.blocksQR == true || code.error.isNotEmpty(),
            modifier = Modifier.size(240.dp).semantics { contentDescription = w.qrTitle },
        )
        if (message.isNotEmpty()) {
            Note(message, bad = true)
            if (usable != null) LinkButton(w.retry) { scope.launch { code.load(usable) } }
        }
        if (company == null && plan != null && plan.blocksQR) {
            Note(
                if (plan.isExpired) w.pick("პაკეტს ვადა გაუვიდა. QR კოდი არ მუშაობს.", "The package has ended. The QR code doesn't work.", "Срок пакета истёк. QR-код не работает.")
                else w.pick("რეცხვები ამოიწურა. QR კოდი არ მუშაობს.", "No washes left. The QR code doesn't work.", "Мойки закончились. QR-код не работает."),
                bad = true,
            )
        }
        if (seconds != null) Countdown(seconds, app.lang)
        if (company != null) CompanyCard(company) else if (plan != null) CompactPlanCard(plan)
    }
}

@Composable
private fun Countdown(seconds: Int, lang: String) {
    val w = words()
    Row(horizontalArrangement = Arrangement.spacedBy(Space.s4), verticalAlignment = Alignment.CenterVertically) {
        AppText(w.pick("განახლდება", "Refreshes in", "Обновится через"), Type.secondary(), color = AppColors.Muted)
        Row {
            AppText(clockText(seconds), Type.bodyStrong().copy(fontFeatureSettings = "tnum"), color = AppColors.Navy)
            // The Georgian suffix sits on the time with no gap: "5:52-ში".
            if (lang != "en" && lang != "ru") AppText("-ში", Type.secondary(), color = AppColors.Muted)
        }
    }
}
