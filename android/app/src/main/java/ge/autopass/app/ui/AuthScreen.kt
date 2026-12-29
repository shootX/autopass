package ge.autopass.app.ui

import android.content.Intent
import android.net.Uri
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
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsTopHeight
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckBox
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.CheckBoxOutlineBlank
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.Language
import androidx.compose.material.icons.outlined.LocationOn
import androidx.compose.material.icons.outlined.QrCode
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material.icons.outlined.VisibilityOff
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import ge.autopass.app.AppModel
import ge.autopass.app.data.ApiClient
import ge.autopass.app.data.ApiError
import ge.autopass.app.data.PhoneInput
import ge.autopass.app.data.Server
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.appFont
import kotlinx.coroutines.delay
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.ui.platform.LocalDensity
import kotlinx.coroutines.launch

enum class Step { Phone, Code, Password }

/** Sign in without a password (2026-12-18): the phone number, then a one-time SMS code. Same as the iOS AuthView. */
@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
fun AuthScreen(app: AppModel, start: Step = Step.Phone) {
    val w = app.words
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    val context = LocalContext.current

    var step by rememberSaveable { mutableStateOf(start) }
    var phone by rememberSaveable { mutableStateOf("") }
    var agreed by rememberSaveable { mutableStateOf(false) }
    var resendAt by rememberSaveable { mutableLongStateOf(0L) }
    var code by rememberSaveable { mutableStateOf("") }
    var tempCode by rememberSaveable { mutableStateOf("") }
    var notice by rememberSaveable { mutableStateOf("") }
    var error by rememberSaveable { mutableStateOf("") }
    // Optional password sign-in (2026-12-26). Not saveable: a password is not kept in the saved state.
    var password by remember { mutableStateOf("") }
    var showPassword by remember { mutableStateOf(false) }
    val enterPassword = w.pick("შეიყვანეთ პაროლი", "Enter your password", "Введите пароль")
    // Not saveable: a recreation cancels the request, and a restored true would leave the spinner forever.
    var busy by remember { mutableStateOf(false) }

    // An invite link that could not sign in (spent, expired) says why here.
    LaunchedEffect(app.linkError) { if (app.linkError.isNotEmpty()) error = app.linkError }

    fun go(next: Step) {
        step = next; error = ""; notice = ""; code = ""
    }

    suspend fun sendCode() {
        val formatted = PhoneInput.api(phone) ?: run { error = app.text(CopyKey.invalidPhone); return }
        val json = ApiClient.send("auth/code", "POST", mapOf("phone" to formatted), authorized = false)
        tempCode = json.string("temp_code") ?: ""
        if (tempCode.isEmpty()) throw ApiError.Server(json.failureText ?: app.text(CopyKey.errorGeneric))
        notice = if (json.string("delivery") == "simulated") app.text(CopyKey.testSms) else app.text(CopyKey.smsHint)
        resendAt = System.currentTimeMillis() + 60_000
        step = Step.Code
        code = ""
        error = ""
    }

    fun submit() {
        if (busy) return
        error = ""
        app.linkError = ""
        focus.clearFocus()
        scope.launch {
            busy = true
            try {
                when (step) {
                    Step.Phone -> {
                        if (!agreed) { error = w.consentNeeded; return@launch }
                        sendCode()
                    }
                    Step.Code -> {
                        if (code.length != 6 || !code.all { it.isDigit() }) { error = app.words.enterFullCode; return@launch }
                        app.signIn(tempCode, code)
                    }
                    Step.Password -> {
                        val formatted = PhoneInput.api(phone) ?: run { error = app.text(CopyKey.invalidPhone); return@launch }
                        if (password.isEmpty()) { error = enterPassword; return@launch }
                        if (!agreed) { error = w.consentNeeded; return@launch }
                        app.signInWithPassword(formatted, password)
                    }
                }
            } catch (thrown: ApiError.Rejected) {
                // 401 from the password sign-in: wrong number or password (the server's own text is Russian).
                error = if (step == Step.Password) app.text(CopyKey.badLogin) else app.describe(thrown)
            } catch (thrown: Exception) {
                error = app.describe(thrown)
                if (step == Step.Code) code = ""
            } finally {
                busy = false
            }
        }
    }

    fun resend() {
        if (busy) return
        error = ""
        scope.launch {
            busy = true
            try {
                sendCode()
            } catch (thrown: Exception) {
                error = app.describe(thrown)
            } finally {
                busy = false
            }
        }
    }

    val phoneBad = error == app.text(CopyKey.invalidPhone)
    val codeBad = error == app.words.enterFullCode
    val consentBad = error == w.consentNeeded
    val passwordBad = step == Step.Password && (error == app.text(CopyKey.badLogin) || error == enterPassword)
    // The hero with the welcome text: the phone and password steps, not the code step.
    val welcome = step != Step.Code

    // With the keyboard up the sign-in button stays in view under the fields, not behind the keyboard (2026-12-29).
    val buttonInView = remember { BringIntoViewRequester() }
    val imeHeight = WindowInsets.ime.getBottom(LocalDensity.current)
    LaunchedEffect(imeHeight, step) { if (imeHeight > 0) buttonInView.bringIntoView() }

    // System back from the code goes back to the number instead of closing the app.
    androidx.activity.compose.BackHandler(enabled = step != Step.Phone) { go(Step.Phone) }

    // On small screens or with the keyboard up the form scrolls; otherwise the sheet sits at the bottom.
    BoxWithConstraints(
        Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(listOf(AppColors.Navy, AppColors.NavyDeep)))
            .imePadding(),
    ) {
    val screenHeight = maxHeight
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState()),
    ) {
    Column(Modifier.fillMaxWidth().heightIn(min = screenHeight), verticalArrangement = Arrangement.SpaceBetween) {
        // Hero
        Column(
            Modifier
                .fillMaxWidth()
                .windowInsetsPadding(WindowInsets.statusBars)
                .padding(horizontal = 24.dp)
                .padding(top = 8.dp, bottom = 32.dp),
            verticalArrangement = Arrangement.spacedBy(if (welcome) 28.dp else Space.s16),
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
                AutopassLogo(onNavy = true, modifier = Modifier.height(88.dp))
                Spacer(Modifier.weight(1f))
                LanguageMenu(app)
            }
            if (!welcome) {
                AppText("AUTOPASS · ${app.text(CopyKey.login)}", appFont(13, FontWeight.SemiBold), color = AppColors.Mint, modifier = Modifier.padding(top = Space.s8))
            }
            AppText(
                if (welcome) w.pick("კეთილი იყოს\nთქვენი მობრძანება", "Welcome\nto Autopass", "Добро\nпожаловать") else app.text(CopyKey.welcome),
                appFont(if (welcome) 32 else 34, FontWeight.SemiBold).copy(lineHeight = 40.sp),
                color = Color.White,
            )
            if (welcome) {
                Column {
                    Box(Modifier.padding(top = 16.dp).width(40.dp).height(3.dp).background(AppColors.Mint, CircleShape))
                    Column(Modifier.padding(top = 32.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        LoginTag(Icons.Outlined.AutoAwesome, w.pick("სისუფთავე", "A clean car", "Чистота"))
                        LoginTag(Icons.Outlined.QrCode, w.pick("QR გადახდა", "Pay with QR", "Оплата по QR"))
                        LoginTag(Icons.Outlined.LocationOn, w.pick("ფილიალები ყველგან", "Branches all over", "Филиалы повсюду"))
                    }
                }
            } else {
                Box(Modifier.width(36.dp).height(3.dp).background(AppColors.Mint, CircleShape))
                AppText(app.text(CopyKey.smsHint), appFont(TextRole.Subheadline), color = AppColors.OnNavyMuted)
            }
        }
        // White sheet with the form
        Column(
            Modifier
                .fillMaxWidth()
                .background(AppColors.Surface, RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp))
                .windowInsetsPadding(WindowInsets.navigationBars)
                .padding(horizontal = 24.dp)
                .padding(top = 12.dp, bottom = 8.dp),
            verticalArrangement = Arrangement.spacedBy(Space.s16),
        ) {
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                Box(Modifier.width(36.dp).height(4.dp).background(AppColors.Hairline, CircleShape))
            }
            // One card at a time: an error replaces the hint, and the hint the header already says is not repeated.
            if (error.isNotEmpty()) Banner(error, bad = true)
            else if (notice.isNotEmpty() && notice != app.text(CopyKey.smsHint)) Banner(notice, bad = false)

            if (step != Step.Code) {
                Labeled(app.text(CopyKey.phone)) {
                    AppField(
                        value = phone,
                        onValueChange = { phone = PhoneInput.digits(it) },
                        visual = PhoneGrouping,
                        placeholder = "599 12 34 56",
                        bad = phoneBad,
                        keyboard = KeyboardOptions(keyboardType = KeyboardType.Phone, imeAction = if (step == Step.Password) ImeAction.Next else ImeAction.Done),
                        actions = KeyboardActions(onDone = { submit() }),
                        leading = {
                            GeorgiaFlag()
                            AppText("+995", appFont(TextRole.Body, FontWeight.SemiBold))
                            Box(Modifier.width(1.dp).height(22.dp).background(AppColors.Hairline))
                        },
                    )
                }
                if (step == Step.Password) {
                    Labeled(app.text(CopyKey.password)) {
                        AppField(
                            value = password,
                            onValueChange = { password = it },
                            placeholder = app.text(CopyKey.password),
                            bad = passwordBad,
                            visual = if (showPassword) VisualTransformation.None else PasswordVisualTransformation(),
                            keyboard = KeyboardOptions(keyboardType = KeyboardType.Password, autoCorrectEnabled = false, imeAction = ImeAction.Done),
                            actions = KeyboardActions(onDone = { submit() }),
                            trailing = {
                                Box(
                                    Modifier
                                        .size(44.dp)
                                        .clip(CircleShape)
                                        .clickable(role = Role.Button) { showPassword = !showPassword }
                                        .semantics {
                                            contentDescription = if (showPassword) w.pick("პაროლის დამალვა", "Hide password", "Скрыть пароль")
                                            else w.pick("პაროლის ჩვენება", "Show password", "Показать пароль")
                                        },
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(
                                        if (showPassword) Icons.Outlined.VisibilityOff else Icons.Outlined.Visibility,
                                        contentDescription = null,
                                        tint = AppColors.Ink2,
                                    )
                                }
                            },
                        )
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s6)) {
                    Box(
                        Modifier
                            .size(44.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .clickable(role = Role.Checkbox) { agreed = !agreed }
                            .semantics {
                                contentDescription = w.consentSpoken
                                stateDescription = if (agreed) w.on else w.off
                            },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            if (agreed) Icons.Filled.CheckBox else Icons.Outlined.CheckBoxOutlineBlank,
                            contentDescription = null,
                            tint = if (consentBad) AppColors.Danger else if (agreed) AppColors.Navy else AppColors.Ink2,
                            modifier = Modifier.size(24.dp),
                        )
                    }
                    ConsentText(w.lang) {
                        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(Server.privacy)))
                    }
                }
            } else {
                Labeled(app.text(CopyKey.smsCode)) {
                    AppField(
                        value = code,
                        onValueChange = {
                            code = it.filter { c -> c.isDigit() }.take(6)
                            // The code pasted or filled in from the SMS: sign in without another tap.
                            if (code.length == 6 && !busy) submit()
                        },
                        placeholder = "000000",
                        bad = codeBad,
                        keyboard = KeyboardOptions(keyboardType = KeyboardType.NumberPassword, imeAction = ImeAction.Done),
                        actions = KeyboardActions(onDone = { submit() }),
                        textStyle = appFont(22, FontWeight.Bold),
                        align = TextAlign.Center,
                    )
                }
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
                    LaunchedEffect(resendAt) {
                        while (System.currentTimeMillis() < resendAt) {
                            now = System.currentTimeMillis()
                            delay(500)
                        }
                        now = System.currentTimeMillis()
                    }
                    val left = maxOf(0L, (resendAt - now + 999) / 1000).toInt()
                    LinkButton(
                        if (left > 0) w.resendIn(left) else w.resend,
                        enabled = left == 0 && !busy,
                        color = if (left > 0) AppColors.Muted else AppColors.Navy,
                    ) { resend() }
                    Spacer(Modifier.weight(1f))
                    LinkButton(w.changeNumber) { go(Step.Phone) }
                }
            }

            PrimaryButton(
                if (step == Step.Phone) w.pick("კოდის მიღება", "Get a code", "Получить код") else app.text(CopyKey.login),
                loading = busy,
                modifier = Modifier.bringIntoViewRequester(buttonInView),
            ) { submit() }

            if (step != Step.Code) {
                // SMS code or password, whichever the driver prefers.
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                    LinkButton(
                        if (step == Step.Phone) w.pick("პაროლით შესვლა", "Sign in with a password", "Войти по паролю")
                        else w.pick("SMS კოდით შესვლა", "Sign in with an SMS code", "Войти по SMS-коду"),
                    ) {
                        password = ""
                        go(if (step == Step.Phone) Step.Password else Step.Phone)
                    }
                }
            }

            if (step == Step.Phone) {
                AppText(
                    w.pick(
                        "შესვლა შეუძლია მძღოლს, რომლის ნომერიც კომპანიამ ავტოპარკში დაამატა.",
                        "Drivers whose number a company added to its fleet can sign in.",
                        "Войти может водитель, чей номер компания добавила в автопарк.",
                    ),
                    appFont(TextRole.Footnote),
                    color = AppColors.Muted,
                    align = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth().heightIn(min = 44.dp),
                )
            }
        }
    }
    }
    // With the keyboard up the form scrolls the logo upwards: the status bar keeps its own navy strip,
    // so the logo and the language button never run under the clock and battery.
    Box(Modifier.fillMaxWidth().windowInsetsTopHeight(WindowInsets.statusBars).background(AppColors.Navy))
    }
}

