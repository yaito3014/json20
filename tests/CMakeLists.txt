include(CTest)

option(YK_JSON20_CI "for CI" OFF)

set(CMAKE_COLOR_DIAGNOSTICS ${YK_JSON20_CI})

function(yk_json20_add_test test_name)
    set(target_name yk_json20_${test_name}_test)
    add_executable(${target_name} ${test_name}.cpp)
    target_compile_features(${target_name} PRIVATE cxx_std_20)
    target_link_libraries(${target_name} PRIVATE yk_json20::yk_json20)
    find_package(Catch2 CONFIG REQUIRED)
    target_link_libraries(${target_name} PRIVATE Catch2::Catch2WithMain)
    add_test(NAME ${target_name} COMMAND ${target_name})
endfunction()

yk_json20_add_test(json)
yk_json20_add_test(main)
yk_json20_add_test(number)
yk_json20_add_test(parse)
yk_json20_add_test(util)

# The same suites again through `import yk.json20;` instead of the header.
# number.cpp and util.cpp test detail:: internals, which the module does not
# export. The sources import yk.json20 after every #include: GCC 16 and Clang
# with libc++ fail on standard headers included after importing a module that
# includes them.
#
# Leave CXX_EXTENSIONS of yk_json20_module at its default: every importer must
# match it, and CMake exports it to installed consumers with the target.
if(TARGET yk_json20_module)
    find_package(Catch2 CONFIG REQUIRED)
    foreach(test_name IN ITEMS json main parse)
        set(target_name yk_json20_${test_name}_module_test)
        add_executable(${target_name} ${test_name}.cpp)
        target_compile_features(${target_name} PRIVATE cxx_std_20)
        target_compile_definitions(${target_name} PRIVATE YK_JSON20_TEST_MODULE)
        # CMP0155 is OLD under the minimum version 3.23, so sources are not
        # scanned for imports by default.
        set_target_properties(${target_name} PROPERTIES CXX_SCAN_FOR_MODULES ON)
        target_link_libraries(
            ${target_name}
            PRIVATE yk_json20::module Catch2::Catch2WithMain
        )
        add_test(NAME ${target_name} COMMAND ${target_name})
    endforeach()

    # The suites above see the standard library through their own #includes;
    # this one sees only what yk.json20 makes visible to an importer.
    #
    # Besides the discarded declarations of issue #19, GCC and MSVC fail on it
    # for bugs of their own. GCC (15 and 16 were checked) looks up again, in
    # the importer, names that the module's templates resolved at their
    # definition, std::strong_ordering and placement operator new among them
    # (GCC bugs 122609 and 101140). GCC 15 also misses, in argument-dependent
    # lookup, declarations that the global module fragment keeps (GCC bug
    # 117658), and so does MSVC (19.44 and 19.52) for string_view's
    # operator<=> in std::ranges::less.
    if(NOT CMAKE_CXX_COMPILER_ID MATCHES "^(GNU|MSVC)$")
        add_executable(yk_json20_import_first_module_test import_first.cpp)
        target_compile_features(
            yk_json20_import_first_module_test
            PRIVATE cxx_std_20
        )
        set_target_properties(
            yk_json20_import_first_module_test
            PROPERTIES CXX_SCAN_FOR_MODULES ON
        )
        target_link_libraries(
            yk_json20_import_first_module_test
            PRIVATE yk_json20::module
        )
        add_test(
            NAME yk_json20_import_first_module_test
            COMMAND yk_json20_import_first_module_test
        )
    endif()
endif()

# The library's minimum standard, whatever CMAKE_CXX_STANDARD the other tests use
add_executable(yk_json20_cxx20_test cxx20.cpp)
set_target_properties(yk_json20_cxx20_test PROPERTIES CXX_STANDARD 20 CXX_STANDARD_REQUIRED ON)
target_link_libraries(yk_json20_cxx20_test PRIVATE yk_json20::yk_json20)
add_test(NAME yk_json20_cxx20_test COMMAND yk_json20_cxx20_test)

# Every part of the split header compiles on its own, in the library's
# minimum standard: one translation unit per header, including it twice
if(NOT YK_JSON20_SINGLE_INCLUDE)
    file(
        GLOB_RECURSE YK_JSON20_PARTS
        RELATIVE ${PROJECT_SOURCE_DIR}/include
        CONFIGURE_DEPENDS
        ${PROJECT_SOURCE_DIR}/include/*.hpp
    )
    set(YK_JSON20_PART_SOURCES)
    foreach(part IN LISTS YK_JSON20_PARTS)
        string(MAKE_C_IDENTIFIER ${part} part_name)
        set(source ${CMAKE_CURRENT_BINARY_DIR}/self_contained/${part_name}.cpp)
        file(
            CONFIGURE
            OUTPUT ${source}
            CONTENT "#include <${part}>\n#include <${part}>\n"
        )
        list(APPEND YK_JSON20_PART_SOURCES ${source})
    endforeach()
    add_library(yk_json20_self_contained OBJECT ${YK_JSON20_PART_SOURCES})
    set_target_properties(
        yk_json20_self_contained
        PROPERTIES CXX_STANDARD 20 CXX_STANDARD_REQUIRED ON
    )
    target_link_libraries(yk_json20_self_contained PRIVATE yk_json20::yk_json20)
endif()

# EBCDIC support check: all assertions in ebcdic.cpp are static_asserts, so
# successful compilation is the actual test. Only possible where the compiler
# can target an EBCDIC execution character set (GCC with iconv; clang cannot).
# The probe checks that literals are actually translated, not merely that the
# flag is accepted: MSVC ignores unknown options with a warning.
include(CheckCXXSourceCompiles)
set(CMAKE_REQUIRED_FLAGS "-fexec-charset=IBM1047")
check_cxx_source_compiles(
    [[static_assert(static_cast<unsigned char>('A') == 0xC1, "not EBCDIC"); int main() {}]]
    YK_JSON20_HAS_EXEC_CHARSET_IBM1047
)
unset(CMAKE_REQUIRED_FLAGS)
if(YK_JSON20_HAS_EXEC_CHARSET_IBM1047)
    add_executable(yk_json20_ebcdic_test ebcdic.cpp)
    target_compile_features(yk_json20_ebcdic_test PRIVATE cxx_std_20)
    target_compile_options(yk_json20_ebcdic_test PRIVATE -fexec-charset=IBM1047)
    target_link_libraries(yk_json20_ebcdic_test PRIVATE yk_json20::yk_json20)
    add_test(NAME yk_json20_ebcdic_test COMMAND yk_json20_ebcdic_test)
endif()
