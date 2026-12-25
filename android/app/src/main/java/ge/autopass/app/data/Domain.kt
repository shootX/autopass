package ge.autopass.app.data

import ge.autopass.app.i18n.Words
import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.roundToLong

/**
 * Package and booking dates are calendar days in Georgia ("2026-10-30"). They are read, compared and
 * printed in Tbilisi time, so a phone set to another time zone shows the same day as the branch.
 */
object ServiceDay {
    val zone: ZoneId = ZoneId.of("Asia/Tbilisi")
    val today: LocalDate get() = LocalDate.now(zone)

    fun date(raw: String): LocalDate? = try {
        LocalDate.parse(raw.take(10))
    } catch (_: Exception) {
        null
    }

    fun string(date: LocalDate): String = date.toString()

    /** An exact server time: "2026-11-06T21:30:00.000000Z" (Laravel's default, in UTC) or without the fraction. */
    fun moment(raw: String): Instant? = try {
        OffsetDateTime.parse(raw).toInstant()
    } catch (_: Exception) {
        try { Instant.parse(raw) } catch (_: Exception) { null }
    }

    /** "21:30" in Tbilisi time. */
    fun clock(instant: Instant): String = DateTimeFormatter.ofPattern("HH:mm").withZone(zone).format(instant)

    fun spoken(date: LocalDate, lang: String): String {
        val locale = when (lang) {
            "en" -> Locale.forLanguageTag("en-GB")
            "ru" -> Locale.forLanguageTag("ru-RU")
            else -> Locale.forLanguageTag("ka-GE")
        }
        val pattern = if (lang == "en") "d MMMM" else "d MMMM"
        return DateTimeFormatter.ofPattern(pattern, locale).format(date)
    }
}

fun spokenDate(raw: String, lang: String = "ka"): String {
    val date = ServiceDay.date(raw) ?: return dayLabel(raw)
    return ServiceDay.spoken(date, lang)
}

fun daysUntil(raw: String): Int? {
    val date = ServiceDay.date(raw) ?: return null
    return maxOf(0, ChronoUnit.DAYS.between(ServiceDay.today, date).toInt())
}

fun displayPlate(raw: String): String {
    val plate = PlateInput.normalize(raw)
    if (plate.length != 7) return raw
    return "${plate.take(2)}-${plate.substring(2, 5)}-${plate.takeLast(2)}"
}

/** "49 ₾" for whole amounts, "49.90 ₾" otherwise. Never truncates tetri. */
fun lariLabel(amount: Double): String {
    val rounded = (amount * 100).roundToLong() / 100.0
    if (rounded == Math.rint(rounded)) return "${rounded.toLong()} ₾"
    return String.format(Locale.US, "%.2f ₾", rounded)
}

fun washMarks(total: Int, left: Int): List<Boolean> {
    if (total <= 0) return emptyList()
    val count = minOf(total, 10)
    val on = (maxOf(0, left).toDouble() / total * count).roundToInt()
    return (0 until count).map { it < on }
}

fun shopPhoto(raw: String?): String? {
    var text = raw?.trim() ?: return null
    if (text.isEmpty() || text.lowercase() == "null") return null
    if (text.startsWith("//")) text = "https:$text"
    if (text.startsWith("/")) text = Server.origin + text
    if (!text.lowercase().startsWith("http")) text = Server.origin + "/" + text
    return text
}

data class PointTx(val id: Int, val points: Int, val comment: String, val created: String) {
    companion object {
        fun from(json: Json): PointTx? {
            val id = json.int("id") ?: return null
            val amount = (json.double("amount") ?: 0.0).roundToInt()
            val type = (json.string("type") ?: "income").lowercase()
            val spent = type == "outcome" || type == "expense" || type == "debit"
            return PointTx(id, if (spent) -abs(amount) else abs(amount), json.string("comment") ?: "", json.string("created_at") ?: "")
        }
    }
}

