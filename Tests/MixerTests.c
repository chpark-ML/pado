#include "../Core/Presets.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static float l[16384], r[16384];
static float energy(const float *buf, int n) {
    float s = 0;
    for (int i = 0; i < n; i++) {
        assert(isfinite(buf[i]) && fabsf(buf[i]) <= 1);
        s += buf[i] * buf[i];
    }
    return s;
}
static void load(PadoMixer *m, unsigned b) {
    const char *name = pado_preset(b)->name;
    char path[100];
    snprintf(path, sizeof(path), "Resources/%s.bank", name);
    FILE *f = fopen(path, "rb");
    assert(f);
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    rewind(f);
    unsigned char *data = malloc(n);
    assert(data && fread(data, 1, n, f) == (size_t)n);
    fclose(f);
    assert(pado_load(m, b, data, n));
    PadoMixer *invalid = pado_create();
    assert(!pado_load(invalid, b, data, n - 1));
    pado_destroy(invalid);
    unsigned total = 0;
    for (size_t off = 4; off < (size_t)n;) {
        unsigned len;
        memcpy(&len, data + off + 4, 4);
        if (data[off] == 49) assert(len <= 48 * (data[off + 1] ? 25 : 36));
        assert(pado_note(m, b, data[off], data[off + 1], 1, .6f, 0));
        pado_render(m, l, r, 16384);
        assert(!memcmp(l, r, sizeof(l)) && energy(l, 480) > .00001f);
        bool quiet = strcmp(name, "Hush") == 0;
        assert(energy(l, 16384) > (quiet ? .0001f : .01f) && l[16383] == 0);
        off += 8 + len * 2;
        total++;
    }
    assert(total == 200);
    free(data);
    printf("%s: %u clips checked\n", name, total);
}

static void presets(void) {
    bool shown[PADO_BANK_COUNT] = {false};
    for (unsigned i = 0; i < PADO_BANK_COUNT; i++) {
        const PadoPreset *p = pado_preset(i);
        assert(p && p->name && p->kind && p->character && p->source);
        assert(p->tuning >= .5f && p->tuning <= 2);
        for (unsigned j = 0; j < i; j++)
            assert(strcmp(p->name, pado_preset(j)->name) != 0);
        unsigned slot = pado_display_order(i);
        assert(slot < PADO_BANK_COUNT && !shown[slot]);
        shown[slot] = true;
    }
    assert(!pado_preset(PADO_BANK_COUNT) && PADO_DEFAULT_PRESET < PADO_BANK_COUNT);
    unsigned ms = 0;
    for (unsigned i = 0; i < PADO_DEMO_STEPS; i++) {
        const PadoDemoStep *step = pado_demo_step(i);
        assert(step && step->key < 128);
        ms += PADO_KEY_HOLD_MS + step->gap_ms;
    }
    // The demo plays one phrase per preset in two-second slots.
    assert(!pado_demo_step(PADO_DEMO_STEPS) && ms < 2000);
    for (int input = 0; input < 3; ++input) {
        for (unsigned tone = 0; tone < PADO_TONE_COUNT; ++tone) {
            for (int brief = 0; brief < 2; ++brief) {
                unsigned duration = 0;
                for (unsigned i = 0;; ++i) {
                    assert(i < 100);
                    PadoPreviewStep s = input ? pado_pointer_preview(i, input == 2, tone, brief)
                                              : pado_key_preview(i, brief);
                    if (input == 2)
                        assert(s.action == PadoScroll && s.distance > 0);
                    else
                        assert(s.action == (i % 2 ? PadoRelease : PadoPress));
                    if (!s.delay_ms) {
                        // Each click consists of one press followed by one release.
                        if (input == 1) assert(i + 1 == (brief ? 2u : 6u));
                        break;
                    }
                    duration += s.delay_ms;
                }
                if (brief)
                    assert(duration > 0 && duration < 400);
                else if (input == 1)
                    assert(duration >= 900 && duration <= 1100);
                else
                    assert(duration >= 2800 && duration <= 3100);
            }
        }
    }
    puts("Preset table and preview durations checked");
}

