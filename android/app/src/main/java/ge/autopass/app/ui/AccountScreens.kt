package ge.autopass.app.ui

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AccessTime
import androidx.compose.material.icons.outlined.Email
import androidx.compose.material.icons.outlined.KeyboardArrowDown
import androidx.compose.material.icons.outlined.KeyboardArrowUp
import androidx.compose.material.icons.outlined.Language
import androidx.compose.material.icons.outlined.Phone
import androidx.compose.material.icons.outlined.Place
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.core.app.NotificationManagerCompat
import ge.autopass.app.AppModel
import ge.autopass.app.ContactInfo
import ge.autopass.app.FaqItem
import ge.autopass.app.confirmEmail
import ge.autopass.app.confirmPhoneChange
import ge.autopass.app.data.ApiClient
import ge.autopass.app.data.ApiError
import ge.autopass.app.data.PhoneInput
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.i18n.spokenPhone
import ge.autopass.app.loadContacts
import ge.autopass.app.loadFaq
import ge.autopass.app.requestEmail
import ge.autopass.app.requestPhoneChange
import ge.autopass.app.saveProfile
import ge.autopass.app.savePushSettings
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import ge.autopass.app.ui.theme.card
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch

/** Name, surname and sex. */
@Composable
fun ProfileEditScreen(app: AppModel) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf(app.user?.name ?: "") }
    var surname by remember { mutableStateOf(app.user?.surname ?: "") }
    var sex by remember { mutableStateOf(app.user?.sex ?: "") }
    var error by remember { mutableStateOf("") }
    var notice by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }

    PushedScreen(title = w.personalData) {
        Labeled(app.text(CopyKey.firstName)) { AppField(name, { name = it }) }
        Labeled(app.text(CopyKey.surname)) { AppField(surname, { surname = it }) }
        Labeled(app.text(CopyKey.sex)) {
            Row(horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                Chip(app.text(CopyKey.male), selected = sex == "male") { sex = "male" }
                Chip(app.text(CopyKey.female), selected = sex == "female") { sex = "female" }
            }
        }
        if (notice.isNotEmpty()) Note(notice)
        if (error.isNotEmpty()) Note(error, bad = true)
        PrimaryButton(app.text(CopyKey.save), Modifier.padding(top = Space.s8), loading = busy) {
            // The server keeps a name it has and refuses an empty one: say so instead of a "saved" over the old name.
            val cleared = listOf(name to (app.user?.name ?: ""), surname to (app.user?.surname ?: "")).any { (typed, saved) -> typed.isBlank() && saved.isNotBlank() }
            if (cleared) { notice = ""; error = w.nameRequired; return@PrimaryButton }
            busy = true
            scope.launch {
                try {
                    app.saveProfile(name.trim(), surname.trim(), sex)
                    notice = app.text(CopyKey.saved)
                    error = ""
                } catch (e: Exception) {
                    notice = ""
                    error = app.describe(e)
                }
                busy = false
            }
        }
    }
}

/** The three push switches the server keeps, plus the system permission they depend on. */
@Composable
fun NotificationSettingsScreen(app: AppModel) {
    val w = app.words
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val user = app.user
    var values by remember { mutableStateOf(listOf(user?.pushBooking ?: true, user?.pushRenewal ?: true, user?.pushPromo ?: true)) }
    var saved by remember { mutableStateOf(values) }
    var saving by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    val allowed = remember { NotificationManagerCompat.from(context).areNotificationsEnabled() }

    fun set(index: Int, on: Boolean) {
        // One save at a time, so two quick taps can't race and leave the server on the older answer.
        if (saving) return
        val next = values.toMutableList().also { it[index] = on }
        values = next
        saving = true
        scope.launch {
            try {
                app.savePushSettings(next[0], next[1], next[2])
                saved = next
                error = ""
            } catch (e: Exception) {
                error = app.describe(e)
                // Show what the server kept, not the tap that failed.
                values = saved
            }
            saving = false
        }
    }

    PushedScreen(title = w.notifications) {
        if (!allowed) {
            Note(w.pushBlocked, bad = true)
            GhostButton(w.openSettings) {
                val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                try { context.startActivity(intent) } catch (_: ActivityNotFoundException) {}
            }
        }
        Column(Modifier.fillMaxWidth().card(Radius.list)) {
            val rows = listOf(w.pushBooking to w.pushBookingHint, w.pushRenewal to w.pushRenewalHint, w.pushPromo to w.pushPromoHint)
            rows.forEachIndexed { index, (title, hint) ->
                Row(
                    Modifier.fillMaxWidth().heightIn(min = Space.row).clickable(enabled = !saving, role = Role.Switch) { set(index, !values[index]) }
                        .padding(horizontal = Space.s16, vertical = Space.s12)
                        .semantics(mergeDescendants = true) {},
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(Space.s12),
                ) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        AppText(title, Type.bodyStrong())
                        AppText(hint, Type.secondary(), color = AppColors.Muted)
                    }
                    Switch(
                        checked = values[index],
                        onCheckedChange = null,
                        enabled = !saving,
                        colors = SwitchDefaults.colors(checkedTrackColor = AppColors.Navy, checkedThumbColor = AppColors.Surface),
                    )
                }
                if (index < rows.lastIndex) HorizontalDivider(Modifier.padding(start = Space.s16), color = AppColors.Hairline)
            }
        }
        if (error.isNotEmpty()) Note(error, bad = true)
    }
}

