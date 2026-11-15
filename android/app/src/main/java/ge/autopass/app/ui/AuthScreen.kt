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
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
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
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material.icons.outlined.VisibilityOff
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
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
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import ge.autopass.app.AppModel
import ge.autopass.app.data.ApiClient
import ge.autopass.app.data.ApiError
import ge.autopass.app.data.PhoneInput
import ge.autopass.app.data.Referral
import ge.autopass.app.data.Server
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.appFont
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

enum class Step { Login, RegisterPhone, RegisterCode, RegisterPassword, ResetPhone, ResetCode, ResetPassword }

/** Sign in, register with an SMS code, and reset the password: the same three flows as the iOS AuthView. */
@Composable
fun AuthScreen(app: AppModel, pendingInvite: String?, start: Step = Step.Login) {
    val w = app.words
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    val context = LocalContext.current

    var step by rememberSaveable { mutableStateOf(start) }
    var phone by rememberSaveable { mutableStateOf("") }
    var password by rememberSaveable { mutableStateOf("") }
    var repeatPassword by rememberSaveable { mutableStateOf("") }
    var agreed by rememberSaveable { mutableStateOf(false) }
    var resendAt by rememberSaveable { mutableLongStateOf(0L) }
    var code by rememberSaveable { mutableStateOf("") }
    var tempCode by rememberSaveable { mutableStateOf("") }
    var setupToken by rememberSaveable { mutableStateOf("") }
    var notice by rememberSaveable { mutableStateOf("") }
    var error by rememberSaveable { mutableStateOf("") }
    // Not saveable: a recreation cancels the request, and a restored true would leave the spinner forever.
    var busy by remember { mutableStateOf(false) }
    var showPassword by rememberSaveable { mutableStateOf(false) }
    var inviteCode by rememberSaveable { mutableStateOf(Referral.code ?: "") }

    // An invite link opened while this screen is up.
    LaunchedEffect(pendingInvite) { if (pendingInvite != null) inviteCode = pendingInvite }

    fun go(next: Step) {
        step = next; error = ""; notice = ""; code = ""; password = ""; repeatPassword = ""
    }

    fun shown(thrown: Throwable): String {
        if (thrown == ApiError.Network) return app.text(CopyKey.network)
        if (thrown == ApiError.ResetRequired) return app.text(CopyKey.resetRequired)
        if (step != Step.Login) return app.describe(thrown)
        // 401 is the server's answer to a wrong phone or password; its own text comes in Russian only.
        if (thrown is ApiError.Rejected) return app.text(CopyKey.badLogin)
        val text = app.describe(thrown)
        val raw = text.lowercase()
        if (raw.contains("6") && (raw.contains("парол") || raw.contains("password") || raw.contains("პაროლ"))) return app.text(CopyKey.shortPassword)
        return text
    }

    suspend fun sendCode(path: String, next: Step) {
        val formatted = PhoneInput.api(phone) ?: run { error = app.text(CopyKey.invalidPhone); return }
        val body = mutableMapOf<String, Any?>("phone" to formatted)
        if (path == "register" && inviteCode.length == 5) body["code"] = inviteCode
        val json = ApiClient.send(path, "POST", body, authorized = false)
        tempCode = json.string("temp_code") ?: ""
        if (tempCode.isEmpty()) throw ApiError.Server(json.failureText ?: app.text(CopyKey.errorGeneric))
        notice = if (json.string("delivery") == "simulated") app.text(CopyKey.testSms) else app.text(CopyKey.smsHint)
        resendAt = System.currentTimeMillis() + 60_000
        step = next
        error = ""
    }

    suspend fun verify(path: String, next: Step) {
        if (code.length != 6 || !code.all { it.isDigit() }) { error = app.text(CopyKey.smsCode); return }
        val json = ApiClient.send(path, "POST", mapOf("temp_code" to tempCode, "code" to code), authorized = false)
        setupToken = json.string("setup_token") ?: ""
        if (setupToken.length < 20) throw ApiError.Server(json.failureText ?: app.text(CopyKey.errorGeneric))
        step = next; notice = ""; error = ""
    }

    fun submit() {
        if (busy) return
        error = ""
        focus.clearFocus()
        scope.launch {
            busy = true
            try {
                when (step) {
                    Step.Login -> {
                        val formatted = PhoneInput.api(phone) ?: run { error = app.text(CopyKey.invalidPhone); return@launch }
                        if (password.length < 6) { error = app.text(CopyKey.shortPassword); return@launch }
                        app.login(formatted, password)
                    }
                    Step.RegisterPhone -> {
                        if (!agreed) { error = w.consentNeeded; return@launch }
                        sendCode("register", Step.RegisterCode)
                    }
                    Step.RegisterCode -> verify("register/verify", Step.RegisterPassword)
                    Step.RegisterPassword -> {
                        if (password.length < 6) { error = app.text(CopyKey.shortPassword); return@launch }
                        if (password != repeatPassword) { error = w.passwordsDiffer; return@launch }
                        app.finishRegistration(setupToken, password)
                        Referral.clear()
                    }
                    Step.ResetPhone -> sendCode("change_password", Step.ResetCode)
                    Step.ResetCode -> verify("change_password/verify", Step.ResetPassword)
                    Step.ResetPassword -> {
                        if (password.length < 6) { error = app.text(CopyKey.shortPassword); return@launch }
                        if (password != repeatPassword) { error = w.passwordsDiffer; return@launch }
                        ApiClient.send(
                            "change_password/verify_submit",
                            "POST",
                            mapOf("setup_token" to setupToken, "password" to password),
                            authorized = false,
                        )
                        go(Step.Login)
                        notice = app.text(CopyKey.passwordChanged)
                    }
                }
            } catch (thrown: Exception) {
                if (thrown == ApiError.ResetRequired) step = Step.ResetPhone
                error = shown(thrown)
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
                sendCode(if (step == Step.RegisterCode) "register" else "change_password", step)
            } catch (thrown: Exception) {
                error = shown(thrown)
            } finally {
                busy = false
            }
        }
    }

    val phoneBad = error == app.text(CopyKey.invalidPhone)
    val passwordBad = error == app.text(CopyKey.shortPassword)
    val codeBad = error == app.text(CopyKey.smsCode)
    val repeatBad = error == w.passwordsDiffer
    val consentBad = error == w.consentNeeded

    val mintLabel = when (step) {
        Step.Login -> "AUTOPASS · ${app.text(CopyKey.login)}"
        Step.RegisterPhone -> "${app.text(CopyKey.register)} · 1/3"
        Step.RegisterCode -> "${app.text(CopyKey.register)} · 2/3"
        Step.RegisterPassword -> "${app.text(CopyKey.register)} · 3/3"
        else -> "AUTOPASS · ${w.pick("აღდგენა", "Reset", "Восстановление")}"
    }
    val title = when (step) {
        Step.Login -> app.text(CopyKey.welcome)
        Step.RegisterPhone, Step.RegisterCode, Step.RegisterPassword -> app.text(CopyKey.register)
        else -> app.text(CopyKey.forgot)
    }
    val subline = when (step) {
        Step.Login -> app.text(CopyKey.welcomeSub)
        Step.RegisterCode, Step.ResetCode -> app.text(CopyKey.smsHint)
        else -> ""
    }
    val actionTitle = when (step) {
        Step.Login -> app.text(CopyKey.login)
        Step.RegisterPassword, Step.ResetPassword -> app.text(CopyKey.save)
        else -> app.text(CopyKey.next)
    }

    // System back walks the steps back to sign-in instead of closing the app.
    androidx.activity.compose.BackHandler(enabled = step != Step.Login) {
        go(
            when (step) {
                Step.RegisterCode -> Step.RegisterPhone
                Step.ResetCode -> Step.ResetPhone
                else -> Step.Login
            },
        )
    }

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
            verticalArrangement = Arrangement.spacedBy(if (step == Step.Login) 28.dp else Space.s16),
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
                AutopassLogo(onNavy = true, modifier = Modifier.height(88.dp))
                Spacer(Modifier.weight(1f))
                LanguageMenu(app)
            }
            if (step != Step.Login) {
                AppText(mintLabel, appFont(13, FontWeight.SemiBold), color = AppColors.Mint, modifier = Modifier.padding(top = Space.s8))
            }
            AppText(
                if (step == Step.Login) w.pick("კეთილი იყოს\nთქვენი მობრძანება", "Welcome\nto Autopass", "Добро\nпожаловать") else title,
                appFont(if (step == Step.Login) 32 else 34, FontWeight.SemiBold).copy(lineHeight = if (step == Step.Login) 40.sp else 40.sp),
                color = Color.White,
            )
            if (step == Step.Login) {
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
                if (subline.isNotEmpty()) AppText(subline, appFont(TextRole.Subheadline), color = AppColors.OnNavyMuted)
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
            if (error.isNotEmpty()) Banner(error, bad = true)
            if (notice.isNotEmpty()) Banner(notice, bad = false)

            if (step == Step.Login || step == Step.RegisterPhone || step == Step.ResetPhone) {
                Labeled(app.text(CopyKey.phone)) {
                    AppField(
                        value = phone,
                        onValueChange = { phone = PhoneInput.digits(it) },
                        visual = PhoneGrouping,
                        placeholder = "599 12 34 56",
                        bad = phoneBad,
                        keyboard = KeyboardOptions(keyboardType = KeyboardType.Phone, imeAction = ImeAction.Next),
                        leading = {
                            GeorgiaFlag()
                            AppText("+995", appFont(TextRole.Body, FontWeight.SemiBold))
                            Box(Modifier.width(1.dp).height(22.dp).background(AppColors.Hairline))
                        },
                    )
                }
            }
            if (step == Step.Login || step == Step.RegisterPassword || step == Step.ResetPassword) {
                Labeled(app.text(CopyKey.password)) {
                    PasswordField(
                        value = password,
                        onValueChange = { password = it },
                        placeholder = app.text(CopyKey.password),
                        visible = showPassword,
                        bad = passwordBad,
                        onToggle = { showPassword = !showPassword },
                        toggleLabel = if (showPassword) w.pick("პაროლის დამალვა", "Hide password", "Скрыть пароль") else w.pick("პაროლის ჩვენება", "Show password", "Показать пароль"),
                        done = step == Step.Login,
                        onDone = { submit() },
                    )
                    if (step != Step.Login) {
                        AppText(w.pick("მინიმუმ 6 სიმბოლო", "At least 6 characters", "Не меньше 6 символов"), appFont(TextRole.Footnote), color = if (passwordBad) AppColors.Danger else AppColors.Muted)
                    }
                }
            }
            if (step == Step.RegisterPassword || step == Step.ResetPassword) {
                Labeled(w.repeatPassword) {
                    PasswordField(
                        value = repeatPassword,
                        onValueChange = { repeatPassword = it },
                        placeholder = w.repeatPassword,
                        visible = showPassword,
                        bad = repeatBad,
                        onToggle = null,
                        toggleLabel = "",
                        done = true,
                        onDone = { submit() },
                    )
                }
            }
            if (step == Step.RegisterCode || step == Step.ResetCode) {
                Labeled(app.text(CopyKey.smsCode)) {
                    AppField(
                        value = code,
                        onValueChange = { code = it.filter { c -> c.isDigit() }.take(6) },
                        placeholder = "000000",
                        bad = codeBad,
                        keyboard = KeyboardOptions(keyboardType = KeyboardType.NumberPassword, imeAction = ImeAction.Done),
                        actions = KeyboardActions(onDone = { submit() }),
                        textStyle = appFont(22, FontWeight.Bold),
                        align = TextAlign.Center,
                    )
                }
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    var now by androidx.compose.runtime.remember { mutableLongStateOf(System.currentTimeMillis()) }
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
                    LinkButton(w.changeNumber) { go(if (step == Step.RegisterCode) Step.RegisterPhone else Step.ResetPhone) }
                }
            }
            if (step == Step.RegisterPhone) {
                Labeled(w.inviteCode) {
                    AppField(
                        value = inviteCode,
                        onValueChange = { inviteCode = it.uppercase().filter { c -> c.isLetterOrDigit() && c.code < 128 }.take(5) },
                        placeholder = w.inviteCodeHint,
                        keyboard = KeyboardOptions(capitalization = KeyboardCapitalization.Characters, keyboardType = KeyboardType.Ascii, autoCorrectEnabled = false),
                    )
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
            }

            PrimaryButton(actionTitle, loading = busy) { submit() }

            if (step == Step.Login) {
                Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(Space.s4)) {
                    LinkButton(app.text(CopyKey.forgot)) { go(Step.ResetPhone) }
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s6)) {
                        AppText(app.text(CopyKey.noAccount), appFont(TextRole.Subheadline), color = AppColors.Muted)
                        LinkButton(app.text(CopyKey.register)) { go(Step.RegisterPhone) }
                    }
                }
            } else {
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                    LinkButton(app.text(CopyKey.login)) { go(Step.Login) }
                }
            }
        }
    }
    }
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
private fun PasswordField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    visible: Boolean,
    bad: Boolean,
    onToggle: (() -> Unit)?,
    toggleLabel: String,
    done: Boolean,
    onDone: () -> Unit,
) {
    AppField(
        value = value,
        onValueChange = onValueChange,
        placeholder = placeholder,
        bad = bad,
        // Password keyboards on Android are Latin, which is what the iOS LatinPasswordField forces.
        keyboard = KeyboardOptions(
            keyboardType = if (visible) KeyboardType.Ascii else KeyboardType.Password,
            autoCorrectEnabled = false,
            imeAction = if (done) ImeAction.Done else ImeAction.Next,
        ),
        actions = KeyboardActions(onDone = { onDone() }),
        visual = if (visible) VisualTransformation.None else PasswordVisualTransformation(),
        trailing = if (onToggle != null) {
            {
                IconButton(onClick = onToggle, modifier = Modifier.semantics { contentDescription = toggleLabel }) {
                    Icon(if (visible) Icons.Outlined.VisibilityOff else Icons.Outlined.Visibility, contentDescription = null, tint = AppColors.Ink2)
                }
            }
        } else null,
    )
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
