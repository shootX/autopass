package ge.autopass.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.DirectionsCar
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import ge.autopass.app.AppModel
import ge.autopass.app.CodeState
import ge.autopass.app.buyPackage
import ge.autopass.app.data.BodyLabel
import ge.autopass.app.data.BodyStatus
import ge.autopass.app.data.CatalogOffer
import ge.autopass.app.data.PackageDiscount
import ge.autopass.app.data.WashPass
import ge.autopass.app.data.displayPlate
import ge.autopass.app.data.lariLabel
import ge.autopass.app.data.spokenDate
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.i18n.discountPrice
import ge.autopass.app.i18n.discountTag
import ge.autopass.app.loadCars
import ge.autopass.app.loadOffers
import ge.autopass.app.loadPasses
import ge.autopass.app.removePass
import ge.autopass.app.selectedCar
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.card
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Buy a package for a car (wash or discount packages), and the user's own packages with their codes. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun PackagesScreen(app: AppModel) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var error by remember { mutableStateOf("") }
    var passesError by remember { mutableStateOf("") }
    var notice by remember { mutableStateOf("") }
    var carID by remember { mutableStateOf<Int?>(null) }
    var offerID by remember { mutableStateOf<Int?>(null) }
    var priceID by remember { mutableStateOf<Int?>(null) }
    var busy by remember { mutableStateOf(false) }
    var checkout by remember { mutableStateOf<String?>(null) }
    var removing by remember { mutableStateOf<Int?>(null) }
    var qrPassID by remember { mutableStateOf<Int?>(null) }
    var prepared by remember { mutableStateOf(false) }

    val offer = app.offers.firstOrNull { it.id == offerID }
    // No package is sold for a car whose body type waits: its card asks for the type instead.
    val waitingCar = app.cars.firstOrNull { it.id == carID && it.bodyStatus != BodyStatus.Confirmed }
    val price = offer?.prices?.firstOrNull { it.id == priceID }
    val washOffers = app.offers.filter { it.discount == null }
    val discountOffers = app.offers.filter { it.discount != null }
    // A company car gets its package from the company: only private cars are offered packages here.
    val buyableCars = app.cars.filter { it.companyCar == null }

    LaunchedEffect(Unit) {
        // Offers from the last visit may belong to another car.
        app.offers = emptyList()
        offerID = null
        passesError = app.loadPasses() ?: ""
        error = passesError
        if (app.cars.isEmpty()) app.loadCars()
        val buyable = app.cars.filter { it.companyCar == null }
        carID = buyable.firstOrNull { it.id == app.selectedCar?.id }?.id ?: buyable.firstOrNull()?.id
        prepared = true
    }
    // A car pick (or its type just confirmed on the card): that car's offers, never the last car's.
    LaunchedEffect(carID, waitingCar == null, prepared) {
        val id = carID ?: return@LaunchedEffect
        if (!prepared) return@LaunchedEffect
        app.offers = emptyList()
        offerID = null
        val failure = app.loadOffers(id) ?: ""
        if (carID != id) return@LaunchedEffect
        // A car whose body type waits has no offers; its card says why.
        if (app.cars.firstOrNull { it.id == id }?.bodyStatus == BodyStatus.Confirmed) error = failure.ifEmpty { passesError }
        offerID = app.offers.firstOrNull()?.id
    }
    LaunchedEffect(offerID) { priceID = app.offers.firstOrNull { it.id == offerID }?.prices?.firstOrNull()?.id }

    fun buy() {
        val car = carID
        val chosen = offer?.prices?.firstOrNull { it.id == priceID }
        if (car == null || offer == null || chosen == null) { error = app.text(CopyKey.choose); return }
        busy = true
        scope.launch {
            try { checkout = app.buyPackage(car, offer.id, chosen.month, renewal = false) } catch (e: Exception) { error = app.describe(e) }
            busy = false
        }
    }

    PushedScreen(
        title = app.text(CopyKey.packages),
        bottom = if (buyableCars.isNotEmpty() && carID != null && app.offers.isNotEmpty()) {
            { PrimaryButton(price?.let { w.pay(lariLabel(it.price)) } ?: app.text(CopyKey.buy), loading = busy) { buy() } }
        } else null,
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(Space.s4)) {
            AppText(app.text(CopyKey.pickPackage), Type.largeTitle())
            AppText(w.countAndPeriod, Type.secondary(), color = AppColors.Ink2)
        }
        if (error.isNotEmpty()) Note(error, bad = true)
        if (notice.isNotEmpty()) Note(notice)
        if (app.passes.isNotEmpty()) {
            SectionHeader(w.myPackages, Modifier.padding(top = Space.s16))
            app.passes.forEach { pass -> PassCard(pass, onQR = { qrPassID = pass.id }, onRemove = { removing = pass.id }) }
        }
        if (app.cars.isEmpty()) {
            Box(Modifier.padding(top = Space.s16)) { EmptyState(Icons.Outlined.DirectionsCar, app.text(CopyKey.noCars)) }
        } else if (buyableCars.isEmpty()) {
            Note(w.companyOnlyCars, tone = NoteTone.Info)
        } else {
            SectionHeader(app.text(CopyKey.car), Modifier.padding(top = Space.s16))
            FlowRow(horizontalArrangement = Arrangement.spacedBy(Space.s8), verticalArrangement = Arrangement.spacedBy(Space.s8)) {
                buyableCars.forEach { car -> Chip(displayPlate(car.plate), selected = car.id == carID) { carID = car.id } }
            }
            waitingCar?.let { key(it.id) { CarBodyCard(app, it) } }
            if (washOffers.isNotEmpty()) {
                SectionHeader(w.washTitle, Modifier.padding(top = Space.s16))
                washOffers.forEach { item -> WashOfferCard(item, selected = item.id == offerID) { offerID = item.id } }
            }
            if (discountOffers.isNotEmpty()) {
                SectionHeader(w.discountPackages, Modifier.padding(top = Space.s16))
                discountOffers.forEach { item ->
                    item.discount?.let { DiscountOfferCard(item, it, selected = item.id == offerID) { offerID = item.id } }
                }
            }
            // A discount package has one price, for its 30 days: no period to pick.
            if (offer != null && offer.discount == null && offer.prices.isNotEmpty()) {
                SectionHeader(w.period, Modifier.padding(top = Space.s16))
                FlowRow(horizontalArrangement = Arrangement.spacedBy(Space.s8), verticalArrangement = Arrangement.spacedBy(Space.s8)) {
                    offer.prices.forEach { item ->
                        Chip("${w.months(item.month)} · ${lariLabel(item.price)}", selected = item.id == priceID) { priceID = item.id }
                    }
                }
            }
        }
    }

    qrPassID?.let { id -> PassCodeSheet(app, id, onError = { error = it }) { qrPassID = null } }

    removing?.let { id ->
        ConfirmDialog(
            title = app.text(CopyKey.removePassConfirm),
            confirm = app.text(CopyKey.remove),
            cancel = app.text(CopyKey.cancel),
            destructive = true,
            onConfirm = {
                removing = null
                scope.launch { try { app.removePass(id) } catch (e: Exception) { error = app.describe(e) } }
            },
            onDismiss = { removing = null },
        )
    }

    checkout?.let { url ->
        CheckoutDialog(url) { paid ->
            checkout = null
            scope.launch {
                passesError = app.loadPasses() ?: ""
                error = passesError
                if (error.isEmpty()) {
                    if (paid == false) error = app.text(CopyKey.paymentFailed) else notice = app.text(CopyKey.paymentClosed)
                }
            }
        }
    }
}

