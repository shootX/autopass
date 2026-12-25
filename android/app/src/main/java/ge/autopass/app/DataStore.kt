package ge.autopass.app

import ge.autopass.app.data.ApiClient
import ge.autopass.app.data.ApiError
import ge.autopass.app.data.Branch
import ge.autopass.app.data.Car
import ge.autopass.app.data.CatalogOffer
import ge.autopass.app.data.CompanyCar
import ge.autopass.app.data.FleetInvite
import ge.autopass.app.data.FuelType
import ge.autopass.app.data.Json
import ge.autopass.app.data.OwnedVoucher
import ge.autopass.app.data.PackagePlan
import ge.autopass.app.data.PointTx
import ge.autopass.app.data.ReferralPerson
import ge.autopass.app.data.ScanHit
import ge.autopass.app.data.ShopProduct
import ge.autopass.app.data.Visit
import ge.autopass.app.data.VoucherRecord
import ge.autopass.app.data.WashPass
import ge.autopass.app.data.shopPhoto
import ge.autopass.app.i18n.CopyKey
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import java.net.URLEncoder
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter

// Loading and changing the account's data: the Android twin of DataStore.swift and DataStoreExtras.swift.

private suspend fun <T> AppModel.loadList(path: String, key: String, make: (Json) -> T?, store: (List<T>) -> Unit): String? = try {
    val json = ApiClient.send(path)
    store(json[key]?.array?.mapNotNull(make) ?: emptyList())
    null
} catch (e: Exception) {
    describe(e)
}

/**
 * A change runs to the end together with the refresh after it, even when the screen that sent it closes mid-request:
 * the server already has the change, and a skipped refresh would leave the old points, car or booking on screen.
 */
private suspend fun <T> AppModel.finish(work: suspend AppModel.() -> T): T = withContext(NonCancellable) { work() }

suspend fun AppModel.loadBranches(): String? = loadList("branches", "branches", Branch::from) { branches = it }
suspend fun AppModel.loadCars(): String? = loadList("mycars", "cars", Car::from) { cars = it }
suspend fun AppModel.loadVisits(): String? = loadList("myappointments", "appointments", Visit::from) { visits = it }
suspend fun AppModel.loadPasses(): String? = loadList("packages/my", "packages", WashPass::from) { passes = it }
suspend fun AppModel.loadAgenda(): String? = loadList("allrecords", "appointments", Visit::from) { agenda = it }

/** The pass to show for a plate: usable first, then used up, then expired; ties go to the one that ends last. */
fun AppModel.bestPass(plate: String): WashPass? {
    fun rank(p: WashPass) = if (p.isOver) 2 else if (p.hasWashes) 0 else 1
    return passes.filter { it.plate == plate }.sortedWith(compareBy<WashPass> { rank(it) }.thenByDescending { it.end }).firstOrNull()
}

/** A company car shows the company's washes, unless only the driver's own package for that plate can still be used. */
fun AppModel.companyCar(plate: String): CompanyCar? {
    val company = cars.firstOrNull { it.plate == plate }?.companyCar ?: return null
    if (company.blocksQR) {
        val pass = bestPass(plate)
        if (pass != null && !PackagePlan.of(pass).blocksQR) return null
    }
    return company
}

val AppModel.selectedCar: Car? get() = cars.firstOrNull { it.id == selectedCarID } ?: cars.firstOrNull()

suspend fun AppModel.loadHome(): String? = coroutineScope {
    val b = async { loadBranches() }
    val c = async { loadCars() }
    val v = async { loadVisits() }
    val p = async { loadPasses() }
    val i = async { loadFleetInvites() }
    val errors = listOf(b.await(), c.await(), v.await(), p.await())
    i.await()
    errors.firstOrNull { it != null }
}

/** Company cars waiting for the driver's yes. Quiet on failure: the next load asks again. */
suspend fun AppModel.loadFleetInvites() {
    if (user?.isManager == true) return
    val json = try { ApiClient.send("fleet-invites") } catch (_: Exception) { return }
    fleetInvites = json["invites"]?.array?.mapNotNull { FleetInvite.from(it) } ?: emptyList()
}

