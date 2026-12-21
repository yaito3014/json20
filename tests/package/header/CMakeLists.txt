cmake_minimum_required(VERSION 3.23)

project(yk_json20_package_header_test LANGUAGES CXX)

# 0.0 rather than the exact version, so that the CPS package must declare
# its compatible versions.
find_package(yk_json20 0.0 REQUIRED)

include(${CMAKE_CURRENT_LIST_DIR}/../check_config.cmake)

add_executable(yk_json20_package_header_test main.cpp)
target_link_libraries(
    yk_json20_package_header_test
    PRIVATE yk_json20::yk_json20
)

enable_testing()
add_test(
    NAME yk_json20_package_header_test
    COMMAND yk_json20_package_header_test
)
