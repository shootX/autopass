package ge.autopass.app.ui

import ge.autopass.app.Features
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.Logout
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.Language
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import android.content.ActivityNotFoundException
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.clickable
import androidx.compose.ui.semantics.Role
import ge.autopass.app.AppModel
import ge.autopass.app.data.AppLock
import ge.autopass.app.bestPass
import ge.autopass.app.data.displayPlate
import ge.autopass.app.deleteAccount
import ge.autopass.app.loadCars
import ge.autopass.app.loadPasses
import ge.autopass.app.selectedCar
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.material.icons.automirrored.outlined.HelpOutline
import androidx.compose.material.icons.outlined.DirectionsCar
import androidx.compose.material.icons.outlined.Email
import androidx.compose.material.icons.outlined.Fingerprint
import androidx.compose.material.icons.outlined.Key
import androidx.compose.material.icons.outlined.LocalOffer
import androidx.compose.material.icons.outlined.Notifications
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.Phone
import androidx.compose.material.icons.outlined.StarOutline
import androidx.compose.material.icons.outlined.WaterDrop
import ge.autopass.app.data.Server
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.i18n.Words
import ge.autopass.app.i18n.spokenPhone
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.TextRole
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.appFont
import kotlinx.coroutines.launch

fun personInitials(name: String, surname: String, phone: String): String {
    val letters = listOf(name, surname).mapNotNull { it.firstOrNull()?.uppercase() }
    if (letters.isNotEmpty()) return letters.joinToString("")
    val digits = phone.filter { it.isDigit() }
    return if (digits.isEmpty()) "•" else digits.takeLast(2)
}

