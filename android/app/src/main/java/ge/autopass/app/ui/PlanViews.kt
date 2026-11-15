package ge.autopass.app.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import ge.autopass.app.data.PackagePlan
import ge.autopass.app.data.spokenDate
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.i18n.Words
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
import kotlin.math.PI
import kotlin.math.min

@Composable
fun words(): Words = Words(LocalLang.current)

@Composable
fun Chip(title: String, selected: Boolean = false, dot: Color? = null, onClick: () -> Unit) {
    Box(
        Modifier
            .heightIn(min = 44.dp)
            .semantics { this.selected = selected },
        contentAlignment = Alignment.Center,
    ) {
        Box(
            Modifier
                .height(Space.chip)
                .then(if (selected) Modifier.background(AppColors.Navy, CircleShape) else Modifier.card(Radius.chip))
                .clip(CircleShape)
                .clickable(role = Role.Button, onClick = onClick)
                .padding(horizontal = Space.s16),
            contentAlignment = Alignment.Center,
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                // A status dot before the title (open now); mint on the selected navy fill.
                if (dot != null) Box(Modifier.size(8.dp).background(if (selected) AppColors.Mint else dot, CircleShape))
                AppText(title, appFont(TextRole.Subheadline, FontWeight.SemiBold), color = if (selected) Color.White else AppColors.Ink, maxLines = 1)
            }
        }
    }
}

enum class TagKind { Neutral, Ok, Warn, Bad, Accent }

@Composable
fun Tag(text: String, kind: TagKind = TagKind.Neutral) {
    val (fg, bg) = when (kind) {
        TagKind.Neutral -> AppColors.Ink2 to AppColors.NeutralFill
        TagKind.Ok -> AppColors.Success to AppColors.SuccessTint
        TagKind.Warn -> AppColors.Warning to AppColors.WarningTint
        TagKind.Bad -> AppColors.Danger to AppColors.DangerTint
        TagKind.Accent -> AppColors.NavyDeep to AppColors.SageTint
    }
    Box(Modifier.height(Space.tag).background(bg, CircleShape).padding(horizontal = Space.s10), contentAlignment = Alignment.Center) {
        AppText(text, Type.badge(), color = fg, maxLines = 1)
    }
}

/** The chevron drawn as on iOS: 8×14, 1.5 stroke. */
@Composable
fun ChevronMark() {
    Canvas(Modifier.size(8.dp, 14.dp)) {
        val s = size.width / 8f
        val path = androidx.compose.ui.graphics.Path().apply {
            moveTo(1 * s, 1 * s); lineTo(7 * s, 7 * s); lineTo(1 * s, 13 * s)
        }
        drawPath(path, AppColors.Chevron, style = Stroke(width = 1.5.dp.toPx(), cap = StrokeCap.Round))
    }
}

@Composable
fun InfinityMark(color: Color, size: Int = 56) {
    AppText("∞", appFont(maxOf(13, size), FontWeight.Bold), color = color)
}

/** Washes left as ring segments with gaps; the number and "of N" in the middle. */
@Composable
fun SegmentedRing(
    left: Int,
    total: Int,
    size: Dp = 124.dp,
    lineWidth: Dp = 12.dp,
    gap: Dp = 6.dp,
    remainingColor: Color = Color.White,
    usedColor: Color = Color.White.copy(alpha = 0.16f),
    labelColor: Color = Color.White,
    captionColor: Color = AppColors.OnNavyMuted,
    showsLabel: Boolean = true,
) {
    val w = words()
    val remaining = min(maxOf(left, 0), maxOf(total, 0))
    Box(
        Modifier.size(size).clearAndSetSemantics { contentDescription = w.washesLeftOf(remaining, maxOf(total, 0)) },
        contentAlignment = Alignment.Center,
    ) {
        Canvas(Modifier.size(size)) {
            val stroke = lineWidth.toPx()
            val radius = (this.size.minDimension - stroke) / 2
            if (radius <= 0) return@Canvas
            val topLeft = Offset(center.x - radius, center.y - radius)
            val arcSize = Size(radius * 2, radius * 2)
            if (total <= 0) {
                drawArc(usedColor, 0f, 360f, false, topLeft, arcSize, style = Stroke(stroke, cap = StrokeCap.Round))
                return@Canvas
            }
            val circumference = 2 * PI.toFloat() * radius
            val slot = circumference / total
            // Round caps stick out by half the stroke; add that so the opening stays `gap`.
            val pathGap = min(gap.toPx() + stroke, slot * 0.7f)
            val gapDegrees = pathGap / circumference * 360f
            val sweep = 360f / total - gapDegrees
            for (index in 0 until total) {
                val start = -90f + gapDegrees / 2 + index * (360f / total)
                drawArc(if (index < remaining) remainingColor else usedColor, start, sweep, false, topLeft, arcSize, style = Stroke(stroke, cap = StrokeCap.Round))
            }
        }
        if (showsLabel) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                AppText("$remaining", appFont(maxOf(13, (40 * size.value / 124).toInt()), FontWeight.Bold), color = labelColor)
                AppText(w.ofTotal(maxOf(total, 0)), Type.badge(), color = captionColor)
            }
        }
    }
}

