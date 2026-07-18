cmake_minimum_required(VERSION 3.22.1)
project("poker_native")

# Le moteur C++ (logique pure) + le wrapper C pour dart:ffi
# Pas de poker_jni.cpp ici — on n'a plus besoin de JNI avec Flutter/FFI
add_library(
    poker_native
    SHARED
    poker_engine.cpp
    poker_ffi.cpp
)

# Support 16 Ko de pages (Android 15+ / Pixel 8 et ultérieurs)
target_link_options(poker_native PRIVATE "-Wl,-z,max-page-size=16384")

# Cacher les symboles par défaut — seules les fonctions marquées
# __attribute__((visibility("default"))) dans poker_ffi.cpp sont exportées.
# Cela réduit la taille du .so et évite les collisions de symboles.
set_target_properties(poker_native PROPERTIES
    CXX_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON
)

target_compile_options(poker_native PRIVATE -std=c++17 -Wall -O2)

find_library(log-lib log)
target_link_libraries(poker_native ${log-lib})