data class ReferralPerson(val id: Int, val name: String) {
    companion object {
        fun from(json: Json): ReferralPerson? {
            val id = json.int("id") ?: return null
            return ReferralPerson(id, (json.string("name") ?: "").ifEmpty { "—" })
        }
    }
}

data class BranchService(val id: Int, val name: String)

data class Branch(
    val id: Int,
    val name: String,
    val address: String,
    val phone: String,
    val workStart: String,
    val workEnd: String,
    val location: String,
    val services: List<BranchService>,
) {
    val hours: String
        get() {
            val start = clockLabel(workStart)
            val end = clockLabel(workEnd)
            if (start == "00:00" && end == "00:00") return "24/7"
            if (start.isEmpty() || end.isEmpty()) return ""
            return "$start–$end"
        }

    val latitude: Double get() = location.split(",").getOrNull(0)?.trim()?.toDoubleOrNull() ?: 0.0
    val longitude: Double get() = location.split(",").getOrNull(1)?.trim()?.toDoubleOrNull() ?: 0.0
    val hasPoint: Boolean get() = abs(latitude) > 0.01 || abs(longitude) > 0.01

    companion object {
        fun from(json: Json): Branch? {
            val id = json.int("id") ?: return null
            return Branch(
                id = id,
                name = json.string("name") ?: "",
                address = json.string("address") ?: "",
                phone = json.string("phone") ?: "",
                workStart = json.string("work_start") ?: "",
                workEnd = json.string("work_end") ?: "",
                location = json.string("location") ?: "",
                services = json["services"]?.array?.mapNotNull { item ->
                    item.int("id")?.let { BranchService(it, item.string("name") ?: "") }
                } ?: emptyList(),
            )
        }
    }
}

/** Fuel the owner picked; raw values match `UserCar::FUEL_TYPES` on the backend. */
enum class FuelType(val raw: String) {
    Regular("regular"), Premium("premium"), Super("super"), Diesel("diesel"), Electric("electric"),
    GasPetrol("gas_petrol"), Cng("cng"), Lpg("lpg"), Hydrogen("hydrogen");

    val isPetrol: Boolean get() = this == Regular || this == Premium || this == Super

    fun title(w: Words): String = when (this) {
        Regular -> w.pick("რეგულარი (RON 91 / 92)", "Regular (RON 92–95)", "Регуляр (RON 92–95)")
        Premium -> w.pick("პრემიუმი (RON 95)", "Premium (RON 95)", "Премиум (RON 95)")
        Super -> w.pick("სუპერი (RON 98)", "Super (Premium RON 98)", "Супер (RON 98)")
        Diesel -> w.pick("დიზელი", "Diesel", "Дизель")
        Electric -> w.pick("ელექტრო", "Electricity", "Электричество")
        GasPetrol -> w.pick("გაზი / ბენზინი", "Gas/petrol", "Газ / бензин")
        Cng -> w.pick("ბუნებრივი გაზი CNG", "Natural gas CNG", "Природный газ CNG")
        Lpg -> w.pick("თხევადი გაზი LPG", "Liquefied gas LPG", "Сжиженный газ LPG")
        Hydrogen -> w.pick("წყალბადი", "Hydrogen", "Водород")
    }

    companion object {
        fun of(raw: String?): FuelType? = entries.firstOrNull { it.raw == raw }
    }
}

enum class BodyStatus { Confirmed, Choose, Unknown;
    companion object {
        fun of(raw: String?): BodyStatus? = when (raw) {
            "confirmed" -> Confirmed
            "choose" -> Choose
            "unknown" -> Unknown
            else -> null
        }
    }
}

/** The company discount for one body type: the full price, the percent off and what the driver pays on site. */
data class CompanyPrice(val carType: String, val fullPrice: Double, val percent: Int, val toPay: Double) {
    companion object {
        fun from(json: Json?): CompanyPrice? {
            val j = json ?: return null
            val full = j.double("full_price") ?: return null
            val pay = j.double("to_pay") ?: return null
            return CompanyPrice(j.string("car_type") ?: "", full, j.int("percent") ?: 0, pay)
        }
    }
}

