package dev.natively.example.imagecomposition

import android.app.Application
import io.flutter.FlutterInjector

class Application : Application() {
    companion object {
        const val ENGINE_ID = "natively_engine"
    }

    override fun onCreate() {
        super.onCreate()

        // Initialize the managed Flutter Zero runtime early for the Natively host.
        FlutterInjector.instance().flutterLoader().startInitialization(this)
        FlutterInjector.instance().flutterLoader().ensureInitializationComplete(this, null)
    }
}