/** A simple yes/no dialog, the Android form of the iOS confirmation dialog. */
@Composable
fun ConfirmDialog(
    title: String,
    confirm: String,
    cancel: String,
    message: String? = null,
    destructive: Boolean = false,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit,
) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { AppText(title, Type.hero()) },
        text = message?.let { { AppText(it, Type.secondary(), color = AppColors.Ink2) } },
        confirmButton = {
            TextButton(onClick = onConfirm) { AppText(confirm, Type.bodyStrong(), color = if (destructive) AppColors.Danger else AppColors.Navy) }
        },
        dismissButton = { TextButton(onClick = onDismiss) { AppText(cancel, Type.bodyStrong(), color = AppColors.Navy) } },
        containerColor = AppColors.Surface,
    )
}

@Composable
private fun PassCard(pass: WashPass, onQR: () -> Unit, onRemove: () -> Unit) {
    val w = words()
    val lang = ge.autopass.app.ui.theme.LocalLang.current
    val ended = pass.isOver
    Column(
        Modifier.fillMaxWidth().card(Radius.option).padding(Space.s16),
        verticalArrangement = Arrangement.spacedBy(Space.s12),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
            SegmentedRing(
                left = if (ended) 0 else if (pass.unlimited) 1 else pass.left,
                total = if (pass.unlimited) 1 else maxOf(pass.total, 1),
                size = 44.dp, lineWidth = 5.dp, gap = 3.dp,
                remainingColor = AppColors.Navy, usedColor = AppColors.RingTrack, showsLabel = false,
            )
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                AppText(if (pass.unlimited) w.unlimited else w.washesLeftOf(if (ended) 0 else pass.left, pass.total), Type.bodyStrong())
                AppText("${spokenDate(pass.start, lang)} – ${spokenDate(pass.end, lang)}", Type.secondary(), color = AppColors.Muted)
            }
            if (pass.plate.isNotEmpty()) PlateView(displayPlate(pass.plate))
        }
        pass.discount?.let { Tag(w.discountTag(it), TagKind.Accent) }
        if (ended) Tag(w.key(CopyKey.expired), TagKind.Bad) else if (!pass.hasWashes) Tag(w.usedUpTag, TagKind.Bad)
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (!ended && pass.hasWashes) LinkButton(w.showQR, onClick = onQR)
            Box(Modifier.weight(1f))
            LinkButton(w.key(CopyKey.remove), destructive = true, onClick = onRemove)
        }
    }
}

