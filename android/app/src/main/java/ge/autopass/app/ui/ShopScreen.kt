package ge.autopass.app.ui

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.KeyboardArrowRight
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.LocalOffer
import androidx.compose.material.icons.outlined.Percent
import androidx.compose.material.icons.outlined.Place
import androidx.compose.material.icons.outlined.Remove
import androidx.compose.material.icons.outlined.Storefront
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import coil.compose.SubcomposeAsyncImage
import ge.autopass.app.AppModel
import ge.autopass.app.buyVoucher
import ge.autopass.app.data.OwnedVoucher
import ge.autopass.app.data.ShopProduct
import ge.autopass.app.data.VoucherRecord
import ge.autopass.app.data.clockLabel
import ge.autopass.app.data.spokenDate
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.loadShop
import ge.autopass.app.loadVoucherHistory
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.LocalLang
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import ge.autopass.app.ui.theme.card
import ge.autopass.app.ui.theme.floating
import ge.autopass.app.ui.theme.heroBackground
import kotlinx.coroutines.launch

/** Shop tab: balance, the vouchers on offer and the user's own vouchers. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShopScreen(app: AppModel) {
    val nav = LocalNav.current
    val scope = rememberCoroutineScope()
    var error by remember { mutableStateOf("") }
    var refreshing by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { error = app.loadShop() ?: "" }

    PullToRefreshBox(
        isRefreshing = refreshing,
        onRefresh = { scope.launch { refreshing = true; error = app.loadShop() ?: ""; refreshing = false } },
        modifier = Modifier.fillMaxSize(),
    ) {
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp).padding(bottom = Space.s8),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            AppText(app.text(CopyKey.shop), Type.largeTitle(), modifier = Modifier.padding(top = Space.s16))
            BalanceCard(app)
            if (error.isNotEmpty()) Note(error, bad = true)
            val offers = app.vouchers.filter { !it.isOver }
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                SectionHead(app.text(CopyKey.discounts), app.text(CopyKey.all)) { nav.push(Route.ShopCatalog) }
                if (offers.isEmpty()) {
                    AppText(app.text(CopyKey.empty), appFont(14), color = AppColors.Muted, modifier = Modifier.fillMaxWidth().padding(vertical = 24.dp), align = androidx.compose.ui.text.style.TextAlign.Center)
                } else {
                    ShopRail(offers, perPage = 4) { item -> ShopOfferCard(item) { nav.push(Route.ShopDetail(item.id)) } }
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                SectionHead(app.text(CopyKey.myVouchers), app.text(CopyKey.all)) { nav.push(Route.Vouchers) }
                if (app.ownedVouchers.isEmpty()) {
                    AppText(app.text(CopyKey.noVouchers), appFont(14), color = AppColors.Muted, modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp), align = androidx.compose.ui.text.style.TextAlign.Center)
                } else {
                    ShopRail(app.ownedVouchers, perPage = 2) { item ->
                        val product = app.vouchers.firstOrNull { it.id == item.voucherID } ?: placeholder(item)
                        ShopOfferCard(product, code = item.code) { nav.push(Route.ShopDetail(item.voucherID, item.id)) }
                    }
                }
                ShopMore(app.text(CopyKey.buyMore)) { nav.push(Route.ShopCatalog) }
            }
        }
    }
}

private fun placeholder(item: OwnedVoucher) =
    ShopProduct(item.voucherID, item.name, 0, 0, 1, "", "", "", item.photo, "", "", "", "")

@Composable
private fun BalanceCard(app: AppModel) {
    val shape = RoundedCornerShape(Radius.card)
    Row(
        Modifier.fillMaxWidth().floating(shape).heroBackground(shape).padding(16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        CoinMark(32.dp)
        AppText(app.text(CopyKey.balance), appFont(16), color = AppColors.OnNavyMuted, modifier = Modifier.weight(1f))
        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(2.dp)) {
            AppText(formatNumber(app.user?.spendable ?: 0), appFont(20, FontWeight.SemiBold), color = Color.White)
            AppText(app.text(CopyKey.coins), appFont(13), color = AppColors.OnNavyMuted)
        }
    }
}

@Composable
private fun SectionHead(title: String, all: String, onAll: () -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        AppText(title, appFont(20, FontWeight.SemiBold), color = AppColors.Navy, modifier = Modifier.weight(1f))
        Row(
            Modifier.clip(RoundedCornerShape(8.dp)).clickable(role = Role.Button, onClick = onAll).heightIn(min = 44.dp).padding(horizontal = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            AppText(all, appFont(16), color = AppColors.Navy)
            Icon(Icons.AutoMirrored.Outlined.KeyboardArrowRight, contentDescription = null, tint = AppColors.Navy, modifier = Modifier.size(20.dp))
        }
    }
}

/** Pages of cards, two per row, swiped sideways; dots under it when there is more than one page. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun <T> ShopRail(items: List<T>, perPage: Int, card: @Composable (T) -> Unit) {
    val pages = items.chunked(perPage)
    val pager = rememberPagerState { pages.size }
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        HorizontalPager(
            state = pager,
            contentPadding = PaddingValues(end = if (pages.size > 1) 36.dp else 0.dp),
            pageSpacing = 10.dp,
            verticalAlignment = Alignment.Top,
        ) { index ->
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                pages[index].chunked(2).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        row.forEach { Box(Modifier.weight(1f)) { card(it) } }
                        if (row.size == 1) Box(Modifier.weight(1f))
                    }
                }
            }
        }
        if (pages.size > 1) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally)) {
                pages.indices.forEach { i ->
                    val on = i == pager.currentPage
                    Box(Modifier.size(if (on) 16.dp else 6.dp, 6.dp).background(if (on) AppColors.Navy else AppColors.RingTrack, CircleShape))
                }
            }
        }
    }
}

@Composable
private fun ShopOfferCard(item: ShopProduct, code: String? = null, onClick: () -> Unit) {
    val shape = RoundedCornerShape(Radius.card)
    Column(
        Modifier.fillMaxWidth().shadow(1.dp, shape).background(AppColors.Surface, shape).border(1.dp, AppColors.Hairline, shape).clip(shape)
            .clickable(role = Role.Button, onClick = onClick),
    ) {
        Box(contentAlignment = Alignment.BottomStart) {
            ShopPhoto(item.photo, Modifier.fillMaxWidth().aspectRatio(4f / 3f))
            if (code == null && item.badge.isNotEmpty()) {
                AppText(
                    item.badge, appFont(13, FontWeight.Bold), color = AppColors.Navy,
                    modifier = Modifier.padding(8.dp).background(AppColors.SageTint, RoundedCornerShape(8.dp)).padding(horizontal = 6.dp, vertical = 2.dp),
                )
            }
        }
        Column(Modifier.padding(start = 10.dp, end = 10.dp, top = 10.dp, bottom = 12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            AppText(item.name, appFont(13, FontWeight.SemiBold), color = AppColors.Navy, maxLines = 2, modifier = Modifier.heightIn(min = 32.dp))
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                AppText(if (!code.isNullOrEmpty()) voucherCode(code) else item.category, appFont(13), color = AppColors.Muted, maxLines = 1, modifier = Modifier.weight(1f))
                if (code == null) {
                    CoinMark(16.dp)
                    AppText(formatNumber(item.price), appFont(13, FontWeight.Bold), color = AppColors.Navy)
                }
            }
        }
    }
}

@Composable
private fun ShopMore(title: String, onClick: () -> Unit) {
    val shape = RoundedCornerShape(Radius.card)
    Row(
        Modifier.fillMaxWidth().heightIn(min = 52.dp).shadow(1.dp, shape).background(AppColors.Surface, shape).border(1.dp, AppColors.Hairline, shape).clip(shape)
            .clickable(role = Role.Button, onClick = onClick).padding(vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(40.dp).border(1.5.dp, AppColors.Navy, CircleShape), contentAlignment = Alignment.Center) {
            Icon(Icons.Outlined.Add, contentDescription = null, tint = AppColors.Navy)
        }
        AppText(title, appFont(14), color = AppColors.Navy)
        Icon(Icons.Outlined.Percent, contentDescription = null, tint = AppColors.Navy, modifier = Modifier.size(16.dp))
    }
}

@Composable
fun CoinMark(size: Dp) {
    Box(
        Modifier.size(size).background(Brush.verticalGradient(listOf(Color(0xFFFFD954), Color(0xFFFA9C17))), CircleShape),
        contentAlignment = Alignment.Center,
    ) {
        Icon(Icons.Filled.Star, contentDescription = null, tint = Color.White, modifier = Modifier.size(size * 0.56f))
    }
}

@Composable
fun ShopPhoto(url: String?, modifier: Modifier, icon: androidx.compose.ui.graphics.vector.ImageVector = Icons.Outlined.LocalOffer, grey: Boolean = false) {
    Box(modifier.background(AppColors.SageTint), contentAlignment = Alignment.Center) {
        val fallback = @Composable { Icon(icon, contentDescription = null, tint = AppColors.Navy.copy(alpha = 0.35f), modifier = Modifier.size(34.dp)) }
        if (url == null) fallback() else SubcomposeAsyncImage(
            model = url,
            contentDescription = null,
            contentScale = ContentScale.Crop,
            colorFilter = if (grey) ColorFilter.colorMatrix(ColorMatrix().apply { setToSaturation(0f) }) else null,
            error = { fallback() },
            modifier = Modifier.fillMaxSize(),
        )
    }
}

fun voucherCode(raw: String): String = raw.filter { !it.isWhitespace() && it != '-' }.chunked(2).joinToString(" - ")

private fun termLines(raw: String): List<String> = raw.lines().map { line ->
    var text = line.trim()
    if (text.isNotEmpty() && text.first() in "•-–") text = text.drop(1).trim()
    text
}.filter { it.isNotEmpty() }

private fun mapUri(raw: String): Uri? {
    val text = raw.trim()
    if (text.isEmpty()) return null
    val uri = Uri.parse(text)
    if (uri.scheme?.lowercase() in listOf("http", "https")) return uri
    val parts = text.split(",").map { it.trim() }
    val lat = parts.getOrNull(0)?.toDoubleOrNull()
    val lng = parts.getOrNull(1)?.toDoubleOrNull()
    if (parts.size != 2 || lat == null || lng == null) return null
    return Uri.parse("geo:$lat,$lng?q=$lat,$lng")
}

private fun placeLabel(raw: String): String {
    val text = raw.trim()
    if (text.isEmpty() || text.contains("http") || text.contains("://")) return ""
    val parts = text.split(",").map { it.trim() }
    if (parts.size == 2 && parts[0].toDoubleOrNull() != null && parts[1].toDoubleOrNull() != null) return ""
    return text
}

fun copyText(context: Context, text: String) {
    val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    clipboard.setPrimaryClip(ClipData.newPlainText("code", text))
}

@Composable
private fun PointsPill(points: Int) {
    Row(
        Modifier.padding(end = Space.s12).height(32.dp).background(AppColors.NeutralFill, CircleShape).padding(horizontal = Space.s10),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        CoinMark(18.dp)
        AppText(formatNumber(points), appFont(14, FontWeight.SemiBold), color = AppColors.Navy)
    }
}

/** Every voucher on offer, two per row. */
@Composable
fun ShopCatalogScreen(app: AppModel) {
    val nav = LocalNav.current
    val items = app.vouchers.filter { !it.isOver }
    PushedScreen(title = app.text(CopyKey.discounts)) {
        if (items.isEmpty()) {
            AppText(app.text(CopyKey.empty), appFont(14), color = AppColors.Muted, modifier = Modifier.fillMaxWidth().padding(top = 32.dp), align = androidx.compose.ui.text.style.TextAlign.Center)
        } else {
            items.chunked(2).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    row.forEach { item -> Box(Modifier.weight(1f)) { ShopOfferCard(item) { nav.push(Route.ShopDetail(item.id)) } } }
                    if (row.size == 1) Box(Modifier.weight(1f))
                }
            }
        }
    }
}

