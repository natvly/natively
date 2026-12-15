#include <jni.h>
#include <android/log.h>
#include <unistd.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <cmath>
#include <random>
#include <string>
#include <limits>

#include "natively_android.h"
#include "natively_ingress_store.h"

#define TAG "NativelyAndroid"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, TAG, __VA_ARGS__)

static JavaVM* s_jvm = nullptr;
static NativelyEventDispatcher s_event_dispatcher = nullptr;
static jclass s_bridge_class = nullptr;
static jmethodID s_apply_mutations_mid = nullptr;
static jmethodID s_mount_content_root_mid = nullptr;
static jmethodID s_reset_mid = nullptr;
static jmethodID s_navigation_epoch_mid = nullptr;
static bool s_reset_failed = false;
static jmethodID s_view_count_mid = nullptr;
static jmethodID s_trigger_event_mid = nullptr;
static jmethodID s_is_host_ready_mid = nullptr;
static jmethodID s_request_runtime_frame_mid = nullptr;
static jmethodID s_measure_text_mid = nullptr;
static jmethodID s_measure_text_with_diagnostics_mid = nullptr;
static jmethodID s_get_environment_mid = nullptr;
static jmethodID s_get_system_color_schemes_mid = nullptr;
static jmethodID s_app_bar_status_icon_version_mid = nullptr;
static jmethodID s_clipboard_set_text_mid = nullptr;
static jmethodID s_clipboard_get_text_mid = nullptr;
static jmethodID s_clipboard_has_text_mid = nullptr;
static natively::IngressStore s_ingress_store;

static uint64_t new_ingress_incarnation() {
    std::random_device random;
    uint64_t incarnation = 0;
    while (incarnation == 0) {
        incarnation = (static_cast<uint64_t>(random()) << 32) | random();
    }
    return incarnation;
}

// Acceptance test instrumentation
static int64_t s_commit_count = 0;
static int64_t s_materialized_count = 0;

static JNIEnv* get_jni_env(bool* attached) {
    *attached = false;
    if (!s_jvm) return nullptr;
    JNIEnv* env = nullptr;
    jint res = s_jvm->GetEnv((void**)&env, JNI_VERSION_1_6);
    if (res == JNI_EDETACHED) {
        if (s_jvm->AttachCurrentThread(&env, nullptr) == JNI_OK) {
            *attached = true;
        } else {
            LOGE("Failed to attach thread to JVM");
            return nullptr;
        }
    }
    return env;
}

static void release_jni_env(bool attached) {
    if (attached && s_jvm) {
        s_jvm->DetachCurrentThread();
    }
}