@Composable
private fun PhoneEntry(value: String, onChange: (String) -> Unit, placeholder: String) {
    AppField(
        value, { onChange(PhoneInput.digits(it)) },
        visual = PhoneGrouping,
        placeholder = placeholder,
        keyboard = KeyboardOptions(keyboardType = KeyboardType.Phone, imeAction = ImeAction.Done),
        leading = {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s6)) {
                GeorgiaFlag()
                AppText("+995", Type.bodyStrong())
            }
        },
    )
}

@Composable
private fun CodeEntry(value: String, onChange: (String) -> Unit, length: Int = 6) {
    AppField(value, { v -> onChange(v.filter { it.isDigit() }.take(length)) }, placeholder = "••••••", keyboard = KeyboardOptions(keyboardType = KeyboardType.NumberPassword, imeAction = ImeAction.Done))
}

/** New phone number: SMS to the new number, then the 6-digit code. */
@Composable
fun ChangePhoneScreen(app: AppModel) {
    val w = app.words
    val nav = LocalNav.current
    val scope = rememberCoroutineScope()
    var phone by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    var tempCode by remember { mutableStateOf("") }
    var sentTo by remember { mutableStateOf("") }
    var notice by remember { mutableStateOf("") }
    var error by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }

    PushedScreen(title = w.changePhone) {
        app.user?.phone?.takeIf { it.isNotEmpty() }?.let { AppText(w.currentPhone(spokenPhone(it)), Type.secondary(), color = AppColors.Muted) }
        if (tempCode.isEmpty()) {
            Labeled(w.newPhone) { PhoneEntry(phone, { phone = it }, "5XX XX XX XX") }
            if (error.isNotEmpty()) Note(error, bad = true)
            PrimaryButton(app.text(CopyKey.next), loading = busy) {
                val formatted = PhoneInput.api(phone)
                if (formatted == null) { error = app.text(CopyKey.invalidPhone); return@PrimaryButton }
                busy = true
                scope.launch {
                    try {
                        val (temp, simulated) = app.requestPhoneChange(formatted)
                        tempCode = temp
                        sentTo = formatted
                        notice = if (simulated) app.text(CopyKey.testSms) else app.text(CopyKey.smsHint)
                        error = ""
                    } catch (e: Exception) { error = app.describe(e) }
                    busy = false
                }
            }
        } else {
            Labeled(app.text(CopyKey.smsCode)) { CodeEntry(code, { code = it }) }
            if (notice.isNotEmpty()) Note(notice)
            if (error.isNotEmpty()) Note(error, bad = true)
            PrimaryButton(app.text(CopyKey.save), loading = busy) {
                if (code.length != 6) { error = app.text(CopyKey.smsCode); return@PrimaryButton }
                busy = true
                scope.launch {
                    try {
                        app.confirmPhoneChange(sentTo, tempCode, code)
                        nav.pop()
                    } catch (e: Exception) { error = app.describe(e) }
                    busy = false
                }
            }
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                LinkButton(w.otherNumber) { tempCode = ""; code = ""; error = "" }
            }
        }
    }
}