/** A car of a company fleet. It washes from the washes the company gave it, or at the company discount. */
data class CompanyCar(
    val company: String,
    val discount: Boolean,
    val washesLeft: Int,
    val blocked: Boolean,
    val price: CompanyPrice?,
    val bodyConfirmed: Boolean,
) {
    /** No code while the company is blocked, the body type is not confirmed, or there is nothing to wash with. */
    val blocksQR: Boolean get() = blocked || !bodyConfirmed || (if (discount) price == null else washesLeft <= 0)

    companion object {
        fun from(json: Json?, company: String?): CompanyCar? {
            val j = json ?: return null
            return CompanyCar(
                company = company ?: "",
                discount = j.string("mode") == "discount",
                washesLeft = j.int("washes_left") ?: 0,
                blocked = j.bool("blocked") ?: false,
                price = CompanyPrice.from(j["discount"]),
                bodyConfirmed = j.bool("body_confirmed") ?: true,
            )
        }
    }
}

data class Car(
    val id: Int,
    val plate: String,
    val year: Int?,
    val brand: String,
    val model: String,
    val image: String?,
    val generation: String,
    val carType: String,
    val bodyStatus: BodyStatus,
    val bodyTypes: List<String>,
    val bodyIncomplete: Boolean,
    val fuel: FuelType?,
    val vin: String,
    val color: String,
    val companyCar: CompanyCar?,
) {
    val title: String
        get() {
            val name = listOf(brand, model).filter { it.isNotEmpty() }.joinToString(" ")
            return if (name.isEmpty()) plate else "$plate · $name"
        }

    companion object {
        fun from(json: Json): Car? {
            val id = json.int("id") ?: return null
            return Car(
                id = id,
                plate = json.string("plate") ?: "",
                year = json.int("year"),
                brand = json["brand"]?.string("name") ?: json["model"]?.get("brand")?.string("name") ?: "",
                model = json["model"]?.string("name") ?: "",
                image = shopPhoto(json.string("image")),
                generation = json["generation"]?.string("name") ?: "",
                bodyStatus = BodyStatus.of(json.string("body_status")) ?: BodyStatus.Confirmed,
                bodyTypes = json["body_types"]?.array?.mapNotNull { it.string("key") } ?: emptyList(),
                bodyIncomplete = json.bool("body_incomplete") ?: false,
                // An older server has no body status: there the model's type is still the fallback.
                carType = json.string("car_type") ?: (if (json["body_status"] == null) json["model"]?.string("type") else null) ?: "",
                fuel = FuelType.of(json.string("fuel_type")),
                vin = json.string("vin") ?: "",
                color = json.string("color") ?: "",
                companyCar = CompanyCar.from(json["company_car"], json.string("company")),
            )
        }
    }
}

data class Visit(
    val id: Int,
    val branchID: Int,
    val date: String,
    val time: String,
    val status: Int,
    val plate: String,
    val service: String,
    val person: String,
    val phone: String,
) {
    companion object {
        fun from(json: Json): Visit? {
            val id = json.int("id") ?: return null
            val first = json["user"]?.string("name") ?: ""
            val last = json["user"]?.string("surname") ?: ""
            return Visit(
                id = id,
                branchID = json.int("car_wash_id") ?: 0,
                date = (json.string("date") ?: "").take(10),
                time = clockLabel(json.string("time") ?: ""),
                status = json.int("approved") ?: 0,
                plate = json["car"]?.string("plate") ?: "",
                service = json["services"]?.array?.mapNotNull { it.string("name") }?.joinToString(", ") ?: "",
                person = listOf(first, last).filter { it.isNotEmpty() }.joinToString(" "),
                phone = json["user"]?.string("phone") ?: "",
            )
        }
    }
}