static void ensure_bridge_class(JNIEnv* env) {
    if (s_bridge_class == nullptr && env != nullptr) {
        jclass local_class = env->FindClass("com/natively/android/NativelyAndroidBridge");
        if (local_class != nullptr) {
            s_bridge_class = (jclass)env->NewGlobalRef(local_class);
            env->DeleteLocalRef(local_class);

            s_apply_mutations_mid = env->GetStaticMethodID(
                s_bridge_class, "applyMutations", "(Ljava/nio/ByteBuffer;)I");
            s_measure_text_mid = env->GetStaticMethodID(
                s_bridge_class, "measureText", "(Ljava/nio/ByteBuffer;Ljava/nio/ByteBuffer;)J");
            s_measure_text_with_diagnostics_mid = env->GetStaticMethodID(
                s_bridge_class, "measureTextWithDiagnostics",
                "(Ljava/nio/ByteBuffer;Ljava/nio/ByteBuffer;Ljava/nio/ByteBuffer;)J");
            if (s_measure_text_with_diagnostics_mid == nullptr && env->ExceptionCheck()) {
                env->ExceptionClear(); // The legacy bridge remains supported.
            }
            s_mount_content_root_mid = env->GetStaticMethodID(
                s_bridge_class, "mountContentRoot", "(J)I");
            s_navigation_epoch_mid = env->GetStaticMethodID(
                s_bridge_class, "navigationEpoch", "()J");
            s_reset_mid = env->GetStaticMethodID(
                s_bridge_class, "reset", "()V");
            s_view_count_mid = env->GetStaticMethodID(
                s_bridge_class, "viewCount", "()J");
            s_trigger_event_mid = env->GetStaticMethodID(
                s_bridge_class, "triggerEvent", "(JLjava/lang/String;)I");
            s_is_host_ready_mid = env->GetStaticMethodID(
                s_bridge_class, "isHostReady", "()I");
            s_request_runtime_frame_mid = env->GetStaticMethodID(
                s_bridge_class, "requestRuntimeFrame", "()V");
            if (s_request_runtime_frame_mid == nullptr && env->ExceptionCheck()) {
                env->ExceptionClear();
            }
            s_get_environment_mid = env->GetStaticMethodID(
                s_bridge_class, "getEnvironment", "(Ljava/nio/ByteBuffer;)I");
            s_get_system_color_schemes_mid = env->GetStaticMethodID(
                s_bridge_class, "getSystemColorSchemes", "(Ljava/nio/ByteBuffer;)I");
            s_app_bar_status_icon_version_mid = env->GetStaticMethodID(
                s_bridge_class, "appBarStatusIconVersion", "()I");
            if (s_app_bar_status_icon_version_mid == nullptr && env->ExceptionCheck()) {
                env->ExceptionClear(); // Earlier application bridges lack the opt-in.
            }
            s_clipboard_set_text_mid = env->GetStaticMethodID(
                s_bridge_class, "clipboardSetText", "(Ljava/lang/String;)I");
            s_clipboard_get_text_mid = env->GetStaticMethodID(
                s_bridge_class, "clipboardGetText", "()Ljava/lang/String;");
            s_clipboard_has_text_mid = env->GetStaticMethodID(
                s_bridge_class, "clipboardHasText", "()I");
        } else {
            LOGE("Failed to find com/natively/android/NativelyAndroidBridge class");
        }
    }
}

extern "C" __attribute__((visibility("default"))) uint32_t natively_android_image_abi_version() { return 1; }

extern "C" {

JNIEXPORT jint JNI_OnLoad(JavaVM* vm, void* reserved) {
    s_jvm = vm;
    LOGI("[NativelyAndroid] JNI_OnLoad, JavaVM: %p", vm);
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env != nullptr) {
        ensure_bridge_class(env);
    }
    release_jni_env(attached);
    return JNI_VERSION_1_6;
}

JNIEXPORT void JNICALL
Java_com_natively_android_NativelyAndroidBridge_nativeClearEventDispatcher(
    JNIEnv* env,
    jclass clazz
) {
    // The dispatcher is a Dart function pointer owned by the current isolate.
    // It must never survive destruction of that isolate/FlutterEngine.
    s_event_dispatcher = nullptr;
}

JNIEXPORT void JNICALL
Java_com_natively_counter_MainActivity_nativeIngressBeginHost(
    JNIEnv*, jobject
) {
    s_ingress_store.begin_host(new_ingress_incarnation());
}

JNIEXPORT void JNICALL
Java_com_natively_counter_MainActivity_nativeIngressEndHost(
    JNIEnv*, jobject
) {
    s_ingress_store.end_host();
}

