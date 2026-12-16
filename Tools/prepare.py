"""Rebuild the bundled PCM banks. Development only. Requires numpy and ffmpeg."""
import json
import struct
import subprocess
from pathlib import Path
import numpy as np
import soft_banks

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / '.build'
CACHE.mkdir(exist_ok=True)
REV = 'f36dceaf3143cbcbf26835f76aaa18e665667397'
URL = f'https://raw.githubusercontent.com/hainguyents13/mechvibes/{REV}/soundpacks/keyboard'
PACKS = {
    'Pebble': ('topre-purple-hybrid-pbt', 11000),
    'Walnut': ('cherrymx-black-pbt', 8500),
    'Linen': ('cherrymx-brown-pbt', 12800),
    'Glacier': ('cherrymx-blue-abs', 15800),
    'Velvet': ('cherrymx-red-abs', 4900),
    'Bubble': ('cherrymx-black-abs', 9600),
    'Hush': ('cherrymx-red-abs', 2100),
    'Coral': ('cherrymx-brown-abs', 14700),
}
# Rows use macOS virtual key codes, independent of the active input method.
ROWS = [
    ('Escape F1 F2 F3 F4 F5 F6 F7 F8 F9 F10 F11 F12 Delete',
     [53,122,120,99,118,96,97,98,100,101,109,103,111,117]),
    ('Backquote Digit1 Digit2 Digit3 Digit4 Digit5 Digit6 Digit7 Digit8 Digit9 Digit0 Minus Equal Backspace',
     [50,18,19,20,21,23,22,26,28,25,29,27,24,51]),
    ('Tab KeyQ KeyW KeyE KeyR KeyT KeyY KeyU KeyI KeyO KeyP BracketLeft BracketRight Backslash',
     [48,12,13,14,15,17,16,32,34,31,35,33,30,42]),
    ('CapsLock KeyA KeyS KeyD KeyF KeyG KeyH KeyJ KeyK KeyL Semicolon Quote Enter',
     [57,0,1,2,3,5,4,38,40,37,41,39,36]),
    ('ShiftLeft KeyZ KeyX KeyC KeyV KeyB KeyN KeyM Comma Period Slash ShiftRight',
     [56,6,7,8,9,11,45,46,43,47,44,60]),
    ('ControlLeft AltLeft MetaLeft Space MetaRight AltRight ControlRight',
     [59,58,55,49,54,61,62]),
    ('ArrowLeft ArrowUp ArrowDown ArrowRight Home End PageUp PageDown Insert',
     [123,126,125,124,115,119,116,121,114]),
    ('Numpad0 Numpad1 Numpad2 Numpad3 Numpad4 Numpad5 Numpad6 Numpad7 Numpad8 Numpad9 NumpadEnter NumpadAdd NumpadDecimal NumpadDivide NumpadMultiply NumpadSubtract NumLock',
     [82,83,84,85,86,87,88,89,91,92,76,69,65,75,67,78,71]),
]

def source(pack, ext, name):
    file = CACHE / f'{pack}.{ext}'
    if not file.exists():
        subprocess.run(['curl','--fail','--location','--retry','2',f'{URL}/{pack}/{name}','-o',str(file)],check=True)
    return file

def split(x, early):
    # The published halves can cut through the second impact. Pick a quiet
    # 7 ms window between the downstroke and the return instead.
    lo, hi = (.30,.43) if early else (.42,.59)
    centers = np.arange(round(len(x)*lo),round(len(x)*hi),24)
    energy = np.cumsum(np.r_[0.,x.astype(float)**2])
    gap = energy[centers+168]-energy[centers-168]
    cut = centers[gap.argmin()]
    return x[:cut],x[cut:]

