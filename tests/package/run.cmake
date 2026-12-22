# Installs yk_json20 to a temporary prefix, then builds and runs the consumer
# projects next to this script against it with the CMake running the script:
#
#   cmake -D YK_JSON20_PACKAGE_TEST_DIR=<dir> [-D YK_JSON20_MODULE=ON]
#         [-D YK_JSON20_SINGLE_INCLUDE=ON]
#         [-D "YK_JSON20_PACKAGE_TEST_CMAKE_ARGS=-G;Ninja;-DCMAKE_CXX_COMPILER=clang++"]
#         -P tests/package/run.cmake
#
# YK_JSON20_PACKAGE_TEST_CMAKE_ARGS is passed to every configure step.

cmake_minimum_required(VERSION 3.23)

if(NOT YK_JSON20_PACKAGE_TEST_DIR)
    message(FATAL_ERROR "set YK_JSON20_PACKAGE_TEST_DIR to a scratch directory")
endif()
if(NOT DEFINED YK_JSON20_MODULE)
    set(YK_JSON20_MODULE OFF)
endif()
if(NOT DEFINED YK_JSON20_SINGLE_INCLUDE)
    set(YK_JSON20_SINGLE_INCLUDE OFF)
endif()

get_filename_component(yk_json20_source_dir "${CMAKE_CURRENT_LIST_DIR}/../.." ABSOLUTE)
get_filename_component(yk_json20_test_dir "${YK_JSON20_PACKAGE_TEST_DIR}" ABSOLUTE)
set(yk_json20_prefix "${yk_json20_test_dir}/prefix")

# The directory is emptied first, so it must be empty or left by an earlier run.
set(yk_json20_test_dir_marker "${yk_json20_test_dir}/.yk_json20_package_test")
file(GLOB yk_json20_test_dir_entries LIST_DIRECTORIES true "${yk_json20_test_dir}/*" "${yk_json20_test_dir}/.*")
if(yk_json20_test_dir_entries AND NOT EXISTS "${yk_json20_test_dir_marker}")
    message(FATAL_ERROR "YK_JSON20_PACKAGE_TEST_DIR is not empty and was not made by this script: ${yk_json20_test_dir}")
endif()
file(REMOVE_RECURSE "${yk_json20_test_dir}")
file(WRITE "${yk_json20_test_dir_marker}" "")

function(yk_json20_package_test_run)
    execute_process(COMMAND ${ARGN} COMMAND_ERROR_IS_FATAL ANY)
endfunction()

# The library's tests are configured too, since they are added whenever
# yk_json20 is the top-level project, but only what is installed is built.
yk_json20_package_test_run(
    "${CMAKE_COMMAND}" -S "${yk_json20_source_dir}" -B "${yk_json20_test_dir}/yk_json20"
    ${YK_JSON20_PACKAGE_TEST_CMAKE_ARGS}
    -DCMAKE_BUILD_TYPE=Release
    "-DCMAKE_INSTALL_PREFIX=${yk_json20_prefix}"
    -DYK_JSON20_INSTALL=ON
    "-DYK_JSON20_MODULE=${YK_JSON20_MODULE}"
    "-DYK_JSON20_SINGLE_INCLUDE=${YK_JSON20_SINGLE_INCLUDE}"
)
if(YK_JSON20_MODULE)
    yk_json20_package_test_run(
        "${CMAKE_COMMAND}" --build "${yk_json20_test_dir}/yk_json20" --config Release --target yk_json20_module
    )
endif()
yk_json20_package_test_run("${CMAKE_COMMAND}" --install "${yk_json20_test_dir}/yk_json20" --config Release)

set(yk_json20_consumers header)
if(YK_JSON20_MODULE)
    list(APPEND yk_json20_consumers module)
endif()

foreach(consumer IN LISTS yk_json20_consumers)
    set(consumer_binary_dir "${yk_json20_test_dir}/${consumer}")
    yk_json20_package_test_run(
        "${CMAKE_COMMAND}" -S "${CMAKE_CURRENT_LIST_DIR}/${consumer}" -B "${consumer_binary_dir}"
        ${YK_JSON20_PACKAGE_TEST_CMAKE_ARGS}
        -DCMAKE_BUILD_TYPE=Release
        "-DCMAKE_PREFIX_PATH=${yk_json20_prefix}"
    )
    yk_json20_package_test_run("${CMAKE_COMMAND}" --build "${consumer_binary_dir}" --config Release)
    get_filename_component(cmake_bin_dir "${CMAKE_COMMAND}" DIRECTORY)
    yk_json20_package_test_run(
        "${cmake_bin_dir}/ctest" --test-dir "${consumer_binary_dir}" -C Release --output-on-failure --no-tests=error
    )
endforeach()

message(STATUS "yk_json20 package test passed: ${yk_json20_consumers}")
