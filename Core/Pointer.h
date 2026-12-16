#pragma once
#include <stdbool.h>
#include <stdint.h>

// Internal 48 kHz mono clips, prepared once before the audio thread starts.
// Leave one extra zero after each clip for linear interpolation.
enum { MouseDown, MouseUp, PadDown, PadUp, Wheel, Pop, PointerCount, PointerFrames = 2880 };
void pado_synthesize(float pcm[PointerCount][PointerFrames + 1]);

// Audio-thread state for one uninterrupted surface sound, independent of
// the rate at which the OS delivers scroll events.
typedef struct {
    uint32_t seed;
    unsigned hold;
    float target, gain, fast, smooth, low;
} PadoGlide;
bool pado_glide_render(PadoGlide *g, float target, float rate, float *left, float *right,
                       unsigned frames);