@Composable
private fun LanguageMenu(app: AppModel) {
    var open by rememberSaveable { mutableStateOf(false) }
    Box {
        Row(
            Modifier
                .heightIn(min = 44.dp)
                .clip(CircleShape)
                .border(1.dp, Color.White.copy(alpha = 0.3f), CircleShape)
                .clickable(role = Role.DropdownList) { open = true }
                .padding(horizontal = Space.s12)
                .semantics { contentDescription = app.text(CopyKey.language) },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(Space.s4),
        ) {
            Icon(Icons.Outlined.Language, contentDescription = null, tint = Color.White, modifier = Modifier.size(18.dp))
            AppText(app.lang.uppercase(), appFont(TextRole.Footnote, FontWeight.SemiBold), color = Color.White)
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }, containerColor = AppColors.Surface) {
            listOf("ka" to "ქართული", "en" to "English", "ru" to "Русский").forEach { (code, name) ->
                DropdownMenuItem(
                    text = { Text(name, style = appFont(TextRole.Body), color = AppColors.Ink) },
                    trailingIcon = { if (app.lang == code) Icon(Icons.Outlined.Check, contentDescription = null, tint = AppColors.Navy) },
                    onClick = {
                        app.setLanguage(code)
                        open = false
                    },
                )
            }
        }
    }
}

