#pragma once
#include <windows.h>
#include <cmath>
#include "../Core/Presets.h"

struct PointerLevels {
    int volume;
    int tone = PADO_DEFAULT_POINTER_TONE;
    bool enabled = true;
    int pitch = 50; // The same 0..100 slider position as the keyboard.
    float semitones() const { return float((pitch - 50) * PADO_PITCH_RANGE / 50); }

    bool play(PadoMixer *mixer, PadoAction action, bool right, float distance,
              ULONGLONG now) const {
        return pado_pointer(mixer, tone, action, right, volume * .01f, distance, now, semitones());
    }
};

struct InputSounds {
    bool keyboard = true;
    PointerLevels click{PADO_DEFAULT_CLICK_PERCENT}, scroll{PADO_DEFAULT_SCROLL_PERCENT};
    bool wantsPointer() const { return click.enabled || scroll.enabled; }

    // Both devices use the same tones. Ignore raw motion and device identifiers.
    void play(PadoMixer *mixer, const RAWMOUSE &input, ULONGLONG now) const {
        const USHORT flags = input.usButtonFlags;
        if (!flags) return;
        if (click.enabled) {
            if (flags & RI_MOUSE_LEFT_BUTTON_DOWN) click.play(mixer, PadoPress, false, 0, now);
            if (flags & RI_MOUSE_LEFT_BUTTON_UP) click.play(mixer, PadoRelease, false, 0, now);
            if (flags & RI_MOUSE_RIGHT_BUTTON_DOWN) click.play(mixer, PadoPress, true, 0, now);
            if (flags & RI_MOUSE_RIGHT_BUTTON_UP) click.play(mixer, PadoRelease, true, 0, now);
        }
        if (scroll.enabled && (flags & (RI_MOUSE_WHEEL | RI_MOUSE_HWHEEL))) {
            float steps = std::abs(static_cast<SHORT>(input.usButtonData)) / float(WHEEL_DELTA);
            scroll.play(mixer, PadoScroll, false,
                        scroll.tone == PADO_POP_GLIDE ? steps * 28 : steps, now);
        }
    }
};