private fun Modifier.heroCard(): Modifier {
    val shape = RoundedCornerShape(Radius.card)
    return floating(shape).heroBackground(shape)
}

@Composable
fun WashesCard(plan: PackagePlan, onDetails: (() -> Unit)? = null) {
    val w = words()
    val lang = LocalLang.current
    when {
        plan.isExpired -> Column(Modifier.fillMaxWidth().card().padding(Space.s22), verticalArrangement = Arrangement.spacedBy(Space.s16)) {
            if (plan.unlimited) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    AppText(w.key(CopyKey.packages), Type.badge(), color = AppColors.Muted)
                    Spacer(Modifier.weight(1f))
                    Tag(w.key(CopyKey.expired), TagKind.Bad)
                }
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                    InfinityMark(AppColors.Ink)
                    AppText(w.unlimited, Type.display(), modifier = Modifier.padding(bottom = 8.dp))
                }
                AppText(w.expiredOn(spokenDate(plan.end, lang), plan.discountPercent ?: 0), Type.secondary(), color = AppColors.Muted)
            } else {
                AppText(w.washesLeft(0), Type.hero())
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s16)) {
                    SegmentedRing(0, maxOf(plan.total, 1), remainingColor = AppColors.Danger, usedColor = AppColors.RingTrack, labelColor = AppColors.Ink, captionColor = AppColors.Muted)
                    Column(verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                        AppText(w.key(CopyKey.packageEnds), Type.badge(), color = AppColors.Muted)
                        AppText(w.key(CopyKey.expired), appFont(TextRole.Title2, FontWeight.Bold), color = AppColors.Danger)
                        AppText(spokenDate(plan.end, lang), Type.badge(), color = AppColors.Muted)
                    }
                }
            }
        }
        plan.unlimited -> {
            val percent = plan.discountPercent ?: 0
            Column(
                Modifier.fillMaxWidth().heroCard().padding(Space.s22).semantics(mergeDescendants = true) {},
                verticalArrangement = Arrangement.spacedBy(Space.s14),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    AppText(w.key(CopyKey.packages), Type.badge(), color = AppColors.OnNavyMuted)
                    Spacer(Modifier.weight(1f))
                    Tag(w.discountAll(percent), TagKind.Accent)
                }
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                    InfinityMark(Color.White)
                    AppText(w.unlimited, Type.display(), color = Color.White, modifier = Modifier.padding(bottom = 8.dp))
                }
                Box(Modifier.fillMaxWidth().height(1.dp).background(Color.White.copy(alpha = 0.14f)))
                Row(verticalAlignment = Alignment.Bottom) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(Space.s6)) {
                            AppText("${plan.daysLeft}", Type.display(), color = Color.White)
                            AppText(w.dayLeftUnit(plan.daysLeft), Type.hero(), color = Color.White, modifier = Modifier.padding(bottom = 5.dp))
                        }
                        AppText(spokenDate(plan.end, lang), Type.badge(), color = AppColors.OnNavyMuted)
                    }
                    if (onDetails != null) {
                        Box(Modifier.heightIn(min = 44.dp).clip(RoundedCornerShape(8.dp)).clickable(role = Role.Button, onClick = onDetails).padding(horizontal = 4.dp), contentAlignment = Alignment.Center) {
                            AppText(w.details, Type.badge(), color = Color.White)
                        }
                    }
                }
            }
        }
        else -> {
            val usedUp = plan.usedUp
            Column(Modifier.fillMaxWidth().heroCard().padding(Space.s22), verticalArrangement = Arrangement.spacedBy(Space.s16)) {
                // The ring below already says "of N", so the headline does not repeat it.
                AppText(w.washesLeft(if (usedUp) 0 else plan.left), Type.hero(), color = Color.White)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s16)) {
                    SegmentedRing(if (usedUp) 0 else plan.left, if (usedUp) maxOf(plan.total, 1) else plan.total)
                    ExpiryColumn(plan, onNavy = true, tag = if (usedUp) w.usedUpTag else null, tagKind = TagKind.Bad)
                }
            }
        }
    }
}

