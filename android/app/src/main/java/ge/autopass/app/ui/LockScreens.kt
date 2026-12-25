package ge.autopass.app.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.Backspace
import androidx.compose.material.icons.outlined.Fingerprint
import androidx.compose.material.icons.outlined.LockOpen
import androidx.compose.material.icons.outlined.Pin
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.fragment.app.FragmentActivity
import ge.autopass.app.AppModel
import ge.autopass.app.data.AppLock
import ge.autopass.app.i18n.Words
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import ge.autopass.app.ui.theme.heroBackground
import kotlinx.coroutines.launch

/** Quick unlock screens (2026-12-18), twins of the iOS LockView, QuickUnlockSetupView and QuickUnlockSettingsView. */

private fun Words.openApp() = pick("Autopass-ის გახსნა", "Open Autopass", "Открыть Autopass")
private fun Words.usePin() = pick("PIN-ით შესვლა", "Use PIN", "Войти по PIN")
private fun Words.fingerprint() = pick("თითის ანაბეჭდი", "Fingerprint", "Отпечаток пальца")

@Composable
private fun biometricsAvailable(): Boolean {
    if (LocalInspectionMode.current) return false
    val context = LocalContext.current
    return remember { AppLock.biometricsAvailable(context) }
}

@Composable
private fun activity(): FragmentActivity? = LocalContext.current as? FragmentActivity

@Composable
fun PinDots(count: Int) {
    Row(horizontalArrangement = Arrangement.spacedBy(18.dp), modifier = Modifier.semantics { contentDescription = "$count / ${AppLock.PIN_LENGTH}" }) {
        repeat(AppLock.PIN_LENGTH) { index ->
            Box(Modifier.size(14.dp).background(if (index < count) AppColors.Mint else Color.White.copy(alpha = 0.25f), CircleShape))
        }
    }
}

@Composable
fun PinPad(pin: String, onPin: (String) -> Unit, words: Words, showBiometrics: Boolean = false, onBiometrics: () -> Unit = {}, onFilled: (String) -> Unit) {
    val rows = listOf(listOf("1", "2", "3"), listOf("4", "5", "6"), listOf("7", "8", "9"), listOf("bio", "0", "del"))
    Column(verticalArrangement = Arrangement.spacedBy(14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        rows.forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(24.dp)) {
                row.forEach { key ->
                    val keyModifier = Modifier.size(76.dp).clip(CircleShape)
                    when (key) {
                        "bio" -> if (showBiometrics) {
                            Box(keyModifier.clickable(role = Role.Button, onClick = onBiometrics).semantics { contentDescription = words.fingerprint() }, contentAlignment = Alignment.Center) {
                                Icon(Icons.Outlined.Fingerprint, contentDescription = null, tint = AppColors.Surface, modifier = Modifier.size(34.dp))
                            }
                        } else {
                            Spacer(Modifier.size(76.dp))
                        }
                        "del" -> Box(
                            keyModifier.clickable(role = Role.Button) { if (pin.isNotEmpty()) onPin(pin.dropLast(1)) }
                                .semantics { contentDescription = words.pick("წაშლა", "Delete", "Удалить") },
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(Icons.AutoMirrored.Outlined.Backspace, contentDescription = null, tint = AppColors.Surface, modifier = Modifier.size(26.dp))
                        }
                        else -> Box(
                            keyModifier.background(Color.White.copy(alpha = 0.12f), CircleShape).clickable(role = Role.Button) {
                                if (pin.length < AppLock.PIN_LENGTH) {
                                    val next = pin + key
                                    onPin(next)
                                    if (next.length == AppLock.PIN_LENGTH) onFilled(next)
                                }
                            },
                            contentAlignment = Alignment.Center,
                        ) {
                            AppText(key, appFont(30, FontWeight.Medium), color = AppColors.Surface)
                        }
                    }
                }
            }
        }
    }
}

/** Navy full-screen backdrop shared by the lock and the PIN setup. */
@Composable
private fun NavyPanel(content: @Composable () -> Unit) {
    Box(
        Modifier.fillMaxSize().heroBackground().clickable(enabled = false) {}.windowInsetsPadding(WindowInsets.safeDrawing).padding(horizontal = 24.dp),
        contentAlignment = Alignment.Center,
    ) { content() }
}

