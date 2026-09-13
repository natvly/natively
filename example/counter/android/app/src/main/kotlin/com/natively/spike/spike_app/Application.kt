package com.natively.spike.spike_app

import android.app.Application
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

class Application : Application() {
    companion object {
        const val ENGINE_ID = "natively_spike_engine"
    }

    private var engine: FlutterEngine? = null

    override fun onCreate() {
        super.onCreate()

        // Ensure Flutter engine loader is initialized
        FlutterInjector.instance().flutterLoader().startInitialization(this)
        FlutterInjector.instance().flutterLoader().ensureInitializationComplete(this, null)

        // Create headless FlutterEngine to run Dart main()
        val flutterEngine = FlutterEngine(this)
        val entrypoint = DartExecutor.DartEntrypoint.createDefault()
        flutterEngine.dartExecutor.executeDartEntrypoint(entrypoint)

        // Cache engine so other components can reference it if needed
        FlutterEngineCache.getInstance().put(ENGINE_ID, flutterEngine)
        engine = flutterEngine
    }

    override fun onTerminate() {
        engine?.destroy()
        engine = null
        super.onTerminate()
    }
}
