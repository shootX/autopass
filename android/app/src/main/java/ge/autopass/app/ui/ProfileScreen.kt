package ge.autopass.app.ui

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
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.clickable
import androidx.compose.ui.semantics.Role
import ge.autopass.app.AppModel
import ge.autopass.app.data.ApiClient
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

/** Profile tab. Stage 1 has the account header, language, privacy, sign-out and delete; the rest comes with stage 2. */
@Composable
fun ProfileScreen(app: AppModel) {
    val w = app.words
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var error by rememberSaveable { mutableStateOf("") }
    var confirmLogout by rememberSaveable { mutableStateOf(false) }
    var confirmDelete by rememberSaveable { mutableStateOf(false) }
    var choosingLanguage by rememberSaveable { mutableStateOf(false) }
    val user = app.user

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

        SectionHeader(app.text(CopyKey.settings), Modifier.padding(top = Space.s16))
        ListGroup {
            ListRow(Icons.Outlined.Language, app.text(CopyKey.language), trailing = Words.languageName(app.lang), showsDivider = true) {
                choosingLanguage = true
            }
            ListRow(Icons.Outlined.Lock, app.text(CopyKey.privacy)) {
                context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(Server.privacy)))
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
                            ApiClient.send("account/delete", "POST")
                            app.forceSignOut()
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
