#include <yk/json20.hpp>

int main() { return yk::json20::json_parser::parse(R"({"answer": 42})").at("answer").as_unsigned_integer<unsigned>() == 42 ? 0 : 1; }
