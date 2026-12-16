package dev.flutter.multipleflutters

import android.app.Application
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngineGroup

/**
 * Application class for this app.
 *
 * This holds onto our engine group.
 */
class App : Application() {
    lateinit var engines: FlutterEngineGroup

    override fun onCreate() {
        super.onCreate()
        if (!BuildConfig.DEBUG) {
            FlutterInjector.setInstance(
                FlutterInjector.Builder()
                    .setDeferredComponentManager(LocalDeferredLibraryManager(this))
                    .build()
            )
        }
        engines = FlutterEngineGroup(this)
    }
}