JNIEXPORT jboolean JNICALL
Java_com_natively_counter_MainActivity_nativeIngressCapture(
    JNIEnv* env, jobject, jbyteArray uri_bytes, jboolean cold
) {
    if (uri_bytes == nullptr) return JNI_FALSE;
    const jsize length = env->GetArrayLength(uri_bytes);
    if (length < 1 || length > 8192) return JNI_FALSE;

    std::string uri(static_cast<size_t>(length), '\0');
    env->GetByteArrayRegion(uri_bytes, 0, length,
                            reinterpret_cast<jbyte*>(&uri[0]));
    if (env->ExceptionCheck()) return JNI_FALSE;
    return s_ingress_store.capture(uri, cold == JNI_TRUE) != 0
        ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT void JNICALL
Java_com_natively_counter_MainActivity_nativeIngressRejectMalformedInitial(
    JNIEnv*, jobject
) {
    s_ingress_store.reject_malformed_initial();
}

JNIEXPORT void JNICALL
Java_com_natively_android_NativelyAndroidBridge_nativeDispatchEvent(
    JNIEnv* env,
    jclass clazz,
    jlong nodeId,
    jstring eventType,
    jbyteArray payload
) {
    if (s_event_dispatcher == nullptr || eventType == nullptr) {
        return;
    }

    const char* c_event_type = env->GetStringUTFChars(eventType, nullptr);
    jbyte* c_payload = nullptr;
    jsize payload_len = 0;

    if (payload != nullptr) {
        payload_len = env->GetArrayLength(payload);
        c_payload = env->GetByteArrayElements(payload, nullptr);
    }

    s_event_dispatcher(
        (uint64_t)nodeId,
        c_event_type,
        (const uint8_t*)c_payload,
        (uint64_t)payload_len
    );

    if (payload != nullptr && c_payload != nullptr) {
        env->ReleaseByteArrayElements(payload, c_payload, JNI_ABORT);
    }
    env->ReleaseStringUTFChars(eventType, c_event_type);
}

// -----------------------------------------------------------------------------
// Stable C ABI Exports
// -----------------------------------------------------------------------------

__attribute__((visibility("default")))
uint32_t natively_android_abi_version(void) {
    return 9;
}

__attribute__((visibility("default")))
uint32_t natively_android_ingress_abi_version(void) {
    return 1;
}

__attribute__((visibility("default")))
int32_t natively_android_ingress_initial(
    uint64_t epoch, natively::IngressRecord* record,
    uint8_t* buffer, uint32_t capacity
) {
    return s_ingress_store.read(true, epoch, record, buffer, capacity);
}

__attribute__((visibility("default")))
int32_t natively_android_ingress_next(
    uint64_t epoch, natively::IngressRecord* record,
    uint8_t* buffer, uint32_t capacity
) {
    return s_ingress_store.read(false, epoch, record, buffer, capacity);
}

__attribute__((visibility("default")))
int32_t natively_android_ingress_bind(
    uint64_t epoch, natively::IngressStore::Notification callback
) {
    return s_ingress_store.bind(epoch, callback);
}

__attribute__((visibility("default")))
int32_t natively_android_ingress_ack(
    uint64_t epoch, uint64_t incarnation, uint64_t sequence
) {
    return s_ingress_store.acknowledge(epoch, incarnation, sequence);
}

__attribute__((visibility("default")))
void natively_android_ingress_unbind(uint64_t epoch) {
    s_ingress_store.unbind(epoch);
}

__attribute__((visibility("default")))
uint32_t natively_android_supports_scoped_retirement(void) {
    return 1;
}

__attribute__((visibility("default")))
uint32_t natively_android_supports_zero_edit_navigation(void) {
    return 1;
}

__attribute__((visibility("default")))
int32_t natively_android_apply_mutations(const uint8_t* buffer, uint64_t length) {
    if (buffer == nullptr) {
        return -1; // NATIVELY_ERROR_NULL_POINTER
    }
    if (length < 16) {
        return -2; // NATIVELY_ERROR_INVALID_LENGTH
    }
    if (gettid() != getpid()) {
        return -14; // NATIVELY_ERROR_THREAD_VIOLATION
    }

    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) {
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || s_apply_mutations_mid == nullptr) {
        release_jni_env(attached);
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }

    jobject direct_buf = env->NewDirectByteBuffer((void*)buffer, length);
    if (direct_buf == nullptr) {
        release_jni_env(attached);
        return -1;
    }

    jint result = env->CallStaticIntMethod(s_bridge_class, s_apply_mutations_mid, direct_buf);
    env->DeleteLocalRef(direct_buf);
    release_jni_env(attached);

    return (int32_t)result;
}

__attribute__((visibility("default")))
uint32_t natively_android_measurement_abi_version(void) {
    return 3;
}

__attribute__((visibility("default")))
uint32_t natively_android_glass_fallback_version(void) {
    return 1;
}

__attribute__((visibility("default")))
uint32_t natively_android_static_appbar_measurement_abi_version(void) {
    return 7;
}

__attribute__((visibility("default")))
uint32_t natively_android_app_bar_content_abi_version(void) {
    return 1;
}

__attribute__((visibility("default")))
uint32_t natively_android_app_bar_button_abi_version(void) {
    return 1;
}