static void strike(PadoMixer *m) {
    // The widest pitch and variation stay inside the range the mixer accepts.
    PadoLevels levels = pado_default_levels();
    for (unsigned b = 0; b < PADO_BANK_COUNT; b++) {
        pado_reset(m);
        levels.pitch = PADO_PITCH_RANGE;
        assert(pado_strike(m, b, 0, false, levels, 1, 1));
        levels.pitch = -PADO_PITCH_RANGE;
        assert(pado_strike(m, b, 0, true, levels, -1, 0));
    }
    pado_reset(m);
    assert(!pado_strike(m, PADO_BANK_COUNT, 0, false, levels, 0, 0));
    levels.volume = 0;
    assert(!pado_strike(m, 0, 0, false, levels, 0, 0));

    // Release scales only the key-up gain: half the gain is a quarter of the energy.
    levels = (PadoLevels){.volume = .5, .pitch = 0, .release = .5, .width = 0};
    assert(pado_strike(m, 0, 0, true, levels, 0, 0));
    pado_render(m, l, r, 16384);
    float half = energy(l, 16384);
    levels.release = 1;
    assert(pado_strike(m, 0, 0, true, levels, 0, 0));
    pado_render(m, l, r, 16384);
    float full = energy(l, 16384);
    assert(fabsf(4 * half - full) < full * .01f);
    assert(pado_strike(m, 0, 0, false, levels, 0, 0));
    pado_render(m, l, r, 16384);
    float down = energy(l, 16384);
    levels.release = .5;
    assert(pado_strike(m, 0, 0, false, levels, 0, 0));
    pado_render(m, l, r, 16384);
    assert(energy(l, 16384) == down);
    pado_reset(m);
    puts("Strike checked");
}

static void volumeTest(PadoMixer *m) {
    assert(pado_volume_at(0) == 0 && pado_volume_at(.5) == 1);
    assert(pado_volume_at(.75) == 2 && pado_volume_at(1) == 4);
    for (int i = 0; i <= PADO_MAX_VOLUME_PERCENT; i++) {
        double gain = i * .01;
        assert(fabs(pado_volume_at(pado_volume_position(gain)) - gain) < 1e-6);
    }
    for (unsigned b = 0; b < PADO_BANK_COUNT; b++) {
        assert(pado_note(m, b, 0, false, 1, 1, 0));
        pado_render(m, l, r, 16384);
        float reference = energy(l, 16384);
        assert(pado_note(m, b, 0, false, 1, 4, 0));
        pado_render(m, l, r, 16384);
        float boosted = energy(l, 16384);
        assert(boosted > reference * 2);
        printf("%s 100%% to 400%%: +%.1f dB\n", pado_preset(b)->name,
               10 * log10(boosted / reference));
        for (unsigned k = 54; k <= 63; k++) {
            assert(pado_note(m, b, k, false, 1, 4.4f, 1));
            assert(pado_note(m, b, k, true, 1, 4.4f, 1));
        }
        pado_render(m, l, r, 16384);
        assert(energy(l, 16384) > 0 && energy(r, 16384) > 0);
        pado_reset(m);
    }
}

// 16-bit stereo PCM at 48 kHz. All supported platforms are little-endian.
static void wav_header(FILE *out, uint32_t data_bytes) {
    const uint32_t riff_bytes = 36 + data_bytes, fmt_bytes = 16, rate = 48000, byte_rate = rate * 4;
    const uint16_t pcm = 1, channels = 2, block = 4, bits = 16;
    fwrite("RIFF", 1, 4, out);
    fwrite(&riff_bytes, 4, 1, out);
    fwrite("WAVEfmt ", 1, 8, out);
    fwrite(&fmt_bytes, 4, 1, out);
    fwrite(&pcm, 2, 1, out);
    fwrite(&channels, 2, 1, out);
    fwrite(&rate, 4, 1, out);
    fwrite(&byte_rate, 4, 1, out);
    fwrite(&block, 2, 1, out);
    fwrite(&bits, 2, 1, out);
    fwrite("data", 1, 4, out);
    fwrite(&data_bytes, 4, 1, out);
}

