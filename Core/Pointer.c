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
        // A rounded felt detent with a little surface noise. Avoid a pitched
        // train of identical clicks when the wheel is moving quickly.
        float envelope = (1 - expf(-1200 * t)) * expf(-195 * t) * tail;
        float body = sinf(6.2831853f * (510 - 3800 * t) * t);
        pcm[Pop][i] = .26f * envelope * sinf(6.2831853f * (1270 - 21700 * t) * t);
        pcm[Wheel][i] = envelope * (.068f * body + .16f * high);
    }
}

bool pado_glide_render(PadoGlide *g, float target, float rate, float *left, float *right,
                       unsigned frames) {
    if (target > 0) {
        g->target = target;
        g->hold = 48 * 35; // bridge gaps between events, including slower touchpads
    }
    if (g->hold == 0 && g->gain == 0) return false;
    for (unsigned i = 0; i < frames; i++) {
        if (g->hold)
            g->hold--;
        else
            g->target = 0;
        // Smooth both speed changes and the end of contact (~9/12 ms).
        g->gain += (g->target - g->gain) * (g->target > g->gain ? .0023f : .0018f);
        if (g->target == 0 && g->gain < .00005f) {
            g->gain = 0;
            break;
        }
        // Continuous, gently band-limited noise instead of looped samples.
        g->seed = g->seed * 1664525u + 1013904223u;
        float noise = (g->seed >> 8) / 8388608.f - 1;
        g->fast += .24f * rate * (noise - g->fast);
        g->smooth += .19f * rate * (g->fast - g->smooth);
        g->low += .036f * (g->smooth - g->low);
        float x = .15f * g->gain * (g->smooth - g->low);
        left[i] += x;
        right[i] += x;
    }
    return true;
}