/** A voucher: photo, code (when owned), name, price, terms, where, and buy with points. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShopDetailScreen(app: AppModel, productID: Int, ownedID: Int?) {
    val w = app.words
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var buying by remember { mutableStateOf(false) }
    var qty by remember { mutableIntStateOf(1) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    var notice by remember { mutableStateOf("") }
    var freshCode by remember { mutableStateOf("") }
    var copied by remember { mutableStateOf(false) }
    val item = app.vouchers.firstOrNull { it.id == productID }
    val owned = ownedID?.let { id -> app.ownedVouchers.firstOrNull { it.id == id } }
    val code = freshCode.ifEmpty { owned?.code ?: "" }

    fun shopError(e: Exception): String {
        val text = app.describe(e).lowercase()
        return when {
            "not enough" in text -> app.text(CopyKey.notEnough)
            "limit" in text -> app.text(CopyKey.limitReached)
            "expired" in text -> w.offerOver
            else -> app.describe(e)
        }
    }

    PushedScreen(
        title = app.text(CopyKey.discounts),
        actions = { PointsPill(app.user?.spendable ?: 0) },
        bottom = if (ownedID == null && item != null) {
            {
                if (item.isOver || item.left < 1) {
                    Box(Modifier.fillMaxWidth().background(AppColors.DangerTint, RoundedCornerShape(Radius.field)).padding(Space.s14)) {
                        Note(if (item.isOver) w.offerOver else app.text(CopyKey.limitReached), bad = true)
                    }
                } else {
                    PrimaryButton(app.text(CopyKey.buy)) { qty = 1; error = ""; buying = true }
                }
            }
        } else null,
    ) {
        val shape = RoundedCornerShape(Radius.card)
        ShopPhoto(item?.photo ?: owned?.photo, Modifier.fillMaxWidth().aspectRatio(16f / 10f).shadow(1.dp, shape).clip(shape).border(1.dp, AppColors.Hairline, shape))
        if (notice.isNotEmpty()) Note(notice)
        if (code.isNotEmpty()) {
            Column(Modifier.fillMaxWidth().card().padding(Space.s16), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                AppText(app.text(CopyKey.yourCode), appFont(13), color = AppColors.Muted)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    AppText(voucherCode(code), appFont(18, FontWeight.Bold), color = AppColors.Navy, modifier = Modifier.weight(1f))
                    Box(
                        Modifier.size(44.dp).clip(CircleShape).clickable { copyText(context, code.filter { !it.isWhitespace() && it != '-' }); copied = true }
                            .semantics { contentDescription = app.text(CopyKey.copyLink) },
                        contentAlignment = Alignment.Center,
                    ) { Icon(if (copied) Icons.Outlined.Check else Icons.Outlined.ContentCopy, contentDescription = null, tint = AppColors.Navy) }
                }
            }
        }
        Column(Modifier.fillMaxWidth().card().padding(Space.s16), verticalArrangement = Arrangement.spacedBy(Space.s12)) {
            if (ownedID == null && item != null) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                    if (item.badge.isNotEmpty()) {
                        AppText(item.badge, appFont(14, FontWeight.Bold), color = AppColors.Navy,
                            modifier = Modifier.heightIn(min = Space.tag).background(AppColors.SageTint, CircleShape).padding(horizontal = Space.s10, vertical = 4.dp))
                    }
                    Box(Modifier.weight(1f))
                    CoinMark(22.dp)
                    AppText(formatNumber(item.price), appFont(18, FontWeight.Bold), color = AppColors.Navy)
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                AppText(item?.name ?: owned?.name ?: "", Type.hero())
                if (!item?.detail.isNullOrEmpty()) AppText(item!!.detail, Type.secondary(), color = AppColors.Muted)
            }
        }
        if (ownedID == null && item != null) LimitNote(item, app)
        if (item != null) {
            val lines = termLines(item.terms)
            if (lines.isNotEmpty()) {
                Column(Modifier.fillMaxWidth().card().padding(Space.s16), verticalArrangement = Arrangement.spacedBy(Space.s10)) {
                    AppText(app.text(CopyKey.termsTitle), Type.bodyStrong())
                    lines.forEach { line ->
                        Row(horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                            Icon(Icons.Filled.CheckCircle, contentDescription = null, tint = AppColors.Success, modifier = Modifier.size(18.dp).padding(top = 2.dp))
                            AppText(line, appFont(TextRole.Subheadline), color = AppColors.Ink2)
                        }
                    }
                }
            }
            val footer = item.footer.lines().map { it.trim() }.filter { it.isNotEmpty() }
            val uri = mapUri(item.map)
            if (footer.isNotEmpty() || uri != null) {
                Row(Modifier.fillMaxWidth().card().padding(Space.s14), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
                    Box(Modifier.size(44.dp).background(AppColors.SageTint, RoundedCornerShape(Radius.field)), contentAlignment = Alignment.Center) {
                        Icon(Icons.Outlined.Storefront, contentDescription = null, tint = AppColors.Navy)
                    }
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        footer.forEachIndexed { i, line ->
                            AppText(line, if (i == 0) Type.bodyStrong() else Type.secondary(), color = if (i == 0) AppColors.Ink else AppColors.Muted)
                        }
                        if (footer.isEmpty() && placeLabel(item.map).isNotEmpty()) AppText(placeLabel(item.map), Type.bodyStrong())
                    }
                    if (uri != null) {
                        Box(
                            Modifier.size(44.dp).background(AppColors.Navy, CircleShape).clip(CircleShape)
                                .clickable { try { context.startActivity(Intent(Intent.ACTION_VIEW, uri)) } catch (_: ActivityNotFoundException) {} }
                                .semantics { contentDescription = placeLabel(item.map).ifEmpty { w.key(CopyKey.branch) } },
                            contentAlignment = Alignment.Center,
                        ) { Icon(Icons.Outlined.Place, contentDescription = null, tint = AppColors.Surface) }
                    }
                }
            }
        }
        if (error.isNotEmpty() && !buying) Note(error, bad = true)
    }

    if (buying && item != null) {
        val cost = item.price * qty
        val balance = app.user?.spendable ?: 0
        val next = balance - cost
        ModalBottomSheet(onDismissRequest = { buying = false }, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = AppColors.Surface) {
            Column(Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 20.dp).navigationBarsPadding(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                AppText(item.name, appFont(20, FontWeight.SemiBold))
                if (item.detail.isNotEmpty()) AppText(item.detail, appFont(13), color = AppColors.Muted, maxLines = 3)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    CoinMark(24.dp)
                    AppText(formatNumber(item.price), appFont(18, FontWeight.SemiBold), color = AppColors.Navy, modifier = Modifier.padding(start = 8.dp).weight(1f))
                    if (item.left > 1) {
                        StepButton(Icons.Outlined.Remove, "−") { if (qty > 1) qty-- }
                        AppText("$qty", appFont(18, FontWeight.ExtraBold), modifier = Modifier.widthIn(min = 32.dp), align = androidx.compose.ui.text.style.TextAlign.Center)
                        StepButton(Icons.Outlined.Add, "+") { if (qty < item.left) qty++ }
                    }
                }
                LimitNote(item, app)
                HorizontalDivider(color = AppColors.Hairline)
                BalanceLine(app, app.text(CopyKey.currentBalance), balance, false)
                BalanceLine(app, app.text(CopyKey.newBalance), next, true)
                if (next < 0) Note(app.text(CopyKey.notEnough), bad = true)
                if (error.isNotEmpty()) Note(error, bad = true)
                PrimaryButton(app.text(CopyKey.take), Modifier.alpha(if (next < 0) 0.5f else 1f), loading = busy, enabled = next >= 0) {
                    if (qty < 1 || qty > item.left) { error = app.text(CopyKey.limitReached); return@PrimaryButton }
                    busy = true
                    scope.launch {
                        try {
                            app.buyVoucher(item.id, qty)
                            freshCode = app.ownedVouchers.lastOrNull { it.voucherID == item.id }?.code ?: freshCode
                            notice = app.text(CopyKey.bought)
                            error = ""
                            buying = false
                        } catch (e: Exception) {
                            error = shopError(e)
                        }
                        busy = false
                    }
                }
            }
        }
    }
}

/** How many of this voucher one person can get, shown before buying (the owner's rule). */
@Composable
private fun LimitNote(item: ShopProduct, app: AppModel) {
    if (item.limit <= 0) return
    Row(
        Modifier.fillMaxWidth().background(AppColors.WarningTint, RoundedCornerShape(Radius.list)).padding(Space.s14),
        horizontalArrangement = Arrangement.spacedBy(Space.s8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Outlined.ErrorOutline, contentDescription = null, tint = AppColors.Ink, modifier = Modifier.size(20.dp))
        AppText(app.words.voucherLimit(item.limit), appFont(TextRole.Subheadline, FontWeight.SemiBold))
    }
}

