#pragma once
#include <windows.h>
#include <string>

// Converts UTF-8 text from the shared preset table for Win32 and GDI+.
inline std::wstring widen(const char *utf8) {
    int length = MultiByteToWideChar(CP_UTF8, 0, utf8, -1, nullptr, 0);
    if (length <= 1) return {};
    std::wstring text(length - 1, L'\0');
    MultiByteToWideChar(CP_UTF8, 0, utf8, -1, text.data(), length);
    return text;
}
