# json20

json20 is a header-only C++20 JSON library whose parser and DOM are `constexpr`,
so JSON can be validated and read at compile time as well as at run time.

- **Compile-time JSON**: `checked_string` rejects a malformed JSON literal at compile time, and
  parsing and DOM access can run inside constant expressions
- **Every character type**: `char`, `wchar_t`, `char8_t`, `char16_t` and `char32_t`. The grammar
  is written in terms of code points, so parsing and number conversion also work under non-ASCII
  execution character sets such as EBCDIC
- **Strict**: input must be RFC 8259 JSON, a DOM rejects duplicate object keys by default, and
  accessors never convert between kinds
- **No dependencies**: include `<yk/json20.hpp>`, or bundle the library into one self-contained
  file

## Quick start

```cpp
#include <yk/json20.hpp>

using namespace yk::json20;

json const doc = json_parser::parse(R"({"name": "json20", "version": [0, 0, 1], "stable": false})");

doc.at("name").as_string();                               // "json20"
doc.at("version").at(2).as_unsigned_integer<unsigned>();  // 1
doc.at("stable").as_boolean();                            // false
```

Values can also be built directly:

```cpp
json j = json::object();
j["name"] = "json20";
j["tags"] = {"constexpr", "header-only"};  // an array
j["answer"] = 42;

json const k = json::object({{"x", 1.5}, {"y", json()}});  // json() is null
```

## Compile-time JSON

A function taking `checked_string` only accepts string literals that are valid JSON:

```cpp
void send(yk::json20::checked_string body);

send(R"({"id": 1, "tags": ["a", "b"]})");  // OK
send(R"({"id": 1,})");                     // compile error: not valid JSON
```

Parsing into a DOM works in constant expressions too:

```cpp
constexpr unsigned answer =
    yk::json20::json_parser::parse(R"({"answer": 42})").at("answer").as_unsigned_integer<unsigned>();
static_assert(answer == 42);
```

This needs a standard library whose `std::variant` of `std::string` can be used in constant
evaluation: it works with GCC 14 and Clang 21, but not with Clang 18 and libstdc++.
`checked_string` works everywhere.

## Values are strict

Each value has a kind (`get_kind()`), and numbers keep their original text, converted only when
read. The kind of a number follows its spelling: `5` is an unsigned integer, `-5` a signed
integer, and `5.0` or `5e0` a floating-point number. Accessors check the kind and never convert:

```cpp
json const n = json_parser::parse("5");

n.as_unsigned_integer<unsigned>();  // 5
n.as_signed_integer<int>();         // throws bad_json_access: "5" is unsigned
```

Errors are reported by exceptions, and each operation has a non-throwing form:

| Throws | Does not throw |
|---|---|
| `json_parser::parse(str)` (`std::invalid_argument`) | `json_parser::try_parse(str)` returns `std::optional<json>` |
| `as_string()`, `as_unsigned_integer<T>()`, ... (`bad_json_access`) | `try_as_string()` returns a pointer, `try_as_unsigned_integer<T>()` an `std::optional` |
| `at(key)`, `at(index)` (`std::out_of_range` if missing) | `try_at(key)`, `try_at(index)` return a pointer |

When building a DOM, objects with a repeated key are rejected by default. To accept them, choose
which value to keep:

```cpp
json_parser::parse(R"({"a": 1, "a": 2})",
                   {.duplicate_keys = duplicate_key_policy::last_wins});  // {"a": 2}
```

## Numbers

json20 converts integers and floating-point numbers itself instead of using `std::from_chars` /
`std::to_chars`, so conversion works for every character type, under EBCDIC, and in constant
expressions. Results match the standard functions: parsing rounds correctly, and output is the
shortest text that reads back to the same value.

```cpp
json const x = 0.1;                                       // stored as "0.1"
json_parser::parse("1e400").as_floating_point<double>();  // throws std::invalid_argument: out of range
json(std::numeric_limits<double>::infinity());            // throws std::invalid_argument
```

JSON has no infinity or NaN, so constructing or assigning them throws; encode them yourself if
needed, for example as `json()` (null) or a string.

json20's own conversion covers the IEEE 754 binary32 and binary64 formats. A type is recognized by
its format, not its name: `float` and `double` on practically every platform, and also
`std::float32_t`, `std::float64_t`, or a `long double` that is binary64 (as on MSVC and Apple
silicon). Other floating-point types (an x87 or binary128 `long double`, `std::float16_t`, and
`float` / `double` where they are not IEEE 754) use the standard functions and support `char` only.

## Other character types

Every type has a version for each character type: `wjson` / `wjson_parser` for `wchar_t`, and
`u8json`, `u16json` and `u32json` likewise. Strings, numbers and booleans convert the same way in
all of them.

```cpp
u16json const doc = u16json_parser::parse(u"{\"name\": \"json20\", \"ok\": true}");
doc.at(u"name").as_string();  // u"json20"
doc.at(u"ok").as_boolean();   // true
```

## Streaming with a visitor

`parse` also accepts a visitor, which receives each value as it is parsed (with its text)
instead of building a DOM:

