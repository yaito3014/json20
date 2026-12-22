import yk.json20;

// Nothing is included before the import, so only what yk.json20 exports is
// visible here, as for a consumer that includes no standard header.
int main()
{
  auto const doc = yk::json20::json_parser::parse(R"({"answer": 42})");
  return doc.at("answer").as_unsigned_integer<unsigned>() == 42 ? 0 : 1;
}
