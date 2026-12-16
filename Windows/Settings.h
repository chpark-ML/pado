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
    auto &inputs = panel.inputs;
    inputs.keyboard = read(L"KeyboardEnabled", 1, 1);
    // Migrate the per-device preview settings once per action.
    int device = read(L"PointerDevice", -1, 2);
    if (device >= 0) {
        bool mouseClick = device != 1 && read(L"MouseClick", 0, 1);
        bool mouseScroll = device != 1 && read(L"MouseScroll", 0, 1);
        bool padClick = device != 2 && read(L"PadClick", 0, 1);
        bool padScroll = device != 2 && read(L"PadScroll", 0, 1);
        int mouseVolume = read(L"MouseVolume", PADO_DEFAULT_POINTER_PERCENT, 100);
        int padVolume = read(L"PadVolume", PADO_DEFAULT_POINTER_PERCENT, 100);
        inputs.click.enabled = mouseClick || padClick;
        inputs.scroll.enabled = mouseScroll || padScroll;
        inputs.click.volume = !mouseClick && (padClick || device == 1) ? padVolume : mouseVolume;
        inputs.scroll.volume = !mouseScroll && (padScroll || device == 1) ? padVolume : mouseVolume;
    }
    inputs.click.enabled = read(L"ClickEnabled", inputs.click.enabled, 1);
    inputs.scroll.enabled = read(L"ScrollEnabled", inputs.scroll.enabled, 1);
    inputs.click.volume = read(L"ClickVolume", inputs.click.volume, 100);
    inputs.scroll.volume = read(L"ScrollVolume", inputs.scroll.volume, 100);
    inputs.click.tone = read(L"ClickTone", inputs.click.tone, PADO_TONE_COUNT - 1);
    inputs.scroll.tone = read(L"ScrollTone", inputs.scroll.tone, PADO_TONE_COUNT - 1);
    inputs.click.pitch = read(L"ClickPitch", 50, 100);
    inputs.scroll.pitch = read(L"ScrollPitch", 50, 100);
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
    const auto &inputs = panel.inputs;
    put(L"KeyboardEnabled", inputs.keyboard);
    put(L"ClickEnabled", inputs.click.enabled);
    put(L"ScrollEnabled", inputs.scroll.enabled);
    put(L"ClickVolume", inputs.click.volume);
    put(L"ScrollVolume", inputs.scroll.volume);
    put(L"ClickTone", inputs.click.tone);
    put(L"ScrollTone", inputs.scroll.tone);
    put(L"ClickPitch", inputs.click.pitch);
    put(L"ScrollPitch", inputs.scroll.pitch);
    put(L"Bank", panel.bank);
    put(L"Enabled", panel.enabled);
    put(L"Background", panel.background);
    for (int i = 0; i < 4; i++)
        put(levelNames[i], panel.levels[i]);
    RegCloseKey(handle);
}
} // namespace settings
