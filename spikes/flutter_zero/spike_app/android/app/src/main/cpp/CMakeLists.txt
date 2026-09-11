cmake_minimum_required(VERSION 3.18.1)
project("natively_spike")

add_library(
    natively_spike
    SHARED
    natively_spike_jni.cpp
)

find_library(log-lib log)

target_link_libraries(
    natively_spike
    ${log-lib}
)
