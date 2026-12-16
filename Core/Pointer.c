#include "Pointer.h"
#include <math.h>
#include <stdint.h>

// A short contact transient followed by two decaying resonances. The softer
// surface has a lower body tone, the wheel a much shorter detent.
static float contact(float t, float noise, float body, float snap, float decay) {
    const float tau = 6.2831853f;
    float attack = fminf(1, t * 6000);
    float thud = sinf(tau * body * t) * expf(-decay * t);
    float tick = (.65f * noise + .5f * sinf(tau * snap * t)) * expf(-3 * decay * t);
    return attack * (thud + tick);
}

void pado_synthesize(float pcm[PointerCount][PointerFrames + 1]) {
    uint32_t seed = 0x5041444f;
    float low = 0, high = 0;
    for (int i = 0; i < PointerFrames; i++) {
        float t = i / 48000.f;
        seed = seed * 1664525u + 1013904223u;
        float noise = (seed >> 8) / 8388608.f - 1;
        low += .055f * (noise - low);
        high += .34f * (noise - high);
        float tail = fminf(1, (PointerFrames - 1 - i) / 240.f);
        pcm[MouseDown][i] = .32f * tail * contact(t, noise, 1160, 3640, 215);
        pcm[MouseUp][i] = .19f * tail * contact(t, noise, 1660, 4280, 260);
        pcm[PadDown][i] = .25f * tail * contact(t, low, 380, 1080, 150);
        pcm[PadUp][i] = .13f * tail * contact(t, low, 555, 1520, 200);
        pcm[Wheel][i] = .18f * tail * contact(t, noise, 850, 2350, 390);
        // Overlap short, windowed grains of band-limited noise during a swipe.
        float grain = .19f * (high - low) * sinf(3.14159265f * i / (PointerFrames - 1));
        pcm[GlideA][i] = grain;
        pcm[GlideB][PointerFrames - 1 - i] = grain;
    }
}