@Composable
private fun LoginTag(icon: androidx.compose.ui.graphics.vector.ImageVector, title: String) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Icon(icon, contentDescription = null, tint = AppColors.Mint, modifier = Modifier.size(16.dp))
        AppText(title, appFont(13), color = AppColors.Mint)
    }
}

@Composable
private fun ConsentText(lang: String, openPolicy: () -> Unit) {
    val w = ge.autopass.app.i18n.Words(lang)
    // "I agree to the [privacy policy]": the bracketed part is the link.
    val raw = w.consent("#")
    val start = raw.indexOf('[')
    val end = raw.indexOf("](")
    val text = buildAnnotatedString {
        append(raw.substring(0, start))
        withStyle(SpanStyle(color = AppColors.Navy, fontWeight = FontWeight.SemiBold, textDecoration = TextDecoration.Underline)) {
            append(raw.substring(start + 1, end))
        }
        append(raw.substring(raw.indexOf(')', end) + 1))
    }
    Text(
        text,
        style = appFont(TextRole.Subheadline),
        color = AppColors.Ink2,
        modifier = Modifier.clip(RoundedCornerShape(6.dp)).clickable(role = Role.Button, onClick = openPolicy).padding(vertical = 8.dp),
    )
}

/** The Georgian flag drawn in code, as on iOS. */
@Composable
internal fun GeorgiaFlag() {
    val shape = RoundedCornerShape(3.dp)
    Canvas(
        Modifier
            .size(width = 28.dp, height = 20.dp)
            .clip(shape)
            .border(1.dp, AppColors.Hairline, shape),
    ) {
        val red = Color(0xFFFF0000)
        drawRect(Color.White)
        val bar = size.height * 0.16f
        drawRect(red, Offset((size.width - bar) / 2, 0f), Size(bar, size.height))
        drawRect(red, Offset(0f, (size.height - bar) / 2), Size(size.width, bar))
        val arm = size.height * 0.11f
        val thick = size.height * 0.04f
        listOf(0.22f to 0.25f, 0.78f to 0.25f, 0.22f to 0.75f, 0.78f to 0.75f).forEach { (x, y) ->
            val cx = size.width * x
            val cy = size.height * y
            drawRect(red, Offset(cx - thick / 2, cy - arm), Size(thick, arm * 2))
            drawRect(red, Offset(cx - arm, cy - thick / 2), Size(arm * 2, thick))
        }
    }
}
