package ge.autopass.app.data

object PhoneInput {
    /** "599 12 34 56" → "995599123456", or null when it is not a Georgian mobile number. */
    fun api(raw: String): String? {
        var digits = raw.filter { it.isDigit() }
        if (digits.startsWith("995") && digits.length > 9) digits = digits.drop(3)
        if (digits.length != 9 || digits.first() != '5') return null
        return "995$digits"
    }

    /** The local number's digits only, at most 9. Autofill and paste bring "+995 5xx…". */
    fun digits(raw: String): String {
        var all = raw.filter { it.isDigit() }
        if (all.length > 9 && all.startsWith("995")) all = all.drop(3)
        return all.take(9)
    }

    /** Groups the local number: "599 12 34 56". */
    fun grouped(raw: String): String {
        val digits = digits(raw)
        val parts = mutableListOf<String>()
        var index = 0
        for (size in listOf(3, 2, 2, 2)) {
            if (index >= digits.length) break
            val end = minOf(index + size, digits.length)
            parts += digits.substring(index, end)
            index = end
        }
        return parts.joinToString(" ")
    }
}

object PlateInput {
    /** Georgian plate AA000AA: letters in slots 0–1 and 5–6, digits in 2–4; a character that does not fit is dropped. */
    fun normalize(raw: String): String {
        val plate = StringBuilder()
        for (char in raw.uppercase()) {
            if (plate.length >= 7) break
            val digitSlot = plate.length in 2..4
            if (if (digitSlot) char in '0'..'9' else char in 'A'..'Z') plate.append(char)
        }
        return plate.toString()
    }

    /** "AB123CD" → "AB-123-CD", also for a partly typed plate ("AB1" → "AB-1"). */
    fun formatted(plate: String): String {
        val out = StringBuilder()
        plate.forEachIndexed { index, char ->
            if (index == 2 || index == 5) out.append('-')
            out.append(char)
        }
        return out.toString()
    }

    /** The backend (`CarsController::addMyCar`) accepts only AA000AA. */
    fun valid(raw: String): Boolean = Regex("^[A-Z]{2}[0-9]{3}[A-Z]{2}$").matches(raw)
}

data class Account(
    val id: Int,
    val name: String,
    val surname: String,
    val phone: String,
    val email: String,
    val sex: String,
    val role: Int,
    val points: Int,
    val testPoints: Int,
    val hasTestPoints: Boolean,
    val referralsCount: Int,
    val emailVerified: Boolean,
    // The three push switches the server keeps (`enable_push_*`); a missing field reads as on.
    val pushBooking: Boolean,
    val pushRenewal: Boolean,
    val pushPromo: Boolean,
    // The account has a password of its own (2026-12-26); drivers who only used the SMS code have none yet.
    val hasPassword: Boolean = false,
) {
    val isManager: Boolean get() = role == 1
    val spendable: Int get() = if (hasTestPoints) maxOf(0, points - testPoints) else points
    val displayName: String
        get() = listOf(name, surname).filter { it.isNotEmpty() }.joinToString(" ").ifEmpty { phone }

    companion object {
        fun from(json: Json?): Account? {
            val j = json ?: return null
            val id = j.int("id") ?: return null
            return Account(
                id = id,
                name = j.string("name") ?: "",
                surname = j.string("surname") ?: "",
                phone = j.string("phone") ?: "",
                email = j.string("email") ?: "",
                sex = j.string("sex") ?: "",
                role = j.int("role") ?: 0,
                points = j.int("points") ?: 0,
                hasTestPoints = j["test_points"] != null,
                testPoints = j.int("test_points") ?: 0,
                referralsCount = j.int("referrals_count") ?: 0,
                emailVerified = j["email_verified_at"] != null,
                pushBooking = flag(j["enable_push_wash_appointment"]),
                pushRenewal = flag(j["enable_push_renewal_subscription"]),
                pushPromo = flag(j["enable_push_special_promotions"]),
                hasPassword = j.bool("has_password") ?: false,
            )
        }

        /** The server sends these as booleans or as 0/1. */
        private fun flag(value: Json?): Boolean {
            if (value == null) return true
            value.bool?.let { return it }
            return (value.int ?: 1) != 0
        }
    }
}

data class FleetInvite(
    val id: Int,
    val company: String,
    val plate: String,
    /** Brand, model and year, as the company typed them. */
    val car: String,
) {
    companion object {
        fun from(json: Json): FleetInvite? {
            val id = json.int("id") ?: return null
            return FleetInvite(
                id = id,
                company = json.string("company") ?: "",
                plate = json.string("plate") ?: "",
                car = listOfNotNull(json.string("brand"), json.string("model"), json.int("year")?.toString())
                    .filter { it.isNotEmpty() }
                    .joinToString(" "),
            )
        }
    }
}

/** "2026-11-04…" → "04.11.2026". */
fun dayLabel(raw: String): String {
    val day = raw.take(10)
    val parts = day.split("-")
    if (parts.size != 3) return day
    return "${parts[2]}.${parts[1]}.${parts[0]}"
}

/** "9:5:00" → "09:05". */
fun clockLabel(raw: String): String {
    val parts = raw.split(":")
    if (parts.size < 2) return ""
    val hour = parts[0].toIntOrNull() ?: return ""
    val minute = parts[1].toIntOrNull() ?: return ""
    return "%02d:%02d".format(hour, minute)
}
