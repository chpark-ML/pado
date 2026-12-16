#pragma once
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

#define PADO_BANK_COUNT 12
#define PADO_MAX_VOLUME_PERCENT 400
// Keep 0–100% on the first half of the slider. Store the gain, not the position.
double pado_volume_at(double position);
double pado_volume_position(double gain);

typedef struct PadoMixer PadoMixer;
PadoMixer *pado_create(void);
bool pado_load(PadoMixer *m, unsigned bank, const uint8_t *bytes, size_t length);
// Call only after the audio engine has stopped.
void pado_reset(PadoMixer *m);
void pado_destroy(PadoMixer *m);

// One producer on the main thread. No sample data changes during playback.
bool pado_note(PadoMixer *m, unsigned bank, unsigned key, bool up, float rate, float gain,
               float width);
// Pointer gain is independent of the keyboard. Scroll distance is in points
// (or wheel steps). Use a monotonic clock in milliseconds for burst limiting.
typedef enum { PadoPress, PadoRelease, PadoScroll } PadoAction;
// Stable tone IDs shared by both platforms. The fourth option is a pop on
// click and continuous friction on scroll.
enum { PADO_CLICK, PADO_SOFT, PADO_WHEEL, PADO_POP_GLIDE, PADO_TONE_COUNT };
bool pado_pointer(PadoMixer *m, unsigned tone, PadoAction action, bool right, float volume,
                  float distance, uint64_t time_ms, float pitch);

// One consumer on the audio thread, 48 kHz non-interleaved stereo.
void pado_render(PadoMixer *m, float *left, float *right, unsigned frames);

#ifdef __cplusplus
}
#endif
