"""Build four softer keyboard voices from Pado's existing CC BY 4.0 banks."""
from pathlib import Path
import struct

import numpy as np

ROOT = Path(__file__).resolve().parents[1] / "Resources"
HEADER = struct.Struct("<BBhI")
# Two recorded layers, second layer weight, low-pass Hz, body Hz, decay ms,
# body weight and key-up gain. Playback tuning lives in Core/Presets.c.
VOICES = {
    "Marble": ("Walnut", "Pebble", .56, 3500, 760, 10, .70, .56),
    "Silk": ("Velvet", "Pebble", .45, 2150, 610, 13, .48, .40),
    "Cedar": ("Walnut", "Velvet", .36, 2800, 550, 7, .82, .48),
    "Onyx": ("Pebble", "Walnut", .36, 2400, 420, 16, .76, .44),
}


def clips(name):
    data = (ROOT / f"{name}.bank").read_bytes()
    assert data[:4] == b"PAD1"
    offset = 4
    while offset < len(data):
        key, up, pan, size = HEADER.unpack_from(data, offset)
        offset += HEADER.size
        yield (key, up, pan), np.frombuffer(data, "<i2", size, offset).astype(float)
        offset += 2 * size


def unit(x):
    return x / np.linalg.norm(x)


def render(key, up, a, b, blend, cutoff, body, decay, weight, release):
    # Keep the recorded attack of each individual key. Limit the spacebar tail.
    length = (25 if up else 36) if key == 49 else (42 if up else 76)
    t = np.arange(length * 48) / 48
    x = np.zeros_like(t)
    for layer, gain in [(a, 1), (b, blend)]:
        part = layer[:len(x)]
        x[:len(part)] += gain * unit(part)
    # Symmetric FIR to soften the sharp edge without delaying the attack.
    n = np.arange(-48, 49)
    kernel = np.sinc(2 * cutoff * n / 48000) * np.hanning(len(n))
    attack = np.convolve(x, kernel / kernel.sum(), mode="same")
    attack *= np.exp(-t / (3 * decay))
    # Short inharmonic modes give the impact weight without a sustained pitch.
    # Vary the body with the key, and damp the return sooner than the press.
    hz = body * (1 + ((key * 13) % 23 - 11) * .008) * (1.18 if up else 1)
    phase = 2 * np.pi * hz * t / 1000
    tail = np.sin(phase) + .63 * np.sin(1.69 * phase) + .32 * np.sin(2.74 * phase)
    tail *= (1 - np.exp(-t / .8)) * np.exp(-t / (decay * (.58 if up else 1)))
    y = unit(attack) + weight * unit(tail)
    y *= np.minimum(t / .45, 1) * np.minimum((length - t) / 9, 1) ** 2
    gain = 1.52 * (release if up else 1) * (.72 if key == 49 else 1)
    y *= min(gain / np.linalg.norm(y), .36 / abs(y).max())
    return np.rint(y * 32767).astype("<i2").tobytes()


def build():
    for name, (first, second, *params) in VOICES.items():
        bank = bytearray(b"PAD1")
        other = dict(clips(second))
        for (key, up, pan), a in clips(first):
            b = other.pop((key, up, pan))
            pcm = render(key, up, a, b, *params)
            bank += HEADER.pack(key, up, pan, len(pcm) // 2) + pcm
        assert not other
        (ROOT / f"{name}.bank").write_bytes(bank)
        print(name, len(bank))


if __name__ == "__main__":
    build()
