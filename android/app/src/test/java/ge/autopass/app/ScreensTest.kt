package ge.autopass.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.remember
import ge.autopass.app.data.Account
import ge.autopass.app.data.Branch
import ge.autopass.app.data.Car
import ge.autopass.app.data.CatalogOffer
import ge.autopass.app.data.Json
import ge.autopass.app.data.ShopProduct
import ge.autopass.app.data.Visit
import ge.autopass.app.data.WashPass
import ge.autopass.app.ui.CarAddScreen
import ge.autopass.app.ui.CarsScreen
import ge.autopass.app.ui.LocalNav
import ge.autopass.app.ui.Nav
import ge.autopass.app.ui.PackagesScreen
import ge.autopass.app.ui.PointsScreen
import java.time.LocalDate
import ge.autopass.app.ui.AuthScreen
import ge.autopass.app.ui.LockScreen
import ge.autopass.app.ui.QuickUnlockSetup
import ge.autopass.app.ui.MainScreen
import ge.autopass.app.ui.ShopScreen
import ge.autopass.app.ui.Step
import ge.autopass.app.ui.theme.LocalLang
import org.junit.Rule
import org.junit.Test

/** Renders the main screens on the JVM, so layout changes can be looked at without a phone. */
class ScreensTest {
    @get:Rule
    val paparazzi = Paparazzi(deviceConfig = DeviceConfig.PIXEL_6, showSystemUi = false, maxPercentDifference = 0.1)

    init { TestFonts.install() }

    private fun shot(lang: String = "ka", content: @Composable (AppModel) -> Unit) {
        val app = AppModel()
        app.setLanguage(lang)
        paparazzi.snapshot {
            CompositionLocalProvider(LocalLang provides lang, ge.autopass.app.ui.LocalNoMap provides true) { content(app) }
        }
    }

    private val driver = Account(
        id = 1, name = "გიორგი", surname = "ბერიძე", phone = "995599123456", email = "", sex = "male", role = 0,
        points = 120, testPoints = 0, hasTestPoints = false, referralsCount = 0, emailVerified = false,
        pushBooking = true, pushRenewal = true, pushPromo = true,
    )

    @Test fun loginKa() = shot { AuthScreen(it) }
    @Test fun loginEn() = shot("en") { AuthScreen(it) }
    @Test fun loginCode() = shot { AuthScreen(it, Step.Code) }
    @Test fun loginPassword() = shot { AuthScreen(it, Step.Password) }
    @Test fun lockScreen() = shot { LockScreen(it) }
    @Test fun quickUnlockSetup() = shot { QuickUnlockSetup(it) {} }
    private fun sample(app: AppModel) {
        app.showForPreview(driver)
        val end = LocalDate.now().plusDays(18).toString()
        val start = LocalDate.now().minusDays(12).toString()
        app.cars = listOfNotNull(
            Car.from(Json.parse("""{"id":1,"plate":"TB458AA","year":2019,"model":{"name":"CLA","brand":{"name":"Mercedes"}},"car_type":"sedan","body_status":"confirmed","generation":{"name":"C118"}}""")),
            Car.from(Json.parse("""{"id":2,"plate":"GG221GG","year":2021,"model":{"name":"RAV4","brand":{"name":"Toyota"}},"body_status":"choose","body_types":[{"key":"suv"},{"key":"crossover"}]}""")),
        )
        app.passes = listOfNotNull(
            WashPass.from(Json.parse("""{"id":7,"car":{"plate":"TB458AA"},"number_of_washes":8,"used_washes":3,"start_date":"$start","end_date":"$end"}""")),
        )
        app.branches = listOfNotNull(
            Branch.from(Json.parse("""{"id":1,"name":"Autopass Vake","address":"Chavchavadze Ave 37","phone":"+995 32 200 00 00","work_start":"00:00","work_end":"23:59","location":"41.709,44.766","services":[{"id":1,"name":"Full wash"},{"id":2,"name":"Interior"}]}""")),
            Branch.from(Json.parse("""{"id":2,"name":"Autopass Saburtalo","address":"Kazbegi Ave 12","work_start":"09:00","work_end":"21:00","location":"41.73,44.75","services":[{"id":1,"name":"Full wash"}]}""")),
        )
        app.offers = listOfNotNull(
            CatalogOffer.from(Json.parse("""{"id":3,"washes":4,"car_type":"sedan","prices":[{"id":31,"month":1,"price":60},{"id":32,"month":3,"price":165}]}""")),
            CatalogOffer.from(Json.parse("""{"id":4,"washes":8,"car_type":"sedan","prices":[{"id":41,"month":1,"price":110}]}""")),
            CatalogOffer.from(Json.parse("""{"id":5,"washes":0,"type":"discount","car_type":"sedan","discount":{"full_price":30,"percent":20,"to_pay":24,"unlimited":true,"days":30},"prices":[{"id":51,"month":1,"price":15}]}""")),
        )
        app.vouchers = listOfNotNull(
            ShopProduct.from(Json.parse("""{"id":1,"name":"Coffee at Lui","price":40,"percent":15,"category":{"name":"Café"}}""")),
            ShopProduct.from(Json.parse("""{"id":2,"name":"Tyre check","price":120,"percent":30,"category":{"name":"Service"}}""")),
            ShopProduct.from(Json.parse("""{"id":3,"name":"Cinema ticket","price":200,"category":{"name":"Fun"}}""")),
        )
    }

    @Test fun home() = shot { app -> sample(app); app.tab = 0; MainScreen(app) }
    @Test fun branches() = shot { app -> sample(app); app.tab = 1; MainScreen(app) }
    @Test fun qr() = shot { app -> sample(app); QRPreview(app) }
    // The shop tab may be switched off (Features.SHOP); the screen itself stays covered.
    @Test fun shop() = shot { app -> sample(app); Pushed(app) { ShopScreen(app) } }
    @Test fun packages() = shot { app -> sample(app); Pushed(app) { PackagesScreen(app) } }
    @Test fun cars() = shot { app -> sample(app); Pushed(app) { CarsScreen(app) } }
    @Test fun carAdd() = shot("en") { app -> sample(app); Pushed(app) { CarAddScreen(app) } }
    @Test fun points() = shot { app -> sample(app); Pushed(app) { PointsScreen(app) } }

    @Composable
    private fun Pushed(app: AppModel, content: @Composable () -> Unit) {
        val nav = Nav(remember { mutableStateListOf() })
        CompositionLocalProvider(LocalNav provides nav) { content() }
    }

    @Composable
    private fun QRPreview(app: AppModel) {
        app.tab = 2
        MainScreen(app)
    }

    @Test fun managerAgenda() = shot { app ->
        app.showForPreview(driver.copy(role = 1, name = "ნინო"))
        val today = LocalDate.now().toString()
        app.agenda = listOfNotNull(
            Visit.from(Json.parse("""{"id":1,"branch_id":1,"date":"$today","time":"10:00","approved":1,"car":{"plate":"TB458AA"},"user":{"name":"გიორგი","surname":"ბერიძე"},"services":[{"name":"Full wash"}]}""")),
            Visit.from(Json.parse("""{"id":2,"branch_id":1,"date":"$today","time":"12:30","approved":0,"car":{"plate":"GG221GG"},"user":{"name":"ანა"}}""")),
        )
        app.tab = 0
        MainScreen(app)
    }

    @Test fun profile() = shot { app ->
        app.showForPreview(driver)
        app.tab = if (Features.SHOP) 4 else 3
        MainScreen(app)
    }
}