suspend fun AppModel.answerFleetInvite(id: Int, accept: Boolean): Unit = finish {
    ApiClient.send("fleet-invites/$id/${if (accept) "accept" else "decline"}", "POST")
    dropFleetInvite(id)
    if (accept) coroutineScope {
        val a = async { loadCars() }
        val b = async { loadPasses() }
        a.await(); b.await()
    }
}

fun AppModel.dropFleetInvite(id: Int) {
    fleetInvites = fleetInvites.filter { it.id != id }
}

suspend fun AppModel.loadOffers(carID: Int): String? {
    offersCarID = carID
    return try {
        val json = ApiClient.send("packages?carid=$carID&discount=1")
        if (offersCarID == carID) offers = json["packages"]?.array?.mapNotNull { CatalogOffer.from(it) } ?: emptyList()
        null
    } catch (e: Exception) {
        if (offersCarID != carID) return null
        offers = emptyList()
        describe(e)
    }
}

suspend fun AppModel.loadShop(): String? = try {
    val json = ApiClient.send("shop/home")
    val products = json["vouchers"]?.array?.mapNotNull { ShopProduct.from(it) } ?: emptyList()
    ownedVouchers = json["my_vouchers"]?.array?.mapIndexedNotNull { index, item ->
        val name = item.string("name") ?: ""
        val code = item.string("code") ?: ""
        val id = item.int("id") ?: index
        if (name.isEmpty() && code.isEmpty()) null
        else OwnedVoucher(id, item.int("voucher_id") ?: id, name, code, shopPhoto(item.string("photo")))
    } ?: emptyList()
    vouchers = products.map { p -> p.copy(owned = maxOf(p.owned, ownedVouchers.count { it.voucherID == p.id })) }
    null
} catch (e: Exception) {
    describe(e)
}

suspend fun AppModel.book(branch: Int, service: Int, car: Int, date: String, time: String): Unit = finish {
    ApiClient.send("appointments/add", "POST", mapOf("car_wash_id" to branch, "service_id" to service, "car_id" to car, "date" to date, "time" to time))
    loadVisits()
}

suspend fun AppModel.cancelVisit(id: Int): Unit = finish {
    ApiClient.send("appointments/$id/remove", "DELETE")
    // The booking stays in the history as cancelled.
    loadVisits()
}

suspend fun AppModel.removePass(id: Int): Unit = finish {
    ApiClient.send("packages/$id/remove", "DELETE")
    passes = passes.filter { it.id != id }
}

private fun AppModel.checkoutUrl(json: Json): String {
    val raw = json.string("url")
    if (raw == null || !raw.lowercase().startsWith("https://")) throw ApiError.Server(text(CopyKey.errorGeneric))
    return raw
}

/** Buys the package by its id; a discount package has one price, so the server ignores `month` for it. */
suspend fun AppModel.buyPackage(carID: Int, packageID: Int, month: Int, renewal: Boolean): String =
    checkoutUrl(ApiClient.send("packages/buy", "POST", mapOf("car_id" to carID, "package_id" to packageID, "sub_term" to month, "renewal" to renewal)))

/** A code as the server sends it: the SVG, when it ends (`X-QR-Expires`, server clock) and which code it is. */
data class QRCodeImage(val svg: String, val expiresAt: Long, val id: String?)

enum class CodeState { Live, Spent, Replaced }

suspend fun AppModel.qrSVG(passID: Int): QRCodeImage = svgCode("packages/$passID/qr")
suspend fun AppModel.companyQRSVG(carID: Int): QRCodeImage = svgCode("mycars/$carID/company-qr")
suspend fun AppModel.qrLive(passID: Int, codeID: String?): CodeState? = liveCheck("packages/$passID/qr/live", codeID)
suspend fun AppModel.companyQRLive(carID: Int, codeID: String?): CodeState? = liveCheck("mycars/$carID/company-qr/live", codeID)

/** A dropped connection counts as still live; null when the server can't tell (an older server). */
private suspend fun liveCheck(path: String, codeID: String?): CodeState? = try {
    val json = ApiClient.send(path + (codeID?.let { "?code=$it" } ?: ""))
    when (json.bool("live")) {
        null -> null
        true -> CodeState.Live
        false -> if (json.bool("replaced") == true) CodeState.Replaced else CodeState.Spent
    }
} catch (e: ApiError) {
    if (e == ApiError.Network) CodeState.Live else null
}

