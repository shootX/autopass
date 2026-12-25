package ge.autopass.app.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.QrCode
import androidx.compose.material.icons.outlined.StarOutline
import androidx.compose.material.icons.outlined.WaterDrop
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import ge.autopass.app.data.PackagePlan
import ge.autopass.app.data.ServiceDay
import ge.autopass.app.data.displayPlate
import ge.autopass.app.data.lariLabel
import ge.autopass.app.data.spokenDate
import ge.autopass.app.i18n.CopyKey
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

/** One package: washes left (or unlimited with its savings), how it works, and the QR button. */
@Composable
fun PackageDetailScreen(plan: PackagePlan, onQR: () -> Unit) {
    val w = words()
    val lang = LocalLang.current
    val plate = displayPlate(plan.plate)
    val until = w.validUntil(spokenDate(plan.end, lang))
    PushedScreen(title = w.pick("ჩემი პაკეტი", "My package", "Мой пакет")) {
        Column(verticalArrangement = Arrangement.spacedBy(Space.s6)) {
            if (plan.unlimited) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                    InfinityMark(AppColors.Ink, 44)
                    AppText(w.unlimited, Type.largeTitle())
                }
            } else {
                AppText(w.washesLeft(plan.left), Type.largeTitle())
                AppText(w.ofTotal(plan.total), Type.secondary(), color = AppColors.Muted)
            }
            AppText(if (plate.isEmpty()) until else "$plate · $until", Type.secondary(), color = AppColors.Muted)
        }
        if (plan.unlimited) {
            plan.monthSaved?.let { saved ->
                val shape = RoundedCornerShape(Radius.card)
                Column(
                    Modifier.fillMaxWidth().floating(shape).heroBackground(shape).padding(Space.s22),
                    verticalArrangement = Arrangement.spacedBy(Space.s6),
                ) {
                    val percent = plan.discountPercent ?: 0
                    val washes = plan.washesThisMonth ?: 0
                    AppText(w.pick("ამ პაკეტით დაზოგე", "Saved with this package", "Сэкономлено с этим пакетом"), Type.badge(), color = AppColors.OnNavyMuted)
                    AppText(lariLabel(saved), Type.display(), color = AppColors.Surface)
                    AppText(
                        w.pick("$washes რეცხვა · −$percent% თითოეულზე", "${w.washes(washes)} · −$percent% each", "${w.washes(washes)} · −$percent% на каждую"),
                        Type.badge(), color = AppColors.OnNavyMuted,
                    )
                }
            }
            SectionHeader(w.key(CopyKey.how))
            ListGroup {
                ListRow(
                    Icons.Outlined.WaterDrop,
                    w.pick("რეცხვების რაოდენობა", "Number of washes", "Количество моек"),
                    w.pick("შეუზღუდავი, ვადის ბოლომდე", "No limit until the end date", "Без ограничений до конца срока"),
                    showsChevron = false, showsDivider = true,
                )
                ListRow(
                    Icons.Outlined.StarOutline,
                    w.discountAll(plan.discountPercent ?: 0),
                    w.pick("ფასდაკლება ავტომატურად აქტიურდება გადახდისას", "The discount applies automatically at payment", "Скидка применяется автоматически при оплате"),
                    showsChevron = false, showsDivider = true,
                )
                ListRow(
                    Icons.Outlined.CalendarMonth,
                    w.pick("ვადა", "Term", "Срок"),
                    "${w.daysLeft(plan.daysLeft)} · ${spokenDate(plan.end, lang)}",
                    showsChevron = false,
                )
            }
            if (plan.fullPrice != null && plan.paidPrice != null) {
                val full = lariLabel(plan.fullPrice)
                val paid = lariLabel(plan.paidPrice)
                AppText(w.pick("სრული რეცხვა $full → $paid", "Full wash $full → $paid", "Полная мойка $full → $paid"), appFont(TextRole.Callout), color = AppColors.Muted)
            }
        } else {
            Row(
                Modifier.fillMaxWidth().card().padding(Space.s16),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(Space.s16),
            ) {
                SegmentedRing(
                    left = plan.left, total = maxOf(plan.total, 1),
                    remainingColor = AppColors.Navy, usedColor = AppColors.RingTrack,
                    labelColor = AppColors.Ink, captionColor = AppColors.Muted,
                )
                Column(verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                    AppText(w.key(CopyKey.packageEnds), Type.badge(), color = AppColors.Muted)
                    Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(Space.s6)) {
                        AppText("${plan.daysLeft}", Type.display())
                        AppText(w.dayLeftUnit(plan.daysLeft), Type.hero(), modifier = Modifier.padding(bottom = 4.dp))
                    }
                }
            }
        }
        SectionHeader(w.key(CopyKey.history))
        if (plan.history.isEmpty()) {
            AppText(w.pick("ისტორია ჯერ არ არის", "No history yet", "Истории пока нет"), Type.secondary(), color = AppColors.Muted)
        } else {
            ListGroup {
                plan.history.forEachIndexed { index, item ->
                    val day = item.at?.let { "${ServiceDay.spoken(it.atZone(ServiceDay.zone).toLocalDate(), lang)} · ${ServiceDay.clock(it)}" }
                    // Discount packages: paid on site, and the discount when there was one.
                    val money = item.paid?.let { paid ->
                        lariLabel(paid) + (item.saved?.takeIf { it > 0 }?.let { " (−${lariLabel(it)})" } ?: "")
                    }
                    ListRow(
                        icon = Icons.Outlined.WaterDrop,
                        title = item.branch,
                        subtitle = day,
                        trailing = money,
                        showsChevron = false,
                        showsDivider = index < plan.history.size - 1,
                    )
                }
            }
        }
        if (!plan.blocksQR) PrimaryButton(w.showQR, icon = Icons.Outlined.QrCode, onClick = onQR)
    }
}

private val Int.dp get() = androidx.compose.ui.unit.Dp(this.toFloat())