/** An app discount package's terms; the bought package keeps the terms it was bought with. */
data class PackageDiscount(
    val fullPrice: Double,
    val percent: Int,
    val toPay: Double,
    val unlimited: Boolean,
    val days: Int,
    val saved: Double,
) {
    companion object {
        fun from(json: Json?): PackageDiscount? {
            val j = json ?: return null
            val full = j.double("full_price") ?: return null
            val pay = j.double("to_pay") ?: return null
            return PackageDiscount(full, j.int("percent") ?: 0, pay, j.bool("unlimited") ?: false, j.int("days") ?: 30, j.double("saved") ?: 0.0)
        }
    }
}

data class WashPass(
    val id: Int,
    val plate: String,
    val total: Int,
    val used: Int,
    val start: String,
    val end: String,
    /** The exact moment the package stops working (`ends_at`). */
    val endsAt: Instant?,
    val renewal: Boolean,
    val renewalAvailable: Boolean,
    val discount: PackageDiscount?,
    val unlimited: Boolean,
    /** The latest washes with this package (server's `history`, newest first). */
    val history: List<WashHistoryItem> = emptyList(),
) {
    val left: Int get() = maxOf(0, total - used)
    val hasWashes: Boolean get() = unlimited || left > 0
    /** Past its end: the exact time when the server sent it, else the whole end day (an older server). */
    val isOver: Boolean get() = endsAt?.let { !it.isAfter(Instant.now()) } ?: PackagePlan.ended(end)

    companion object {
        fun from(json: Json): WashPass? {
            val id = json.int("id") ?: return null
            return WashPass(
                id = id,
                plate = json["car"]?.string("plate") ?: "",
                total = json.int("number_of_washes") ?: 0,
                used = json.int("used_washes") ?: 0,
                start = (json.string("start_date") ?: "").take(10),
                end = (json.string("end_date") ?: "").take(10),
                endsAt = json.string("ends_at")?.let { ServiceDay.moment(it) },
                renewal = json.bool("renewal") ?: false,
                renewalAvailable = json.bool("renewal_available") ?: false,
                discount = PackageDiscount.from(json["discount"]),
                unlimited = json.bool("unlimited") ?: false,
                history = json["history"]?.array.orEmpty().mapNotNull { WashHistoryItem.from(it) },
            )
        }
    }
}

/** One wash of a package: the branch, when, and for discount packages what was paid and saved. */
data class WashHistoryItem(
    val id: Int,
    val branch: String,
    val at: Instant?,
    val paid: Double?,
    val saved: Double?,
) {
    companion object {
        fun from(json: Json): WashHistoryItem? {
            val id = json.int("id") ?: return null
            return WashHistoryItem(
                id = id,
                branch = json.string("branch") ?: "",
                at = json.string("at")?.let { ServiceDay.moment(it) },
                paid = json.double("paid"),
                saved = json.double("saved"),
            )
        }
    }
}

/** View-only plan shape built from a bought package. */
data class PackagePlan(
    val unlimited: Boolean,
    val discountPercent: Int?,
    val left: Int,
    val total: Int,
    val daysLeft: Int,
    val end: String,
    val renewal: Boolean,
    val plate: String,
    val isExpired: Boolean,
    val monthSaved: Double?,
    val washesThisMonth: Int?,
    val fullPrice: Double?,
    val paidPrice: Double?,
    val discount: PackageDiscount?,
    val passID: Int?,
    val renewalAvailable: Boolean,
    val history: List<WashHistoryItem> = emptyList(),
) {
    val usedUp: Boolean get() = !unlimited && !isExpired && left <= 0
    val blocksQR: Boolean get() = isExpired || usedUp

    companion object {
        fun of(pass: WashPass): PackagePlan = PackagePlan(
            unlimited = pass.unlimited,
            discountPercent = if (pass.unlimited) pass.discount?.percent ?: 0 else null,
            left = pass.left,
            total = pass.total,
            daysLeft = daysUntil(pass.end) ?: 0,
            end = pass.end,
            renewal = pass.renewal,
            plate = pass.plate,
            isExpired = pass.isOver,
            monthSaved = pass.discount?.saved,
            washesThisMonth = if (pass.discount != null) pass.used else null,
            fullPrice = pass.discount?.fullPrice,
            paidPrice = pass.discount?.toPay,
            discount = pass.discount,
            passID = pass.id,
            renewalAvailable = pass.renewalAvailable,
            history = pass.history,
        )

        fun ended(raw: String): Boolean {
            val date = ServiceDay.date(raw) ?: return false
            return date.isBefore(ServiceDay.today)
        }
    }
}