/** Covers the app until the PIN or the fingerprint opens it. */
@Composable
fun LockScreen(app: AppModel) {
    val w = app.words
    val scope = rememberCoroutineScope()
    val activity = activity()
    var pin by remember { mutableStateOf("") }
    var error by remember { mutableStateOf("") }

    fun biometrics() {
        activity?.let { AppLock.unlockWithBiometrics(it, w.openApp(), w.usePin()) }
    }
    LaunchedEffect(Unit) {
        // The app was closed right after the fifth wrong PIN: sign out now.
        if (AppLock.exhausted) app.forceSignOut() else biometrics()
    }
    // Back leaves the app instead of slipping past the lock.
    BackHandler { activity?.moveTaskToBack(true) }

    NavyPanel {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(22.dp)) {
            AutopassLogo(onNavy = true, modifier = Modifier.heightIn(max = 56.dp))
            AppText(w.pick("შეიყვანეთ PIN", "Enter your PIN", "Введите PIN"), appFont(22, FontWeight.SemiBold), color = AppColors.Surface)
            PinDots(pin.length)
            AppText(error, Type.badge(), color = AppColors.Mint, align = TextAlign.Center, modifier = Modifier.heightIn(min = 20.dp))
            PinPad(pin, { pin = it }, w, showBiometrics = AppLock.biometricsOn, onBiometrics = { biometrics() }) { value ->
                pin = ""
                if (AppLock.check(value)) {
                    error = ""
                } else if (AppLock.exhausted) {
                    scope.launch { app.forceSignOut() }
                } else {
                    val left = AppLock.MAX_TRIES - AppLock.failures
                    error = w.pick("PIN არასწორია. დარჩა $left ცდა.", "Wrong PIN. $left tries left.", "Неверный PIN. Осталось попыток: $left.")
                }
            }
            LinkButton(w.pick("დაგავიწყდათ PIN? შედით თავიდან", "Forgot your PIN? Sign in again", "Забыли PIN? Войдите заново"), color = AppColors.OnNavyMuted) {
                scope.launch { app.forceSignOut() }
            }
        }
    }
}

/** Setting (or changing) the PIN, then the offer to turn on the fingerprint. */
@Composable
fun QuickUnlockSetup(app: AppModel, onDone: () -> Unit) {
    val w = app.words
    val activity = activity()
    val canBiometrics = biometricsAvailable()
    var stage by remember { mutableStateOf(0) } // 0 first PIN, 1 again, 2 fingerprint offer
    var first by remember { mutableStateOf("") }
    var pin by remember { mutableStateOf("") }
    var error by remember { mutableStateOf("") }

    BackHandler { AppLock.markOffered(); onDone() }

    NavyPanel {
        Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(22.dp)) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                LinkButton(w.pick("ახლა არა", "Not now", "Не сейчас"), color = AppColors.OnNavyMuted) { AppLock.markOffered(); onDone() }
            }
            Spacer(Modifier.weight(1f))
            if (stage == 2) {
                Icon(Icons.Outlined.Fingerprint, contentDescription = null, tint = AppColors.Mint, modifier = Modifier.size(64.dp))
                AppText(w.pick("ჩავრთოთ თითის ანაბეჭდი?", "Turn on fingerprint?", "Включить отпечаток пальца?"), appFont(22, FontWeight.SemiBold), color = AppColors.Surface, align = TextAlign.Center)
                AppText(
                    w.pick("აპი PIN-ის ნაცვლად თითით გაიხსნება.", "The app will open with your finger instead of the PIN.", "Приложение будет открываться пальцем вместо PIN."),
                    Type.secondary(), color = AppColors.OnNavyMuted, align = TextAlign.Center,
                )
                PrimaryButton(w.pick("ჩართვა", "Turn on", "Включить")) {
                    activity?.let { AppLock.enableBiometrics(it, w.openApp(), w.pick("ახლა არა", "Not now", "Не сейчас")) }
                    onDone()
                }
            } else {
                AppText(
                    if (stage == 0) w.pick("სწრაფი შესვლა: დააყენეთ 4-ნიშნა PIN", "Quick unlock: choose a 4-digit PIN", "Быстрый вход: задайте PIN из 4 цифр")
                    else w.pick("გაიმეორეთ PIN", "Enter the PIN again", "Повторите PIN"),
                    appFont(22, FontWeight.SemiBold), color = AppColors.Surface, align = TextAlign.Center,
                )
                PinDots(pin.length)
                AppText(error, Type.badge(), color = AppColors.Mint, align = TextAlign.Center, modifier = Modifier.heightIn(min = 20.dp))
                PinPad(pin, { pin = it }, w) { value ->
                    pin = ""
                    if (stage == 0) {
                        first = value; error = ""; stage = 1
                    } else if (value != first) {
                        first = ""
                        error = w.pick("PIN-ები არ ემთხვევა. სცადეთ თავიდან.", "The PINs don't match. Try again.", "PIN не совпадают. Попробуйте ещё раз.")
                        stage = 0
                    } else {
                        AppLock.setPin(value)
                        if (canBiometrics && !AppLock.biometricsOn) stage = 2 else onDone()
                    }
                }
            }
            Spacer(Modifier.weight(1f))
        }
    }
}

