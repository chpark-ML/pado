#pragma once
#include "../Core/Mixer.h"

// Panel geometry in 96-DPI pixels, shared by drawing (Panel.h) and clicks (Main.cpp).
namespace layout {
constexpr int width = 384, height = 662, left = 18, right = 366;
// Header controls are drawn at *X and take clicks from *Left to the next control.
constexpr int headerBottom = 54;
constexpr int settingsLeft = 204, settingsX = 210, switchLeft = 265, switchX = 274;
constexpr int hideLeft = 327, hideX = 342;
constexpr int heroTop = 57, heroBottom = 253;
constexpr int gridTop = 267, columns = 4, tileWidth = 81, tileHeight = 74;
constexpr int tileStepX = 89, tileStepY = 82;
constexpr int gridRows = (PADO_BANK_COUNT + columns - 1) / columns;
constexpr int gridBottom = gridTop + (gridRows - 1) * tileStepY + tileHeight;
constexpr int sliders = 4, trackLeft = 125, trackRight = 305, firstRow = 454, rowHeight = 37;
constexpr int footerRule = 597, footerTop = 602, quitLeft = 300, quitX = 302;

enum class Target { None, Drag, Settings, Switch, Hide, Demo, Preset, Slider, Status, Quit };
struct Hit {
    Target target;
    int index = 0; // grid slot for Preset, row for Slider
};

inline Hit hitTest(int x, int y) {
    if (y < headerBottom) {
        if (x >= hideLeft) return {Target::Hide};
        if (x >= switchLeft) return {Target::Switch};
        if (x >= settingsLeft) return {Target::Settings};
        return {Target::Drag};
    }
    bool across = x >= left && x <= right;
    if (across && y >= heroTop && y <= heroBottom) return {Target::Demo};
    if (across && y >= gridTop && y <= gridBottom) {
        int slot = columns * ((y - gridTop) / tileStepY) + (x - left) / tileStepX;
        return slot < PADO_BANK_COUNT ? Hit{Target::Preset, slot} : Hit{Target::None};
    }
    // Sliders accept clicks a little beyond the track and between rows.
    if (y >= firstRow - 16 && y <= firstRow + rowHeight * (sliders - 1) + 16 &&
        x >= trackLeft - 10 && x <= trackRight + 10)
        return {Target::Slider, (y - firstRow + rowHeight / 2) / rowHeight};
    if (y >= footerTop) return {x >= quitLeft ? Target::Quit : Target::Status};
    return {Target::None};
}
} // namespace layout