/** E-mail with a code sent to it; a verified address shows a tag. */
@Composable
fun EmailScreen(app: AppModel) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var email by remember { mutableStateOf(app.user?.email ?: "") }
    var code by remember { mutableStateOf("") }
    var sent by remember { mutableStateOf(false) }
    var notice by remember { mutableStateOf("") }
    var error by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }

    fun send() {
        val value = email.trim()
        if (!value.contains("@") || !value.contains(".")) { error = w.badEmail; return }
        busy = true
        scope.launch {
            try {
                app.requestEmail(value)
                sent = true
                notice = w.emailSent(value)
                error = ""
            } catch (e: Exception) { error = app.describe(e) }
            busy = false
        }
    }

    PushedScreen(title = w.email) {
        app.user?.email?.takeIf { it.isNotEmpty() }?.let { current ->
            val verified = app.user?.emailVerified == true
            Row(Modifier.semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s8)) {
                AppText(current, Type.bodyStrong(), modifier = Modifier.weight(1f))
                Tag(if (verified) w.verified else w.notVerified, if (verified) TagKind.Ok else TagKind.Warn)
            }
        }
        if (sent) {
            Labeled(w.emailCode) { CodeEntry(code, { code = it }, 8) }
            if (notice.isNotEmpty()) Note(notice)
            if (error.isNotEmpty()) Note(error, bad = true)
            PrimaryButton(w.confirm, loading = busy) {
                if (code.isBlank()) { error = w.emailCode; return@PrimaryButton }
                busy = true
                scope.launch {
                    try {
                        app.confirmEmail(code.trim())
                        sent = false
                        code = ""
                        notice = w.emailVerified
                        error = ""
                    } catch (e: Exception) { error = app.describe(e) }
                    busy = false
                }
            }
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { LinkButton(w.resend, enabled = !busy) { send() } }
        } else {
            Labeled(w.email) {
                AppField(email, { email = it }, keyboard = KeyboardOptions(keyboardType = KeyboardType.Email, autoCorrectEnabled = false, imeAction = ImeAction.Done))
            }
            if (notice.isNotEmpty()) Note(notice)
            if (error.isNotEmpty()) Note(error, bad = true)
            PrimaryButton(w.sendCode, loading = busy) { send() }
        }
    }
}

/** Profile > Set a password / Change password (2026-12-26), twin of the iOS PasswordView. The password is optional:
 *  the SMS code always works. A code to the account's own number confirms it; the other devices are signed out,
 *  this one gets a fresh session and stays signed in. */
@Composable
fun PasswordScreen(app: AppModel) {
    val w = app.words
    val nav = LocalNav.current
    val scope = rememberCoroutineScope()
    var tempCode by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var repeat by remember { mutableStateOf("") }
    var notice by remember { mutableStateOf("") }
    var error by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }

    fun run(work: suspend () -> Unit) {
        busy = true
        scope.launch {
            try { work(); error = "" } catch (e: Exception) { error = app.describe(e) }
            busy = false
        }
    }
    fun send() = run {
        val json = ApiClient.send("password/code", "POST")
        val temp = json.string("temp_code")
        if (temp.isNullOrEmpty()) throw ApiError.Server(json.failureText ?: app.text(CopyKey.errorGeneric))
        tempCode = temp
        code = ""
        notice = if (json.string("delivery") == "simulated") app.text(CopyKey.testSms) else app.text(CopyKey.smsHint)
    }
    val passwordKeys = KeyboardOptions(keyboardType = KeyboardType.Password, autoCorrectEnabled = false, imeAction = ImeAction.Next)

    PushedScreen(title = passwordTitle(app.user?.hasPassword == true, w)) {
        if (tempCode.isEmpty()) {
            val phone = spokenPhone(app.user?.phone ?: "")
            AppText(
                w.pick(
                    "პაროლით შესვლა სურვილისამებრია: SMS კოდით შესვლა ისევ იმუშავებს. დასადასტურებლად კოდს გამოგიგზავნით ნომერზე $phone.",
                    "A password is optional: signing in with an SMS code keeps working. To confirm, we'll text a code to $phone.",
                    "Пароль необязателен: вход по SMS-коду продолжит работать. Для подтверждения отправим код на $phone.",
                ),
                Type.secondary(), color = AppColors.Muted,
            )
            if (error.isNotEmpty()) Note(error, bad = true)
            PrimaryButton(w.sendCode, loading = busy) { send() }
        } else {
            Labeled(app.text(CopyKey.smsCode)) { CodeEntry(code, { code = it }) }
            Labeled(w.newPassword) { AppField(password, { password = it }, keyboard = passwordKeys, visual = PasswordVisualTransformation()) }
            Labeled(w.repeatPassword) {
                AppField(repeat, { repeat = it }, keyboard = passwordKeys.copy(imeAction = ImeAction.Done), visual = PasswordVisualTransformation())
            }
            AppText(
                w.pick("მინიმუმ $PASSWORD_MIN სიმბოლო", "At least $PASSWORD_MIN characters", "Не меньше $PASSWORD_MIN символов"),
                appFont(TextRole.Footnote), color = AppColors.Muted,
            )
            if (notice.isNotEmpty() && error.isEmpty()) Note(notice)
            if (error.isNotEmpty()) Note(error, bad = true)
            PrimaryButton(app.text(CopyKey.save), loading = busy) {
                when {
                    code.length != 6 -> error = w.enterFullCode
                    password.length < PASSWORD_MIN -> error = app.text(CopyKey.shortPassword)
                    password != repeat -> error = w.passwordsDiffer
                    else -> run {
                        val json = ApiClient.send("password", "POST", mapOf("temp_code" to tempCode, "code" to code, "password" to password))
                        app.passwordSet(json)
                        nav.pop()
                    }
                }
            }
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { LinkButton(w.resend, enabled = !busy) { send() } }
        }
    }
}