/** Profile > Quick unlock. */
@Composable
fun QuickUnlockSettingsScreen(app: AppModel) {
    val w = app.words
    val activity = activity()
    val canBiometrics = biometricsAvailable()
    var settingUp by remember { mutableStateOf(false) }

    if (settingUp) {
        Dialog(
            onDismissRequest = { settingUp = false },
            properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
        ) { QuickUnlockSetup(app) { settingUp = false } }
    }
    PushedScreen(title = quickUnlockTitle(w)) {
        AppText(
            w.pick(
                "PIN ან თითის ანაბეჭდი აპს ამ ტელეფონზე ხსნის. აპი იკეტება გახსნისას და როცა 5 წუთზე მეტი იყო ფონზე. PIN მხოლოდ ამ ტელეფონზე ინახება.",
                "A PIN or your fingerprint opens the app on this phone. The app locks when it starts and after 5 minutes in the background. The PIN stays on this phone.",
                "PIN или отпечаток пальца открывает приложение на этом телефоне. Оно блокируется при запуске и после 5 минут в фоне. PIN хранится только на этом телефоне.",
            ),
            Type.secondary(), color = AppColors.Muted,
        )
        ListGroup {
            ListRow(
                Icons.Outlined.Pin,
                if (AppLock.hasPin) w.pick("PIN-ის შეცვლა", "Change PIN", "Сменить PIN") else w.pick("PIN-ის დაყენება", "Set a PIN", "Задать PIN"),
                showsDivider = AppLock.hasPin && canBiometrics,
            ) { settingUp = true }
            if (AppLock.hasPin && canBiometrics) {
                Row(
                    Modifier.fillMaxWidth().heightIn(min = Space.row)
                        .clickable(role = Role.Switch) {
                            if (AppLock.biometricsOn) AppLock.disableBiometrics()
                            else activity?.let { AppLock.enableBiometrics(it, w.openApp(), w.usePin()) }
                        }
                        .padding(horizontal = Space.s16, vertical = Space.s12)
                        .semantics(mergeDescendants = true) {},
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    AppText(w.fingerprint(), Type.bodyStrong(), modifier = Modifier.weight(1f))
                    Switch(
                        checked = AppLock.biometricsOn,
                        onCheckedChange = null,
                        colors = SwitchDefaults.colors(checkedTrackColor = AppColors.Navy, checkedThumbColor = AppColors.Surface),
                    )
                }
            }
        }
        if (AppLock.hasPin) {
            ListGroup {
                ListRow(Icons.Outlined.LockOpen, w.pick("სწრაფი შესვლის გამორთვა", "Turn off quick unlock", "Выключить быстрый вход"), showsChevron = false, destructive = true) {
                    AppLock.turnOff()
                }
            }
        }
    }
}

fun quickUnlockTitle(w: Words) = w.pick("სწრაფი შესვლა", "Quick unlock", "Быстрый вход")
