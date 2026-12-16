#pragma once
#include <stdbool.h>

// Internal 48 kHz mono clips, prepared once before the audio thread starts.
// Leave one extra zero after each clip for linear interpolation.
enum {
    MouseDown,
    MouseUp,
    PadDown,
    PadUp,
    Wheel,
    GlideA,
    GlideB,
    PointerCount,
    PointerFrames = 2880
};
void pado_synthesize(float pcm[PointerCount][PointerFrames + 1]);
