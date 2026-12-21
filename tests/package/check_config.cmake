# find_package only tends to prefer the CPS file, so check which file it read.
if(CMAKE_VERSION VERSION_GREATER_EQUAL 4.3)
    set(yk_json20_expected_config yk_json20.cps)
else()
    set(yk_json20_expected_config yk_json20-config.cmake)
endif()
get_filename_component(yk_json20_found_config "${yk_json20_CONFIG}" NAME)
if(NOT yk_json20_found_config STREQUAL yk_json20_expected_config)
    message(
        FATAL_ERROR
        "yk_json20 was found through ${yk_json20_CONFIG}, expected ${yk_json20_expected_config}"
    )
endif()
