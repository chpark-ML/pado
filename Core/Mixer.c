#include "Mixer.h"
#include "Pointer.h"
#include <math.h>
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

enum { BANKS = PADO_BANK_COUNT, KEYS = 128, QUEUE = 128, VOICES = 48 };
static const double maxVolume = PADO_MAX_VOLUME_PERCENT / 100.0;

double pado_volume_at(double position) {
    if (position <= 0) return 0;
    if (position >= 1) return maxVolume;
    return position <= .5 ? 2 * position : pow(maxVolume, 2 * position - 1);
}

double pado_volume_position(double gain) {
    if (gain <= 0) return 0;
    if (gain >= maxVolume) return 1;
    return gain <= 1 ? gain * .5 : .5 + .5 * log(gain) / log(maxVolume);
}

typedef struct {
    float *pcm;
    unsigned frames;
    float pan;
} Sample;
typedef struct {
    Sample *sample;
    float position, step, left, right;
} Voice;

struct PadoMixer {
    Sample clips[BANKS][KEYS][2];
    float pointerPCM[PointerCount][PointerFrames + 1];
    Sample pointer[PointerCount];
    uint64_t lastGlide, nextWheel;
    _Atomic float glideTarget, glideRate;
    PadoGlide glide;
    Voice events[QUEUE], voices[VOICES];
    atomic_uint head, tail;
};

PadoMixer *pado_create(void) {
    PadoMixer *m = calloc(1, sizeof(*m));
    if (m) {
        pado_synthesize(m->pointerPCM);
        for (int i = 0; i < PointerCount; i++)
            m->pointer[i] = (Sample){m->pointerPCM[i], PointerFrames, 0};
        atomic_init(&m->glideTarget, 0);
        atomic_init(&m->glideRate, 1);
        atomic_init(&m->head, 0);
        atomic_init(&m->tail, 0);
    }
    return m;
}

void pado_reset(PadoMixer *m) {
    atomic_store(&m->head, 0);
    atomic_store(&m->tail, 0);
    m->lastGlide = m->nextWheel = 0;
    atomic_store(&m->glideTarget, 0);
    m->glide = (PadoGlide){0};
    memset(m->voices, 0, sizeof(m->voices));
    memset(m->events, 0, sizeof(m->events));
}

void pado_destroy(PadoMixer *m) {
    if (!m) return;
    for (int b = 0; b < BANKS; b++)
        for (int k = 0; k < KEYS; k++)
            for (int u = 0; u < 2; u++)
                free(m->clips[b][k][u].pcm);
    free(m);
}

// All supported platforms are little-endian. Read unaligned fields via memcpy.
bool pado_load(PadoMixer *m, unsigned b, const uint8_t *data, size_t n) {
    if (!m || b >= BANKS || !data || n < 4 || memcmp(data, "PAD1", 4)) return false;
    size_t off = 4;
    while (n - off >= 8) {
        unsigned k = data[off], u = data[off + 1];
        int16_t pan;
        uint32_t count;
        memcpy(&pan, data + off + 2, 2);
        memcpy(&count, data + off + 4, 4);
        off += 8;
        if (k >= KEYS || u > 1 || count < 2 || count > 48000 || count * 2 > n - off || pan < -100 ||
            pan > 100)
            return false;
        Sample *s = &m->clips[b][k][u];
        if (s->pcm) return false;
        s->pcm = calloc(count + 1, sizeof(float)); // extra zero for interpolation
        if (!s->pcm) return false;
        s->frames = count;
        s->pan = pan * .01f;
        for (unsigned i = 0; i < count; i++, off += 2) {
            int16_t x;
            memcpy(&x, data + off, 2);
            s->pcm[i] = x / 32768.f;
        }
    }
    return off == n && m->clips[b][0][0].pcm && m->clips[b][0][1].pcm;
}

static bool enqueue(PadoMixer *m, Sample *clip, float rate, float gain, float pan) {
    unsigned head = atomic_load_explicit(&m->head, memory_order_relaxed);
    unsigned next = (head + 1) % QUEUE;
    if (next == atomic_load_explicit(&m->tail, memory_order_acquire)) return false;
    m->events[head] = (Voice){clip, 0, rate, gain * sqrtf(1 - pan), gain * sqrtf(1 + pan)};
    atomic_store_explicit(&m->head, next, memory_order_release);
    return true;
}