@Composable
private fun BalanceLine(app: AppModel, title: String, value: Int, emphasize: Boolean) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        AppText(title, Type.secondary(), color = AppColors.Muted, modifier = Modifier.weight(1f))
        AppText(formatNumber(value), appFont(16, FontWeight.Bold), color = if (emphasize && value < 0) AppColors.Danger else AppColors.Navy)
        AppText(app.text(CopyKey.coins), appFont(13), color = AppColors.Muted)
    }
}

@Composable
private fun StepButton(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, onClick: () -> Unit) {
    Box(
        Modifier.padding(horizontal = 4.dp).size(44.dp).clip(RoundedCornerShape(10.dp)).background(AppColors.SageTint).clickable(role = Role.Button, onClick = onClick)
            .semantics { contentDescription = label },
        contentAlignment = Alignment.Center,
    ) { Icon(icon, contentDescription = null, tint = AppColors.Navy) }
}

/** "My vouchers": active vouchers with their codes, and the used or withdrawn ones as history. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VoucherHistoryScreen(app: AppModel) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var records by remember { mutableStateOf<List<VoucherRecord>>(emptyList()) }
    var loaded by remember { mutableStateOf(false) }
    var showHistory by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    suspend fun load() {
        try { records = app.loadVoucherHistory(); error = "" } catch (e: Exception) { error = app.describe(e) }
        loaded = true
    }
    LaunchedEffect(Unit) { load() }
    val active = records.filter { it.status == VoucherRecord.Status.Active }
    val past = records.filter { it.status != VoucherRecord.Status.Active }

    PushedScreen(title = app.text(CopyKey.myVouchers)) {
        Row(horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
            Chip("${w.activeVouchers} · ${active.size}", selected = !showHistory) { showHistory = false }
            Chip("${app.text(CopyKey.history)} · ${past.size}", selected = showHistory) { showHistory = true }
        }
        if (error.isNotEmpty()) {
            Note(error, bad = true)
            LinkButton(w.retry) { scope.launch { load() } }
        }
        val list = if (showHistory) past else active
        when {
            !loaded -> Box(Modifier.fillMaxWidth().padding(top = 32.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = AppColors.Navy) }
            list.isEmpty() -> Box(Modifier.padding(top = 24.dp)) { EmptyState(Icons.Outlined.LocalOffer, if (showHistory) w.noVoucherHistory else w.noActiveVouchers) }
            else -> list.forEach { VoucherRecordCard(it) }
        }
    }
}

@Composable
private fun VoucherRecordCard(item: VoucherRecord) {
    val w = words()
    val lang = LocalLang.current
    val context = LocalContext.current
    var copied by remember { mutableStateOf(false) }
    val shape = RoundedCornerShape(Radius.card)
    fun stamp(raw: String): String {
        val day = spokenDate(raw, lang)
        val time = raw.split("T").getOrNull(1) ?: return day
        val clock = clockLabel(time)
        return if (clock.isEmpty()) day else "$day · $clock"
    }
    Column(
        Modifier.fillMaxWidth().shadow(1.dp, shape).background(AppColors.Surface, shape).border(1.dp, AppColors.Hairline, shape).padding(Space.s16),
        verticalArrangement = Arrangement.spacedBy(Space.s12),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
            ShopPhoto(item.photo, Modifier.size(64.dp).clip(RoundedCornerShape(12.dp)), grey = item.status != VoucherRecord.Status.Active)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                AppText(item.name, appFont(16, FontWeight.SemiBold), color = AppColors.Navy, maxLines = 2)
                val place = listOf(item.partner, item.category).filter { it.isNotEmpty() }.joinToString(" · ")
                if (place.isNotEmpty()) AppText(place, appFont(13), color = AppColors.Muted, maxLines = 1)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    val (text, kind) = when (item.status) {
                        VoucherRecord.Status.Active -> w.voucherActive to TagKind.Ok
                        VoucherRecord.Status.Used -> w.voucherUsed to TagKind.Neutral
                        VoucherRecord.Status.Expired -> w.voucherExpired to TagKind.Bad
                        VoucherRecord.Status.Unavailable -> w.voucherUnavailable to TagKind.Bad
                    }
                    Tag(text, kind)
                    if (item.percent > 0) Tag("-${item.percent}%", TagKind.Accent)
                }
            }
        }
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            if (item.bought.isNotEmpty()) AppText(w.boughtOn(stamp(item.bought)), appFont(13), color = AppColors.Ink2)
            if (item.used.isNotEmpty()) AppText(w.usedOn(stamp(item.used)), appFont(13), color = AppColors.Ink2)
        }
        if (item.status == VoucherRecord.Status.Active && item.code.isNotEmpty()) {
            Row(
                Modifier.fillMaxWidth().background(AppColors.SageTint, RoundedCornerShape(12.dp)).padding(horizontal = Space.s12, vertical = Space.s4),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    AppText(w.showCodeToPartner, appFont(12), color = AppColors.Muted)
                    AppText(voucherCode(item.code), appFont(18, FontWeight.Bold), color = AppColors.Navy)
                }
                Box(
                    Modifier.size(44.dp).clip(CircleShape).clickable { copyText(context, item.code); copied = true }
                        .semantics { contentDescription = w.key(CopyKey.copied) },
                    contentAlignment = Alignment.Center,
                ) { Icon(if (copied) Icons.Outlined.Check else Icons.Outlined.ContentCopy, contentDescription = null, tint = AppColors.Navy) }
            }
        }
    }
}
