#pragma once
#include "Mixer.h"

#ifdef __cplusplus
extern "C" {
#endif

// Everything both apps, the tests and the demo agree on about how Pado sounds.
// Adding a preset: append a row to the table in Presets.c, place its index in
// display_order there, add Resources/<name>.bank and raise PADO_BANK_COUNT. Bank
// indices are saved in user settings, so never reorder or remove rows.

typedef struct {
    const char *name;                   // display name and bank file name, Resources/<name>.bank
    const char *kind;                   // switch family shown in the UI
    const char *character;              // how the preset sounds
    const char *source;                 // the recording the bank was cut from
    float tuning;                       // playback-rate multiplier
    uint32_t accent, shadow, highlight; // 0xRRGGBB
} PadoPreset;

typedef struct {
    double volume;  // 0...4
    double pitch;   // semitones, -PADO_PITCH_RANGE...+PADO_PITCH_RANGE
    double release; // key-up gain relative to key-down, 0...1
    double width;   // stereo spread, 0...1
} PadoLevels;

typedef struct {
    unsigned key;    // position code
    unsigned gap_ms; // silence after the key-up
} PadoDemoStep;

#define PADO_PITCH_RANGE 4.0

enum {
    PADO_DEFAULT_PRESET = 6, // Hush
    PADO_PREVIEW_KEY = 38,   // position played when a preset or level changes
    PADO_KEY_HOLD_MS = 66,   // key-down to key-up in previews and the demo
    PADO_DEMO_STEPS = 10,
    PADO_DEFAULT_POINTER_TONE = PADO_SOFT,
    PADO_DEFAULT_POINTER_PERCENT = 50,
};

typedef struct {
    const char *name;
    const char *character;
    uint32_t accent;
} PadoPointerPreset;
const PadoPointerPreset *pado_pointer_preset(unsigned tone, bool scroll);

// NULL when index >= PADO_BANK_COUNT.
const PadoPreset *pado_preset(unsigned index);
// The preset shown in grid slot `slot` (0...PADO_BANK_COUNT-1), in UI order.
unsigned pado_display_order(unsigned slot);
PadoLevels pado_default_levels(void);
// NULL when index >= PADO_DEMO_STEPS.
const PadoDemoStep *pado_demo_step(unsigned index);

// Click cards play three clicks. Keyboard and scroll cards play about three seconds.
// Slider feedback uses a single gesture.
// Schedule the next step after delay_ms, or stop after playing a zero-delay step.
typedef struct {
    PadoAction action;
    unsigned key;
    float distance;
    unsigned delay_ms;
} PadoPreviewStep;
PadoPreviewStep pado_key_preview(unsigned step, bool brief);
PadoPreviewStep pado_pointer_preview(unsigned step, bool scroll, unsigned tone, bool brief);

// Queues one key sound using the preset's tuning and the user's levels.
// pitch_jitter in [-1, 1] and gain_jitter in [0, 1] add the slight variation that keeps
// repeated keys from sounding identical. Pass 0 for both to get the exact sound.
bool pado_strike(PadoMixer *m, unsigned preset, unsigned key, bool up, PadoLevels levels,
                 float pitch_jitter, float gain_jitter);

#ifdef __cplusplus
}
#endif