__attribute__((visibility("default")))
uint32_t natively_android_native_theme_abi_version(void) {
    return 1;
}

__attribute__((visibility("default")))
uint32_t natively_android_color_abi_version(void) {
    return 2;
}

// Bounded synchronous color snapshot. No caller buffers survive this call.
__attribute__((visibility("default")))
int32_t natively_android_resolve_color(uint64_t node_id, const uint8_t* record,
                                      uint32_t length, double* rgba, uint32_t* space) {
    if (!record || !rgba || !space) return -1;
    if (length == 0 || node_id == 0) return -2;
    if (memchr(record, 0, length)) return -12;
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (!env) return -19;
    ensure_bridge_class(env);
    if (!s_bridge_class) { release_jni_env(attached); return -19; }
    jmethodID method = env->GetStaticMethodID(s_bridge_class, "resolveColor", "(JLjava/lang/String;Ljava/nio/ByteBuffer;)I");
    if (!method) {
        if (env->ExceptionCheck()) env->ExceptionClear();
        release_jni_env(attached); return -19;
    }
    // Canonical color descriptions contain only JSON numbers and ASCII names.
    std::string encoded(reinterpret_cast<const char*>(record), length);
    jstring input = env->NewStringUTF(encoded.c_str());
    alignas(double) uint8_t output[40] = {};
    jobject buffer = env->NewDirectByteBuffer(output, sizeof(output));
    int32_t result = -19;
    if (input && buffer) result = env->CallStaticIntMethod(s_bridge_class, method,
        static_cast<jlong>(node_id), input, buffer);
    if (env->ExceptionCheck()) { env->ExceptionClear(); result = -12; }
    if (result == 0) {
        memcpy(rgba, output, sizeof(double) * 4);
        memcpy(space, output + sizeof(double) * 4, sizeof(uint32_t));
    }
    if (input) env->DeleteLocalRef(input);
    if (buffer) env->DeleteLocalRef(buffer);
    release_jni_env(attached);
    return result;
}

__attribute__((visibility("default")))
uint32_t natively_android_label_button_variants_abi_version(void) {
    return 1;
}

__attribute__((visibility("default")))
uint32_t natively_android_native_button_typography_abi_version(void) {
    return 1;
}

__attribute__((visibility("default")))
uint32_t natively_android_native_button_icon_metrics_abi_version(void) {
    return 1;
}

uint32_t natively_android_content_button_measurement_abi_version(void) {
    return 5;
}

uint32_t natively_android_styled_button_measurement_abi_version(void) {
    return 4;
}

