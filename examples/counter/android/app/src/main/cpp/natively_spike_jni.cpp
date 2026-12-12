#include <jni.h>
#include <android/log.h>
#include <pthread.h>
#include <unistd.h>
#include <stdint.h>
#include <stdbool.h>

#define TAG "NativelySpikeJNI"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, TAG, __VA_ARGS__)

static JavaVM* s_jvm = nullptr;
static jobject s_main_activity = nullptr;
static jmethodID s_update_text_method = nullptr;
static void (*s_click_callback)(void) = nullptr;

extern "C" {

JNIEXPORT jint JNI_OnLoad(JavaVM* vm, void* reserved) {
    s_jvm = vm;
    LOGI("[Android C++ ABI] JNI_OnLoad called, JavaVM stored: %p", vm);
    return JNI_VERSION_1_6;
}

// JNI method called from MainActivity.onCreate
JNIEXPORT void JNICALL
Java_com_natively_spike_spike_1app_MainActivity_nativeInit(JNIEnv* env, jobject thiz) {
    if (s_main_activity) {
        env->DeleteGlobalRef(s_main_activity);
    }
    s_main_activity = env->NewGlobalRef(thiz);
    jclass clazz = env->GetObjectClass(thiz);
    s_update_text_method = env->GetMethodID(clazz, "updateTextView", "(Ljava/lang/String;)V");
    LOGI("[Android C++ ABI] nativeInit registered MainActivity: %p, method: %p", s_main_activity, s_update_text_method);
}

// JNI method called from Button setOnClickListener
JNIEXPORT void JNICALL
Java_com_natively_spike_spike_1app_MainActivity_nativeButtonClicked(JNIEnv* env, jobject thiz) {
    LOGI("[Android C++ ABI] nativeButtonClicked! thread=%d", (int)gettid());
    if (s_click_callback) {
        LOGI("[Android C++ ABI] Invoking registered Dart callback pointer...");
        s_click_callback();
        LOGI("[Android C++ ABI] Dart callback completed.");
    } else {
        LOGE("[Android C++ ABI] Error: No Dart click callback registered!");
    }
}

// --- Stable C ABI called by Dart via dart:ffi ---

__attribute__((visibility("default")))
void natively_spike_set_text(const char* text) {
    if (!text || !s_jvm || !s_main_activity || !s_update_text_method) {
        LOGE("[Android C++ ABI] natively_spike_set_text missing refs (jvm=%p, act=%p, meth=%p)", s_jvm, s_main_activity, s_update_text_method);
        return;
    }
    LOGI("[Android C++ ABI] natively_spike_set_text('%s') called on thread=%d", text, (int)gettid());

    JNIEnv* env = nullptr;
    bool attached = false;
    jint res = s_jvm->GetEnv((void**)&env, JNI_VERSION_1_6);
    if (res == JNI_EDETACHED) {
        if (s_jvm->AttachCurrentThread(&env, nullptr) != JNI_OK) {
            LOGE("[Android C++ ABI] Failed to attach current thread to JVM");
            return;
        }
        attached = true;
    }

    jstring jstr = env->NewStringUTF(text);
    env->CallVoidMethod(s_main_activity, s_update_text_method, jstr);
    env->DeleteLocalRef(jstr);

    if (attached) {
        s_jvm->DetachCurrentThread();
    }
}

__attribute__((visibility("default")))
void natively_spike_register_click_callback(void (*callback)(void)) {
    LOGI("[Android C++ ABI] natively_spike_register_click_callback: %p on thread=%d", callback, (int)gettid());
    s_click_callback = callback;
}

__attribute__((visibility("default")))
void natively_spike_trigger_click(void) {
    LOGI("[Android C++ ABI] natively_spike_trigger_click programmatically invoking click callback");
    if (s_click_callback) {
        s_click_callback();
    }
}

__attribute__((visibility("default")))
void natively_spike_reset(void) {
    LOGI("[Android C++ ABI] natively_spike_reset called (hot restart hook)");
    s_click_callback = nullptr;
    natively_spike_set_text("Counter: 0");
}

__attribute__((visibility("default")))
uint64_t natively_spike_get_thread_id(void) {
    return (uint64_t)gettid();
}

__attribute__((visibility("default")))
bool natively_spike_is_main_thread(void) {
    return gettid() == getpid();
}

__attribute__((visibility("default")))
void natively_spike_test_reentrancy(void) {
    LOGI("[Android C++ ABI] natively_spike_test_reentrancy: starting native -> Dart -> native call...");
    if (s_click_callback) {
        s_click_callback();
    }
    LOGI("[Android C++ ABI] natively_spike_test_reentrancy: completed.");
}

} // extern "C"