data class PriceOption(val id: Int, val month: Int, val price: Double)

data class CatalogOffer(
    val id: Int,
    val washes: Int,
    val carType: String,
    val prices: List<PriceOption>,
    /** A discount package: 30 days at a percent off, with one price; `washes` is its limit (0 when unlimited). */
    val discount: PackageDiscount?,
) {
    companion object {
        fun from(json: Json): CatalogOffer? {
            val id = json.int("id") ?: return null
            return CatalogOffer(
                id = id,
                washes = json.int("washes") ?: 0,
                carType = json.string("car_type") ?: "",
                discount = if (json.string("type") == "discount") PackageDiscount.from(json["discount"]) else null,
                prices = json["prices"]?.array?.mapNotNull { item ->
                    val pid = item.int("id") ?: return@mapNotNull null
                    val month = item.int("month") ?: return@mapNotNull null
                    PriceOption(pid, month, item.double("price") ?: 0.0)
                } ?: emptyList(),
            )
        }
    }
}

data class ShopProduct(
    val id: Int,
    val name: String,
    val price: Int,
    val limit: Int,
    val owned: Int,
    val detail: String,
    val category: String,
    val badge: String,
    val photo: String?,
    val ends: String,
    val terms: String,
    val footer: String,
    val map: String,
    /** How many more this user may buy, as the server counts it; null when it sends none. */
    val available: Int? = null,
) {
    val left: Int get() = available?.let { maxOf(0, it) } ?: if (limit > 0) maxOf(0, limit - owned) else 99

    /** Past its last day. */
    val isOver: Boolean
        get() {
            val end = ServiceDay.date(ends) ?: return false
            return end.isBefore(ServiceDay.today)
        }

    companion object {
        fun from(item: Json): ShopProduct? {
            if (item.bool("deleted") == true) return null
            val id = item.int("id") ?: return null
            val percent = item.int("percent") ?: 0
            return ShopProduct(
                id = id,
                name = item.string("name") ?: "",
                price = item.int("price") ?: 0,
                // A voucher's limit per user; `count` is the stock in all, not what one person may buy.
                limit = item.int("user_limit") ?: 0,
                owned = item.int("owned") ?: 0,
                detail = item.string("description") ?: "",
                category = item["category"]?.string("name") ?: "",
                badge = if (percent > 0) "-$percent%" else "",
                photo = shopPhoto(item.string("photo")),
                ends = item.string("date_to") ?: "",
                terms = item.string("conditions") ?: "",
                footer = item.string("footer_text") ?: "",
                map = item.string("footer_geo") ?: "",
                available = item.int("left"),
            )
        }
    }
}

data class OwnedVoucher(val id: Int, val voucherID: Int, val name: String, val code: String, val photo: String?)

