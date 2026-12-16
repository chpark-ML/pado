#include "Presets.h"
#include <math.h>

const PadoPointerPreset *pado_pointer_preset(unsigned tone, bool scroll) {
    static const PadoPointerPreset tones[PADO_TONE_COUNT] = {
        [PADO_CLICK] = {"Click", "선명한", 0xafbcff},
        [PADO_SOFT] = {"Soft", "부드러운", 0xffacbf},
        [PADO_WHEEL] = {"Wheel", "가벼운", 0x8fe4d1},
        [PADO_POP_GLIDE] = {"Pop", "통통 튀는", 0xffb77e},
    };
    static const PadoPointerPreset glide = {"Glide", "스치는", 0xb9df79};
    if (tone >= PADO_TONE_COUNT) return NULL;
    return scroll && tone == PADO_POP_GLIDE ? &glide : &tones[tone];
}

static const PadoPreset presets[PADO_BANK_COUNT] = {
    {"Pebble", "무접점", "Thocky", "Topre Hybrid", .96f, 0x8fe4d1, 0x21695f, 0xd0fff0},
    {"Walnut", "리니어", "Thocky", "MX Black PBT", .89f, 0xffb77e, 0x954425, 0xffe3bd},
    {"Linen", "택타일", "Poppy", "MX Brown PBT", 1.02f, 0xf0daab, 0x876740, 0xfff6e1},
    {"Glacier", "클릭키", "Clicky", "MX Blue ABS", 1.f, 0xafbcff, 0x404698, 0xe2e7ff},
    {"Velvet", "리니어", "Creamy", "MX Red ABS", .92f, 0xffacbf, 0x983d65, 0xffe1ee},
    {"Bubble", "리니어", "Poppy", "MX Black ABS", 1.05f, 0xb9df79, 0x4e742d, 0xf0ffc4},
    {"Hush", "리니어", "Silent", "MX Red 필터", .92f, 0xb1c9d4, 0x435b6c, 0xe6f3f5},
    {"Coral", "택타일", "Clacky", "MX Brown ABS", 1.09f, 0xff937b, 0x9c342c, 0xffdfc9},
};

// Linear presets first, then Topre, tactile and clicky.
static const unsigned display_order[PADO_BANK_COUNT] = {1, 4, 5, 6, 0, 2, 7, 3};

// A short, repeatable phrase that makes side-by-side comparisons easy.
static const PadoDemoStep demo[PADO_DEMO_STEPS] = {
    {0, 58},  {3, 39},  {8, 74},  {40, 44}, {49, 140},
    {34, 36}, {38, 55}, {37, 60}, {12, 38}, {36, 200},
};

const PadoPreset *pado_preset(unsigned index) {
    return index < PADO_BANK_COUNT ? &presets[index] : NULL;
}

unsigned pado_display_order(unsigned slot) {
    return slot < PADO_BANK_COUNT ? display_order[slot] : PADO_DEFAULT_PRESET;
}

PadoLevels pado_default_levels(void) {
    return (PadoLevels){.volume = .40, .pitch = 0, .release = .48, .width = .46};
}

const PadoDemoStep *pado_demo_step(unsigned index) {
    return index < PADO_DEMO_STEPS ? &demo[index] : NULL;
}

bool pado_strike(PadoMixer *m, unsigned preset, unsigned key, bool up, PadoLevels levels,
                 float pitch_jitter, float gain_jitter) {
    const PadoPreset *p = pado_preset(preset);
    if (!p) return false;
    float rate = p->tuning * exp2f((float)levels.pitch / 12) * (1 + .019f * pitch_jitter);
    float gain = (float)(levels.volume * (up ? levels.release : 1)) * (1 - .10f * gain_jitter);
    return pado_note(m, preset, key, up, rate, gain, (float)levels.width);
}