// Renders the comparison WAV: the demo phrase once per preset, in two-second slots.
static void demo(PadoMixer *m) {
    FILE *out = fopen(".build/Pado-demo.wav", "wb");
    assert(out);
    const uint32_t data_bytes = PADO_BANK_COUNT * 2000 * 48 * 4;
    wav_header(out, data_bytes);
    // Match the 1.5.0 comparison mix even when the app defaults change.
    PadoLevels levels = {.volume = .55, .pitch = 0, .release = .48, .width = .46};
    for (unsigned j = 0; j < PADO_BANK_COUNT; j++) {
        unsigned b = pado_display_order(j);
        unsigned ms = 0;
        for (unsigned k = 0; k < PADO_DEMO_STEPS; k++) {
            const PadoDemoStep *step = pado_demo_step(k);
            for (int up = 0; up <= 1; up++) {
                assert(pado_strike(m, b, step->key, up, levels, 0, 0));
                unsigned frames = 48 * (up ? step->gap_ms : PADO_KEY_HOLD_MS);
                ms += frames / 48;
                pado_render(m, l, r, frames);
                for (unsigned i = 0; i < frames; i++) {
                    int16_t pair[] = {(int16_t)(32767 * l[i]), (int16_t)(32767 * r[i])};
                    assert(fwrite(pair, 2, 2, out) == 2);
                }
            }
        }
        assert(ms < 2000);
        int zero = 0;
        for (unsigned i = 0; i < (2000 - ms) * 48; i++)
            fwrite(&zero, 4, 1, out);
    }
    assert(ftell(out) == (long)(44 + data_bytes));
    fclose(out);
}

static void pointerTests(PadoMixer *m) {
    pado_reset(m);
    assert(!pado_pointer(m, PADO_CLICK, PadoPress, false, 0, 0, 0, 0));
    assert(!pado_pointer(m, PADO_SOFT, PadoPress, false, NAN, 0, 0, 0));
    assert(!pado_pointer(m, PADO_WHEEL, PadoScroll, false, .5f, 0, 0, 0));
    assert(!pado_pointer(m, PADO_POP_GLIDE, PadoScroll, false, .5f, INFINITY, 0, 0));
    assert(!pado_pointer(m, PADO_CLICK, (PadoAction)99, false, .5f, 1, 0, 0));
    assert(!pado_pointer_preset(PADO_TONE_COUNT, false));
    assert(!pado_pointer(m, PADO_TONE_COUNT, PadoPress, false, 1, 0, 0, 0));
    assert(!pado_pointer(m, PADO_CLICK, PadoPress, false, 1, 0, 0, NAN));
    assert(!pado_pointer(m, PADO_CLICK, PadoPress, false, 1, 0, 0, 5));
    for (int tone = 0; tone < PADO_TONE_COUNT; tone++) {
        pado_reset(m);
        assert(pado_pointer_preset(tone, false) && pado_pointer_preset(tone, true));
        for (int right = 0; right < 2; right++) {
            float down = 0;
            for (int up = 0; up < 2; up++) {
                PadoAction a = up ? PadoRelease : PadoPress;
                assert(pado_pointer(m, tone, a, right, .5f, 0, 1, 0));
                pado_render(m, l, r, 16384);
                float half = energy(l, 16384);
                assert(half > .001f && (half < energy(r, 16384)) == right);
                if (up)
                    assert(half < down);
                else
                    down = half;
                assert(pado_pointer(m, tone, a, right, 1, 0, 1, 0));
                pado_render(m, l, r, 16384);
                assert(fabsf(energy(l, 16384) - 4 * half) < .001f);
            }
        }
        assert(pado_pointer(m, tone, PadoScroll, false, 1, 2, 10, 0));
        if (tone != PADO_POP_GLIDE)
            assert(!pado_pointer(m, PADO_WHEEL, PadoScroll, false, 1, 2, 12, 0));
        pado_render(m, l, r, 16384);
        float slow = energy(l, 16384);
        assert(slow > .01f && !memcmp(l, r, sizeof(l)));
        assert(pado_pointer(m, tone, PadoScroll, false, 1, 40, 50, 0));
        pado_render(m, l, r, 16384);
        if (tone == PADO_POP_GLIDE)
            assert(energy(l, 16384) > 3 * slow);
        else
            assert(energy(l, 16384) < .6f * slow);
        assert(energy(l + 8192, 8192) == 0);
    }
    for (int tone = 0; tone < PADO_TONE_COUNT; tone++) {
        for (int pitch = -4; pitch <= 4; pitch += 8) {
            pado_reset(m);
            assert(pado_pointer(m, tone, PadoScroll, false, .5f, 1, 100, pitch));
            pado_render(m, l, r, 8192);
            assert(energy(l, 8192) > .001f);
        }
    }
    // Dense events refresh a single texture. It should not pulse or grow louder
    // as the queue fills, and a pause should fade to silence without another event.
    pado_reset(m);
    float total = 0, peak = 0, trough = 1;
    for (int i = 0; i < 100; i++) {
        assert(pado_pointer(m, PADO_POP_GLIDE, PadoScroll, false, 1, 12, 10 * i, 0));
        pado_render(m, l, r, 480);
        float level = energy(l, 480);
        if (i > 10) {
            total += level;
            peak = fmaxf(peak, level);
            trough = fminf(trough, level);
        }
    }
    assert(total > 0 && peak < 4 * trough);
    pado_render(m, l, r, 8192);
    assert(energy(l, 480) > 5 * energy(l + 2400, 480));
    assert(energy(l + 7680, 512) == 0);
    pado_reset(m);
    assert(pado_pointer(m, PADO_POP_GLIDE, PadoScroll, false, 1, 40, 0, 0));
    assert(pado_pointer(m, PADO_WHEEL, PadoScroll, false, 1, 1, 0, 0));
    assert(pado_note(m, 0, 0, false, 1, .5f, 0));
    pado_reset(m);
    pado_render(m, l, r, 1024);
    assert(energy(l, 1024) == 0);
    puts("Pointer clicks, release gain, stereo, scroll speed, throttling and reset passed");
}

