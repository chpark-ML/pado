#pragma once
#include "../Core/Mixer.h"

// Panel geometry in 96-DPI pixels, shared by drawing (Panel.h) and clicks (Main.cpp).
namespace layout {
constexpr int width = 384, height = 662, left = 18, right = 366;
// Header controls are drawn at *X and take clicks from *Left to the next control.
constexpr int headerBottom = 54;
constexpr int settingsLeft = 140, settingsX = 140, switchLeft = 192, switchX = 274;
constexpr int hideLeft = 327, hideX = 342;
constexpr int tabsTop = 56, tabsHeight = 38, tabWidth = (right - left) / 2;
constexpr int heroTop = 106, heroBottom = 232;
constexpr int mouseBottom = 192;
constexpr int pointerTop = 198, cardStep = 201, tonesTop = 36, volumeRow = 130;
inline int pointerRow(int index) {
    return pointerTop + index / 2 * cardStep + volumeRow + (index % 2) * 33;
}
constexpr int gridTop = 244, columns = 4, tileWidth = 81, tileHeight = 74, keyHeight = 58;
constexpr int tileStepX = 89, tileStepY = 64;
constexpr int gridRows = (PADO_BANK_COUNT + columns - 1) / columns;
constexpr int gridBottom = gridTop + (gridRows - 1) * tileStepY + keyHeight;
constexpr int sliders = 4, trackLeft = 125, trackRight = 305, firstRow = 454, rowHeight = 37;
constexpr int footerRule = 597, footerTop = 602, quitLeft = 300, quitX = 302;

enum class Target {
    None,
    Drag,
    Settings,
    Switch,
    Hide,
    Tab,
    Keyboard,
    Preset,
    Slider,
    MousePicture,
    PointerSwitch,
    Tone,
    Status,
    Quit
};
struct Hit {
    Target target;
    int index = 0; // grid slot for Preset, row for Slider
};

inline Hit hitTest(int x, int y, bool mouseTab) {
    if (y < headerBottom) {
        if (x >= hideLeft) return {Target::Hide};
        if (x >= switchLeft) return {Target::Switch};
        if (x >= settingsLeft) return {Target::Settings};
        return {Target::Drag};
    }
    bool across = x >= left && x <= right;
    if (y >= footerTop) return {x >= quitLeft ? Target::Quit : Target::Status};
    if (!across) return {Target::None};
    if (y >= tabsTop && y < tabsTop + tabsHeight) return {Target::Tab, x < left + tabWidth ? 0 : 1};
    if (mouseTab) {
        if (y >= heroTop && y < mouseBottom) return {Target::MousePicture};
        for (int i = 0; i < 2; ++i) {
            int dy = y - (pointerTop + i * cardStep);
            if (dy >= 0 && dy < 34) {
                if (x >= right - 54) return {Target::PointerSwitch, i};
            }
            if (dy >= tonesTop && dy < tonesTop + tileHeight && (x - left) % tileStepX < tileWidth)
                return {Target::Tone, i * PADO_TONE_COUNT + (x - left) / tileStepX};
        }
        for (int index = 0; index < 4; index++)
            if (y >= pointerRow(index) - 16 && y <= pointerRow(index) + 16 && x >= trackLeft - 10 &&
                x <= trackRight + 10)
                return {Target::Slider, index};
        return {Target::None};
    }
    if (y >= heroTop && y <= heroBottom) {
        if (x >= 266 && y <= heroTop + 42) return {Target::Keyboard};
        return {Target::None};
    }
    if (y >= gridTop && y < gridBottom && (y - gridTop) % tileStepY < keyHeight &&
        (x - left) % tileStepX < tileWidth) {
        int slot = columns * ((y - gridTop) / tileStepY) + (x - left) / tileStepX;
        return slot < PADO_BANK_COUNT ? Hit{Target::Preset, slot} : Hit{Target::None};
    }
    // Sliders accept clicks a little beyond the track and between rows.
    if (y >= firstRow - 16 && y <= firstRow + rowHeight * (sliders - 1) + 16 &&
        x >= trackLeft - 10 && x <= trackRight + 10)
        return {Target::Slider, (y - firstRow + rowHeight / 2) / rowHeight};
    return {Target::None};
}
} // namespace layout
