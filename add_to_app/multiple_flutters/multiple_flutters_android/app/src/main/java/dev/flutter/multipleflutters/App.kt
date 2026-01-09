package dev.flutter.multipleflutters

import android.app.Application
import io.flutter.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.FlutterEngineGroup

/**
 * Application class for this app.
 *
 * This holds onto our engine group.
 */
class App : Application() {
    lateinit var engines: FlutterEngineGroup

    lateinit var engine: FlutterEngine

    override fun onCreate() {
        super.onCreate()
        Log.setLogLevel(Log.VERBOSE)
        engines = FlutterEngineGroup(this)
        engine = FlutterEngine(this)
        FlutterEngineCache.getInstance().put(engine.engineId.toString(), engine)
    }
}
