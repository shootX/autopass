package ge.autopass.app.ui

import ge.autopass.app.Features
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.DirectionsCar
import androidx.compose.material.icons.outlined.LocationOn
import androidx.compose.material.icons.outlined.QrCode
import androidx.compose.material.icons.outlined.WaterDrop
import androidx.compose.material.icons.outlined.WifiOff
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import coil.compose.SubcomposeAsyncImage
import ge.autopass.app.AppModel
import ge.autopass.app.bestPass
import ge.autopass.app.companyCar
import ge.autopass.app.data.PackagePlan
import ge.autopass.app.data.Server
import ge.autopass.app.data.displayPlate
import ge.autopass.app.data.isOpen
import ge.autopass.app.data.spokenDate
import ge.autopass.app.i18n.Copy
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.loadHome
import ge.autopass.app.selectedCar
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import ge.autopass.app.ui.theme.card
import kotlinx.coroutines.launch
import java.time.LocalTime
import java.text.NumberFormat

fun formatNumber(n: Int): String = NumberFormat.getIntegerInstance().format(n)

/** Home tab: the selected car, its package or company washes, the QR button, tiles and a branch. */
@OptIn(ExperimentalMaterial3Api::class, androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
fun HomeScreen(app: AppModel) {
    val nav = LocalNav.current
    val w = app.words
    val lang = app.lang
    val scope = rememberCoroutineScope()
    var error by rememberSaveable { mutableStateOf("") }
    var loaded by rememberSaveable { mutableStateOf(false) }
    // Not saveable: a recreation cancels the refresh, and a restored true would spin forever.
    var refreshing by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        error = app.loadHome() ?: ""
        loaded = true
    }

    val car = app.selectedCar
    val plan = car?.plate?.takeIf { it.isNotEmpty() }?.let { app.bestPass(it) }?.let { PackagePlan.of(it) }
    val company = car?.let { app.companyCar(it.plate) }
    val carName = car?.let { listOf(it.brand, it.model).filter { s -> s.isNotEmpty() }.joinToString(" ").ifEmpty { displayPlate(it.plate) } } ?: ""
    // A branch that is open now, else the first one. Not the nearest: the app does not ask for location.
    val branch = app.branches.firstOrNull { it.isOpen() == true } ?: app.branches.firstOrNull()
    val hello = Copy.greeting(lang, LocalTime.now().hour)
    val greeting = app.user?.name?.takeIf { it.isNotEmpty() }?.let { "$hello, $it" } ?: hello
    val onQR = { app.tab = 2 }
    val onBranches = { app.tab = 1 }

    Column(Modifier.fillMaxSize()) {
        if (error.isNotEmpty()) {
            Row(Modifier.fillMaxWidth().background(AppColors.DangerTint).padding(horizontal = Space.s16), verticalAlignment = Alignment.CenterVertically) {
                AppText(error, appFont(TextRole.Subheadline, androidx.compose.ui.text.font.FontWeight.SemiBold), color = AppColors.Danger, modifier = Modifier.weight(1f))
                LinkButton(w.retry) { scope.launch { error = app.loadHome() ?: "" } }
            }
        }
        PullToRefreshBox(
            isRefreshing = refreshing,
            onRefresh = {
                scope.launch {
                    refreshing = true
                    error = app.loadHome() ?: ""
                    refreshing = false
                }
            },
            modifier = Modifier.weight(1f),
        ) {
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = Space.screen).padding(top = Space.s12, bottom = Space.s16),
                verticalArrangement = Arrangement.spacedBy(Space.s16),
            ) {
                // Header: logo and the points pill
                Row(verticalAlignment = Alignment.CenterVertically) {
                    AutopassLogo(modifier = Modifier.width(128.dp))
                    Box(Modifier.weight(1f))
                    if (Features.SHOP) {
                        val points = app.user?.spendable ?: 0
                        Row(
                            Modifier
                                .heightIn(min = 44.dp)
                                .card(22.dp)
                                .clip(CircleShape)
                                .clickable(role = Role.Button) { nav.push(Route.Points) }
                                .padding(horizontal = Space.s14)
                                .semantics(mergeDescendants = true) { contentDescription = w.pointsSpoken(points) },
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(Space.s6),
                        ) {
                            Icon(Icons.Filled.Star, contentDescription = null, tint = AppColors.Champagne, modifier = Modifier.size(16.dp))
                            AppText(formatNumber(points), Type.bodyStrong())
                        }
                    }
                }

                if (!loaded && car == null && app.cars.isEmpty()) {
                    Box(Modifier.fillMaxWidth().heightIn(min = 220.dp), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(color = AppColors.Navy)
                    }
                } else if (car == null) {
                    Box(Modifier.padding(top = Space.s28)) {
                        if (error.isNotEmpty()) {
                            // Offline with nothing cached: say so, don't claim the driver has no cars.
                            EmptyState(
                                Icons.Outlined.WifiOff,
                                w.pick("ვერ ჩაიტვირთა", "Couldn't load", "Не удалось загрузить"),
                                w.pick("შეამოწმე ინტერნეტი და ჩამოწიე გასაახლებლად.", "Check your connection and pull down to refresh.", "Проверьте соединение и потяните вниз, чтобы обновить."),
                            )
                        } else {
                            EmptyState(
                                Icons.Outlined.DirectionsCar,
                                w.key(CopyKey.noCars),
                                w.pick("დაამატე ნომრით, რომ შეარჩიო პაკეტი და მიიღო QR კოდი.", "Add it by plate to pick a package and get a QR code.", "Добавьте по номеру, чтобы выбрать пакет и получить QR-код."),
                                w.key(CopyKey.addCar),
                            ) { nav.push(Route.CarAdd) }
                        }
                    }
                } else {
                    // Car block
                    Column(verticalArrangement = Arrangement.spacedBy(Space.s8)) {
                        AppText(greeting, Type.secondary(), color = AppColors.Muted)
                        FlowRow(horizontalArrangement = Arrangement.spacedBy(Space.s8), verticalArrangement = Arrangement.spacedBy(Space.s6)) {
                            AppText(carName, Type.largeTitle(), maxLines = 2, modifier = Modifier.align(Alignment.CenterVertically))
                            if (car.plate.isNotEmpty()) Box(Modifier.align(Alignment.CenterVertically)) { PlateView(displayPlate(car.plate)) }
                        }
                        CarPicture(car.image)
                    }
                    if (app.cars.size > 1) {
                        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                            app.cars.forEach { item ->
                                Chip(item.model.ifEmpty { displayPlate(item.plate) }, selected = item.id == car.id) { app.selectedCarID = item.id }
                            }
                        }
                    }
                    if (company != null) {
                        CompanyCard(company)
                        if (!company.blocksQR) PrimaryButton(w.showQR, icon = Icons.Outlined.QrCode, onClick = onQR)
                    } else if (plan != null) {
                        val opensDetail = plan.unlimited && !plan.isExpired
                        WashesCard(plan, onDetails = if (opensDetail) ({ nav.push(Route.PackageDetail(plan)) }) else null)
                        PlanNoticeFor(plan, lang)
                        if (plan.blocksQR) {
                            val title = if (plan.isExpired) {
                                if (plan.discountPercent == null) w.key(CopyKey.pickPackage) else w.pick("განაახლე ულიმიტო", "Renew unlimited", "Продлить безлимит")
                            } else w.pick("ახალი პაკეტი", "New package", "Новый пакет")
                            PrimaryButton(title) { nav.push(Route.Packages) }
                        } else {
                            PrimaryButton(w.showQR, icon = Icons.Outlined.QrCode, onClick = onQR)
                        }
                    } else if (car.companyCar == null) {
                        // A company car is never sold a package: its company gives it one.
                        PrimaryButton(w.key(CopyKey.pickPackage)) { nav.push(Route.Packages) }
                    }
                    // Tiles
                    Row(horizontalArrangement = Arrangement.spacedBy(Space.s10)) {
                        Tile(Icons.Outlined.LocationOn, w.pick("ფილიალები", "Branches", "Филиалы"), Modifier.weight(1f), onBranches)
                        Tile(Icons.Outlined.WaterDrop, w.pick("პაკეტები", "Packages", "Пакеты"), Modifier.weight(1f)) {
                            val owned = car.companyCar
                            when {
                                plan != null && !plan.blocksQR -> nav.push(Route.PackageDetail(plan))
                                owned != null -> nav.push(Route.CompanyPackage(owned))
                                else -> nav.push(Route.Packages)
                            }
                        }
                    }
                    if (branch != null && branch.name.isNotEmpty()) {
                        Row(
                            Modifier.fillMaxWidth().card().clip(RoundedCornerShape(Radius.card)).clickable(role = Role.Button, onClick = onBranches).padding(Space.s16),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                                AppText(w.key(CopyKey.branch), Type.badge(), color = AppColors.Muted)
                                AppText(branch.name, Type.bodyStrong())
                                if (branch.address.isNotEmpty()) AppText(branch.address, Type.secondary(), color = AppColors.Muted)
                            }
                            ChevronMark()
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun PlanNoticeFor(plan: PackagePlan, lang: String) {
    val w = words()
    if (plan.isExpired) {
        PlanNotice(
            NoticeTone.Danger,
            w.pick("პაკეტს ვადა გაუვიდა", "Your package has ended", "Срок пакета истёк"),
            if (plan.discountPercent == null) w.pick("QR კოდი არ იმუშავებს, სანამ ახალ პაკეტს არ შეარჩევ.", "The QR code won't work until you pick a new package.", "QR-код не сработает, пока вы не выберете новый пакет.")
            else w.pick("QR კოდი არ იმუშავებს, სანამ პაკეტს არ განაახლებ.", "The QR code won't work until you renew the package.", "QR-код не сработает, пока вы не продлите пакет."),
        )
    } else if (plan.usedUp) {
        val end = spokenDate(plan.end, lang)
        PlanNotice(
            NoticeTone.Warning,
            w.pick("ყველა რეცხვა გამოიყენე", "You've used every wash", "Все мойки использованы"),
            w.pick(
                "${plan.total}-დან ${plan.total} რეცხვა გამოყენებულია. პაკეტი $end-მდე მოქმედებს, მაგრამ QR კოდი აღარ იმუშავებს. რეცხვისთვის შეარჩიე ახალი პაკეტი.",
                "All ${plan.total} washes are used. The package runs until $end, but the QR code won't work. Pick a new package to wash again.",
                "Использованы все ${plan.total} моек. Пакет действует до $end, но QR-код не сработает. Выберите новый пакет.",
            ),
        )
    }
}

@Composable
private fun Tile(icon: androidx.compose.ui.graphics.vector.ImageVector, title: String, modifier: Modifier, onClick: () -> Unit) {
    Column(
        modifier.heightIn(min = 88.dp).card(Radius.list).clip(RoundedCornerShape(Radius.list)).clickable(role = Role.Button, onClick = onClick).padding(Space.s12),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Space.s8, Alignment.CenterVertically),
    ) {
        Icon(icon, contentDescription = null, tint = AppColors.Navy, modifier = Modifier.size(24.dp))
        AppText(title, Type.badge(), align = TextAlign.Center)
    }
}

/** One photo that fills the whole card edge to edge, on a soft studio backdrop. */
@Composable
fun CarPicture(image: String?) {
    val shape = RoundedCornerShape(Radius.card)
    Box(
        Modifier
            .padding(top = Space.s8)
            .fillMaxWidth()
            .aspectRatio(2.08f)
            .card()
            .clip(shape)
            .background(Brush.verticalGradient(listOf(AppColors.NeutralFill, AppColors.Surface)))
            .border(1.dp, AppColors.Hairline, shape),
        contentAlignment = Alignment.Center,
    ) {
        SubcomposeAsyncImage(
            model = image ?: Server.sedan,
            contentDescription = null,
            contentScale = ContentScale.Crop,
            modifier = Modifier.fillMaxSize(),
            loading = { Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = AppColors.Navy, modifier = Modifier.size(28.dp)) } },
            error = { Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) { Icon(Icons.Outlined.DirectionsCar, contentDescription = null, tint = AppColors.RingTrack, modifier = Modifier.size(72.dp)) } },
        )
    }
}

