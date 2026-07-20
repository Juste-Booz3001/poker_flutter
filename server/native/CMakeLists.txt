cmake_minimum_required(VERSION 3.13)
project(poker_native_server LANGUAGES CXX)

add_library(poker_native SHARED
  ${CMAKE_SOURCE_DIR}/../../android/app/src/main/cpp/poker_engine.cpp
  ${CMAKE_SOURCE_DIR}/../../android/app/src/main/cpp/poker_ffi.cpp
)
target_compile_options(poker_native PRIVATE -std=c++17 -O2 -fvisibility=hidden)
set_target_properties(poker_native PROPERTIES CXX_VISIBILITY_PRESET hidden)