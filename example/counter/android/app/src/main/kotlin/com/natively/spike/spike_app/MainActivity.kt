package com.natively.spike.spike_app

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.util.Log
import com.natively.android.NativelyAndroidBridge
import com.natively.android.NativelyAndroidHost
import com.natively.android.NativelyViewGroup
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

class MainActivity : Activity() {
    companion object {
        const val TAG = "NativelyMainActivity"
        init {
            try {
                System.loadLibrary("natively_android")
                Log.i(TAG, "Successfully loaded libnatively_android.so")
            } catch (e: UnsatisfiedLinkError) {
                try {
                    System.loadLibrary("natively_spike")
                    Log.i(TAG, "Successfully loaded libnatively_spike.so")
                } catch (e2: UnsatisfiedLinkError) {
                    Log.e(TAG, "Failed to load natively library", e2)
                }
            }
        }
    }

    private var engine: FlutterEngine? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Log.i(TAG, "onCreate: Initializing Natively Android Host")

        val host = NativelyAndroidHost({ this })
        NativelyAndroidHost.shared = host

        val rootLayout = NativelyViewGroup(this).apply {
            setBackgroundColor(Color.WHITE)
        }
        setContentView(rootLayout)

        host.rootView = rootLayout
        NativelyAndroidBridge.init(host)

        // Ensure Flutter loader is ready
        FlutterInjector.instance().flutterLoader().startInitialization(this)
        FlutterInjector.instance().flutterLoader().ensureInitializationComplete(this, null)

        // Launch Flutter engine running Natively Dart entrypoint once host container is ready
        val flutterEngine = FlutterEngine(this)
        val entrypoint = DartExecutor.DartEntrypoint.createDefault()
        flutterEngine.dartExecutor.executeDartEntrypoint(entrypoint)
        FlutterEngineCache.getInstance().put(Application.ENGINE_ID, flutterEngine)
        engine = flutterEngine
    }

    override fun onDestroy() {
        engine?.destroy()
        engine = null
        NativelyAndroidHost.shared.reset()
        super.onDestroy()
    }
}
