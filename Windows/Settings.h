#pragma once
#include <windows.h>
#include "Panel.h"

// Panel settings under HKCU\Software\Pado\Keyboard. The value names are already stored on
// users' machines: never rename them.
namespace settings {
constexpr wchar_t key[] = L"Software\\Pado\\Keyboard";
constexpr const wchar_t *levelNames[] = {L"Volume", L"Pitch", L"Release", L"Width"};

// Returns fallback when the value is missing or above maximum.
inline int read(const wchar_t *name, int fallback, int maximum) {
    DWORD value = 0, size = sizeof(value);
    if (RegGetValueW(HKEY_CURRENT_USER, key, name, RRF_RT_REG_DWORD, nullptr, &value, &size) !=
            ERROR_SUCCESS ||
        value > static_cast<DWORD>(maximum))
        return fallback;
    return static_cast<int>(value);
}
inline void load(Panel &panel) {
    panel.bank = read(L"Bank", PADO_DEFAULT_PRESET, PADO_BANK_COUNT - 1);
    panel.enabled = read(L"Enabled", 1, 1);
    panel.background = read(L"Background", 1, 1);
    for (int i = 0; i < 4; i++)
        panel.levels[i] =
            read(levelNames[i], panel.levels[i], i == 0 ? PADO_MAX_VOLUME_PERCENT : 100);
}
inline void save(const Panel &panel) {
    HKEY handle;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, key, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &handle,
                        nullptr) != ERROR_SUCCESS)
        return;
    auto put = [handle](const wchar_t *name, DWORD v) {
        RegSetValueExW(handle, name, 0, REG_DWORD, reinterpret_cast<const BYTE *>(&v), sizeof(v));
    };
    put(L"Bank", panel.bank);
    put(L"Enabled", panel.enabled);
    put(L"Background", panel.background);
    for (int i = 0; i < 4; i++)
        put(levelNames[i], panel.levels[i]);
    RegCloseKey(handle);
}
} // namespace settings
