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

add_library(
    natively_spike
    SHARED
    ${NATIVELY_ROOT}/native/android/src/main/cpp/natively_android_jni.cpp
)

target_include_directories(
    natively_spike
    PUBLIC
    ${NATIVELY_ROOT}/native/android/include
)

target_link_libraries(
    natively_spike
    ${log-lib}
)
