package ge.autopass.app.data

import ge.autopass.app.BuildConfig

/** The one place that knows the backend address. Debug builds can override it with -PautopassServer. */
object Server {
    val origin: String = BuildConfig.SERVER.trimEnd('/')
    val privacy: String get() = "$origin/privacy"
    val sedan: String get() = "$origin/v4/car-sedan.webp"

    fun api(path: String): String = "$origin/api/${path.trim('/')}"
}