static int32_t measure_text(
    const uint8_t* request_bytes,
    uint64_t request_len,
    uint8_t* response_bytes,
    uint64_t response_capacity,
    uint64_t* out_response_len,
    uint8_t* diagnostic_bytes,
    uint64_t diagnostic_capacity,
    uint64_t* out_diagnostic_length
) {
    if (out_response_len != nullptr) *out_response_len = 0;
    if (out_diagnostic_length != nullptr) *out_diagnostic_length = 0;
    if (request_bytes == nullptr || response_bytes == nullptr || out_response_len == nullptr) {
        return -1; // NATIVELY_ERROR_NULL_POINTER
    }
    if (request_len < 16 || request_len > std::numeric_limits<int32_t>::max() ||
        response_capacity > std::numeric_limits<int32_t>::max()) {
        return -2; // NATIVELY_ERROR_INVALID_LENGTH
    }
    if (gettid() != getpid()) {
        return -14; // NATIVELY_ERROR_THREAD_VIOLATION
    }

    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) {
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || s_measure_text_mid == nullptr) {
        release_jni_env(attached);
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }

    jobject req_direct = env->NewDirectByteBuffer((void*)request_bytes, request_len);
    jobject resp_direct = env->NewDirectByteBuffer((void*)response_bytes, response_capacity);
    if (req_direct == nullptr || resp_direct == nullptr) {
        if (req_direct) env->DeleteLocalRef(req_direct);
        if (resp_direct) env->DeleteLocalRef(resp_direct);
        release_jni_env(attached);
        return -1;
    }

    jobject diagnostic_direct = nullptr;
    diagnostic_capacity = diagnostic_capacity > 256 ? 256 : diagnostic_capacity;
    if (diagnostic_bytes != nullptr && out_diagnostic_length != nullptr &&
        diagnostic_capacity > 16 && s_measure_text_with_diagnostics_mid != nullptr) {
        memset(diagnostic_bytes, 0, 16);
        diagnostic_direct = env->NewDirectByteBuffer(diagnostic_bytes, diagnostic_capacity);
        if (diagnostic_direct == nullptr && env->ExceptionCheck()) {
            env->ExceptionClear(); // Optional storage cannot change the measurement result.
        }
    }
    jlong result = diagnostic_direct != nullptr
        ? env->CallStaticLongMethod(s_bridge_class, s_measure_text_with_diagnostics_mid,
                                    req_direct, resp_direct, diagnostic_direct)
        : env->CallStaticLongMethod(s_bridge_class, s_measure_text_mid, req_direct, resp_direct);
    const bool failed = env->ExceptionCheck();
    if (failed) env->ExceptionClear();
    if (diagnostic_direct != nullptr) {
        if (!failed) {
            const uint32_t text_length =
                static_cast<uint32_t>(diagnostic_bytes[12]) |
                (static_cast<uint32_t>(diagnostic_bytes[13]) << 8) |
                (static_cast<uint32_t>(diagnostic_bytes[14]) << 16) |
                (static_cast<uint32_t>(diagnostic_bytes[15]) << 24);
            if (text_length > 0 && text_length <= diagnostic_capacity - 16) {
                *out_diagnostic_length = 16 + text_length;
            }
        }
        env->DeleteLocalRef(diagnostic_direct);
    }
    env->DeleteLocalRef(req_direct);
    env->DeleteLocalRef(resp_direct);
    release_jni_env(attached);

    if (failed) return -105;
    if (result < 0) {
        return (int32_t)result;
    }
    if (static_cast<uint64_t>(result) > response_capacity) return -107;
    *out_response_len = (uint64_t)result;
    return 0; // NATIVELY_OK
}

__attribute__((visibility("default")))
int32_t natively_android_measure_text(
    const uint8_t* request_bytes, uint64_t request_len, uint8_t* response_bytes,
    uint64_t response_capacity, uint64_t* out_response_len
) {
    return measure_text(request_bytes, request_len, response_bytes, response_capacity,
                        out_response_len, nullptr, 0, nullptr);
}

__attribute__((visibility("default")))
int32_t natively_android_measure_text_with_diagnostics_v1(
    const uint8_t* request_bytes, uint64_t request_len, uint8_t* response_bytes,
    uint64_t response_capacity, uint64_t* out_response_len, uint8_t* diagnostic_bytes,
    uint64_t diagnostic_capacity, uint64_t* out_diagnostic_length
) {
    return measure_text(request_bytes, request_len, response_bytes, response_capacity,
                        out_response_len, diagnostic_bytes, diagnostic_capacity,
                        out_diagnostic_length);
}

__attribute__((visibility("default")))
void natively_android_register_event_dispatcher(NativelyEventDispatcher dispatcher) {
    s_event_dispatcher = dispatcher;
}

__attribute__((visibility("default")))
void natively_android_set_root_view(void* root_view_ptr) {
    // Managed directly through Kotlin NativelyAndroidHost.rootView
}

__attribute__((visibility("default")))
int32_t natively_android_mount_content_root(uint64_t node_id) {
    if (gettid() != getpid()) {
        return -14; // NATIVELY_ERROR_THREAD_VIOLATION
    }

    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return -19;

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || s_mount_content_root_mid == nullptr) {
        release_jni_env(attached);
        return -19;
    }

    jint result = env->CallStaticIntMethod(s_bridge_class, s_mount_content_root_mid, (jlong)node_id);
    release_jni_env(attached);
    return (int32_t)result;
}

__attribute__((visibility("default")))
uint64_t natively_android_navigation_epoch(void) {
    if (s_reset_failed) return 0;
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return 0;
    ensure_bridge_class(env);
    jlong epoch = 0;
    if (!env->ExceptionCheck() && s_bridge_class != nullptr && s_navigation_epoch_mid != nullptr) {
        epoch = env->CallStaticLongMethod(s_bridge_class, s_navigation_epoch_mid);
    }
    if (env->ExceptionCheck()) {
        env->ExceptionClear();
        epoch = 0;
    }
    release_jni_env(attached);
    return epoch > 0 ? static_cast<uint64_t>(epoch) : 0;
}

