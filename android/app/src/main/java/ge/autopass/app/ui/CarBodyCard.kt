package ge.autopass.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import ge.autopass.app.AppModel
import ge.autopass.app.chooseBody
import ge.autopass.app.data.BodyLabel
import ge.autopass.app.data.BodyStatus
import ge.autopass.app.data.Car
import ge.autopass.app.i18n.CopyKey
import ge.autopass.app.recheckBody
import ge.autopass.app.ui.theme.AppColors
import ge.autopass.app.ui.theme.Radius
import ge.autopass.app.ui.theme.Space
import ge.autopass.app.ui.theme.Type
import kotlinx.coroutines.launch

/**
 * A car whose body type is not confirmed. The driver picks one of the types geoapi.ge named (the server checks
 * the pick), or asks geoapi.ge again when it could not tell. No package and no QR for this car until then.
 */
@Composable
fun CarBodyCard(app: AppModel, car: Car) {
    val w = app.words
    val scope = rememberCoroutineScope()
    var busy by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf("") }
    var picking by remember { mutableStateOf(false) }
    val choosing = car.bodyStatus == BodyStatus.Choose && car.bodyTypes.isNotEmpty()

    Column(
        Modifier.fillMaxWidth().background(AppColors.WarningTint, RoundedCornerShape(Radius.list)).padding(Space.s16),
        verticalArrangement = Arrangement.spacedBy(Space.s8),
    ) {
        AppText(if (choosing) w.bodyToChoose else w.bodyNotKnown, Type.bodyStrong())
        AppText(w.bodyBlocks, Type.secondary(), color = AppColors.Ink2)
        if (choosing && car.bodyIncomplete) AppText(w.bodyIncomplete, Type.secondary(), color = AppColors.Muted)
        when {
            busy -> CircularProgressIndicator(color = AppColors.Navy, strokeWidth = 2.dp, modifier = Modifier.size(24.dp))
            choosing -> GhostButton(w.bodyPick) { picking = true }
            else -> LinkButton(w.bodyCheck) {
                scope.launch {
                    busy = true
                    message = try { app.recheckBody(car.id) } catch (e: Exception) { app.describe(e) }
                    busy = false
                }
            }
        }
        if (message.isNotEmpty()) Note(message, bad = true)
    }

    if (picking) {
        AlertDialog(
            onDismissRequest = { picking = false },
            title = { AppText(w.bodyType, Type.hero()) },
            text = {
                Column {
                    car.bodyTypes.forEach { key ->
                        TextButton(onClick = {
                            picking = false
                            scope.launch {
                                busy = true
                                message = try { app.chooseBody(car.id, key); "" } catch (e: Exception) { app.describe(e) }
                                busy = false
                            }
                        }, modifier = Modifier.fillMaxWidth()) {
                            AppText(BodyLabel.title(key, app.lang), Type.bodyStrong(), color = AppColors.Navy, modifier = Modifier.fillMaxWidth())
                        }
                    }
                }
            },
            confirmButton = {},
            dismissButton = { TextButton(onClick = { picking = false }) { AppText(app.text(CopyKey.cancel), Type.bodyStrong(), color = AppColors.Navy) } },
            containerColor = AppColors.Surface,
        )
    }
}
