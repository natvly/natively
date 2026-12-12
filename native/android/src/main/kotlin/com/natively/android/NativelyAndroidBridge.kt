package com.natively.android

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.os.Looper
import androidx.annotation.Keep
import java.nio.ByteBuffer

/**
 * JNI bridge between C++ C ABI shim and Kotlin NativelyAndroidHost.
 */
// JNI resolves the bridge and its methods by name after Android shrinking.
@Keep
object NativelyAndroidBridge {
    init {
        try {
            System.loadLibrary("natively_android")
        } catch (e: UnsatisfiedLinkError) {
            // Ignored if running in local unit test environments where native lib is absent
        }
    }

    /**
     * Initializes the bridge, connecting the host's event dispatcher to the native C++ callback.
     */
    @JvmStatic
    fun init(host: NativelyAndroidHost = NativelyAndroidHost.shared) {
        host.eventDispatcher = { nodeId, eventType, payload ->
            nativeDispatchEvent(nodeId, eventType, payload)
        }
    }

    /**
     * Invoked from C++ natively_android_apply_mutations.
     */
    @JvmStatic
    fun applyMutations(buffer: ByteBuffer): Int {
        return NativelyAndroidHost.shared.applyMutations(buffer).code
    }

    /**
     * Invoked from C++ natively_android_measure_text.
     */
    @JvmStatic
    fun measureText(requestBuffer: ByteBuffer, responseBuffer: ByteBuffer): Long {
        return NativelyMeasurementHost.measureBatch(requestBuffer, responseBuffer)
    }

    @JvmStatic
    fun measureTextWithDiagnostics(
        requestBuffer: ByteBuffer, responseBuffer: ByteBuffer, diagnosticBuffer: ByteBuffer
    ): Long = NativelyMeasurementHost.measureBatch(
        requestBuffer, responseBuffer, diagnosticBuffer = diagnosticBuffer
    )

    /**
     * Invoked from C++ natively_android_mount_content_root.
     */
    @JvmStatic
    fun mountContentRoot(nodeId: Long): Int {
        return NativelyAndroidHost.shared.mountContentRoot(nodeId).code
    }

    /**
     * Invoked from C++ natively_android_reset.
     */
    @JvmStatic
    fun navigationEpoch(): Long {
        if (android.os.Looper.myLooper() != android.os.Looper.getMainLooper()) return 0L
        return NativelyAndroidHost.shared.navigationEpoch
    }

    @JvmStatic
    fun reset() {
        val host = NativelyAndroidHost.shared
        host.reset()
        init(host)
    }

    /**
     * Tears down the Activity-owned runtime host.
     *
     * Unlike [reset], this is terminal for the current Flutter/Dart engine:
     * the native C++ dispatcher must be cleared before the Dart isolate is
     * destroyed so no later Android View event can call a stale Dart function
     * pointer. The platform root is also released to avoid retaining the
     * destroyed Activity.
     */
    @JvmStatic
    fun shutdown(host: NativelyAndroidHost = NativelyAndroidHost.shared) {
        nativeClearEventDispatcher()
        host.reset()
        host.onAppBarStatusIconBrightnessChanged = null
        host.rootView = null
    }

    /**
     * Invoked from C++ natively_android_view_count.
     */
    @JvmStatic
    fun viewCount(): Long {
        return NativelyAndroidHost.shared.registry.size.toLong()
    }

    /**
     * Invoked from C++ natively_android_trigger_event.
     */
    @JvmStatic
    fun triggerEvent(nodeId: Long, eventType: String): Int {
        return NativelyAndroidHost.shared.triggerEvent(nodeId, eventType)
    }

    /**
     * Invoked from C++ natively_android_is_host_ready.
     */
    @JvmStatic
    fun isHostReady(): Int {
        return if (NativelyAndroidHost.shared.isHostReady) 1 else 0
    }

    @Keep
    @JvmStatic
    fun requestRuntimeFrame() {
        check(Looper.myLooper() == Looper.getMainLooper())
        NativelyAndroidHost.shared.scheduleRuntimeFrame()
    }

    @JvmStatic
    fun appBarStatusIconVersion(): Int = NativelyAndroidHost.shared.appBarStatusIconVersion