const val PASSWORD_MIN = 8

fun passwordTitle(hasPassword: Boolean, w: ge.autopass.app.i18n.Words): String =
    if (hasPassword) w.changePassword else w.pick("პაროლის დაყენება", "Set a password", "Задать пароль")

/** Questions and contacts the admin edits under Site → App content. */
@Composable
fun HelpScreen(app: AppModel) {
    val w = app.words
    val context = LocalContext.current
    var faq by remember { mutableStateOf<List<FaqItem>>(emptyList()) }
    var contacts by remember { mutableStateOf<ContactInfo?>(null) }
    var open by remember { mutableStateOf<Int?>(null) }
    var loading by remember { mutableStateOf(true) }
    var error by remember { mutableStateOf("") }

    LaunchedEffect(Unit) {
        // Apart: the support contacts matter most exactly when something else (like the FAQ) fails.
        coroutineScope {
            val f = async { runCatching { app.loadFaq() } }
            val c = async { runCatching { app.loadContacts() } }
            val fr = f.await()
            val cr = c.await()
            fr.onSuccess { faq = it }
            cr.onSuccess { contacts = it }
            error = (fr.exceptionOrNull() ?: cr.exceptionOrNull())?.let { app.describe(it) } ?: ""
        }
        loading = false
    }

    PushedScreen(title = w.help) {
        contacts?.let { info ->
            val site = if (info.website.startsWith("http")) info.website else "https://${info.website}"
            val rows = listOf(
                Triple(Icons.Outlined.Phone, app.text(CopyKey.call), info.phone) to "tel:${info.phone.filter { it.isDigit() || it == '+' }}",
                Triple(Icons.Outlined.Email, w.email, info.email) to "mailto:${info.email}",
                Triple(Icons.Outlined.Language, w.website, info.website) to site,
                Triple(Icons.Outlined.Place, w.address, info.address) to null,
                Triple(Icons.Outlined.AccessTime, w.hours, info.hours) to null,
            ).filter { it.first.third.isNotEmpty() }
            ListGroup {
                rows.forEachIndexed { index, (row, url) ->
                    ListRow(row.first, row.second, row.third, showsChevron = url != null, showsDivider = index < rows.lastIndex) {
                        if (url != null) {
                            val action = if (url.startsWith("tel:")) Intent.ACTION_DIAL else Intent.ACTION_VIEW
                            try { context.startActivity(Intent(action, Uri.parse(url))) } catch (_: ActivityNotFoundException) {}
                        }
                    }
                }
            }
        }
        if (faq.isNotEmpty()) {
            SectionHeader(w.faq, Modifier.padding(top = Space.s8))
            Column(Modifier.fillMaxWidth().card(Radius.list)) {
                faq.forEachIndexed { index, item ->
                    Column(
                        Modifier.fillMaxWidth().clickable { open = if (open == item.id) null else item.id }.padding(horizontal = Space.s16, vertical = Space.s8),
                        verticalArrangement = Arrangement.spacedBy(Space.s8),
                    ) {
                        Row(Modifier.heightIn(min = 44.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
                            AppText(item.question, Type.bodyStrong(), modifier = Modifier.weight(1f))
                            Icon(if (open == item.id) Icons.Outlined.KeyboardArrowUp else Icons.Outlined.KeyboardArrowDown, contentDescription = null, tint = AppColors.Muted)
                        }
                        if (open == item.id) AppText(item.answer, Type.secondary(), color = AppColors.Ink2)
                    }
                    if (index < faq.lastIndex) HorizontalDivider(Modifier.padding(start = Space.s16), color = AppColors.Hairline)
                }
            }
        }
        if (loading && faq.isEmpty() && contacts == null) {
            Box(Modifier.fillMaxWidth().padding(top = Space.s28), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = AppColors.Navy) }
        }
        if (error.isNotEmpty()) Note(error, bad = true)
    }
}
