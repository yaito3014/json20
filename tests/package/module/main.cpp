// <string> comes first so that this checks the installed module with every
// compiler; tests/import_first.cpp covers importing before any include (#19).
#include <string>

import yk.json20;

int main() { return yk::json20::json_parser::parse(R"({"answer": 42})").at("answer").as_unsigned_integer<unsigned>() == 42 ? 0 : 1; }
