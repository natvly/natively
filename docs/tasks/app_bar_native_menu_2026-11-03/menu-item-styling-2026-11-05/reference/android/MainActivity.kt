package dev.natively.bodymenu

import androidx.fragment.app.FragmentActivity
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.ContextThemeWrapper
import android.view.View
import android.view.WindowInsetsController
import android.view.WindowManager
import com.natively.android.NativelyAndroidBridge
import com.natively.android.NativelyAndroidHost
import com.natively.android.NativelyViewGroup
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

open class MainActivity : FragmentActivity() {
    companion object {
        const val TAG = "NativelyMainActivity"
        init {
            System.loadLibrary("natively_android")
        }
    }

    private var engine: FlutterEngine? = null
    private var navigationHost: NativelyAndroidHost? = null

    private external fun nativeIngressBeginHost()
    private external fun nativeIngressEndHost()
    private external fun nativeIngressCapture(uri: ByteArray, cold: Boolean): Boolean
    private external fun nativeIngressRejectMalformedInitial()

    override fun attachBaseContext(base: android.content.Context) {
        // Independent fixture activity variants avoid changing device settings.
        val configuration = Configuration(base.resources.configuration)
        val light = this is LightActivity || this is LargeActivity
        configuration.uiMode = (configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            (if (light) Configuration.UI_MODE_NIGHT_NO else Configuration.UI_MODE_NIGHT_YES)
        configuration.fontScale = if (this is LargeActivity) 1.8f else 1f
        super.attachBaseContext(base.createConfigurationContext(configuration))
    }

    override fun onCreate(savedInstanceState: Bundle?) {

        super.onCreate(savedInstanceState)
        Log.i(TAG, "onCreate: Initializing Natively Android Host")

        nativeIngressBeginHost()
        // A recreated Activity retains its old launch Intent. Only a fresh
        // ACTION_VIEW creation is an initial OS delivery.
        if (savedInstanceState == null && intent?.action == Intent.ACTION_VIEW) {
            captureIngress(intent, cold = true)
        }

        configureEdgeToEdge()

        val host = NativelyAndroidHost({ this })
        navigationHost = host
        NativelyAndroidHost.shared = host
        // FragmentManager restores old native containment before Dart boots.
        // No restored instance belongs to this newly allocated session epoch.
        host.removeStaleNavigationOwners()

        val rootLayout = NativelyViewGroup(this)
        setContentView(rootLayout)
        applyThemeDefaults(rootLayout, resources.configuration)

        host.rootView = rootLayout
        NativelyAndroidBridge.init(host)

        // Ensure Flutter loader is ready
        FlutterInjector.instance().flutterLoader().startInitialization(this)
        FlutterInjector.instance().flutterLoader().ensureInitializationComplete(this, null)

        // Launch Flutter engine running Natively Dart entrypoint once host container has real non-zero layout bounds
        val startEngine = {
            if (engine == null) {
                Log.i(TAG, "Starting Flutter Engine after rootLayout measurement: ${rootLayout.width}x${rootLayout.height}")
                val flutterEngine = FlutterEngine(this)
                val entrypoint = DartExecutor.DartEntrypoint.createDefault()
                flutterEngine.dartExecutor.executeDartEntrypoint(entrypoint)
                FlutterEngineCache.getInstance().put(Application.ENGINE_ID, flutterEngine)
                engine = flutterEngine
            }
        }

        if (rootLayout.isLaidOut && rootLayout.width > 0 && rootLayout.height > 0) {
            startEngine()
        } else {
            rootLayout.addOnLayoutChangeListener(object : android.view.View.OnLayoutChangeListener {
                override fun onLayoutChange(
                    v: android.view.View?,
                    left: Int,
                    top: Int,
                    right: Int,
                    bottom: Int,
                    oldLeft: Int,
                    oldTop: Int,
                    oldRight: Int,
                    oldBottom: Int
                ) {
                    if (right - left > 0 && bottom - top > 0) {
                        rootLayout.removeOnLayoutChangeListener(this)
                        startEngine()
                    }
                }
            })
        }
    }

    @Suppress("DEPRECATION")
    private fun configureEdgeToEdge() {
        // Phase 10 owns a full-window root viewport. System bars must therefore
        // overlay Natively content instead of carving opaque regions out of the
        // Activity's drawable area. Insets are still reported separately through
        // the environment packet so SafeArea can opt content back out.
        window.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS)
        window.clearFlags(
            WindowManager.LayoutParams.FLAG_TRANSLUCENT_STATUS or
                WindowManager.LayoutParams.FLAG_TRANSLUCENT_NAVIGATION
        )
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            // Do not let Android re-introduce an opaque/translucent protection
            // scrim over the content that Natively intentionally draws behind
            // the system bars.
            window.isStatusBarContrastEnforced = false
            window.isNavigationBarContrastEnforced = false
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            }
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
    }

    /**
     * Platform defaults behind Natively content: the root background and the
     * system-bar icon appearance follow the current night mode. This Activity
     * handles uiMode itself, so they are re-applied on a live change.
     */
    private fun applyThemeDefaults(rootView: View, configuration: Configuration) {
        val night = configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES
        val style = packageManager.getActivityInfo(componentName, 0).themeResource
            .takeIf { it != 0 } ?: applicationInfo.theme
        val themed = ContextThemeWrapper(createConfigurationContext(configuration), style)
        val background = themed.obtainStyledAttributes(intArrayOf(com.google.android.material.R.attr.colorSurface))
        try {
            rootView.setBackgroundColor(background.getColor(0, if (night) Color.BLACK else Color.WHITE))
        } finally {
            background.recycle()
        }
        applySystemBarAppearance(rootView, lightBars = !night)
    }

    @Suppress("DEPRECATION")
    private fun applySystemBarAppearance(rootView: View, lightBars: Boolean) {
        // WindowInsetsController depends on an attached DecorView. Calling
        // window.insetsController before setContentView() can crash on Android
        // 16 because PhoneWindow has not created its DecorView yet. Apply the
        // icon appearance through the attached Natively root instead.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            rootView.post {
                val controller = rootView.windowInsetsController ?: return@post
                val mask =
                    WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or
                        WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
                controller.setSystemBarsAppearance(if (lightBars) mask else 0, mask)
            }
            return
        }

        // Backward-compatible edge-to-edge appearance path for API 21-29.
        var visibility =
            View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
        if (lightBars && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            visibility = visibility or View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR
        }
        if (lightBars && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            visibility = visibility or View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR
        }
        rootView.systemUiVisibility = visibility
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        // This activity handles orientation, density, locale/layoutDirection,
        // fontScale and uiMode itself. Re-sample the complete environment so
        // non-size configuration changes (especially fontScale) reach Dart.
        NativelyAndroidHost.shared.rootView?.let { applyThemeDefaults(it, newConfig) }
        NativelyAndroidHost.shared.updateEnvironment()
    }

    override fun onDestroy() {
        nativeIngressEndHost()
        // The C++ bridge owns a Dart function pointer for native -> Dart events.
        // Clear it before destroying the Flutter/Dart engine; otherwise a later
        // Activity in this process can dispatch through a stale isolate pointer.
        NativelyAndroidBridge.shutdown()

        // The cache must not retain an engine after terminal Activity teardown.
        FlutterEngineCache.getInstance().remove(Application.ENGINE_ID)
        engine?.destroy()
        engine = null
        navigationHost = null
        super.onDestroy()
    }

    override fun onResume() {
        super.onResume()
        navigationHost?.updateEnvironment()
        navigationHost?.resumeDeferredNavigation()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == Intent.ACTION_VIEW) {
            captureIngress(intent, cold = false)
        }
    }

    private fun captureIngress(intent: Intent, cold: Boolean) {
        val uri = intent.dataString
        val accepted = uri != null && nativeIngressCapture(uri.toByteArray(Charsets.UTF_8), cold)
        if (!accepted) {
            if (cold) nativeIngressRejectMalformedInitial()
            Log.e(TAG, "Rejected malformed external URI delivery")
        }
    }
}

class LightActivity : MainActivity()
class LargeActivity : MainActivity()
