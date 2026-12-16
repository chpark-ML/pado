#include "../Core/Mixer.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static float l[16384], r[16384];
static const char *banks[] = {"Pebble", "Walnut", "Linen", "Glacier",
                              "Velvet", "Bubble", "Hush",  "Coral"};
static const float tuning[] = {.96f, .89f, 1.02f, 1, .92f, 1.05f, .92f, 1.09f};
static float energy(const float *buf, int n) {
    float s = 0;
    for (int i = 0; i < n; i++) {
        assert(isfinite(buf[i]) && fabsf(buf[i]) <= 1);
        s += buf[i] * buf[i];
    }
    return s;
}
static void load(PadoMixer *m, unsigned b) {
    char path[100];
    snprintf(path, sizeof(path), "Resources/%s.bank", banks[b]);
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
        assert(energy(l, 16384) > (b == 6 ? .0001f : .01f) && l[16383] == 0);
        off += 8 + len * 2;
        total++;
    }
    assert(total == 200);
    free(data);
    printf("%s: %u clips checked\n", banks[b], total);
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
        printf("%s 100%% to 400%%: +%.1f dB\n", banks[b], 10 * log10(boosted / reference));
        for (unsigned k = 54; k <= 63; k++) {
            assert(pado_note(m, b, k, false, 1, 4.4f, 1));
            assert(pado_note(m, b, k, true, 1, 4.4f, 1));
        }
        pado_render(m, l, r, 16384);
        assert(energy(l, 16384) > 0 && energy(r, 16384) > 0);
        pado_reset(m);
    }
}

static void demo(PadoMixer *m) {
    FILE *out = fopen(".build/demo.s16le", "wb");
    assert(out);
    const unsigned keys[] = {0, 3, 8, 40, 49, 34, 38, 37, 12, 36};
    const unsigned gaps[] = {58, 39, 74, 44, 140, 36, 55, 60, 38, 200};
    const unsigned order[] = {1, 4, 5, 6, 0, 2, 7, 3};
    for (unsigned j = 0; j < PADO_BANK_COUNT; j++) {
        unsigned b = order[j];
        unsigned ms = 0;
        for (int k = 0; k < 10; k++) {
            for (int up = 0; up <= 1; up++) {
                assert(pado_note(m, b, keys[k], up, tuning[b], up ? .264f : .55f, .46f));
                unsigned frames = 48 * (up ? gaps[k] : 66);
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
    fclose(out);
}

int main(void) {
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
    demo(m);
    pado_destroy(m);
    puts("Mixer tests passed");
}