/** Selection card: the navy ring of a package's washes, the body type and its lowest price. */
@Composable
private fun WashOfferCard(item: CatalogOffer, selected: Boolean, onTap: () -> Unit) {
    val w = words()
    val lang = ge.autopass.app.ui.theme.LocalLang.current
    val from = item.prices.minOfOrNull { it.price }
    OptionCard(selected, onTap) {
        SegmentedRing(
            left = item.washes, total = maxOf(item.washes, 1),
            size = 44.dp, lineWidth = 5.dp, gap = 3.dp, remainingColor = AppColors.Navy, showsLabel = false,
            usedColor = AppColors.RingTrack,
        )
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            AppText(w.washes(item.washes), Type.hero())
            if (item.carType.isNotEmpty()) AppText(BodyLabel.title(item.carType, lang), Type.secondary(), color = AppColors.Muted)
        }
        from?.let { AppText(lariLabel(it), Type.hero()) }
    }
}

@Composable
fun DiscountOfferCard(offer: CatalogOffer, discount: PackageDiscount, selected: Boolean, onTap: () -> Unit) {
    val w = words()
    OptionCard(selected, onTap) {
        Box(Modifier.size(44.dp).background(AppColors.Navy, CircleShape), contentAlignment = Alignment.Center) {
            AppText("−${discount.percent}%", Type.badge(), color = AppColors.Surface)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            AppText(w.discountTitle(discount.percent), Type.bodyStrong())
            AppText(
                if (discount.unlimited) "${w.unlimited} · ${w.discountDays(discount.days)}" else w.discountLimit(offer.washes, discount.days),
                Type.secondary(), color = AppColors.Ink2,
            )
            AppText(w.discountPrice(discount), Type.secondary(), color = AppColors.Muted)
        }
        offer.prices.firstOrNull()?.let { AppText(lariLabel(it.price), Type.hero()) }
    }
}

@Composable
private fun OptionCard(selected: Boolean, onTap: () -> Unit, content: @Composable androidx.compose.foundation.layout.RowScope.() -> Unit) {
    val shape = RoundedCornerShape(Radius.option)
    Row(
        Modifier
            .fillMaxWidth()
            .card(Radius.option)
            .then(if (selected) Modifier.border(2.dp, AppColors.Navy, shape) else Modifier)
            .clip(shape)
            .clickable(role = Role.RadioButton, onClick = onTap)
            .semantics { this.selected = selected }
            .padding(Space.s16),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Space.s14),
        content = content,
    )
}

/** A package's code in a bottom sheet: countdown, renew on expiry, taken off at once after a wash. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PassCodeSheet(app: AppModel, passID: Int, onError: (String) -> Unit, onClose: () -> Unit) {
    val w = app.words
    val scope = rememberCoroutineScope()
    val code = remember { LiveCode(app) }
    var opened by remember { mutableStateOf(false) }
    val source = QrSource.Pass(passID)

    LaunchedEffect(passID) {
        // A failure before the sheet is up shows on the page instead.
        if (code.load(source)) opened = true else { onError(code.error); onClose() }
    }
    LaunchedEffect(code.expiresAt) {
        if (code.expiresAt == Long.MAX_VALUE) return@LaunchedEffect
        val wait = code.expiresAt - System.currentTimeMillis()
        if (wait <= 0 || wait > 400_000) return@LaunchedEffect
        delay(wait)
        code.load(source)
    }
    LaunchedEffect(code.svg) {
        if (!code.shown) return@LaunchedEffect
        if (code.watch(source) == CodeState.Spent) {
            scope.launch {
                app.loadPasses()
                val pass = app.passes.firstOrNull { it.id == passID }
                // Used up or ended with this wash: nothing more to show.
                if (pass != null && !pass.isOver && pass.hasWashes) code.load(source) else onClose()
            }
        }
    }
    if (!opened) return

    SecureBrightScreen()
    ModalBottomSheet(onDismissRequest = onClose, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = AppColors.Surface) {
        Column(
            Modifier.fillMaxWidth().padding(horizontal = 24.dp).padding(bottom = 24.dp).navigationBarsPadding(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            AppText(app.text(CopyKey.showQR), Type.hero())
            SvgCode(if (code.shown) code.svg else null, blocked = code.error.isNotEmpty(), modifier = Modifier.size(220.dp))
            secondsLeft(code)?.let { AppText(clockText(it), Type.badge().copy(fontFeatureSettings = "tnum"), color = AppColors.Muted) }
            if (code.error.isNotEmpty()) {
                Note(code.error, bad = true)
                LinkButton(w.retry) { scope.launch { code.load(source) } }
            }
            LinkButton(app.text(CopyKey.cancel), onClick = onClose)
        }
    }
}