/** Profile tab: the account, the driver's cars, packages, points and vouchers, settings, sign-out and delete. */
@Composable
fun ProfileScreen(app: AppModel) {
    val nav = LocalNav.current
    val w = app.words
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var error by rememberSaveable { mutableStateOf("") }
    var confirmLogout by rememberSaveable { mutableStateOf(false) }
    var confirmDelete by rememberSaveable { mutableStateOf(false) }
    var choosingLanguage by rememberSaveable { mutableStateOf(false) }
    val user = app.user
    val isManager = user?.isManager == true

    LaunchedEffect(isManager) {
        if (isManager) return@LaunchedEffect
        if (app.cars.isEmpty()) app.loadCars()
        if (app.passes.isEmpty()) app.loadPasses()
    }

    val packageLine = run {
        // With several live packages, count them instead of describing one car's.
        val live = app.passes.filter { !it.isOver }
        if (live.size > 1) return@run w.activePackages(live.size)
        val pass = live.firstOrNull() ?: app.selectedCar?.let { app.bestPass(it.plate) } ?: return@run w.noPackage
        val plate = displayPlate(pass.plate)
        val state = if (pass.isOver) app.text(CopyKey.expired) else if (pass.unlimited) w.unlimited else w.washesLeftOf(pass.left, pass.total)
        if (plate.isEmpty()) state else "$plate · $state"
    }
    val emailLine = user?.email?.takeIf { it.isNotEmpty() }?.let { if (user.emailVerified) it else "$it · ${w.notVerified}" } ?: w.noEmail
    val personLine = listOf(
        listOf(user?.name ?: "", user?.surname ?: "").filter { it.isNotEmpty() }.joinToString(" "),
        when (user?.sex) { "male" -> app.text(CopyKey.male); "female" -> app.text(CopyKey.female); else -> "" },
    ).filter { it.isNotEmpty() }.joinToString(" · ")

    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = Space.screen)
            .padding(top = Space.s8, bottom = Space.s28),
        verticalArrangement = Arrangement.spacedBy(Space.s14),
    ) {
        AppText(app.text(CopyKey.profile), Type.largeTitle(), modifier = Modifier.padding(top = Space.s16))
        Row(
            Modifier.padding(top = Space.s16, bottom = Space.s8),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(Space.s16),
        ) {
            Box(Modifier.size(64.dp).background(AppColors.Navy, CircleShape), contentAlignment = Alignment.Center) {
                AppText(personInitials(user?.name ?: "", user?.surname ?: "", user?.phone ?: ""), appFont(TextRole.Title2, FontWeight.Bold), color = AppColors.Surface)
            }
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                AppText(user?.displayName ?: "", appFont(TextRole.Title2, FontWeight.Bold))
                if (!user?.phone.isNullOrEmpty()) AppText(spokenPhone(user!!.phone), Type.secondary(), color = AppColors.Ink2)
            }
        }
        if (error.isNotEmpty()) Note(error, bad = true)
        if (!isManager) {
            ListGroup {
                ListRow(Icons.Outlined.DirectionsCar, app.text(CopyKey.cars), w.carCount(app.cars.size), showsDivider = true) { nav.push(Route.Cars) }
                ListRow(Icons.Outlined.WaterDrop, app.text(CopyKey.packages), packageLine, showsDivider = Features.SHOP) { nav.push(Route.Packages) }
                if (Features.SHOP) {
                    ListRow(Icons.Outlined.StarOutline, app.text(CopyKey.myPoints), "${formatNumber(user?.spendable ?: 0)} · ${app.text(CopyKey.referrals)}", showsDivider = true) { nav.push(Route.Points) }
                    ListRow(Icons.Outlined.LocalOffer, app.text(CopyKey.myVouchers)) { nav.push(Route.Vouchers) }
                }
            }
        }

        SectionHeader(app.text(CopyKey.settings), Modifier.padding(top = Space.s16))
        ListGroup {
            ListRow(Icons.Outlined.Person, w.personalData, personLine, showsDivider = true) { nav.push(Route.ProfileEdit) }
            ListRow(Icons.Outlined.Phone, w.changePhone, spokenPhone(user?.phone ?: ""), showsDivider = true) { nav.push(Route.ChangePhone) }
            ListRow(Icons.Outlined.Email, w.email, emailLine, showsDivider = true) { nav.push(Route.Email) }
            ListRow(
                Icons.Outlined.Key,
                passwordTitle(user?.hasPassword == true, w),
                subtitle = if (user?.hasPassword == true) null else w.pick("სურვილისამებრ, SMS კოდის გარდა", "Optional, besides the SMS code", "По желанию, кроме SMS-кода"),
                showsDivider = true,
            ) { nav.push(Route.Password) }
            ListRow(Icons.Outlined.Fingerprint, quickUnlockTitle(w), trailing = if (AppLock.hasPin) w.pick("ჩართული", "On", "Вкл.") else null, showsDivider = true) { nav.push(Route.QuickUnlock) }
            ListRow(Icons.Outlined.Notifications, w.notifications, showsDivider = true) { nav.push(Route.Notifications) }
            ListRow(Icons.Outlined.Language, app.text(CopyKey.language), trailing = Words.languageName(app.lang), showsDivider = true) {
                choosingLanguage = true
            }
            ListRow(Icons.AutoMirrored.Outlined.HelpOutline, w.help, showsDivider = true) { nav.push(Route.Help) }
            ListRow(Icons.Outlined.Lock, app.text(CopyKey.privacy)) {
                try { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(Server.privacy))) } catch (_: ActivityNotFoundException) {}
            }
        }
        ListGroup(Modifier.padding(top = Space.s8)) {
            ListRow(Icons.AutoMirrored.Outlined.Logout, app.text(CopyKey.logout), showsChevron = false, showsDivider = true) {
                confirmLogout = true
            }
            ListRow(Icons.Outlined.DeleteOutline, app.text(CopyKey.deleteAccount), subtitle = w.numberReleased, showsChevron = false, destructive = true) {
                confirmDelete = true
            }
        }
    }

    if (choosingLanguage) {
        AlertDialog(
            onDismissRequest = { choosingLanguage = false },
            title = { Text(app.text(CopyKey.language), style = Type.hero(), color = AppColors.Ink) },
            text = {
                Column {
                    listOf("ka", "en", "ru").forEach { code ->
                        Row(
                            Modifier
                                .fillMaxWidth()
                                .clickable(role = Role.RadioButton) {
                                    app.setLanguage(code)
                                    choosingLanguage = false
                                }
                                .padding(vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            RadioButton(
                                selected = app.lang == code,
                                onClick = null,
                                colors = RadioButtonDefaults.colors(selectedColor = AppColors.Navy),
                            )
                            AppText(Words.languageName(code), appFont(TextRole.Body), modifier = Modifier.padding(start = Space.s12))
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { choosingLanguage = false }) { Text(app.text(CopyKey.cancel), color = AppColors.Navy) }
            },
            containerColor = AppColors.Surface,
        )
    }

    if (confirmLogout) {
        AlertDialog(
            onDismissRequest = { confirmLogout = false },
            title = { Text(app.text(CopyKey.signOutTitle), style = Type.hero(), color = AppColors.Ink) },
            confirmButton = {
                TextButton(onClick = {
                    confirmLogout = false
                    app.logout()
                }) { Text(app.text(CopyKey.logout), color = AppColors.Danger) }
            },
            dismissButton = { TextButton(onClick = { confirmLogout = false }) { Text(app.text(CopyKey.cancel), color = AppColors.Navy) } },
            containerColor = AppColors.Surface,
        )
    }

    if (confirmDelete) {
        AlertDialog(
            onDismissRequest = { confirmDelete = false },
            title = { Text(app.text(CopyKey.deleteAccount), style = Type.hero(), color = AppColors.Ink) },
            text = { Text(app.text(CopyKey.deleteConfirm), style = appFont(TextRole.Body), color = AppColors.Ink2) },
            confirmButton = {
                TextButton(onClick = {
                    confirmDelete = false
                    scope.launch {
                        try {
                            app.deleteAccount()
                        } catch (e: Exception) {
                            error = app.describe(e)
                        }
                    }
                }) { Text(app.text(CopyKey.deleteAccount), color = AppColors.Danger) }
            },
            dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text(app.text(CopyKey.cancel), color = AppColors.Navy) } },
            containerColor = AppColors.Surface,
        )
    }
}