@Composable
private fun ExpiryColumn(plan: PackagePlan, onNavy: Boolean, tag: String?, tagKind: TagKind) {
    val w = words()
    val lang = LocalLang.current
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(Space.s4)) {
        AppText(w.key(CopyKey.packageEnds), Type.badge(), color = if (onNavy) AppColors.OnNavyMuted else AppColors.Muted)
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(Space.s6)) {
            val fg = if (onNavy) Color.White else AppColors.Ink
            AppText("${plan.daysLeft}", Type.display(), color = fg)
            AppText(w.dayUnit(plan.daysLeft), Type.hero(), color = fg, modifier = Modifier.padding(bottom = 5.dp))
        }
        AppText(spokenDate(plan.end, lang), Type.badge(), color = if (onNavy) AppColors.OnNavyMuted else AppColors.Muted)
        if (tag != null) Box(Modifier.padding(top = Space.s4)) { Tag(tag, tagKind) }
    }
}

@Composable
fun CompactPlanCard(plan: PackagePlan) {
    val w = words()
    val lang = LocalLang.current
    if (plan.unlimited && !plan.isExpired) {
        val percent = plan.discountPercent ?: 0
        Row(
            Modifier.fillMaxWidth().heroCard().padding(Space.s16).semantics(mergeDescendants = true) {},
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Space.s6)) {
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(Space.s6)) {
                    InfinityMark(Color.White, 34)
                    AppText(w.unlimited, Type.hero(), color = Color.White, modifier = Modifier.padding(bottom = 6.dp))
                }
                AppText("${w.daysLeft(plan.daysLeft)} · ${spokenDate(plan.end, lang)}", Type.badge(), color = AppColors.OnNavyMuted)
            }
            Tag("−$percent%", TagKind.Accent)
        }
    } else {
        Row(Modifier.fillMaxWidth().card().padding(Space.s16), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s14)) {
            SegmentedRing(plan.left, maxOf(plan.total, 1), size = 84.dp, lineWidth = 9.dp, remainingColor = AppColors.Navy, usedColor = AppColors.RingTrack, labelColor = AppColors.Ink, captionColor = AppColors.Muted)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                AppText(w.washesLeft(plan.left), Type.bodyStrong())
                AppText(w.key(CopyKey.packageEnds), Type.badge(), color = AppColors.Muted)
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(Space.s4)) {
                    AppText("${plan.daysLeft}", Type.display())
                    AppText(w.dayUnit(plan.daysLeft), Type.hero(), modifier = Modifier.padding(bottom = 5.dp))
                }
            }
        }
    }
}

enum class NoticeTone { Danger, Warning }

@Composable
fun PlanNotice(tone: NoticeTone, title: String, message: String) {
    val fg = if (tone == NoticeTone.Danger) AppColors.Danger else AppColors.Warning
    val bg = if (tone == NoticeTone.Danger) AppColors.DangerTint else AppColors.WarningTint
    Column(
        Modifier.fillMaxWidth().background(bg, RoundedCornerShape(Radius.list)).padding(Space.s16),
        verticalArrangement = Arrangement.spacedBy(Space.s6),
    ) {
        AppText(title, Type.bodyStrong(), color = fg)
        AppText(message, appFont(TextRole.Callout), color = fg)
    }
}

/** A thin divider line between rows. */
@Composable
fun Hairline(modifier: Modifier = Modifier) {
    Box(modifier.fillMaxWidth().height(1.dp).background(AppColors.Hairline))
}

