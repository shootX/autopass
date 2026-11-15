package ge.autopass.app.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.KeyboardArrowRight
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.input.OffsetMapping
import androidx.compose.ui.text.input.TransformedText
import androidx.compose.ui.text.input.VisualTransformation
import ge.autopass.app.data.PhoneInput
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import ge.autopass.app.R
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import ge.autopass.app.ui.theme.card
import ge.autopass.app.ui.theme.floating
import androidx.compose.material3.Text as M3Text

/** Text with the app font; colour defaults to ink. */
@Composable
fun AppText(
    text: String,
    style: androidx.compose.ui.text.TextStyle,
    modifier: Modifier = Modifier,
    color: Color = AppColors.Ink,
    align: TextAlign? = null,
    maxLines: Int = Int.MAX_VALUE,
) {
    M3Text(text, modifier = modifier, style = style, color = color, textAlign = align, maxLines = maxLines, overflow = TextOverflow.Ellipsis)
}

@Composable
fun PrimaryButton(
    title: String,
    modifier: Modifier = Modifier,
    icon: ImageVector? = null,
    loading: Boolean = false,
    enabled: Boolean = true,
    onClick: () -> Unit,
) {
    val shape = CircleShape
    Row(
        modifier = modifier
            .fillMaxWidth()
            .floating(shape)
            .background(AppColors.Navy, shape)
            .clickable(enabled = enabled && !loading, role = Role.Button, onClick = onClick)
            .heightIn(min = Space.button),
        horizontalArrangement = Arrangement.spacedBy(Space.s10, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (loading) {
            CircularProgressIndicator(color = Color.White, strokeWidth = 2.dp, modifier = Modifier.size(22.dp))
        } else {
            if (icon != null) Icon(icon, contentDescription = null, tint = Color.White, modifier = Modifier.size(22.dp))
            AppText(title, appFont(TextRole.Body, FontWeight.Bold), color = Color.White)
        }
    }
}

@Composable
fun GhostButton(title: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Box(
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = Space.button)
            .border(BorderStroke(1.5.dp, AppColors.GhostStroke), CircleShape)
            .clip(CircleShape)
            .clickable(role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        AppText(title, appFont(TextRole.Body, FontWeight.SemiBold))
    }
}

@Composable
fun LinkButton(title: String, modifier: Modifier = Modifier, destructive: Boolean = false, enabled: Boolean = true, color: Color? = null, onClick: () -> Unit) {
    Box(
        modifier = modifier
            .heightIn(min = 44.dp)
            .clip(RoundedCornerShape(8.dp))
            .clickable(enabled = enabled, role = Role.Button, onClick = onClick)
            .padding(horizontal = 4.dp),
        contentAlignment = Alignment.Center,
    ) {
        AppText(
            title,
            appFont(TextRole.Subheadline, FontWeight.SemiBold),
            color = color ?: if (destructive) AppColors.Danger else AppColors.Navy,
        )
    }
}

/** Red or green notice above a form. */
@Composable
fun Banner(text: String, bad: Boolean, modifier: Modifier = Modifier) {
    AppText(
        text,
        appFont(TextRole.Footnote, FontWeight.SemiBold),
        color = if (bad) AppColors.Danger else AppColors.Success,
        modifier = modifier
            .fillMaxWidth()
            .background(if (bad) AppColors.DangerTint else AppColors.SuccessTint, RoundedCornerShape(Radius.field))
            .padding(Space.s12),
    )
}

/** The rounded field shell: fill, 1dp stroke, navy 2dp when focused, red 2dp when wrong. */
fun Modifier.fieldShell(focused: Boolean, bad: Boolean = false): Modifier {
    val shape = RoundedCornerShape(Radius.field)
    val color = when {
        bad -> AppColors.Danger
        focused -> AppColors.Navy
        else -> AppColors.FieldStroke
    }
    return this
        .fillMaxWidth()
        .heightIn(min = Space.button)
        .background(AppColors.FieldFill, shape)
        .border(if (bad || focused) 2.dp else 1.dp, color, shape)
}

/** A single-line text field in the app style. */
@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
fun AppField(
    value: String,
    onValueChange: (String) -> Unit,
    modifier: Modifier = Modifier,
    placeholder: String = "",
    bad: Boolean = false,
    keyboard: KeyboardOptions = KeyboardOptions.Default,
    actions: KeyboardActions = KeyboardActions.Default,
    visual: VisualTransformation = VisualTransformation.None,
    textStyle: androidx.compose.ui.text.TextStyle? = null,
    align: TextAlign = TextAlign.Start,
    leading: (@Composable () -> Unit)? = null,
    trailing: (@Composable () -> Unit)? = null,
) {
    var focused by remember { mutableStateOf(false) }
    // The keyboard slides up after the field takes focus, so the first scroll left it covered: keep it in view
    // while the keyboard's height changes.
    val bring = remember { BringIntoViewRequester() }
    val imeHeight = WindowInsets.ime.getBottom(LocalDensity.current)
    LaunchedEffect(focused, imeHeight) { if (focused && imeHeight > 0) bring.bringIntoView() }
    val style = (textStyle ?: appFont(TextRole.Body, FontWeight.SemiBold)).copy(color = AppColors.Ink, textAlign = align)
    BasicTextField(
        value = value,
        onValueChange = onValueChange,
        singleLine = true,
        textStyle = style,
        keyboardOptions = keyboard,
        keyboardActions = actions,
        visualTransformation = visual,
        cursorBrush = SolidColor(AppColors.Navy),
        modifier = modifier.bringIntoViewRequester(bring).onFocusChanged { focused = it.isFocused },
        decorationBox = { inner ->
            Row(
                modifier = Modifier
                    .fieldShell(focused, bad)
                    .padding(start = Space.s16, end = if (trailing != null) 0.dp else Space.s16),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(Space.s10),
            ) {
                leading?.invoke()
                Box(Modifier.weight(1f), contentAlignment = if (align == TextAlign.Center) Alignment.Center else Alignment.CenterStart) {
                    if (value.isEmpty() && placeholder.isNotEmpty()) {
                        AppText(placeholder, style.copy(fontWeight = FontWeight.Normal), color = AppColors.Placeholder, maxLines = 1)
                    }
                    inner()
                }
                trailing?.invoke()
            }
        },
    )
}

/**
 * Shows a phone field's digits as "599 12 34 56". The field keeps digits only: grouping the stored text moved the
 * cursor behind each new space, so the next digit landed in the middle ("5991" + "2" gave "599 21").
 */
object PhoneGrouping : VisualTransformation {
    override fun filter(text: AnnotatedString): TransformedText {
        val mapping = object : OffsetMapping {
            // Spaces go after the 3rd, 5th and 7th digit, so they sit at 3, 6 and 9 in the shown text.
            override fun originalToTransformed(offset: Int) = offset + listOf(3, 5, 7).count { offset > it }
            override fun transformedToOriginal(offset: Int) = offset - listOf(3, 6, 9).count { offset > it }
        }
        return TransformedText(AnnotatedString(PhoneInput.grouped(text.text)), mapping)
    }
}

/** Small grey label over a field. */
@Composable
fun Labeled(title: String, content: @Composable ColumnScope.() -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(Space.s8)) {
        AppText(title, appFont(TextRole.Footnote, FontWeight.SemiBold), color = AppColors.Muted)
        content()
    }
}

