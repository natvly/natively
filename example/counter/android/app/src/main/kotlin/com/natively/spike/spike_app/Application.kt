package com.natively.spike.spike_app

import android.app.Application
import io.flutter.FlutterInjector

class Application : Application() {
    companion object {
        const val ENGINE_ID = "natively_spike_engine"
    }

    override fun onCreate() {
        super.onCreate()
        // Initialize Flutter loader
        FlutterInjector.instance().flutterLoader().startInitialization(this)
        FlutterInjector.instance().flutterLoader().ensureInitializationComplete(this, null)
    }
}
