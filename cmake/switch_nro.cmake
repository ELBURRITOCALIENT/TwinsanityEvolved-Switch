# cmake/switch_nro.cmake -- te_switch_add_nro(): the .nro (the Switch's homebrew executable) of an ELF target.
# devkitPro's tools: nacptool (the title's name / author / version block hbmenu shows) and elf2nro (the ELF -> NRO, with the
# NACP, an optional 256x256 JPEG icon and an optional RomFS directory). Not nx_create_nro(): its macro set differs between
# devkitPro releases, these two tools' command lines do not.
#
#   te_switch_add_nro(<target> NAME <title> AUTHOR <author> VERSION <x.y.z> [ICON <icon.jpg>] [ROMFS <dir>])
#   -> <build>/<target>.nro, built by the custom target <target>_nro (ALL)
function(te_switch_add_nro target)
    cmake_parse_arguments(NRO "" "NAME;AUTHOR;VERSION;ICON;ROMFS" "" ${ARGN})
    set(_tools "$ENV{DEVKITPRO}/tools/bin")
    find_program(TE_NACPTOOL nacptool HINTS "${_tools}" REQUIRED)
    find_program(TE_ELF2NRO elf2nro HINTS "${_tools}" REQUIRED)
    set(_nacp "${CMAKE_BINARY_DIR}/${target}.nacp")
    set(_nro  "${CMAKE_BINARY_DIR}/${target}.nro")
    add_custom_command(OUTPUT "${_nacp}"
        COMMAND "${TE_NACPTOOL}" --create "${NRO_NAME}" "${NRO_AUTHOR}" "${NRO_VERSION}" "${_nacp}"
        VERBATIM COMMENT "nacptool ${target}.nacp")
    set(_args "$<TARGET_FILE:${target}>" "${_nro}" "--nacp=${_nacp}")
    set(_deps "${_nacp}" ${target})
    if(NRO_ICON AND EXISTS "${NRO_ICON}")
        list(APPEND _args "--icon=${NRO_ICON}")
        list(APPEND _deps "${NRO_ICON}")
    endif()
    if(NRO_ROMFS AND IS_DIRECTORY "${NRO_ROMFS}")
        list(APPEND _args "--romfsdir=${NRO_ROMFS}")
    endif()
    add_custom_command(OUTPUT "${_nro}"
        COMMAND "${TE_ELF2NRO}" ${_args}
        DEPENDS ${_deps}
        VERBATIM COMMENT "elf2nro ${target}.nro")
    add_custom_target(${target}_nro ALL DEPENDS "${_nro}")
endfunction()