__attribute__((visibility("default")))
void natively_android_reset(void) {
    s_reset_failed = true;
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env != nullptr) {
        ensure_bridge_class(env);
        if (!env->ExceptionCheck() && s_bridge_class != nullptr && s_reset_mid != nullptr) {
            env->CallStaticVoidMethod(s_bridge_class, s_reset_mid);
            s_reset_failed = env->ExceptionCheck();
        }
        // Reset has a void ABI. The epoch query reports unavailable until a
        // later reset succeeds; never leave a pending Java exception in Dart.
        if (env->ExceptionCheck()) env->ExceptionClear();
    }
    release_jni_env(attached);
    s_event_dispatcher = nullptr;
}

__attribute__((visibility("default")))
void* natively_android_get_view(uint64_t node_id) {
    return nullptr;
}

__attribute__((visibility("default")))
uint64_t natively_android_view_count(void) {
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return 0;

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || s_view_count_mid == nullptr) {
        release_jni_env(attached);
        return 0;
    }

    jlong count = env->CallStaticLongMethod(s_bridge_class, s_view_count_mid);
    release_jni_env(attached);
    return (uint64_t)count;
}

__attribute__((visibility("default")))
int32_t natively_android_trigger_event(uint64_t node_id, const char* event_type) {
    if (event_type == nullptr) return -1;

    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return -1;

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || s_trigger_event_mid == nullptr) {
        release_jni_env(attached);
        return -1;
    }

    jstring j_event_type = env->NewStringUTF(event_type);
    jint result = env->CallStaticIntMethod(s_bridge_class, s_trigger_event_mid, (jlong)node_id, j_event_type);
    env->DeleteLocalRef(j_event_type);
    release_jni_env(attached);

    return (int32_t)result;
}

__attribute__((visibility("default")))
int32_t natively_android_is_host_ready(void) {
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return 0;

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || s_is_host_ready_mid == nullptr) {
        release_jni_env(attached);
        return 0;
    }

    jint ready = env->CallStaticIntMethod(s_bridge_class, s_is_host_ready_mid);
    release_jni_env(attached);
    return (int32_t)ready;
}

__attribute__((visibility("default")))
void natively_android_request_runtime_frame(void) {
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return;

    ensure_bridge_class(env);
    if (s_bridge_class != nullptr && s_request_runtime_frame_mid != nullptr) {
        env->CallStaticVoidMethod(s_bridge_class, s_request_runtime_frame_mid);
    }
    release_jni_env(attached);
}

static int32_t query_host_bytes(uint8_t* out_buffer, uint64_t buffer_len,
                                uint64_t minimum, const jmethodID& method) {
    if (out_buffer == nullptr) return -1;
    if (buffer_len < minimum) return -2;

    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return -3;

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || method == nullptr) {
        release_jni_env(attached);
        return -4;
    }

    jobject byte_buffer = env->NewDirectByteBuffer(out_buffer, buffer_len);
    if (byte_buffer == nullptr) {
        release_jni_env(attached);
        return -5;
    }

    jint result = env->CallStaticIntMethod(s_bridge_class, method, byte_buffer);
    env->DeleteLocalRef(byte_buffer);
    release_jni_env(attached);

    return (int32_t)result;
}

__attribute__((visibility("default")))
int32_t natively_android_get_environment(uint8_t* out_buffer, uint64_t buffer_len) {
    return query_host_bytes(out_buffer, buffer_len, 192, s_get_environment_mid);
}

__attribute__((visibility("default")))
int32_t natively_android_get_system_color_schemes(uint8_t* out_buffer, uint64_t buffer_len) {
    return query_host_bytes(out_buffer, buffer_len, 4096, s_get_system_color_schemes_mid);
}

__attribute__((visibility("default")))
bool natively_android_is_main_thread(void) {
    return gettid() == getpid();
}

