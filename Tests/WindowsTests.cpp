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

static void clickRegions() {
    using namespace layout;
    for (bool mouse : {false, true}) {
        assert(hitTest(90, 75, mouse).target == Target::Tab && hitTest(90, 75, mouse).index == 0);
        assert(hitTest(275, 75, mouse).target == Target::Tab && hitTest(275, 75, mouse).index == 1);
        assert(hitTest(165, 29, mouse).target == Target::Settings);
        assert(hitTest(285, 29, mouse).target == Target::Switch);
        assert(hitTest(342, 29, mouse).target == Target::Hide);
        assert(hitTest(323, 630, mouse).target == Target::Quit);
        for (int i = 0; i < 4; i++) {
            int y = mouse ? pointerRow(i) : firstRow + i * rowHeight;
            for (int x : {trackLeft, trackRight}) {
                auto hit = hitTest(x, y, mouse);
                assert(hit.target == Target::Slider && hit.index == i);
            }
        }
    }
    assert(hitTest(60, 141, true).target == Target::MousePicture);
    assert(pointerRow(3) + 16 < footerRule);
    assert(hitTest(330, 125, false).target == Target::Keyboard);
    assert(hitTest(327, 210, false).target == Target::None);
    for (int i = 0; i < 2; i++) {
        int top = pointerTop + cardStep * i;
        assert(hitTest(100, top + 16, true).target == Target::None);
        assert(hitTest(345, top + 16, true).target == Target::PointerSwitch);
        for (int j = 0; j < 4; j++) {
            int x = left + j * tileStepX + tileWidth / 2;
            auto tone = hitTest(x, top + tonesTop + tileHeight / 2, true);
            assert(tone.target == Target::Tone && tone.index == i * 4 + j);
        }
    }
    static_assert(gridBottom < firstRow - 16);
    for (int i = 0; i < PADO_BANK_COUNT; ++i) {
        const int x = left + (i % columns) * tileStepX;
        const int y = gridTop + (i / columns) * tileStepY;
        for (int dy : {0, keyHeight - 1}) {
            auto key = hitTest(x + tileWidth / 2, y + dy, false);
            assert(key.target == Target::Preset && key.index == i);
        }
        assert(hitTest(x, y + keyHeight, false).target == Target::None);
    }
    puts("Both tabs, controls and tone cards passed");
}

int main() {
    keyPositions();
    clickRegions();
}
