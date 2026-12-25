package ge.autopass.app.ui

import android.content.Intent
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.History
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import ge.autopass.app.AppModel
import ge.autopass.app.PointsPrice
import ge.autopass.app.PointsQuote
import ge.autopass.app.activatePromo
import ge.autopass.app.buyPoints
import ge.autopass.app.data.PointTx
import ge.autopass.app.data.ReferralPerson
import ge.autopass.app.data.ServiceDay
import ge.autopass.app.data.clockLabel
import ge.autopass.app.data.lariLabel
import ge.autopass.app.data.spokenDate
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.loadPointsPrice
import ge.autopass.app.loadReferrals
import ge.autopass.app.loadTransactions
import ge.autopass.app.quotePoints
import ge.autopass.app.referralLink
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import ge.autopass.app.ui.theme.card
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Points: balance, price, buy by card (Flitt), promo codes, the invite link, referrals and the history. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PointsScreen(app: AppModel) {
    val w = app.words
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var rows by remember { mutableStateOf<List<PointTx>>(emptyList()) }
    var people by remember { mutableStateOf<List<ReferralPerson>>(emptyList()) }
    var link by remember { mutableStateOf("") }
    var error by remember { mutableStateOf("") }
    var notice by remember { mutableStateOf("") }
    var amount by remember { mutableStateOf("") }
    var buying by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var checkout by remember { mutableStateOf<String?>(null) }
    var price by remember { mutableStateOf<PointsPrice?>(null) }
    var promo by remember { mutableStateOf("") }
    var appliedPromo by remember { mutableStateOf("") }
    var quote by remember { mutableStateOf<PointsQuote?>(null) }
    var promoError by remember { mutableStateOf("") }
    var activating by remember { mutableStateOf(false) }
    var activateCode by remember { mutableStateOf("") }
    var activateBusy by remember { mutableStateOf(false) }
    var activateError by remember { mutableStateOf("") }

    suspend fun reload() {
        app.reloadMe()
        link = try { app.referralLink() } catch (_: Exception) { link }
        price = try { app.loadPointsPrice() } catch (_: Exception) { price }
        try {
            rows = app.loadTransactions().sortedByDescending { it.created }
            people = app.loadReferrals()
            error = ""
        } catch (e: Exception) {
            error = app.describe(e)
        }
    }
    LaunchedEffect(Unit) { reload() }

    fun stamp(raw: String): String {
        // `created_at` comes in UTC; the day and the time are shown in Tbilisi time, like every other date.
        ServiceDay.moment(raw)?.let { m ->
            return "${ServiceDay.spoken(m.atZone(ServiceDay.zone).toLocalDate(), app.lang)} · ${ServiceDay.clock(m)}"
        }
        val day = spokenDate(raw, app.lang)
        val time = raw.split("T").getOrNull(1) ?: return day
        val clock = clockLabel(time)
        return if (clock.isEmpty()) day else "$day · $clock"
    }

    PushedScreen(title = app.text(CopyKey.points)) {
        Column(Modifier.padding(bottom = Space.s8).semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(Space.s4)) {
            AppText(app.text(CopyKey.myPoints), Type.secondary(), color = AppColors.Ink2)
            AppText(formatNumber(app.user?.spendable ?: 0), appFont(64, FontWeight.Bold).copy(letterSpacing = (-1).sp))
            AppText(app.text(CopyKey.pointPurpose), Type.secondary(), color = AppColors.Muted)
        }
        price?.let { PriceLine(it) }
        PrimaryButton(app.text(CopyKey.buyPoints)) { buying = true }
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
            LinkButton(w.havePromo) { activateCode = ""; activateError = ""; activating = true }
        }
        if (notice.isNotEmpty()) Note(notice)
        if (error.isNotEmpty()) Note(error, bad = true)
        if (link.isNotEmpty()) {
            SectionHeader(app.text(CopyKey.yourLink), Modifier.padding(top = Space.s16))
            Row(
                Modifier.fillMaxWidth().fieldShell(false).padding(start = Space.s16, end = Space.s8),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(Space.s8),
            ) {
                androidx.compose.material3.Text(
                    link, style = appFont(TextRole.Body).copy(color = AppColors.Ink), maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f),
                )
                LinkButton(app.text(CopyKey.copyLink)) { copyText(context, link); notice = app.text(CopyKey.copied) }
                Box(
                    Modifier.size(44.dp).clip(CircleShape).clickable(role = Role.Button) {
                        val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, link)
                        context.startActivity(Intent.createChooser(send, app.text(CopyKey.share)))
                    }.semantics { contentDescription = app.text(CopyKey.share) },
                    contentAlignment = Alignment.Center,
                ) { Icon(Icons.Outlined.Share, contentDescription = null, tint = AppColors.Navy) }
            }
        }
        Row(Modifier.fillMaxWidth().card().padding(Space.s18), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                AppText(app.text(CopyKey.referrals), Type.bodyStrong())
                AppText(app.text(CopyKey.refEarn), Type.secondary(), color = AppColors.Muted)
                if (people.isNotEmpty()) AppText(people.joinToString(", ") { it.name }, Type.secondary(), color = AppColors.Ink2, modifier = Modifier.padding(top = Space.s4))
            }
            AppText("${app.user?.referralsCount ?: people.size}", Type.display())
        }
        SectionHeader(app.text(CopyKey.history), Modifier.padding(top = Space.s16))
        if (rows.isEmpty()) {
            Box(Modifier.fillMaxWidth().card().padding(vertical = Space.s28)) {
                EmptyState(Icons.Outlined.History, app.text(CopyKey.noHistory), w.pointsEmptyHint)
            }
        } else {
            ListGroup {
                rows.forEachIndexed { index, row ->
                    Row(
                        Modifier.fillMaxWidth().heightIn(min = Space.row).padding(horizontal = Space.s16, vertical = Space.s12).semantics(mergeDescendants = true) {},
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(Space.s12),
                    ) {
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            AppText(row.comment.ifEmpty { app.text(CopyKey.points) }, Type.bodyStrong())
                            AppText(stamp(row.created), Type.secondary(), color = AppColors.Muted)
                        }
                        AppText(if (row.points > 0) "+${row.points}" else "${row.points}", Type.bodyStrong().copy(fontFeatureSettings = "tnum"), color = if (row.points > 0) AppColors.Success else AppColors.Ink)
                    }
                    if (index < rows.lastIndex) HorizontalDivider(Modifier.padding(horizontal = Space.s16), color = AppColors.Hairline)
                }
            }
        }
    }

    if (buying) {
        // A new quote 350 ms after the amount or the applied promo code changes.
        LaunchedEffect(amount, appliedPromo) {
            val count = amount.toIntOrNull()
            if (count == null || count < 1) { quote = null; return@LaunchedEffect }
            delay(350)
            try {
                quote = app.quotePoints(count, appliedPromo)
                promoError = ""
            } catch (e: Exception) {
                if (e is kotlinx.coroutines.CancellationException) throw e
                if (appliedPromo.isEmpty()) quote = null else { promoError = app.describe(e); appliedPromo = "" }
            }
        }
        ModalBottomSheet(onDismissRequest = { buying = false }, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = AppColors.Surface) {
            Column(
                Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Space.s22).padding(bottom = Space.s22).navigationBarsPadding().imePadding(),
                verticalArrangement = Arrangement.spacedBy(Space.s16),
            ) {
                AppText(app.text(CopyKey.buyPoints), Type.hero())
                price?.let { PriceLine(it) }
                Labeled(app.text(CopyKey.amount)) {
                    AppField(amount, { v -> amount = v.filter { it.isDigit() }.take(7) }, keyboard = KeyboardOptions(keyboardType = KeyboardType.Number, imeAction = ImeAction.Done))
                }
                price?.let { AppText(w.pointsRange(it.min, it.max), Type.secondary(), color = AppColors.Muted) }
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
                    Box(Modifier.weight(1f)) {
                        Labeled(w.promoCode) {
                            AppField(promo, { promo = it.uppercase() }, keyboard = KeyboardOptions(capitalization = KeyboardCapitalization.Characters, autoCorrectEnabled = false, imeAction = ImeAction.Done))
                        }
                    }
                    GhostButton(if (appliedPromo.isEmpty() || appliedPromo != promo.trim()) w.apply else w.applied, Modifier.width(130.dp)) {
                        promoError = ""
                        appliedPromo = promo.trim()
                    }
                }
                if (promoError.isNotEmpty()) Note(promoError, bad = true)
                val count = amount.toIntOrNull() ?: 0
                val fallback = count * (price?.finalPrice ?: 1.0)
                Column(verticalArrangement = Arrangement.spacedBy(Space.s8)) {
                    // The quote of the previous amount must not show while the new one loads.
                    val q = quote?.takeIf { it.points == count }
                    if (q != null && (q.discount > 0 || q.promoDiscount > 0)) {
                        SummaryRow(w.subtotal, lariLabel(q.subtotal))
                        if (q.discount > 0) SummaryRow(w.priceDiscount, "−" + lariLabel(q.discount))
                        if (q.promoDiscount > 0) SummaryRow(w.promoDiscount(q.promoPercent), "−" + lariLabel(q.promoDiscount))
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        AppText(app.text(CopyKey.toPay), Type.secondary(), color = AppColors.Muted, modifier = Modifier.weight(1f))
                        AppText(lariLabel(q?.total ?: fallback), Type.hero())
                    }
                }
                if (error.isNotEmpty()) Note(error, bad = true)
                PrimaryButton(app.text(CopyKey.buy), loading = busy) {
                    val p = price
                    val n = amount.toIntOrNull()
                    if (n == null || n < (p?.min ?: 1) || n > (p?.max ?: Int.MAX_VALUE)) {
                        error = p?.let { w.pointsRange(it.min, it.max) } ?: app.text(CopyKey.choose)
                        return@PrimaryButton
                    }
                    busy = true
                    scope.launch {
                        try {
                            val url = app.buyPoints(n, appliedPromo)
                            buying = false
                            checkout = url
                        } catch (e: Exception) {
                            error = app.describe(e)
                        }
                        busy = false
                    }
                }
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { LinkButton(app.text(CopyKey.cancel)) { buying = false } }
            }
        }
    }

    if (activating) {
        ModalBottomSheet(onDismissRequest = { activating = false }, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = AppColors.Surface) {
            Column(
                Modifier.fillMaxWidth().padding(horizontal = Space.s22).padding(bottom = Space.s22).navigationBarsPadding().imePadding(),
                verticalArrangement = Arrangement.spacedBy(Space.s16),
            ) {
                AppText(w.activatePromo, Type.hero())
                AppText(w.activatePromoHint, Type.secondary(), color = AppColors.Muted)
                Labeled(w.promoCode) {
                    AppField(activateCode, { activateCode = it.uppercase() }, keyboard = KeyboardOptions(capitalization = KeyboardCapitalization.Characters, autoCorrectEnabled = false, imeAction = ImeAction.Done))
                }
                if (activateError.isNotEmpty()) Note(activateError, bad = true)
                PrimaryButton(w.activate, loading = activateBusy) {
                    val code = activateCode.trim()
                    if (code.isEmpty()) { activateError = w.promoCode; return@PrimaryButton }
                    activateBusy = true
                    scope.launch {
                        try {
                            val result = app.activatePromo(code)
                            activating = false
                            if (result.isDiscount) {
                                promo = result.code
                                appliedPromo = result.code
                                notice = result.message.ifEmpty { w.promoForPurchase(result.value) }
                                buying = true
                            } else {
                                notice = result.message.ifEmpty { w.promoPointsAdded(result.value) }
                                reload()
                            }
                        } catch (e: Exception) {
                            activateError = app.describe(e)
                        }
                        activateBusy = false
                    }
                }
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { LinkButton(app.text(CopyKey.cancel)) { activating = false } }
            }
        }
    }

    checkout?.let { url ->
        CheckoutDialog(url) { paid ->
            checkout = null
            scope.launch {
                reload()
                if (paid == false) error = app.text(CopyKey.paymentFailed)
            }
        }
    }
}

@Composable
private fun PriceLine(price: PointsPrice) {
    val w = words()
    Row(Modifier.semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
        AppText(w.pointPrice, Type.secondary(), color = AppColors.Muted, modifier = Modifier.weight(1f))
        if (price.discountPercent > 0) {
            AppText(lariLabel(price.pointPrice), Type.secondary().copy(textDecoration = TextDecoration.LineThrough), color = AppColors.Muted)
            Tag("−${price.discountPercent}%", TagKind.Accent)
        }
        AppText(lariLabel(price.finalPrice), Type.bodyStrong())
    }
}

@Composable
private fun SummaryRow(title: String, value: String) {
    Row(Modifier.semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically) {
        AppText(title, Type.secondary(), color = AppColors.Muted, modifier = Modifier.weight(1f))
        AppText(value, Type.bodyStrong().copy(fontFeatureSettings = "tnum"))
    }
}
