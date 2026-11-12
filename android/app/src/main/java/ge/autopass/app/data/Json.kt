package ge.autopass.app.data

import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener

/** Loose JSON reader that mirrors the iOS `JSON` helper: numbers as strings and strings as numbers both read. */
class Json(val raw: Any?) {

    companion object {
        fun parse(text: String): Json {
            if (text.isBlank()) return Json(JSONObject())
            return try {
                Json(JSONTokener(text).nextValue())
            } catch (_: Exception) {
                Json(JSONObject())
            }
        }

        private fun firstText(obj: JSONObject): String? {
            for (key in obj.keys()) {
                when (val value = obj.opt(key)) {
                    is String -> if (value.isNotEmpty()) return value
                    is JSONArray -> for (i in 0 until value.length()) {
                        val item = value.opt(i)
                        if (item is String && item.isNotEmpty()) return item
                    }
                }
            }
            return null
        }
    }

    private val obj: JSONObject? get() = raw as? JSONObject

    operator fun get(key: String): Json? {
        val o = obj ?: return null
        if (!o.has(key) || o.isNull(key)) return null
        return Json(o.opt(key))
    }

    val array: List<Json>
        get() {
            val a = raw as? JSONArray ?: return emptyList()
            return (0 until a.length()).map { Json(if (a.isNull(it)) null else a.opt(it)) }
        }

    val isObject: Boolean get() = raw is JSONObject
    val keys: List<String> get() = obj?.keys()?.asSequence()?.toList() ?: emptyList()

    fun string(key: String): String? = this[key]?.string
    fun int(key: String): Int? = this[key]?.int
    fun double(key: String): Double? = this[key]?.double
    fun bool(key: String): Boolean? = this[key]?.bool

    val string: String?
        get() = when (val v = raw) {
            is String -> v
            is Int, is Long -> v.toString()
            is Double -> if (v == Math.floor(v) && !v.isInfinite()) v.toLong().toString() else v.toString()
            is Number -> v.toString()
            else -> null
        }

    val int: Int?
        get() = when (val v = raw) {
            is Int -> v
            is Long -> v.toInt()
            is Number -> v.toInt()
            is String -> v.trim().toIntOrNull()
            else -> null
        }

    val double: Double?
        get() = when (val v = raw) {
            is Number -> v.toDouble()
            is String -> v.trim().toDoubleOrNull()
            else -> null
        }

    val bool: Boolean? get() = raw as? Boolean

    /** The server's error text, from `error`, `errors`, or `message`, as the iOS app reads it. */
    val failureText: String?
        get() {
            this["error"]?.let { e ->
                e.string?.takeIf { it.isNotEmpty() }?.let { return it }
                (e.raw as? JSONObject)?.let { o -> firstText(o)?.let { return it } }
            }
            (this["errors"]?.raw as? JSONObject)?.let { o -> firstText(o)?.let { return it } }
            this["message"]?.let { m ->
                (m.raw as? JSONObject)?.let { o -> firstText(o)?.let { return it } }
                m.string?.takeIf { it.isNotEmpty() }?.let { return it }
            }
            return null
        }
}

/** Builds a JSON request body from Kotlin values (maps, lists, numbers, strings, booleans, null). */
fun jsonBody(values: Map<String, Any?>): String = toJson(values).toString()

private fun toJson(value: Any?): Any = when (value) {
    null -> JSONObject.NULL
    is Map<*, *> -> JSONObject().apply { value.forEach { (k, v) -> put(k.toString(), toJson(v)) } }
    is List<*> -> JSONArray().apply { value.forEach { put(toJson(it)) } }
    else -> value
}
