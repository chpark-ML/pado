#include "../Windows/Keys.h"
#include <cassert>
#include <cstdio>
#include <set>
int main() {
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
