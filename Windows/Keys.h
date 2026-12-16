#pragma once
#include <array>
#include <cstdint>

namespace keys {
// PC Set 1 make codes -> physical positions in Pado's existing banks.
// Keep E0 separate so navigation, right modifiers and the keypad stay distinct.
inline int position(unsigned scan, bool e0) {
    if (e0) {
        switch (scan) {
        case 0x1c: return 76; // keypad Enter
        case 0x1d: return 62;
        case 0x35: return 75;
        case 0x38: return 61;
        case 0x47: return 115;
        case 0x48: return 126;
        case 0x49: return 116;
        case 0x4b: return 123;
        case 0x4d: return 124;
        case 0x4f: return 119;
        case 0x50: return 125;
        case 0x51: return 121;
        case 0x52: return 114;
        case 0x53: return 117;
        case 0x5b: return 55;
        case 0x5c: return 54;
        default: return -1;
        }
    }
    // clang-format off
    static constexpr int8_t map[] = {
        -1, 53,  18,  19,  20,  21, 23, 22, 26, 28, 25, 29,  27,  24,  51, 48, // 00
        12, 13,  14,  15,  17,  16, 32, 34, 31, 35, 33, 30,  36,  59,   0,  1, // 10
         2,  3,   5,   4,  38,  40, 37, 41, 39, 50, 56, 42,   6,   7,   8,  9, // 20
        11, 45,  46,  43,  47,  44, 60, 67, 58, 49, 57, 122, 120, 99, 118, 96, // 30
        97, 98, 100, 101, 109,  71, -1, 89, 91, 92, 78, 86,  87,  88,  69, 83, // 40
        84, 85,  82,  65,  -1,  -1, 42, 103, 111,                              // 50
    };
    // clang-format on
    return scan < sizeof(map) / sizeof(map[0]) ? map[scan] : -1;
}

// Only current switch state, never a history of presses or composed text.
class Held {
    std::array<bool, 128> down{};

  public:
    void clear() { down.fill(false); }
    int transition(unsigned scan, bool e0, bool released) {
        int key = position(scan, e0);
        if (key < 0) return -1;
        if (down[key] != released) return -1; // auto-repeat or orphan break
        down[key] = !released;
        return key;
    }
};
} // namespace keys