@Composable
fun SectionHeader(title: String, modifier: Modifier = Modifier) {
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.headerGap)) {
        AppText(title, Type.section())
        Box(Modifier.weight(1f).height(1.dp).background(AppColors.Hairline))
    }
}

@Composable
fun Card(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier = modifier.fillMaxWidth().card().padding(Space.s18),
        verticalArrangement = Arrangement.spacedBy(Space.s8),
        content = content,
    )
}

@Composable
fun ListGroup(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Column(modifier.fillMaxWidth().card(Radius.list).clip(RoundedCornerShape(Radius.list)), content = content)
}

@Composable
fun ListRow(
    icon: ImageVector,
    title: String,
    subtitle: String? = null,
    trailing: String? = null,
    showsChevron: Boolean = true,
    destructive: Boolean = false,
    showsDivider: Boolean = false,
    onClick: () -> Unit = {},
) {
    Column {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clickable(role = Role.Button, onClick = onClick)
                .heightIn(min = Space.row)
                .padding(horizontal = Space.s16, vertical = Space.s12),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(Space.s12),
        ) {
            Icon(icon, contentDescription = null, tint = if (destructive) AppColors.Danger else AppColors.Ink2, modifier = Modifier.size(24.dp))
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                AppText(title, Type.bodyStrong(), color = if (destructive) AppColors.Danger else AppColors.Ink)
                if (!subtitle.isNullOrEmpty()) AppText(subtitle, Type.secondary(), color = AppColors.Muted)
            }
            if (!trailing.isNullOrEmpty()) AppText(trailing, Type.secondary(), color = AppColors.Muted)
            if (showsChevron) Icon(Icons.AutoMirrored.Outlined.KeyboardArrowRight, contentDescription = null, tint = AppColors.Chevron)
        }
        if (showsDivider) HorizontalDivider(Modifier.padding(start = 52.dp), thickness = 1.dp, color = AppColors.Hairline)
    }
}