def trim(x, up):
    # Detect the first prominent impact in 0.5 ms bins. Ignore quiet lead-in,
    # retaining a short pre-roll for the leading edge of the transient.
    env = np.max(np.abs(x[:len(x)//24*24].reshape(-1,24)),axis=1)
    # Faint resonances from the downstroke should not delay the return.
    peak = env.argmax()
    start = max(0,peak - (32 if up else 48))
    idx = start + np.flatnonzero(env[start:] >= .22 * env.max())[0]
    # Keep a 0.25 ms ramp, limiting the lead-in to the first clear attack.
    strong = start + np.flatnonzero(env[start:] >= .40 * env.max())[0]
    first = max(0, idx*24-12, strong*24-144)
    y = x[first:].copy()
    # Drop near-silent tails, leaving room for the switch housing resonance.
    active = np.flatnonzero(abs(y) > .018 * np.max(abs(y)))
    y = y[:active[-1]+480]
    fade = min(len(y)//4,384)
    y[:12] *= np.linspace(0,1,12)
    y[-fade:] *= np.linspace(1,0,fade)**2
    # Equalize short-term energy with a separate transient ceiling.
    power = np.cumsum(np.r_[0.,y.astype(float)**2])
    width = min(len(y),960)
    rms = np.sqrt((power[width:]-power[:-width]).max()/width)
    y *= min(.094/rms, .68/np.max(abs(y)))
    assert np.isfinite(y).all() and len(y)>100
    return np.round(y*32767).astype('<i2').tobytes()

def soft_space(pcm, up):
    # Retain a little stabilizer attack without the hollow cavity resonance.
    # A short, zero-phase low-cut leaves the key's leading edge in place.
    x = np.frombuffer(pcm, '<i2').astype(float)[:48*(25 if up else 36)]
    kernel = np.hanning(65)
    x -= .93*np.convolve(x,kernel/kernel.sum(),mode='same')
    fade = min(len(x),48*16)
    x[-fade:] *= np.cos(np.linspace(0,np.pi/2,fade))**2
    x[:12] *= np.linspace(0,1,12)
    return np.rint(x*(.50 if up else .79)).clip(-32767,32767).astype('<i2').tobytes()

def voice(pcm, title, up):
    # Keep the switch attack, with different decay and brightness for each voicing.
    x = np.frombuffer(pcm, '<i2').astype(float)
    ms = np.arange(len(x)) / 48
    if title == 'Hush':
        x *= (.21 if up else .35) * np.exp(-ms/17)
    elif title == 'Velvet':
        x *= (.72 if up else .94) * np.exp(-ms/95)
    elif title == 'Bubble':
        x *= (1 + .14*np.exp(-((ms-4)/3)**2)) * np.exp(-ms/30)
    elif title == 'Coral':
        x *= np.exp(-ms/46)
    return np.rint(x).clip(-32767,32767).astype('<i2').tobytes()

for title,(pack,cutoff) in PACKS.items():
    d = json.loads(source(pack,'json','config.json').read_text())['definitions']
    raw = subprocess.check_output(['ffmpeg','-loglevel','error','-i',str(source(pack,'ogg','sound.ogg')),
        '-af',f'highpass=f=85,lowpass=f={cutoff}','-ar','48000','-ac','1','-f','f32le','-'])
    signal = np.frombuffer(raw,'<f4')
    bank = bytearray(b'PAD1')
    for row,(names,codes) in enumerate(ROWS):
        assert len(names.split()) == len(codes)
        for i,(key,code) in enumerate(zip(names.split(),codes)):
            position = 2*i/(len(codes)-1)-1 if row < 6 else .82
            (a,_),(_,b) = d[key]['timing']
            recording = signal[round(a*48):round(b*48)]
            for up, part in enumerate(split(recording, title == 'Pebble')):
                pcm = voice(trim(part, up),title,up)
                if key == "Space":
                    pcm = soft_space(pcm,up)
                bank += struct.pack('<BBhI',code,up,round(position*100),len(pcm)//2) + pcm
    (ROOT/'Resources'/f'{title}.bank').write_bytes(bank)
    print(title, len(bank))

soft_banks.build()