private suspend fun AppModel.svgCode(path: String): QRCodeImage {
    val response = ApiClient.bytes(path)
    val text = String(response.bytes)
    if (!text.contains("<svg")) throw ApiError.Server(text(CopyKey.errorGeneric))
    val now = System.currentTimeMillis()
    val stamp = response.headers["X-QR-Expires"]?.toDoubleOrNull()
    val expires = if (stamp != null) {
        // The stamp is on the server's clock; measure its lifetime against the server's own `Date`.
        val serverNow = response.headers["Date"]?.let {
            try { ZonedDateTime.parse(it, DateTimeFormatter.RFC_1123_DATE_TIME).toInstant().toEpochMilli() } catch (_: Exception) { null }
        } ?: now
        now + (stamp * 1000 - serverNow).toLong()
    } else {
        now + 6 * 60 * 1000
    }
    val id = response.headers["X-QR-Id"]?.takeIf { it.isNotEmpty() && it.length <= 64 && it.all { c -> c.isDigit() || c.lowercaseChar() in 'a'..'f' } }
    return QRCodeImage(text, expires, id)
}

/** The car picked from the catalog; the backend maps `source` + ids to its own model row. */
suspend fun AppModel.addCar(
    plate: String,
    brandID: Int,
    modelID: Int,
    source: String,
    year: Int?,
    generation: Int? = null,
    modification: Int? = null,
    fuel: FuelType? = null,
    vin: String = "",
    color: String = "",
): Unit = finish {
    val body = mutableMapOf<String, Any?>("plate" to plate, "source" to source, "brand_id" to brandID, "model_id" to modelID)
    year?.let { body["year"] = it }
    generation?.let { body["generation_id"] = it }
    modification?.let { body["modification_id"] = it }
    fuel?.let { body["fuel_type"] = it.raw }
    if (vin.isNotBlank()) body["vin"] = vin.trim()
    if (color.isNotBlank()) body["color"] = color.trim()
    ApiClient.send("mycars/add", "POST", body)
    loadCars()
}

suspend fun AppModel.chooseBody(carID: Int, type: String): Unit = finish {
    ApiClient.send("mycars/$carID/body", "POST", mapOf("car_type" to type))
    loadCars()
}

suspend fun AppModel.recheckBody(carID: Int): String = finish {
    val json = ApiClient.send("mycars/$carID/body/check", "POST")
    loadCars()
    json.string("message") ?: ""
}

suspend fun AppModel.removeCar(id: Int): Unit = finish {
    ApiClient.send("mycars/$id/remove", "DELETE")
    cars = cars.filter { it.id != id }
}

suspend fun AppModel.editCar(id: Int, plate: String, fuel: FuelType?, vin: String, color: String): Unit = finish {
    // Empty clears them on the server.
    ApiClient.send("mycars/$id/edit", "POST", mapOf("plate" to plate, "fuel_type" to (fuel?.raw ?: ""), "vin" to vin.trim(), "color" to color.trim()))
    loadCars()
}

suspend fun AppModel.saveProfile(name: String, surname: String, sex: String): Unit = finish {
    val body = mutableMapOf<String, Any?>()
    if (name.isNotEmpty()) body["name"] = name
    if (surname.isNotEmpty()) body["surname"] = surname
    if (sex == "male" || sex == "female") body["sex"] = sex
    ApiClient.send("me/edit", "POST", body)
    reloadMe()
}

suspend fun AppModel.deleteAccount(): Unit = finish {
    ApiClient.send("account/delete", "POST")
    forceSignOut()
}

suspend fun AppModel.buyVoucher(id: Int, qty: Int): Unit = finish {
    ApiClient.send("vouchers/buy", "POST", mapOf("voucher_id" to id, "qty" to qty))
    reloadMe()
    loadShop()
}

suspend fun AppModel.loadVoucherHistory(): List<VoucherRecord> =
    ApiClient.send("vouchers/history")["vouchers"]?.array?.mapNotNull { VoucherRecord.from(it) } ?: emptyList()

suspend fun AppModel.loadTransactions(): List<PointTx> =
    ApiClient.send("transactions")["transactions"]?.array?.mapNotNull { PointTx.from(it) } ?: emptyList()

