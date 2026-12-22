cmake_minimum_required(VERSION 3.23)

if(
    CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR
    AND NOT DEFINED CMAKE_PROJECT_TOP_LEVEL_INCLUDES
)
    set(CMAKE_PROJECT_TOP_LEVEL_INCLUDES
        "${CMAKE_CURRENT_LIST_DIR}/cmake/dependencies.cmake"
    )
endif()

project(yk_json20 VERSION 0.0.1 LANGUAGES CXX)

add_library(yk_json20 INTERFACE)

target_compile_features(yk_json20 INTERFACE cxx_std_20)

# The option builds and installs the library as one file, generated from
# include/ by tools/amalgamate.py into the build tree, instead of the parts
option(
    YK_JSON20_SINGLE_INCLUDE
    "use json20 as a single header generated from include/ (needs Python 3)"
    OFF
)
if(YK_JSON20_SINGLE_INCLUDE)
    find_package(Python3 REQUIRED COMPONENTS Interpreter)
    set(YK_JSON20_INCLUDE_DIR ${CMAKE_CURRENT_BINARY_DIR}/single_include)
    file(
        GLOB_RECURSE YK_JSON20_PARTS
        CONFIGURE_DEPENDS
        ${CMAKE_CURRENT_SOURCE_DIR}/include/*.hpp
    )
    # regenerated whenever a part or the script changes, through a reconfigure
    set_property(
        DIRECTORY
        APPEND
        PROPERTY
            CMAKE_CONFIGURE_DEPENDS
                ${YK_JSON20_PARTS}
                ${CMAKE_CURRENT_SOURCE_DIR}/tools/amalgamate.py
    )
    execute_process(
        COMMAND
            ${Python3_EXECUTABLE}
            ${CMAKE_CURRENT_SOURCE_DIR}/tools/amalgamate.py
            ${YK_JSON20_INCLUDE_DIR}/yk/json20.hpp
        COMMAND_ERROR_IS_FATAL ANY
    )
else()
    set(YK_JSON20_INCLUDE_DIR ${CMAKE_CURRENT_SOURCE_DIR}/include)
endif()

file(
    GLOB_RECURSE YK_JSON20_HEADERS
    CONFIGURE_DEPENDS
    ${YK_JSON20_INCLUDE_DIR}/*.hpp
)

target_sources(
    yk_json20
    INTERFACE
        FILE_SET HEADERS
        BASE_DIRS ${YK_JSON20_INCLUDE_DIR}
        FILES ${YK_JSON20_HEADERS}
)

option(
    YK_JSON20_MODULE
    "build the yk.json20 named module (needs CMake 3.28 and the Ninja or Visual Studio generator)"
    OFF
)
if(YK_JSON20_MODULE)
    if(CMAKE_VERSION VERSION_LESS 3.28)
        message(FATAL_ERROR "YK_JSON20_MODULE needs CMake 3.28 or newer")
    endif()
    # A separate target because the module interface unit must be compiled,
    # while yk_json20 stays header-only
    add_library(yk_json20_module STATIC)
    target_sources(
        yk_json20_module
        PUBLIC
            FILE_SET CXX_MODULES
            BASE_DIRS ${CMAKE_CURRENT_SOURCE_DIR}/modules
            FILES ${CMAKE_CURRENT_SOURCE_DIR}/modules/yk.json20.cppm
    )
    target_link_libraries(yk_json20_module PUBLIC yk_json20)
    # yk_json20 supplies this path when building yk.json20 here, but CMake 3.28
    # exports it to an installed module's consumers only from the module
    # target's own include directories
    include(GNUInstallDirs)
    target_include_directories(
        yk_json20_module
        PRIVATE
            $<BUILD_INTERFACE:${YK_JSON20_INCLUDE_DIR}>
            $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>
    )
    target_compile_features(yk_json20_module PUBLIC cxx_std_20)
    set_target_properties(yk_json20_module PROPERTIES EXPORT_NAME module)
    add_library(yk_json20::module ALIAS yk_json20_module)
endif()

if(PROJECT_IS_TOP_LEVEL)
    enable_testing()
    add_subdirectory(tests)
endif()

add_library(yk_json20::yk_json20 ALIAS yk_json20)

option(
    YK_JSON20_INSTALL
    "generate install rules for yk_json20"
    ${PROJECT_IS_TOP_LEVEL}
)

if(YK_JSON20_INSTALL)
    include(GNUInstallDirs)
    include(CMakePackageConfigHelpers)

    set(YK_JSON20_INSTALL_CMAKEDIR ${CMAKE_INSTALL_LIBDIR}/cmake/yk_json20)

    install(TARGETS yk_json20 EXPORT yk_json20-targets FILE_SET HEADERS)
    set(YK_JSON20_EXPORT_MODULE_ARGS)
    if(TARGET yk_json20_module)
        # The interface unit is installed as source: BMIs depend on the
        # compiler and its flags, so each consumer builds yk.json20 itself
        install(
            TARGETS yk_json20_module
            EXPORT yk_json20-targets
            ARCHIVE
            FILE_SET CXX_MODULES
                DESTINATION ${YK_JSON20_INSTALL_CMAKEDIR}/modules
        )
        set(YK_JSON20_EXPORT_MODULE_ARGS CXX_MODULES_DIRECTORY cxx-modules)
    endif()
    install(
        EXPORT yk_json20-targets
        DESTINATION ${YK_JSON20_INSTALL_CMAKEDIR}
        FILE yk_json20-targets.cmake
        NAMESPACE yk_json20::
        ${YK_JSON20_EXPORT_MODULE_ARGS}
    )

    configure_package_config_file(
        ${CMAKE_CURRENT_SOURCE_DIR}/cmake/yk_json20-config.cmake.in
        ${CMAKE_CURRENT_BINARY_DIR}/yk_json20-config.cmake
        INSTALL_DESTINATION ${YK_JSON20_INSTALL_CMAKEDIR}
    )

    # Before 1.0, a minor release may break compatibility.
    if(PROJECT_VERSION_MAJOR EQUAL 0)
        set(YK_JSON20_COMPATIBILITY SameMinorVersion)
        set(YK_JSON20_COMPAT_VERSION
            ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
        )
    else()
        set(YK_JSON20_COMPATIBILITY SameMajorVersion)
        set(YK_JSON20_COMPAT_VERSION ${PROJECT_VERSION_MAJOR}.0)
    endif()

    # The module target installs an archive, which is built for one
    # architecture.
    set(YK_JSON20_VERSION_ARCH_ARGS)
    if(NOT TARGET yk_json20_module)
        set(YK_JSON20_VERSION_ARCH_ARGS ARCH_INDEPENDENT)
    endif()

    write_basic_package_version_file(
        ${CMAKE_CURRENT_BINARY_DIR}/yk_json20-config-version.cmake
        COMPATIBILITY ${YK_JSON20_COMPATIBILITY}
        ${YK_JSON20_VERSION_ARCH_ARGS}
    )

    install(
        FILES
            ${CMAKE_CURRENT_BINARY_DIR}/yk_json20-config.cmake
            ${CMAKE_CURRENT_BINARY_DIR}/yk_json20-config-version.cmake
        DESTINATION ${YK_JSON20_INSTALL_CMAKEDIR}
    )

    if(CMAKE_VERSION VERSION_GREATER_EQUAL 4.3)
        install(
            PACKAGE_INFO yk_json20
            EXPORT yk_json20-targets
            VERSION ${PROJECT_VERSION}
            COMPAT_VERSION ${YK_JSON20_COMPAT_VERSION}
            ${YK_JSON20_EXPORT_MODULE_ARGS}
        )
    endif()
endif()
