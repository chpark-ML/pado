#pragma once
#include <windows.h>
#include <cmath>
#include "../Core/Mixer.h"

struct PointerLevels {
    bool clicks = false, scroll = false;
    int volume = 40;
    bool active() const { return clicks || scroll; }
};

struct InputSounds {
    bool keyboard = true;
    PointerLevels pad, mouse;
    enum Device { Automatic, Trackpad, Mouse };
    int device = Automatic;

    bool wantsPointer() const {
        return (device != Mouse && pad.active()) || (device != Trackpad && mouse.active());
    }

    // Precision touchpads may report a null device handle. The override also
    // supports drivers that expose a trackpad as a conventional mouse.
    void play(PadoMixer *mixer, const RAWINPUT &raw, ULONGLONG now) const {
        const auto &input = raw.data.mouse;
        const USHORT flags = input.usButtonFlags;
        if (!flags) return; // Ignore movement, including dragging.
        const bool touch = device == Automatic ? !raw.header.hDevice : device == Trackpad;
        const auto &levels = touch ? pad : mouse;
        float gain = levels.volume * .01f;
        if (levels.clicks) {
            if (flags & RI_MOUSE_LEFT_BUTTON_DOWN)
                pado_pointer(mixer, touch, PadoPress, false, gain, 0, now);
            if (flags & RI_MOUSE_LEFT_BUTTON_UP)
                pado_pointer(mixer, touch, PadoRelease, false, gain, 0, now);
            if (flags & RI_MOUSE_RIGHT_BUTTON_DOWN)
                pado_pointer(mixer, touch, PadoPress, true, gain, 0, now);
            if (flags & RI_MOUSE_RIGHT_BUTTON_UP)
                pado_pointer(mixer, touch, PadoRelease, true, gain, 0, now);
        }
        if (levels.scroll && (flags & (RI_MOUSE_WHEEL | RI_MOUSE_HWHEEL))) {
            float steps = std::abs(static_cast<SHORT>(input.usButtonData)) / float(WHEEL_DELTA);
            pado_pointer(mixer, touch, PadoScroll, false, gain, touch ? steps * 28 : steps, now);
        }
    }

    // Command IDs are separate from the panel's top-level commands.
    enum {
        Keyboard = 100,
        PadClick,
        PadScroll,
        MouseClick,
        MouseScroll,
        SelectDevice = 110,
        PadVolume = 120,
        MouseVolume = 140
    };
    HMENU menu() const {
        HMENU root = CreatePopupMenu();
        auto check = [](HMENU into, int id, const wchar_t *title, bool on) {
            AppendMenuW(into, MF_STRING | (on ? MF_CHECKED : MF_UNCHECKED), id, title);
        };
        auto volume = [&](const wchar_t *title, int base, int value) {
            HMENU sub = CreatePopupMenu();
            for (int i = 0; i <= 10; i++) {
                wchar_t label[12];
                swprintf(label, 12, L"%d%%", i * 10);
                check(sub, base + i, label, i * 10 == value);
            }
            AppendMenuW(root, MF_POPUP, reinterpret_cast<UINT_PTR>(sub), title);
        };
        check(root, Keyboard, L"키보드 타건음", keyboard);
        AppendMenuW(root, MF_SEPARATOR, 0, nullptr);
        check(root, PadClick, L"트랙패드 클릭과 버튼 뗌", pad.clicks);
        check(root, PadScroll, L"트랙패드 스크롤", pad.scroll);
        volume(L"트랙패드 음량", PadVolume, pad.volume);
        AppendMenuW(root, MF_SEPARATOR, 0, nullptr);
        check(root, MouseClick, L"마우스 클릭과 버튼 뗌", mouse.clicks);
        check(root, MouseScroll, L"마우스 휠", mouse.scroll);
        volume(L"마우스 음량", MouseVolume, mouse.volume);
        AppendMenuW(root, MF_SEPARATOR, 0, nullptr);
        HMENU devices = CreatePopupMenu();
        check(devices, SelectDevice + Automatic, L"자동", device == Automatic);
        check(devices, SelectDevice + Trackpad, L"모두 트랙패드", device == Trackpad);
        check(devices, SelectDevice + Mouse, L"모두 마우스", device == Mouse);
        AppendMenuW(root, MF_POPUP, reinterpret_cast<UINT_PTR>(devices), L"입력 장치 구분");
        return root;
    }

    bool apply(int choice) {
        switch (choice) {
        case Keyboard: keyboard = !keyboard; break;
        case PadClick: pad.clicks = !pad.clicks; break;
        case PadScroll: pad.scroll = !pad.scroll; break;
        case MouseClick: mouse.clicks = !mouse.clicks; break;
        case MouseScroll: mouse.scroll = !mouse.scroll; break;
        default:
            if (choice >= SelectDevice && choice <= SelectDevice + Mouse)
                device = choice - SelectDevice;
            else if (choice >= PadVolume && choice <= PadVolume + 10)
                pad.volume = (choice - PadVolume) * 10;
            else if (choice >= MouseVolume && choice <= MouseVolume + 10)
                mouse.volume = (choice - MouseVolume) * 10;
            else
                return false;
        }
        return true;
    }
};
