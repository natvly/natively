package com.natively.android

import java.nio.ByteBuffer

/**
 * JNI bridge between C++ C ABI shim and Kotlin NativelyAndroidHost.
 */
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
    fun reset() {
        val host = NativelyAndroidHost.shared
        host.reset()
        init(host)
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

    /**
     * Dispatches native event to registered Dart function pointer via C++.
     */
    @JvmStatic
    external fun nativeDispatchEvent(nodeId: Long, eventType: String, payload: ByteArray?)
}