// One second per tone, in the same order as the two rows on the mouse tab.
static void pointerDemo(PadoMixer *m) {
    FILE *out = fopen(".build/Pointer-demo.wav", "wb");
    assert(out);
    wav_header(out, 8000 * 48 * 4);
    for (int ms = 0; ms < 8000; ms += 10) {
        int t = ms % 1000;
        unsigned tone = (ms / 1000) % PADO_TONE_COUNT;
        if (ms < 4000) {
            if (t == 100 || t == 520 || t == 200 || t == 650) {
                PadoAction a = (t == 100 || t == 520) ? PadoPress : PadoRelease;
                assert(pado_pointer(m, tone, a, t > 500, .8f, 0, ms, 0));
            }
        } else if (tone == PADO_POP_GLIDE && t >= 90 && t < 870) {
            float speed = 1 + 16 * sinf((t - 90) / 780.f * 3.14159265f);
            assert(pado_pointer(m, tone, PadoScroll, false, .8f, speed, ms, 0));
        } else if (tone != PADO_POP_GLIDE &&
                   (t == 80 || t == 280 || t == 420 || t == 520 || t == 600 || t == 660 ||
                    t == 710 || t == 760 || t == 820)) {
            assert(pado_pointer(m, tone, PadoScroll, false, .8f, 1, ms, 0));
        }
        pado_render(m, l, r, 480);
        for (int i = 0; i < 480; i++) {
            int16_t pair[] = {(int16_t)(32767 * l[i]), (int16_t)(32767 * r[i])};
            assert(fwrite(pair, 2, 2, out) == 2);
        }
    }
    fclose(out);
}

int main(void) {
    presets();
    PadoMixer *m = pado_create();
    assert(m && !pado_note(m, 0, 1, false, 1, 1, 1));
    for (int b = 0; b < PADO_BANK_COUNT; b++)
        load(m, b);
    pado_render(m, l, r, 16384);
    assert(energy(l, 16384) == 0 && energy(r, 16384) == 0);
    volumeTest(m);
    assert(!pado_note(m, PADO_BANK_COUNT, 0, false, 1, 1, 1));
    assert(!pado_note(m, 0, 0, false, NAN, 1, 1));
    assert(!pado_note(m, 0, 0, false, 1, 0, 1));
    assert(pado_note(m, 0, 0, false, 1, 1, 1));
    pado_render(m, l, r, 16384);
    assert(energy(l, 16384) > energy(r, 16384));
    assert(pado_note(m, 0, 36, false, 1, 1, 1));
    pado_render(m, l, r, 16384);
    assert(energy(l, 16384) < energy(r, 16384));
    float single = energy(r, 16384);
    for (int i = 0; i < 127; i++)
        assert(pado_note(m, 0, 36, false, 1, 1, 1));
    assert(!pado_note(m, 0, 36, false, 1, 1, 1));
    pado_render(m, l, r, 16384);
    assert(energy(r, 16384) > single);
    pado_render(m, l, r, 16384);
    assert(energy(r, 16384) == 0);
    assert(pado_note(m, 0, 0, false, 1, 1, 1));
    pado_render(m, l, r, 80);
    assert(pado_note(m, 2, 1, false, 1, 1, 1));
    pado_reset(m);
    pado_render(m, l, r, 16384);
    assert(energy(l, 16384) == 0 && energy(r, 16384) == 0);
    strike(m);
    pointerTests(m);
    pointerDemo(m);
    demo(m);
    pado_destroy(m);
    puts("Mixer tests passed");
}