// -----------------------------------------------------------------------------
// Test & Acceptance instrumentation exports
// -----------------------------------------------------------------------------

__attribute__((visibility("default")))
bool natively_spike_is_main_thread(void) {
    return natively_android_is_main_thread();
}

__attribute__((visibility("default")))
void natively_phase4_report(int64_t commits, int64_t materialized) {
    s_commit_count = commits;
    s_materialized_count = materialized;
}

__attribute__((visibility("default")))
void natively_phase5_report(int64_t commits, int64_t materialized) {
    s_commit_count = commits;
    s_materialized_count = materialized;
}

__attribute__((visibility("default")))
int64_t natively_phase5_get_commit_count(void) {
    return s_commit_count;
}

__attribute__((visibility("default")))
int64_t natively_phase5_get_materialized_count(void) {
    return s_materialized_count;
}

__attribute__((visibility("default")))
int32_t natively_android_clipboard_set_text(const uint8_t* utf8_bytes, uint64_t len) {
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return -19; // NATIVELY_ERROR_HOST_NOT_READY

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || s_clipboard_set_text_mid == nullptr) {
        release_jni_env(attached);
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }

    jstring j_str = nullptr;
    if (utf8_bytes != nullptr && len > 0) {
        jbyteArray byte_array = env->NewByteArray((jsize)len);
        env->SetByteArrayRegion(byte_array, 0, (jsize)len, (const jbyte*)utf8_bytes);
        jstring charset = env->NewStringUTF("UTF-8");
        jclass str_class = env->FindClass("java/lang/String");
        jmethodID str_init = env->GetMethodID(str_class, "<init>", "([BLjava/lang/String;)V");
        j_str = (jstring)env->NewObject(str_class, str_init, byte_array, charset);
        env->DeleteLocalRef(byte_array);
        env->DeleteLocalRef(charset);
        env->DeleteLocalRef(str_class);
    } else {
        j_str = env->NewStringUTF("");
    }

    jint result = env->CallStaticIntMethod(s_bridge_class, s_clipboard_set_text_mid, j_str);
    if (j_str != nullptr) {
        env->DeleteLocalRef(j_str);
    }
    if (env->ExceptionCheck()) {
        env->ExceptionClear();
        release_jni_env(attached);
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }
    release_jni_env(attached);
    return (int32_t)result;
}

__attribute__((visibility("default")))
int32_t natively_android_clipboard_get_text(uint8_t* out_buffer, uint64_t capacity, uint64_t* out_len) {
    if (out_len == nullptr) return -1;

    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) {
        *out_len = 0;
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || s_clipboard_get_text_mid == nullptr) {
        *out_len = 0;
        release_jni_env(attached);
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }

    jstring j_str = (jstring)env->CallStaticObjectMethod(s_bridge_class, s_clipboard_get_text_mid);
    if (env->ExceptionCheck()) {
        env->ExceptionClear();
        *out_len = 0;
        release_jni_env(attached);
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }
    if (j_str == nullptr) {
        *out_len = 0;
        release_jni_env(attached);
        return 0;
    }

    jstring charset = env->NewStringUTF("UTF-8");
    jclass str_class = env->FindClass("java/lang/String");
    jmethodID get_bytes_mid = env->GetMethodID(str_class, "getBytes", "(Ljava/lang/String;)[B");
    jbyteArray byte_array = (jbyteArray)env->CallObjectMethod(j_str, get_bytes_mid, charset);
    env->DeleteLocalRef(charset);
    env->DeleteLocalRef(str_class);
    env->DeleteLocalRef(j_str);

    if (byte_array == nullptr) {
        *out_len = 0;
        release_jni_env(attached);
        return 0;
    }

    jsize byte_len = env->GetArrayLength(byte_array);
    *out_len = (uint64_t)byte_len;

    if (out_buffer == nullptr || capacity == 0) {
        env->DeleteLocalRef(byte_array);
        release_jni_env(attached);
        return 0;
    }

    if (capacity < (uint64_t)byte_len) {
        env->DeleteLocalRef(byte_array);
        release_jni_env(attached);
        return -2; // NATIVELY_ERROR_INVALID_LENGTH: destination too small
    }

    jbyte* bytes = env->GetByteArrayElements(byte_array, nullptr);
    memcpy(out_buffer, bytes, (size_t)byte_len);
    env->ReleaseByteArrayElements(byte_array, bytes, JNI_ABORT);
    env->DeleteLocalRef(byte_array);
    release_jni_env(attached);
    return 0;
}

