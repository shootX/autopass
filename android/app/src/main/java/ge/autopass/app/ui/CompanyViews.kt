package ge.autopass.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Business
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import ge.autopass.app.AppModel
import ge.autopass.app.answerFleetInvite
import ge.autopass.app.data.ApiError
import ge.autopass.app.data.CompanyCar
import ge.autopass.app.data.FleetInvite
import ge.autopass.app.data.displayPlate
import ge.autopass.app.dropFleetInvite
import ge.autopass.app.i18n.companyDriverPrice
import ge.autopass.app.i18n.companyNote
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.Type
import ge.autopass.app.ui.theme.card
import kotlinx.coroutines.launch

/** What a company car has instead of a package: the company's washes, or the discount price paid on site. */
@Composable
fun CompanyCard(company: CompanyCar) {
    val w = words()
    Row(
        Modifier.fillMaxWidth().card().padding(Space.s16).semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Space.s14),
    ) {
        Box(Modifier.size(56.dp).background(AppColors.SageTint, CircleShape), contentAlignment = Alignment.Center) {
            Icon(Icons.Outlined.Business, contentDescription = null, tint = AppColors.Navy, modifier = Modifier.size(26.dp))
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Space.s4)) {
            AppText(w.companyCar(company.company), Type.badge(), color = AppColors.Muted)
            AppText(if (company.discount) w.companyDiscount else w.washesLeft(company.washesLeft), Type.bodyStrong())
            if (company.discount && company.price != null) AppText(w.companyDriverPrice(company.price), Type.secondary(), color = AppColors.Ink2)
            w.companyNote(company)?.let { AppText(it, Type.secondary(), color = AppColors.Danger) }
        }
    }
}

/** The Packages tile of a company car: the company's card and why no package is sold here. */
@Composable
fun CompanyPackageScreen(company: CompanyCar) {
    val w = words()
    PushedScreen(title = w.pick("პაკეტები", "Packages", "Пакеты")) {
        CompanyCard(company)
        Note(w.companyAssignsPackage, tone = NoteTone.Info)
    }
}

/**
 * A company named a car the driver already has. The car and its packages join the company only after this yes;
 * a no keeps them the driver's. Swiping it away asks again on the next app start.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FleetInviteSheet(app: AppModel, invite: FleetInvite, onPostpone: () -> Unit) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var sending by remember { mutableStateOf<Boolean?>(null) }
    var error by remember { mutableStateOf("") }
    var over by remember { mutableStateOf(false) }
    val state = rememberModalBottomSheetState(skipPartiallyExpanded = true, confirmValueChange = { sending == null })

    fun answer(accept: Boolean) {
        if (sending != null) return
        sending = accept
        scope.launch {
            try {
                app.answerFleetInvite(invite.id, accept)
            } catch (e: ApiError.InviteUnavailable) {
                // The server's answer is final for this invite; a network error can be tried again.
                error = app.describe(ApiError.Server(e.text))
                over = true
            } catch (e: Exception) {
                error = app.describe(e)
            } finally {
                sending = null
            }
        }
    }

    ModalBottomSheet(
        onDismissRequest = { if (app.fleetInvites.any { it.id == invite.id }) onPostpone() },
        sheetState = state,
        containerColor = AppColors.Surface,
    ) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(horizontal = Space.s22).padding(bottom = Space.s22).navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(Space.s16),
        ) {
            AppText(w.fleetInviteTitle(invite.company), Type.hero())
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Space.s12)) {
                PlateView(displayPlate(invite.plate))
                if (invite.car.isNotEmpty()) AppText(invite.car, Type.bodyStrong(), color = AppColors.Ink2)
            }
            AppText(w.fleetInviteBody, Type.secondary(), color = AppColors.Ink2)
            if (error.isNotEmpty()) Note(error, bad = true)
            if (over) {
                PrimaryButton(app.words.gotIt) { app.dropFleetInvite(invite.id) }
            } else {
                PrimaryButton(w.fleetInviteAccept, loading = sending == true) { answer(true) }
                GhostButton(w.fleetInviteDecline) { if (sending == null) answer(false) }
            }
        }
    }
}
