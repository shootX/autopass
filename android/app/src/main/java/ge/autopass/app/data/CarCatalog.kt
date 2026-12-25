package ge.autopass.app.data

import ge.autopass.app.i18n.Copy

/** A brand, model, year, generation or modification from the backend catalog. */
data class CatalogRow(
    val id: Int,
    val name: String,
    val source: String,
    /** Second line in the picker. */
    val detail: String = "",
    /** Brand logo or generation photo, served by our backend. */
    val image: String? = null,
) {
    companion object {
        fun from(json: Json): CatalogRow? {
            val id = json.int("id") ?: return null
            val name = json.string("name")?.takeIf { it.isNotEmpty() } ?: return null
            return CatalogRow(id, name, json.string("source") ?: "local", image = httpsUrl(json.string("logo") ?: json.string("photo")))
        }
    }
}

private fun httpsUrl(raw: String?): String? = raw?.takeIf { it.lowercase().startsWith("https://") }

/** `/api/cars/brands`, models, years, generations and modifications (backend CarsController, CarCatalogController). */
object CarCatalog {
    suspend fun brands(): List<CatalogRow> = ApiClient.send("cars/brands")["brands"]?.array?.mapNotNull { CatalogRow.from(it) } ?: emptyList()

    suspend fun models(brand: CatalogRow): List<CatalogRow> =
        ApiClient.send("cars/brands/${brand.id}/models")["models"]?.array?.mapNotNull { CatalogRow.from(it) } ?: emptyList()

    /** Production years for the model, newest first, or every year when the catalog has none. */
    suspend fun years(brand: CatalogRow, model: CatalogRow): List<CatalogRow> {
        val json = ApiClient.send("cars/years?source=${model.source}&brand_id=${brand.id}&model_id=${model.id}")
        return (json["years"]?.array ?: emptyList()).mapNotNull { it.int }.map { CatalogRow(it, it.toString(), "") }
    }

    /** Generations of a geoapi.ge model built in `year`, each with its photo. */
    suspend fun generations(brand: CatalogRow, model: CatalogRow, year: Int): List<CatalogRow> {
        val json = ApiClient.send("cars/models/${model.id}/generations?brand_id=${brand.id}&year=$year")
        return (json["generations"]?.array ?: emptyList()).mapNotNull { item ->
            val id = item.int("id") ?: return@mapNotNull null
            val name = item.string("name")?.takeIf { it.isNotEmpty() } ?: return@mapNotNull null
            val end = item.int("year_end")?.toString() ?: "…"
            val years = item.int("year_start")?.let { "$it–$end" } ?: ""
            CatalogRow(id, name, model.source, years, httpsUrl(item.string("photo")))
        }
    }

    /** Modifications (configurations) of the picked generation built in `year`. */
    suspend fun modifications(model: CatalogRow, generation: CatalogRow, year: Int): List<CatalogRow> {
        val json = ApiClient.send("cars/models/${model.id}/generations/${generation.id}/modifications?year=$year")
        return (json["modifications"]?.array ?: emptyList()).mapNotNull { item ->
            val id = item.int("id") ?: return@mapNotNull null
            val name = item.string("name")?.takeIf { it.isNotEmpty() } ?: return@mapNotNull null
            val detail = listOfNotNull(
                item.int("engine_volume_cc")?.let { "$it cm³" },
                item.int("power_hp")?.let { "$it hp" },
                item.string("fuel"),
                item.string("transmission"),
                item.string("drive"),
            ).filter { it.isNotEmpty() }.joinToString(" · ")
            CatalogRow(id, name, model.source, detail)
        }
    }
}

/** Body type names for the codes geoapi.ge uses; an unknown code is shown as it comes. */
object BodyLabel {
    private val names = mapOf(
        "sedan" to Triple("სედანი", "Sedan", "Седан"),
        "hatchback" to Triple("ჰეჩბეკი", "Hatchback", "Хэтчбек"),
        "liftback" to Triple("ლიფტბეკი", "Liftback", "Лифтбек"),
        "wagon" to Triple("უნივერსალი", "Wagon", "Универсал"),
        "coupe" to Triple("კუპე", "Coupe", "Купе"),
        "minivan" to Triple("მინივენი", "Minivan", "Минивэн"),
        "van" to Triple("ფურგონი", "Van", "Фургон"),
        "pickup" to Triple("პიკაპი", "Pickup", "Пикап"),
        "suv" to Triple("ჯიპი", "SUV", "Внедорожник"),
        "crossover" to Triple("კროსოვერი", "Crossover", "Кроссовер"),
        "convertible" to Triple("კაბრიოლეტი", "Convertible", "Кабриолет"),
        "cabrio" to Triple("კაბრიოლეტი", "Convertible", "Кабриолет"),
        "panel_van" to Triple("დახურული ფურგონი", "Panel van", "Цельнометаллический фургон"),
        "bus" to Triple("ავტობუსი", "Bus", "Автобус"),
        "truck" to Triple("სატვირთო", "Truck", "Грузовик"),
        "chassis_cab" to Triple("შასი კაბინით", "Chassis cab", "Шасси с кабиной"),
        "flatbed_truck" to Triple("ბორტიანი სატვირთო", "Flatbed truck", "Бортовой грузовик"),
        "tractor_unit" to Triple("საწევარი", "Tractor unit", "Седельный тягач"),
    )

    fun title(code: String, lang: String): String {
        val key = code.trim().lowercase().replace(" ", "_").replace("-", "_")
        val item = names[key] ?: return code
        return Copy.pick(lang, item.first, item.second, item.third)
    }
}