__attribute__((visibility("default")))
int32_t natively_android_clipboard_has_text(void) {
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return -19; // NATIVELY_ERROR_HOST_NOT_READY

    ensure_bridge_class(env);
    if (s_bridge_class == nullptr || s_clipboard_has_text_mid == nullptr) {
        release_jni_env(attached);
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }

    jint result = env->CallStaticIntMethod(s_bridge_class, s_clipboard_has_text_mid);
    if (env->ExceptionCheck()) {
        env->ExceptionClear();
        release_jni_env(attached);
        return -19; // NATIVELY_ERROR_HOST_NOT_READY
    }
    release_jni_env(attached);
    return (int32_t)result;
}

} // extern "C"

extern "C" __attribute__((visibility("default"))) uint32_t natively_android_app_bar_paint_version(void) { return 3; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_app_bar_edge_surface_version(void) { return 1; }

extern "C" __attribute__((visibility("default")))
uint32_t natively_android_app_bar_status_icon_version(void) {
    bool attached = false;
    JNIEnv* env = get_jni_env(&attached);
    if (env == nullptr) return 0;

    ensure_bridge_class(env);
    int32_t result = 0;
    if (s_bridge_class != nullptr && s_app_bar_status_icon_version_mid != nullptr) {
        result = env->CallStaticIntMethod(s_bridge_class, s_app_bar_status_icon_version_mid);
        if (env->ExceptionCheck()) {
            env->ExceptionClear();
            result = 0;
        }
    }
    release_jni_env(attached);
    return result == 1 ? 1 : 0;
}

extern "C" __attribute__((visibility("default"))) int32_t natively_android_app_bar_search_entry_version() { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_navigation_bar_options_version() { return 6; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_platform_sheet_options_version() { return 1; }
extern "C" __attribute__((visibility("default"))) int32_t natively_android_app_bar_search_placement_version() { return 1; }
extern "C" __attribute__((visibility("default"))) int32_t natively_android_app_bar_search_abi_version() { return 1; }
extern "C" __attribute__((visibility("default"))) int32_t natively_android_app_bar_search_results_lifecycle_version() { return 1; }

extern "C" __attribute__((visibility("default"))) uint32_t natively_search_results_release_publication_capability() { return 1; }

extern "C" __attribute__((visibility("default"))) int32_t natively_android_scroll_keyboard_dismissal_version() { return 1; }
extern "C" __attribute__((visibility("default"))) int32_t natively_android_scroll_paging_version() { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_list_section_heading_version() { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_list_tile_version() { return 8; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_switch_abi_version(void) { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_slider_abi_version(void) { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_linear_progress_abi_version(void) { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_segmented_button_abi_version(void) { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_refresh_indicator_abi_version(void) { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_time_picker_abi_version(void) { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_date_picker_abi_version(void) { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_floating_dialog_abi_version(void) { return 1; }

extern "C" __attribute__((visibility("default")))
uint32_t natively_android_app_bar_subtree_abi_version(void) { return 3; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_circular_progress_abi_version(void) { return 2; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_passive_app_bar_actions_abi_version(void) { return 1; }

extern "C" __attribute__((visibility("default"))) uint32_t natively_android_app_bar_menu_abi_version(void) { return 5; }

extern "C" __attribute__((visibility("default"))) uint32_t natively_android_decoration_image_stretch_version(void) { return 1; }
extern "C" __attribute__((visibility("default"))) uint32_t natively_android_paragraph_metrics_version(void) { return 1; }

extern "C" __attribute__((visibility("default"))) uint32_t natively_android_text_paragraph_options_version(void) { return 2; }

extern "C" __attribute__((visibility("default"))) uint32_t natively_android_navigation_artwork_version() { return 1; }

extern "C" __attribute__((visibility("default"))) uint32_t natively_android_stock_dialog_abi_version(void) { return 5; }