suspend fun AppModel.loadReferrals(): List<ReferralPerson> =
    ApiClient.send("referrals/list", "POST")["referrals"]?.array?.mapNotNull { ReferralPerson.from(it) } ?: emptyList()

suspend fun AppModel.referralLink(): String {
    val link = ApiClient.send("me/get-referral-link").string("referral_link")
    if (link.isNullOrEmpty()) throw ApiError.Server(text(CopyKey.errorGeneric))
    return link
}

suspend fun AppModel.readQR(code: String): ScanHit {
    // One path segment only: "/", "?", "#" and ".." from a crafted QR must not reach other endpoints.
    val encoded = URLEncoder.encode(code, "UTF-8").replace("+", "%20").replace(".", "%2E").replace("*", "%2A")
    if (encoded.isEmpty()) throw ApiError.Server(text(CopyKey.errorGeneric))
    return ScanHit.from(ApiClient.send("checkqr/$encoded")) ?: throw ApiError.Server(text(CopyKey.errorGeneric))
}

suspend fun AppModel.approve(hit: ScanHit) {
    ApiClient.send(
        if (hit.company == null) "package/${hit.packageID}/approve" else "corporate-wash/${hit.packageID}/approve",
        "POST",
        mapOf("approve_token" to hit.token),
    )
}

// ---- Points, promo codes, account, help (DataStoreExtras.swift)

data class PointsPrice(val pointPrice: Double, val discountPercent: Int, val finalPrice: Double, val min: Int, val max: Int) {
    companion object {
        fun from(json: Json?): PointsPrice {
            val price = json?.double("point_price") ?: 1.0
            return PointsPrice(price, json?.int("discount_percent") ?: 0, json?.double("point_price_final") ?: price, json?.int("min") ?: 1, json?.int("max") ?: 1000)
        }
    }
}

data class PointsQuote(
    val points: Int,
    val subtotal: Double,
    val discount: Double,
    val promoCode: String?,
    val promoPercent: Int,
    val promoDiscount: Double,
    val total: Double,
) {
    companion object {
        fun from(json: Json?) = PointsQuote(
            json?.int("points") ?: 0,
            json?.double("subtotal") ?: 0.0,
            json?.double("discount") ?: 0.0,
            json?.string("promo_code"),
            json?.int("promo_percent") ?: 0,
            json?.double("promo_discount") ?: 0.0,
            json?.double("total") ?: 0.0,
        )
    }
}

data class PromoResult(val isDiscount: Boolean, val code: String, val value: Int, val message: String)
data class FaqItem(val id: Int, val question: String, val answer: String)
data class ContactInfo(val phone: String, val email: String, val address: String, val website: String, val hours: String)

suspend fun AppModel.loadPointsPrice(): PointsPrice = PointsPrice.from(ApiClient.send("points/price")["price"])

private fun pointsBody(amount: Int, promo: String) = mutableMapOf<String, Any?>("amount" to amount).apply { if (promo.isNotEmpty()) put("promo_code", promo) }

suspend fun AppModel.quotePoints(amount: Int, promo: String): PointsQuote =
    PointsQuote.from(ApiClient.send("points/quote", "POST", pointsBody(amount, promo))["quote"])

suspend fun AppModel.buyPoints(amount: Int, promo: String): String = checkoutUrl(ApiClient.send("points/buy", "POST", pointsBody(amount, promo)))

suspend fun AppModel.activatePromo(code: String): PromoResult = finish {
    val json = ApiClient.send("promo-codes/activate", "POST", mapOf("code" to code))
    val result = PromoResult(json.string("kind") == "discount", json.string("code") ?: code, json.int("value") ?: 0, json.string("message") ?: "")
    if (!result.isDiscount) reloadMe()
    result
}

suspend fun AppModel.savePushSettings(booking: Boolean, renewal: Boolean, promo: Boolean): Unit = finish {
    ApiClient.send("push_settings", "POST", mapOf("wash_appointment" to booking, "renewal_subscription" to renewal, "special_promotions" to promo))
    reloadMe()
}