```cpp
struct number_counter {
  int count = 0;
  void on_number_unsigned_integer(std::string_view) { ++count; }
  void on_number_signed_integer(std::string_view) { ++count; }
  void on_number_floating_point(std::string_view) { ++count; }
  void on_null(std::string_view) {}
  void on_boolean(std::string_view) {}
  void on_string(std::string_view) {}
  void on_array_start() {}
  void on_array_finalize() {}
  void on_array_abort() {}
  void on_object_start() {}
  void on_object_finalize() {}
  void on_object_abort() {}
};

number_counter v;
json_parser::parse(v, R"([1, -2, 3.5, "x"])");  // v.count == 3
```

A visitor receives every object member, repeated keys included; handling duplicates is up to it.

## Limitations

- There is no serialization yet: a DOM cannot be written back out as JSON text.
- Objects are stored sorted by key; the order of members in the input is not kept.

## Installation

Copy the `include/` directory, or use CMake:

```cmake
include(FetchContent)
FetchContent_Declare(yk_json20 GIT_REPOSITORY https://github.com/yaito3014/json20 GIT_TAG main)
FetchContent_MakeAvailable(yk_json20)

target_link_libraries(your_target PRIVATE yk_json20::yk_json20)
```

After `cmake --install`, `find_package(yk_json20)` provides the same `yk_json20::yk_json20` target.

To use a single file instead, generate it from `include/`:

```sh
python3 tools/amalgamate.py   # writes single_include/yk/json20.hpp
```

It needs only Python 3. The file is also kept as the `json20-single-header` artifact of each CI
run, and `-DYK_JSON20_SINGLE_INCLUDE=ON` makes the CMake target use a generated single file.

json20 requires C++20. CI tests C++20, C++23, and C++26 with GCC 14 and Clang 21 (libstdc++ and
libc++), and C++20 and C++23 with MSVC 2022 and 2026.

### Named module

With CMake 3.28 or later and the Ninja or Visual Studio generator, configuring with
`-DYK_JSON20_MODULE=ON` adds the `yk_json20::module` target, which provides the named module
`yk.json20`, both from the build tree and after `cmake --install`:

```cmake
target_link_libraries(your_target PRIVATE yk_json20::module)
```

```cpp
import yk.json20;

yk::json20::json const doc = yk::json20::json_parser::parse(R"({"a": 1})");
```

The module exports the same names as the headers, but no macros, and can be mixed with
`#include <yk/json20.hpp>` in one program. Import it after every `#include` in a source: GCC 16
and Clang with libc++ fail on standard headers included after importing a module that includes
them. Leave `CXX_EXTENSIONS` of the importing targets at its default: CMake builds the module
with GNU extensions, and Clang rejects importing it into a translation unit built without them.

A source that includes no standard header before `import yk.json20;` and then parses JSON, as
in the example above, is not guaranteed to compile yet: json20 reaches some standard library
operators, such as `std::string_view`'s `operator<=>`, only through argument-dependent lookup,
and the standard lets the module discard them
([#19](https://github.com/yaito3014/json20/issues/19)). Clang 23 accepts it. GCC 15 and 16 and
MSVC 19.44 and 19.52 reject it, also because of their own bugs: in the importer, GCC looks up
again names that the module resolved, such as `std::strong_ordering` (GCC bugs
[122609](https://gcc.gnu.org/bugzilla/show_bug.cgi?id=122609) and
[101140](https://gcc.gnu.org/bugzilla/show_bug.cgi?id=101140)), and GCC 15 and MSVC miss, in
argument-dependent lookup, operators that the module keeps (GCC bug
[117658](https://gcc.gnu.org/bugzilla/show_bug.cgi?id=117658)). Including `<string>` before the
import avoided it with both GCC versions in our tests; with MSVC, the tests that include standard
headers before the import pass.

## Building the tests

```sh
cmake -B build
cmake --build build
ctest --test-dir build
```

The tests need C++20 and use Catch2, which CMake downloads automatically. Projects that use
json20 through CMake do not download it.

`-DYK_JSON20_SINGLE_INCLUDE=ON` builds the tests against the generated single file instead of the
headers under `include/`; CI does both.

`-G Ninja -DYK_JSON20_MODULE=ON` also builds the module and runs `json.cpp`, `main.cpp`, and
`parse.cpp` again through `import yk.json20;`, and `import_first.cpp`, which imports before
including anything (except with GCC and MSVC, see above). `modules/yk.json20.cppm` is generated
by [yaito3014/cpp-ci](https://github.com/yaito3014/cpp-ci)'s `tools/gen_module.py`. After adding,
removing, or renaming a public name, regenerate it with Clang on `PATH`, taking the script from
the cpp-ci release that `.github/workflows/test.yml` pins:

```sh
uv run --script https://raw.githubusercontent.com/yaito3014/cpp-ci/v0.4.2/tools/gen_module.py \
  --module yk.json20 --namespace yk::json20 \
  --include-dir include --output modules/yk.json20.cppm yk/json20.hpp
```

CI runs it with `--check` and fails if the committed file is out of date.

## License

[Boost Software License 1.0](LICENSE)

Design decisions and their reasons are recorded in [docs/design-notes.md](docs/design-notes.md)
(in Japanese).