@Composable
fun EmptyState(
    icon: ImageVector,
    title: String,
    message: String? = null,
    actionTitle: String? = null,
    action: (() -> Unit)? = null,
) {
    Column(
        Modifier.fillMaxWidth().padding(horizontal = Space.screen),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Space.s12),
    ) {
        Box(Modifier.size(88.dp).background(AppColors.SageTint, CircleShape), contentAlignment = Alignment.Center) {
            Icon(icon, contentDescription = null, tint = AppColors.Navy, modifier = Modifier.size(40.dp))
        }
        AppText(title, Type.hero(), align = TextAlign.Center)
        if (!message.isNullOrEmpty()) AppText(message, appFont(TextRole.Callout), color = AppColors.Muted, align = TextAlign.Center)
        if (actionTitle != null && action != null) {
            Spacer(Modifier.height(Space.s8))
            PrimaryButton(actionTitle, onClick = action)
        }
    }
}

/** Georgian number plate: navy GE strip and the number in a black frame. */
@Composable
fun PlateView(plate: String, large: Boolean = false) {
    val shape = RoundedCornerShape(Radius.plate)
    Row(
        Modifier
            .height(if (large) 52.dp else 32.dp)
            .clip(shape)
            .background(Color.White)
            .border(1.5.dp, AppColors.Ink, shape)
            .semantics { contentDescription = plate },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.fillMaxHeight().background(AppColors.Navy).padding(horizontal = if (large) Space.s10 else Space.s6), contentAlignment = Alignment.Center) {
            AppText("GE", Type.badge(), color = Color.White)
        }
        AppText(
            plate,
            if (large) appFont(TextRole.Title, FontWeight.Bold).copy(letterSpacing = androidx.compose.ui.unit.TextUnit(1.5f, androidx.compose.ui.unit.TextUnitType.Sp)) else Type.plate(),
            modifier = Modifier.padding(horizontal = if (large) Space.s16 else Space.s8),
        )
    }
}

@Composable
fun AutopassLogo(onNavy: Boolean = false, modifier: Modifier = Modifier) {
    Image(
        painter = painterResource(if (onNavy) R.drawable.logo_lockup_on_navy else R.drawable.logo_lockup),
        contentDescription = "autopass",
        modifier = modifier,
    )
}

data class TabItem(val icon: ImageVector, val selectedIcon: ImageVector, val title: String)

/**
 * Bottom tab bar as on iOS: full width, a hairline on top, surface under the system navigation bar.
 * The selected tab is navy with the filled icon and a bolder label.
 */
@Composable
fun AppTabBar(items: List<TabItem>, selection: Int, select: (Int) -> Unit) {
    Column(Modifier.fillMaxWidth().background(AppColors.Surface)) {
        Box(Modifier.fillMaxWidth().height(0.5.dp).background(AppColors.Hairline))
        Row(Modifier.fillMaxWidth().windowInsetsPadding(WindowInsets.navigationBars)) {
            items.forEachIndexed { index, item ->
                val active = index == selection
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .heightIn(min = 56.dp)
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = ripple(bounded = false, radius = 36.dp),
                            role = Role.Tab,
                        ) { select(index) }
                        .semantics { selected = active }
                        .padding(top = Space.s6, bottom = Space.s4),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(3.dp),
                ) {
                    val tint = if (active) AppColors.Navy else AppColors.Muted
                    Icon(if (active) item.selectedIcon else item.icon, contentDescription = null, tint = tint, modifier = Modifier.size(26.dp))
                    AppText(item.title, appFont(11, if (active) FontWeight.Bold else FontWeight.Medium), color = tint, maxLines = 1)
                }
            }
        }
    }
}

@Composable
fun Note(text: String, bad: Boolean = false) {
    AppText(text, appFont(TextRole.Subheadline, FontWeight.SemiBold), color = if (bad) AppColors.Danger else AppColors.Navy, modifier = Modifier.fillMaxWidth())
}

/** Screen padding helper used by tab screens. */
val ScreenPadding = PaddingValues(start = Space.screen, end = Space.screen, top = Space.s8, bottom = Space.s28)

