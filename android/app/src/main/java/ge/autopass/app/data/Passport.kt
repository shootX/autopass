package ge.autopass.app.data

/**
 * What the tech passport scan gave: the QR code on the back (plate, make and model) and the VIN line (field E).
 * Everything is read on the phone by ML Kit; no photo is taken, kept or sent, and the owner's name, address and
 * personal number are never read.
 */
data class PassportScan(
    /** A: registration number, AA000AA, from the QR. */
    val plate: String? = null,
    /** The QR's third part, make and model together ("SUBARU CROSSTREK SPORT"); the catalog splits it. */
    val makeModel: String? = null,
    /** Make and model after the review card split or edited them. */
    val make: String? = null,
    val model: String? = null,
    /** E: VIN, 17 letters and digits. */
    val vin: String? = null,
    /** The QR text, upper-cased, so the catalog can still find a make in it. */
    val text: List<String> = emptyList(),
) {
    val isEmpty: Boolean get() = plate == null && makeModel == null && make == null && model == null && vin == null
}

/** Reads the QR code printed on the back of a Georgian tech passport. Pure, so it can be checked without a camera. */
object PassportParser {
    /**
     * "KX074XK/AJA8980191/SUBARU CROSSTREK SPORT": plate, certificate number (never used or kept), make and model.
     * Any other QR code gives null.
     */
    fun qr(payload: String): PassportScan? {
        val parts = payload.uppercase().split("/").map { it.trim() }
        if (parts.size < 3) return null
        val plate = parts[0].filter { it.isLetterOrDigit() }
        if (!PlateInput.valid(plate)) return null
        val makeModel = clean(parts.drop(2).joinToString(" "))
        return PassportScan(plate = plate, makeModel = makeModel, text = listOfNotNull(plate, makeModel))
    }

    /** Latin letters, digits, spaces and dashes only ("CROSSTREK SPORT"). */
    private fun clean(raw: String): String? {
        val kept = raw.filter { it.code < 128 && (it.isLetterOrDigit() || it == ' ' || it == '-') }
        val out = kept.split(" ").filter { it.isNotEmpty() }.joinToString(" ")
        return if (out.length >= 2) out else null
    }
}

/** The VIN: format, the North American check digit, and finding one in recognised text. */
object VinCode {
    private val weights = intArrayOf(8, 7, 6, 5, 4, 3, 2, 10, 0, 9, 8, 7, 6, 5, 4, 3, 2)
    private val letters = mapOf(
        'A' to 1, 'B' to 2, 'C' to 3, 'D' to 4, 'E' to 5, 'F' to 6, 'G' to 7, 'H' to 8,
        'J' to 1, 'K' to 2, 'L' to 3, 'M' to 4, 'N' to 5, 'P' to 7, 'R' to 9,
        'S' to 2, 'T' to 3, 'U' to 4, 'V' to 5, 'W' to 6, 'X' to 7, 'Y' to 8, 'Z' to 9,
    )

    /** Characters OCR mixes up on this card's font. */
    private val lookalikes = mapOf(
        '5' to listOf('S'), 'S' to listOf('5'), '8' to listOf('B'), 'B' to listOf('8'), '2' to listOf('Z'), 'Z' to listOf('2'),
        '6' to listOf('G'), 'G' to listOf('6'), '0' to listOf('D'), 'D' to listOf('0'), '1' to listOf('L', 'T'), '4' to listOf('A'), 'A' to listOf('4'),
    )
    private val pattern = Regex("^[A-HJ-NPR-Z0-9]{17}$")

    /** 17 allowed characters, letters and digits mixed (a 17-letter word is not a VIN). */
    fun valid(vin: String): Boolean = pattern.matches(vin) && vin.any { it.isDigit() } && vin.any { it.isLetter() }

    /**
     * Only North American VINs (first character 1–5) must carry the check digit. A European VIN passes it by chance
     * about 1 time in 11, and then the look-alike repair below would rewrite a correct reading and call it checked.
     */
    fun checkDigitOK(vin: String): Boolean {
        if (!valid(vin) || vin.first() !in "12345") return false
        var sum = 0
        vin.forEachIndexed { index, char ->
            val value = if (char.isDigit()) char - '0' else letters[char] ?: return false
            sum += value * weights[index]
        }
        val check = sum % 11
        return vin[8] == if (check == 10) 'X' else '0' + check
    }

    /** The most trustworthy VIN in the recognised text: one whose check digit passes first, else the first valid one. */
    fun find(pieces: List<String>): String? {
        var fallback: String? = null
        for (piece in pieces) {
            for (raw in candidates(piece)) {
                val vin = repaired(raw) ?: continue
                if (checkDigitOK(vin)) return vin
                if (fallback == null) fallback = vin
            }
        }
        return fallback
    }

