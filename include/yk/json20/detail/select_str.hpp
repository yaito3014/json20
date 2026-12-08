#ifndef YK_ZZ_JSON20_DETAIL_SELECT_STR_HPP
#define YK_ZZ_JSON20_DETAIL_SELECT_STR_HPP

#include <yk/json20/detail/fixed_string.hpp>

#include <type_traits>

#include <cstddef>

#define YK_JSON20_WIDEN_STRING(charT, strLiteral) \
  ::yk::json20::detail::select_str<charT>(strLiteral, L##strLiteral, u8##strLiteral, u##strLiteral, U##strLiteral)

namespace yk::json20::detail {

// The literals are function parameters, not class-type template parameters:
// GCC 14 fails to import a module whose templates take basic_fixed_string as
// a template parameter ("recursive lazy load").
template<class charT, std::size_t N, std::size_t WN, std::size_t U8N, std::size_t U16N, std::size_t U32N>
consteval auto select_str(
    char const (&str)[N], wchar_t const (&wstr)[WN], char8_t const (&u8str)[U8N], char16_t const (&u16str)[U16N], char32_t const (&u32str)[U32N]
) noexcept
{
  if constexpr (std::is_same_v<charT, char>) {
    return basic_fixed_string<char, N - 1>(str);
  } else if constexpr (std::is_same_v<charT, wchar_t>) {
    return basic_fixed_string<wchar_t, WN - 1>(wstr);
  } else if constexpr (std::is_same_v<charT, char8_t>) {
    return basic_fixed_string<char8_t, U8N - 1>(u8str);
  } else if constexpr (std::is_same_v<charT, char16_t>) {
    return basic_fixed_string<char16_t, U16N - 1>(u16str);
  } else {
    static_assert(std::is_same_v<charT, char32_t>);
    return basic_fixed_string<char32_t, U32N - 1>(u32str);
  }
}

}  // namespace yk::json20::detail

#endif  // YK_ZZ_JSON20_DETAIL_SELECT_STR_HPP
