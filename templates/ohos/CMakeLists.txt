# OpenHarmony Native C++ HAR CMake starter template for Lin libraries.
# Copy to `src/main/cpp/CMakeLists.txt` inside your OpenHarmony HAR module.
cmake_minimum_required(VERSION 3.5.0)
project(lin_native LANGUAGES C CXX)

set(NATIVERENDER_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR})
option(LIN_LINK_STATIC "Link static Lin library (.a) instead of shared (.so)" OFF)

# Map OpenHarmony OHOS_ARCH (`arm64-v8a` / `riscv64` / `loongarch64`) to Lin output directory.
if(NOT DEFINED OHOS_ARCH)
    set(OHOS_ARCH "arm64-v8a")
endif()

set(LIN_LIBS_DIR "${NATIVERENDER_ROOT_PATH}/../../../libs/${OHOS_ARCH}")

if(LIN_LINK_STATIC)
    add_library(lin_native_lin STATIC IMPORTED)
    set_target_properties(lin_native_lin PROPERTIES
        IMPORTED_LOCATION "${LIN_LIBS_DIR}/liblin_native_lin.a"
    )
else()
    add_library(lin_native_lin SHARED IMPORTED)
    set_target_properties(lin_native_lin PROPERTIES
        IMPORTED_LOCATION "${LIN_LIBS_DIR}/liblin_native_lin.so"
    )
endif()

add_library(lin_native SHARED
    lin_native_napi.c
)

target_include_directories(lin_native PRIVATE
    ${NATIVERENDER_ROOT_PATH}
)

target_link_libraries(lin_native PUBLIC
    libace_napi.z.so
    lin_native_lin
)