    /**
     * 17-character runs in a line: a whole word, two or three neighbouring words (OCR may split the VIN), or a word
     * with the field label "E" stuck in front of it.
     */
    private fun candidates(piece: String): List<String> {
        val words = piece.uppercase().split(Regex("[^\\p{L}\\p{N}]+")).filter { it.isNotEmpty() }
        val out = mutableListOf<String>()
        for (index in words.indices) {
            var joined = ""
            for (word in words.drop(index).take(3)) {
                joined += word
                if (joined.length == 17) out += joined
                if (joined.length >= 17) break
            }
            if (words[index].length == 18 && words[index].startsWith("E")) out += words[index].drop(1)
        }
        return out
    }

    /**
     * I, O and Q never appear in a VIN: they are a misread 1 and 0. When the check digit fails, one look-alike swap
     * that makes it pass is taken, but only if exactly one such swap exists.
     */
    private fun repaired(raw: String): String? {
        val fixed = raw.replace('O', '0').replace('Q', '0').replace('I', '1')
        if (!valid(fixed)) return null
        if (checkDigitOK(fixed)) return fixed
        val chars = fixed.toCharArray()
        val passing = mutableSetOf<String>()
        for (index in chars.indices) {
            val original = chars[index]
            for (swap in lookalikes[original] ?: emptyList()) {
                chars[index] = swap
                val next = String(chars)
                if (checkDigitOK(next)) passing += next
            }
            chars[index] = original
        }
        return if (passing.size == 1) passing.first() else fixed
    }
}

/**
 * Finds the catalog brand and model for a tech passport scan. A pick is made only when the catalog has a clear
 * answer; otherwise it stays empty for the driver, so nothing is guessed.
 */
object PassportMatch {
    private var brandList: List<CatalogRow> = emptyList()

    /**
     * The catalog brand and model for the make and model typed on the review card, or for the QR's
     * "SUBARU CROSSTREK SPORT", where the brand is the longest catalog name the text starts with and the model is
     * what follows it.
     */
    suspend fun brandModel(scan: PassportScan): Pair<CatalogRow?, CatalogRow?> {
        val printedMake = scan.make ?: scan.makeModel
        // The brand list changes rarely; the review card asks again on every edit.
        if (brandList.isEmpty()) brandList = CarCatalog.brands()
        val brand = best(brandList, printedMake, scan.text) ?: return null to null
        val printedModel = scan.model ?: scan.makeModel?.let { remainder(it, brand.name) }
        val models = CarCatalog.models(brand)
        return brand to best(models, printedModel, scan.text)
    }

    /** "SUBARU CROSSTREK SPORT" after "Subaru" → "CROSSTREK SPORT". */
    fun remainder(text: String, brand: String): String? {
        val words = text.split(" ").filter { it.isNotEmpty() }
        val target = key(brand)
        var joined = ""
        for ((index, word) in words.withIndex()) {
            joined += key(word)
            if (joined == target) {
                val rest = words.drop(index + 1).joinToString(" ")
                return rest.ifEmpty { null }
            }
            if (joined.length >= target.length) break
        }
        return null
    }

    /**
     * The printed name first: an exact match, else the longest catalog name it starts with ("CROSSTREK SPORT" →
     * "Crosstrek"). Without a printed name, the longest catalog name found as a word in the scan (the QR text).
     */
    fun best(rows: List<CatalogRow>, printed: String?, text: List<String>): CatalogRow? {
        if (printed != null) {
            val wanted = key(printed)
            rows.firstOrNull { key(it.name) == wanted }?.let { return it }
            rows.filter { val name = key(it.name); name.length >= 2 && wanted.startsWith(name) }
                .maxByOrNull { key(it.name).length }?.let { return it }
        }
        val words = text.flatMap { line -> line.split(Regex("[^\\p{L}\\p{N}]+")).filter { it.isNotEmpty() }.map { key(it) } }.toSet()
        val joined = " " + text.joinToString(" ").uppercase() + " "
        return rows.filter { row ->
            val name = key(row.name)
            if (name.length < 3) return@filter false
            // A one-word name must be a whole word; a longer one ("Land Rover") must appear as printed.
            if (row.name.contains(' ')) joined.contains(" " + row.name.uppercase() + " ") else name in words
        }.maxByOrNull { key(it.name).length }
    }

    /** "Mercedes-Benz" and "MERCEDES BENZ" compare equal. */
    private fun key(raw: String): String = raw.uppercase().filter { it.isLetterOrDigit() }
}
