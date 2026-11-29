# cmake/switch_portlibs.cmake -- the devkitPro portlibs the Switch lane links, as CMake targets. Included through
# CMAKE_PROJECT_INCLUDE (cmake/switch.toolchain.cmake) after every project(): the port's and the engine's own configure.
#
#   SDL2::SDL2        switch-sdl2: the window + EGL GL context (video), audout/audren audio, the Joy-Con / Pro Controller
#                     joysticks (HID). From sdl2.pc --static (the recipe every devkitPro Makefile uses: sdl2-config --libs).
#   OpenGL::GL        switch-mesa: EGL + libglapi + the nouveau DRM backend (the same three libs switch-examples' opengl
#                     samples link). Mesa's desktop-GL entry points (GL 4.3 core on the Switch's Maxwell) + GLES, both over EGL.
#   TE_SWITCH_FFMPEG_STATIC_DEPS   what a static libavcodec / libswscale / libavutil need beyond themselves (zlib, bz2, lzma,
#                     libm ...), from pkg-config --static; FindFFmpeg.cmake (engine/cmake) finds the three archives themselves.
include_guard(GLOBAL)

set(_te_dkp "$ENV{DEVKITPRO}")
set(_te_pc_libdir "${_te_dkp}/portlibs/switch/lib/pkgconfig:${_te_dkp}/libnx/lib/pkgconfig")
find_program(TE_SWITCH_PKG_CONFIG NAMES aarch64-none-elf-pkg-config pkg-config
             HINTS "${_te_dkp}/portlibs/switch/bin" "${_te_dkp}/pacman/bin" "${_te_dkp}/tools/bin")

# te_switch_pkg(<out-prefix> <modules...>): <prefix>_CFLAGS_I (include dirs), <prefix>_CFLAGS_OTHER, <prefix>_LIBS (tokens, link order)
function(te_switch_pkg prefix)
    set(${prefix}_FOUND OFF PARENT_SCOPE)
    if(NOT TE_SWITCH_PKG_CONFIG)
        return()
    endif()
    set(_run ${CMAKE_COMMAND} -E env "PKG_CONFIG_LIBDIR=${_te_pc_libdir}" "PKG_CONFIG_PATH=" "${TE_SWITCH_PKG_CONFIG}")
    execute_process(COMMAND ${_run} --exists ${ARGN} RESULT_VARIABLE _rc OUTPUT_QUIET ERROR_QUIET)
    if(NOT _rc EQUAL 0)
        return()
    endif()
    execute_process(COMMAND ${_run} --static --cflags-only-I ${ARGN} OUTPUT_VARIABLE _i OUTPUT_STRIP_TRAILING_WHITESPACE)
    execute_process(COMMAND ${_run} --static --cflags-only-other ${ARGN} OUTPUT_VARIABLE _o OUTPUT_STRIP_TRAILING_WHITESPACE)
    execute_process(COMMAND ${_run} --static --libs ${ARGN} OUTPUT_VARIABLE _l OUTPUT_STRIP_TRAILING_WHITESPACE)
    execute_process(COMMAND ${_run} --modversion ${ARGN} OUTPUT_VARIABLE _v OUTPUT_STRIP_TRAILING_WHITESPACE)
    separate_arguments(_i UNIX_COMMAND "${_i}")
    separate_arguments(_o UNIX_COMMAND "${_o}")
    separate_arguments(_l UNIX_COMMAND "${_l}")
    list(TRANSFORM _i REPLACE "^-I" "")
    string(REGEX REPLACE "[ \n].*" "" _v "${_v}")
    set(${prefix}_CFLAGS_I "${_i}" PARENT_SCOPE)
    set(${prefix}_CFLAGS_OTHER "${_o}" PARENT_SCOPE)
    set(${prefix}_LIBS "${_l}" PARENT_SCOPE)
    set(${prefix}_VERSION "${_v}" PARENT_SCOPE)
    set(${prefix}_FOUND ON PARENT_SCOPE)
endfunction()

# --- SDL2 -----------------------------------------------------------------------------------------------------------------
if(NOT TARGET SDL2::SDL2)
    te_switch_pkg(TE_SWITCH_SDL2 sdl2)
    if(TE_SWITCH_SDL2_FOUND)
        add_library(SDL2::SDL2 INTERFACE IMPORTED GLOBAL)
        set_property(TARGET SDL2::SDL2 PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${TE_SWITCH_SDL2_CFLAGS_I})
        set_property(TARGET SDL2::SDL2 PROPERTY INTERFACE_COMPILE_OPTIONS ${TE_SWITCH_SDL2_CFLAGS_OTHER})
        set_property(TARGET SDL2::SDL2 PROPERTY INTERFACE_LINK_LIBRARIES ${TE_SWITCH_SDL2_LIBS})
        set(SDL2_VERSION "${TE_SWITCH_SDL2_VERSION}")
        set(SDL2_DIR "pkg-config:sdl2 (devkitPro switch-sdl2)")
    else()
        # no pkg-config: the package's own CMake config (engine/cmake/Sdl2Dependency.cmake does the same find)
        find_package(SDL2 CONFIG QUIET)
    endif()
endif()

# --- OpenGL (Mesa over EGL) -----------------------------------------------------------------------------------------------
if(NOT TARGET OpenGL::GL)
    add_library(OpenGL::GL INTERFACE IMPORTED GLOBAL)
    # order: the GL front (glapi) after EGL, the DRM backend last; libnx comes with the specs' standard libraries
    set_property(TARGET OpenGL::GL PROPERTY INTERFACE_LINK_LIBRARIES -lEGL -lglapi -ldrm_nouveau)
endif()

# --- FFmpeg's static dependencies ----------------------------------------------------------------------------------------------
te_switch_pkg(TE_SWITCH_FFMPEG libavcodec libswscale libavutil)
set(TE_SWITCH_FFMPEG_STATIC_DEPS "")
if(TE_SWITCH_FFMPEG_FOUND)
    foreach(_tok ${TE_SWITCH_FFMPEG_LIBS})
        if(NOT _tok MATCHES "^-l(avcodec|swscale|avutil)$")
            list(APPEND TE_SWITCH_FFMPEG_STATIC_DEPS "${_tok}")
        endif()
    endforeach()
endif()
unset(_te_dkp)
