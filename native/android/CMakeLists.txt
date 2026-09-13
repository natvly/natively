cmake_minimum_required(VERSION 3.18.1)
project("natively_android")

add_library(
    natively_android
    SHARED
    src/main/cpp/natively_android_jni.cpp
)

find_library(log-lib log)

target_include_directories(
    natively_android
    PUBLIC
    include
)

target_link_libraries(
    natively_android
    ${log-lib}
)
