package ge.autopass.app

import android.app.Application
import ge.autopass.app.data.AppLock
import ge.autopass.app.data.Prefs
import ge.autopass.app.data.SecureStore

class AutopassApp : Application() {
    override fun onCreate() {
        super.onCreate()
        Prefs.init(this)
        SecureStore.init(this)
        AppLock.init()
    }
}