/** Sends the SMS for a new phone number; answers the challenge id for the verify step. */
suspend fun AppModel.requestPhoneChange(phone: String): Pair<String, Boolean> {
    val json = ApiClient.send("change_phone", "POST", mapOf("phone" to phone))
    val temp = json.string("temp_code")
    if (temp.isNullOrEmpty()) throw ApiError.Server(json.failureText ?: text(CopyKey.errorGeneric))
    return temp to (json.string("delivery") == "simulated")
}

suspend fun AppModel.confirmPhoneChange(phone: String, tempCode: String, code: String): Unit = finish {
    ApiClient.send("change_phone/verify", "POST", mapOf("phone" to phone, "temp_code" to tempCode, "code" to code))
    reloadMe()
}

suspend fun AppModel.requestEmail(email: String) {
    ApiClient.send("email/set", "POST", mapOf("email" to email))
}

suspend fun AppModel.confirmEmail(code: String): Unit = finish {
    ApiClient.send("email/verify", "POST", mapOf("code" to code))
    reloadMe()
}

suspend fun AppModel.addReview(branchID: Int, stars: Int, text: String) {
    ApiClient.send("myreviews/add", "POST", mapOf("car_wash_id" to branchID, "stars" to stars, "text" to text))
}

/** Branch ids the driver already reviewed, so the branch card offers the form once. */
suspend fun AppModel.reviewedBranches(): Set<Int> = try {
    ApiClient.send("myreviews")["reviews"]?.array?.mapNotNull { it.int("car_wash_id") }?.toSet() ?: emptySet()
} catch (_: Exception) {
    emptySet()
}

suspend fun AppModel.loadFaq(): List<FaqItem> =
    ApiClient.send("faq")["faq"]?.array?.mapNotNull { item ->
        item.int("id")?.let { FaqItem(it, item.string("question") ?: "", item.string("answer") ?: "") }
    } ?: emptyList()

suspend fun AppModel.loadContacts(): ContactInfo? {
    val row = ApiClient.send("contacts")["contacts"] ?: return null
    return ContactInfo(row.string("phone") ?: "", row.string("email") ?: "", row.string("address") ?: "", row.string("website") ?: "", row.string("working_hours") ?: "")
}

// ---- Manager (DataStoreExtras.swift)

data class ManagerReportRow(val id: Int, val date: String, val time: String, val status: String, val client: String, val plate: String, val car: String)

/** A wash approved at this branch by QR (a driver's package or a company car), booked or walk-in. */
data class ManagerQrWash(val id: String, val date: String, val time: String, val corporate: Boolean, val client: String, val plate: String, val walkIn: Boolean)

data class ManagerReport(val branch: String, val total: Int, val rows: List<ManagerReportRow>, val qrTotal: Int, val qrWashes: List<ManagerQrWash>)

/** Confirm, cancel, finish (status) or move (date + time) a booking at the manager's branch. */
suspend fun AppModel.updateVisit(id: Int, status: Int? = null, date: String? = null, time: String? = null): Unit = finish {
    val body = mutableMapOf<String, Any?>()
    status?.let { body["status"] = it }
    date?.let { body["date"] = it }
    time?.let { body["time"] = it }
    ApiClient.send("appointments/$id/edit", "POST", body)
    loadAgenda()
}

suspend fun AppModel.loadManagerReport(from: String, to: String): ManagerReport {
    val json = ApiClient.send("manager/report?date_from=$from&date_to=$to")
    val rows = json["rows"]?.array?.mapNotNull { item ->
        val id = item.int("id") ?: return@mapNotNull null
        ManagerReportRow(id, item.string("date") ?: "", item.string("time") ?: "", item.string("status") ?: "", item.string("client") ?: "", item.string("plate") ?: "", item.string("car") ?: "")
    } ?: emptyList()
    val qr = json["qr_washes"]?.array?.mapNotNull { item ->
        val id = item.string("id") ?: return@mapNotNull null
        ManagerQrWash(id, item.string("date") ?: "", item.string("time") ?: "", item.string("kind") == "corporate", item.string("client") ?: "", item.string("plate") ?: "", item.bool("walk_in") ?: false)
    } ?: emptyList()
    return ManagerReport(json["wash"]?.string("name") ?: "", json.int("total") ?: rows.size, rows, json.int("qr_total") ?: qr.size, qr)
}
