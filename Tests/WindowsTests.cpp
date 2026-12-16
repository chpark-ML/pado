#include "../Windows/Keys.h"
#include "../Windows/Layout.h"
#include <cassert>
#include <cstdio>
#include <set>

static void keyPositions() {
    std::set<int> ids;
    keys::Held held;
    for (unsigned scan = 0; scan < 256; scan++)
        for (bool ext : {false, true}) {
            int k = keys::position(scan, ext);
            if (k < 0) continue;
            assert(k < 128);
            ids.insert(k);
            assert(held.transition(scan, ext, true) == -1);
            assert(held.transition(scan, ext, false) == k);
            assert(held.transition(scan, ext, false) == -1);
            assert(held.transition(scan, ext, true) == k);
        }
    assert(ids.size() == 100);
    assert(keys::position(0x1e, false) == 0 && keys::position(0x39, false) == 49);
    assert(keys::position(0x1c, false) == 36 && keys::position(0x1c, true) == 76);
    assert(keys::position(0x4b, false) == 86 && keys::position(0x4b, true) == 123);
    for (int key = 54; key <= 62; ++key)
        assert(ids.count(key) == 1);
    assert(held.transition(0x1d, true, false) == 62);
    held.clear();
    assert(held.transition(0x1d, true, true) == -1);
    puts("All 100 positions, E0, repeat and reset passed");
}

// The click regions exactly as Main.cpp hard-coded them before Layout.h existed. This
// pins the move to Layout.h; when the layout changes on purpose, delete this comparison.
static layout::Hit hardCodedBeforeLayout(int x, int y) {
    using layout::Target;
    if (y < 54) {
        if (x >= 327) return {Target::Hide};
        if (x >= 265) return {Target::Switch};
        if (x >= 204) return {Target::Settings};
        return {Target::Drag};
    }
    if (y >= 57 && y <= 253 && x >= 18 && x <= 366) return {Target::Demo};
    if (y >= 267 && y <= 423 && x >= 18 && x <= 366)
        return {Target::Preset, 4 * ((y - 267) / 82) + (x - 18) / 89};
    if (y >= 454 - 16 && y <= 454 + 37 * 3 + 16 && x >= 125 - 10 && x <= 305 + 10)
        return {Target::Slider, (y - 454 + 37 / 2) / 37};
    if (y >= 602) return {x >= 300 ? Target::Quit : Target::Status};
    return {Target::None};
}

static void clickRegions() {
    for (int y = 0; y < layout::height; y++)
        for (int x = 0; x < layout::width; x++) {
            layout::Hit now = layout::hitTest(x, y), before = hardCodedBeforeLayout(x, y);
            assert(now.target == before.target && now.index == before.index);
        }
    puts("Every panel pixel hits the same control as before");
}

int main() {
    keyPositions();
    clickRegions();
}