/** One voucher the user bought, from `vouchers/history`. */
data class VoucherRecord(
    val id: Int,
    val voucherID: Int,
    val name: String,
    val photo: String?,
    val percent: Int,
    val category: String,
    val partner: String,
    val code: String,
    val status: Status,
    val bought: String,
    val used: String,
) {
    enum class Status { Active, Used, Expired, Unavailable }

    companion object {
        fun from(json: Json): VoucherRecord? {
            val id = json.int("id") ?: return null
            return VoucherRecord(
                id = id,
                voucherID = json.int("voucher_id") ?: 0,
                name = json.string("name") ?: "",
                photo = shopPhoto(json.string("photo")),
                percent = json.int("percent") ?: 0,
                category = json.string("category") ?: "",
                partner = json.string("partner") ?: "",
                code = json.string("code") ?: "",
                status = when (json.string("status")) {
                    "active" -> Status.Active
                    "used" -> Status.Used
                    "expired" -> Status.Expired
                    else -> Status.Unavailable
                },
                bought = json.string("purchased_at") ?: "",
                used = json.string("used_at") ?: "",
            )
        }
    }
}

data class CompanyScan(
    val name: String,
    val discount: Boolean,
    val companyLeft: Int,
    val canApprove: Boolean,
    /** Why the wash can't be approved: no_washes, car_blocked, company_blocked or discount_not_ready. */
    val reason: String,
    /** The server's own wording, for a reason this app doesn't know yet. */
    val reasonText: String,
    val price: CompanyPrice?,
)

data class ScanHit(
    val packageID: Int,
    val token: String,
    val plate: String,
    val person: String,
    val used: Int,
    val total: Int,
    /** A discount package: what the driver pays on site, the only price the manager sees. */
    val toPay: Double? = null,
    val unlimited: Boolean = false,
    /** Set for a company car: `packageID` is then the fleet car id. */
    val company: CompanyScan? = null,
) {
    companion object {
        fun from(json: Json): ScanHit? {
            if (json.string("kind") == "corporate") {
                val car = json["corporate"] ?: return null
                val id = car.int("id") ?: return null
                val token = json.string("approve_token") ?: ""
                val first = car["user"]?.string("name") ?: ""
                val last = car["user"]?.string("surname") ?: ""
                return ScanHit(
                    packageID = id,
                    token = token,
                    plate = car.string("plate") ?: "",
                    person = listOf(first, last).filter { it.isNotEmpty() }.joinToString(" "),
                    used = 0,
                    total = car.int("washes_left") ?: 0,
                    company = CompanyScan(
                        name = car.string("company") ?: "",
                        discount = car.string("mode") == "discount",
                        companyLeft = car.int("company_washes") ?: 0,
                        canApprove = car.bool("can_approve") == true && token.isNotEmpty(),
                        reason = car.string("reason") ?: "",
                        reasonText = car.string("reason_text") ?: "",
                        price = CompanyPrice.from(car["discount"]),
                    ),
                )
            }
            val token = json.string("approve_token") ?: return null
            val pkg = json["package"] ?: return null
            val id = pkg.int("id") ?: return null
            val first = pkg["user"]?.string("name") ?: ""
            val last = pkg["user"]?.string("surname") ?: ""
            val discount = pkg.string("kind") == "discount"
            return ScanHit(
                packageID = id,
                token = token,
                plate = pkg["car"]?.string("plate") ?: "",
                person = listOf(first, last).filter { it.isNotEmpty() }.joinToString(" "),
                used = pkg.int("used_washes") ?: 0,
                total = pkg.int("number_of_washes") ?: 0,
                toPay = if (discount) pkg.double("to_pay") else null,
                unlimited = if (discount) pkg.bool("unlimited") ?: false else false,
            )
        }
    }
}

/** Open right now in Tbilisi time; null when the hours are unknown. */
fun Branch.isOpen(now: java.time.LocalTime = java.time.LocalTime.now(ServiceDay.zone)): Boolean? {
    if (hours == "24/7") return true
    fun minutes(raw: String): Int? {
        val parts = clockLabel(raw).split(":").mapNotNull { it.toIntOrNull() }
        return if (parts.size == 2) parts[0] * 60 + parts[1] else null
    }
    val start = minutes(workStart) ?: return null
    val end = minutes(workEnd) ?: return null
    val current = now.hour * 60 + now.minute
    return if (start <= end) current in start until end else current >= start || current < end
}
