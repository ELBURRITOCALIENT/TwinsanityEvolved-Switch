# cmake/switch.toolchain.cmake -- the Nintendo Switch lane: devkitA64 (aarch64-none-elf GCC, newlib) + libnx + the
# devkitPro portlibs (switch-sdl2, switch-mesa, switch-ffmpeg ...). Used by the switch-* presets only (CMakePresets.json);
# nothing here is read by the macOS / Linux / Windows / Vita configurations.
#
#   DEVKITPRO   the devkitPro root ($DEVKITPRO in the environment, else /opt/devkitpro)
#
#   dkp-pacman -S switch-dev switch-sdl2 switch-mesa switch-ffmpeg switch-pkg-config switch-zlib switch-bzip2 switch-liblzma
#   cmake --preset switch-release && cmake --build --preset switch-release     # -> build-switch-release/twinsanityevolved.nro
#
# Like the Vita lane, the wasm32 half of the build (wasi-sdk clang, wabt's wasm2c, the Python generators) runs on the HOST
# (x86-64 / arm64 Linux or macOS, WSL2 on Windows); only the C/C++ that becomes the .nro (the wasm2c module, the wasm2c
# runtime, platform/nativeee, the runner, the engine's archives) is compiled by devkitA64.
#
# WHY THE MODULE LANE AND NOT THE VITA'S "NATIVE" ONE: the decomp is ILP32 (the retail image is 32-bit MIPS: a 64-bit host
# cannot compile it natively -- CMakeLists.txt, TE_VITA_NATIVE). The Switch's A57 is AArch64, so the game is compiled to
# wasm32 and lowered to C by wasm2c exactly as on the desktop's linux-aarch64 build.

if(NOT DEFINED ENV{DEVKITPRO})
    if(EXISTS "/opt/devkitpro/devkitA64")
        set(ENV{DEVKITPRO} "/opt/devkitpro")
    else()
        message(FATAL_ERROR "TwinsanityEvolved: DEVKITPRO is not set and /opt/devkitpro has no devkitA64 (install devkitPro: https://devkitpro.org/wiki/Getting_Started)")
    endif()
endif()
set(_te_dkp "$ENV{DEVKITPRO}")
if(NOT EXISTS "${_te_dkp}/devkitA64/bin/aarch64-none-elf-gcc")
    message(FATAL_ERROR "TwinsanityEvolved: ${_te_dkp}/devkitA64/bin/aarch64-none-elf-gcc is missing (dkp-pacman -S switch-dev)")
endif()

# The one switch the tree's CMake reads (as the Vita SDK's toolchain sets VITA). A normal variable, so every configure that
# reads this file -- the port's and the engine's ExternalProject (CMakeLists.txt forwards CMAKE_TOOLCHAIN_FILE) -- sees it.
set(NINTENDO_SWITCH ON)

# devkitPro's own file when the install has one (it knows its release's flags and find roots); the fallback below is the
# same recipe every devkitA64 Makefile (switch_rules) uses, so the lane works on an install without it.
if(EXISTS "${_te_dkp}/cmake/Switch.cmake")
    include("${_te_dkp}/cmake/Switch.cmake")
else()
    set(CMAKE_SYSTEM_NAME Generic)
    set(CMAKE_SYSTEM_PROCESSOR aarch64)
    set(_te_bin "${_te_dkp}/devkitA64/bin")
    set(CMAKE_C_COMPILER   "${_te_bin}/aarch64-none-elf-gcc")
    set(CMAKE_CXX_COMPILER "${_te_bin}/aarch64-none-elf-g++")
    set(CMAKE_ASM_COMPILER "${_te_bin}/aarch64-none-elf-gcc")
    set(CMAKE_AR           "${_te_bin}/aarch64-none-elf-gcc-ar"     CACHE FILEPATH "")
    set(CMAKE_RANLIB       "${_te_bin}/aarch64-none-elf-gcc-ranlib" CACHE FILEPATH "")
    set(CMAKE_STRIP        "${_te_bin}/aarch64-none-elf-strip"      CACHE FILEPATH "")
    # -mtp=soft: Horizon keeps the thread pointer in TPIDRRO_EL0 (read through a helper, not MRS TPIDR_EL0): EVERY object,
    # including the portlibs', is built with it. -fPIE: an NRO is a position-independent image the loader relocates.
    set(_te_arch "-march=armv8-a+crc+crypto -mtune=cortex-a57 -mtp=soft -fPIE")
    set(CMAKE_C_FLAGS_INIT   "${_te_arch} -isystem ${_te_dkp}/libnx/include -isystem ${_te_dkp}/portlibs/switch/include")
    set(CMAKE_CXX_FLAGS_INIT "${CMAKE_C_FLAGS_INIT}")
    set(CMAKE_ASM_FLAGS_INIT "${_te_arch}")
    set(CMAKE_EXE_LINKER_FLAGS_INIT "-specs=${_te_dkp}/libnx/switch.specs ${_te_arch} -L${_te_dkp}/libnx/lib -L${_te_dkp}/portlibs/switch/lib")
    set(CMAKE_C_STANDARD_LIBRARIES   "-lnx" CACHE STRING "")
    set(CMAKE_CXX_STANDARD_LIBRARIES "-lnx" CACHE STRING "")
    set(CMAKE_FIND_ROOT_PATH "${_te_dkp}/portlibs/switch" "${_te_dkp}/libnx" "${_te_dkp}")
    set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)   # the host's Python / cmake / pkg-config
    set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
    set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
    set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
endif()
# a link test needs the specs file's startup objects and an NRO's entry: compile-only checks (what devkitPro's file does too)
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

# What the tree's own code and the portlibs' headers test (__SWITCH__ is not predefined by the compiler: the devkitA64
# Makefiles add it); _GNU_SOURCE opens the POSIX names the tree uses (pread, fseeko, fileno, posix_memalign, strcasecmp)
# under the strict -std=c++17 / -std=c99, as the Vita lane does. APPENDED: devkitPro's file may have set its own _INIT.
foreach(_te_lang C CXX ASM)
    string(APPEND CMAKE_${_te_lang}_FLAGS_INIT " -D__SWITCH__ -D_GNU_SOURCE")
endforeach()

# SDL2::SDL2 and OpenGL::GL for every configure that reads this file (the port's and the engine's): switch-sdl2 and
# switch-mesa have no FindOpenGL / always-present CMake config, so cmake/switch_portlibs.cmake builds the targets from
# the portlibs' pkg-config files. CMAKE_PROJECT_INCLUDE: read right after each project().
set(CMAKE_PROJECT_INCLUDE "${CMAKE_CURRENT_LIST_DIR}/switch_portlibs.cmake")
unset(_te_dkp)