bool pado_note(PadoMixer *m, unsigned b, unsigned k, bool up, float rate, float gain, float width) {
    // Playback varies each stroke by up to 10% before the output limiter.
    if (b >= BANKS || !(rate >= .5f && rate <= 2) || !(gain > 0 && gain <= maxVolume * 1.10f) ||
        !(width >= 0 && width <= 1))
        return false;
    Sample *clip = &m->clips[b][k < KEYS ? k : 0][up];
    if (!clip->pcm) clip = &m->clips[b][0][up];
    if (!clip->pcm) return false;
    return enqueue(m, clip, rate, gain, clip->pan * width * .86f);
}

bool pado_pointer(PadoMixer *m, unsigned tone, PadoAction action, bool right, float volume,
                  float distance, uint64_t time_ms, float pitch) {
    if (tone >= PADO_TONE_COUNT || !(volume > 0 && volume <= 1) || !(pitch >= -4 && pitch <= 4))
        return false;
    float tuning = exp2f(pitch / 12);
    int clip = tone == PADO_CLICK   ? MouseDown
               : tone == PADO_SOFT  ? PadDown
               : tone == PADO_WHEEL ? Wheel
                                    : Pop;
    if (action == PadoScroll) {
        if (!(distance > 0 && isfinite(distance))) return false;
        if (tone == PADO_POP_GLIDE) {
            // Treat one smooth gesture as one voice. A new event changes its
            // target level instead of starting or queueing another sound.
            uint64_t dt = time_ms - m->lastGlide;
            m->lastGlide = time_ms;
            float ms = !dt || dt > 60 ? 16 : fmaxf(6, (float)dt);
            float speed = distance / ms;
            float target = volume * sqrtf(speed / (1.1f + speed));
            atomic_store_explicit(&m->glideRate, tuning, memory_order_relaxed);
            atomic_store_explicit(&m->glideTarget, target, memory_order_release);
            return true;
        }
        if (time_ms < m->nextWheel) return false;
        bool rolling = m->nextWheel && time_ms - m->nextWheel < 55;
        float gain = volume * (rolling ? .58f : 1) * sqrtf(fminf(1, distance));
        float rate = .94f + .01f * (float)(time_ms % 13);
        if (tone != PADO_WHEEL) gain *= .38f;
        if (!enqueue(m, &m->pointer[clip], tuning * rate, gain, 0)) return false;
        m->nextWheel = time_ms + 36;
        return true;
    }
    if (action != PadoPress && action != PadoRelease) return false;
    if (action == PadoRelease) {
        if (tone == PADO_CLICK)
            clip = MouseUp;
        else if (tone == PADO_SOFT)
            clip = PadUp;
        else {
            volume *= .52f;
            tuning *= 1.18f;
        }
    }
    return enqueue(m, &m->pointer[clip], tuning * (right ? .89f : 1), volume, right ? .12f : -.12f);
}

static inline float limit(float x) {
    float excess = fabsf(x) - .78f;
    if (excess <= 0) return x;
    return copysignf(.78f + .22f * excess / (excess + .22f), x);
}

void pado_render(PadoMixer *m, float *left, float *right, unsigned frames) {
    memset(left, 0, frames * sizeof(float));
    memset(right, 0, frames * sizeof(float));
    unsigned tail = atomic_load_explicit(&m->tail, memory_order_relaxed);
    unsigned head = atomic_load_explicit(&m->head, memory_order_acquire);
    for (int i = 0; i < VOICES && tail != head; i++) {
        if (m->voices[i].sample) continue;
        m->voices[i] = m->events[tail];
        tail = (tail + 1) % QUEUE;
    }
    // Drop pathological bursts rather than replaying them after the user stops.
    atomic_store_explicit(&m->tail, head, memory_order_release);
    float target = atomic_exchange_explicit(&m->glideTarget, 0, memory_order_acquire);
    float rate = atomic_load_explicit(&m->glideRate, memory_order_relaxed);
    bool active = pado_glide_render(&m->glide, target, rate, left, right, frames);
    for (int i = 0; i < VOICES; i++) {
        Voice *v = &m->voices[i];
        Sample *s = v->sample;
        if (!s) continue;
        active = true;
        for (unsigned j = 0; j < frames; j++) {
            unsigned p = (unsigned)v->position;
            if (p >= s->frames) {
                v->sample = NULL;
                break;
            }
            float x = s->pcm[p] + (s->pcm[p + 1] - s->pcm[p]) * (v->position - p);
            left[j] += x * v->left;
            right[j] += x * v->right;
            v->position += v->step;
        }
    }
    if (active)
        for (unsigned j = 0; j < frames; j++) {
            left[j] = limit(left[j]);
            right[j] = limit(right[j]);
        }
}
