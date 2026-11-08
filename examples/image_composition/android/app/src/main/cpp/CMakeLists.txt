cmake_minimum_required(VERSION 3.18.1)
project("natively_android")

get_filename_component(NATIVELY_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../../../../../../.." ABSOLUTE)

find_library(log-lib log)

add_library(
    natively_android
    SHARED
    ${NATIVELY_ROOT}/native/android/src/main/cpp/natively_android_jni.cpp
)

target_include_directories(
    natively_android
    PUBLIC
    ${NATIVELY_ROOT}/native/android/include
)

target_link_libraries(
    natively_android
    ${log-lib}
)

# Bind the generated launcher's JNI names to the shared host source.
target_compile_definitions(natively_android PRIVATE
    Java_com_natively_counter_MainActivity_nativeIngressBeginHost=Java_dev_natively_example_imagecomposition_MainActivity_nativeIngressBeginHost
    Java_com_natively_counter_MainActivity_nativeIngressEndHost=Java_dev_natively_example_imagecomposition_MainActivity_nativeIngressEndHost
    Java_com_natively_counter_MainActivity_nativeIngressCapture=Java_dev_natively_example_imagecomposition_MainActivity_nativeIngressCapture
    Java_com_natively_counter_MainActivity_nativeIngressRejectMalformedInitial=Java_dev_natively_example_imagecomposition_MainActivity_nativeIngressRejectMalformedInitial
)