    /** Invoked from C++ natively_android_get_environment. */
    @JvmStatic
    fun getEnvironment(outBuffer: ByteBuffer): Int {
        if (outBuffer.capacity() < 192) return -2
        val snapshot = NativelyAndroidHost.shared.sampleEnvironment()
        val bytes = snapshot.encodeRoot()
        outBuffer.clear()
        outBuffer.put(bytes)
        return 0
    }

    /** Invoked from C++ natively_android_get_system_color_schemes. */
    @JvmStatic
    fun getSystemColorSchemes(outBuffer: ByteBuffer): Int {
        val schemes = NativelyAndroidHost.shared.currentSystemColorSchemes() ?: return 0
        val bytes = schemes.toByteArray(Charsets.UTF_8)
        if (outBuffer.capacity() < bytes.size) return -2
        outBuffer.clear()
        outBuffer.put(bytes)
        return bytes.size
    }

    /**
     * Sets UTF-8 text into Android ClipboardManager. An empty string clears the
     * plain-text clipboard instead of retaining a process-local shadow value.
     */
    @JvmStatic
    fun clipboardSetText(text: String): Int {
        val context = NativelyAndroidHost.shared.contextProvider()
            ?: return NativelyWireError.HOST_NOT_READY.code
        return try {
            val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
                ?: return NativelyWireError.HOST_NOT_READY.code
            if (text.isEmpty()) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    clipboard.clearPrimaryClip()
                } else {
                    clipboard.setPrimaryClip(ClipData.newPlainText("text", ""))
                }
            } else {
                clipboard.setPrimaryClip(ClipData.newPlainText("text", text))
            }
            NativelyWireError.OK.code
        } catch (_: Throwable) {
            NativelyWireError.HOST_NOT_READY.code
        }
    }

    @Keep
    @JvmStatic
    fun resolveColor(nodeId: Long, encoded: String, output: ByteBuffer): Int {
        if (output.capacity() < 36) return NativelyWireError.INVALID_LENGTH.code
        if (Looper.myLooper() != Looper.getMainLooper()) return NativelyWireError.THREAD_VIOLATION.code
        val view = NativelyAndroidHost.shared.registry[nodeId]
            ?: return NativelyWireError.UNKNOWN_NODE_ID.code
        return try {
            val color = NativelyColor.decode(encoded).resolved(view.context)
            output.order(java.nio.ByteOrder.nativeOrder())
            output.putDouble(0, color.alpha)
            output.putDouble(8, color.red)
            output.putDouble(16, color.green)
            output.putDouble(24, color.blue)
            output.putInt(32, color.space)
            NativelyWireError.OK.code
        } catch (_: Exception) {
            NativelyWireError.INVALID_PROPERTY_TYPE.code
        }
    }

    /** Gets the current text directly from Android ClipboardManager. */
    @JvmStatic
    fun clipboardGetText(): String? {
        val context = NativelyAndroidHost.shared.contextProvider()
            ?: throw IllegalStateException("Android clipboard context is unavailable")
        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            ?: throw IllegalStateException("Android ClipboardManager is unavailable")
        val clip = clipboard.primaryClip ?: return null
        if (clip.itemCount <= 0) return null
        return clip.getItemAt(0).coerceToText(context)?.toString()?.takeIf { it.isNotEmpty() }
    }

    /** Checks if Android ClipboardManager currently contains non-empty text. */
    @JvmStatic
    fun clipboardHasText(): Int {
        val context = NativelyAndroidHost.shared.contextProvider()
            ?: return NativelyWireError.HOST_NOT_READY.code
        return try {
            val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
                ?: return NativelyWireError.HOST_NOT_READY.code
            val clip = clipboard.primaryClip
            val hasText = clip != null && clip.itemCount > 0 &&
                !clip.getItemAt(0).coerceToText(context).isNullOrEmpty()
            if (hasText) 1 else 0
        } catch (_: Throwable) {
            NativelyWireError.HOST_NOT_READY.code
        }
    }

    /**
     * Dispatches native event to registered Dart function pointer via C++.
     */
    @JvmStatic
    external fun nativeDispatchEvent(nodeId: Long, eventType: String, payload: ByteArray?)

    /**
     * Clears the C++-owned Dart event dispatcher without reinitializing it.
     * Used only for terminal Activity/engine teardown.
     */
    @JvmStatic
    external fun nativeClearEventDispatcher()
}
