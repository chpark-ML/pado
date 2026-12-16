#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
clang++ -std=c++17 -Wall -Wextra -Werror Tests/WindowsTests.cpp -o .build/WindowsTests
.build/WindowsTests
clang -std=c11 -O2 -Wall -Wextra -Werror -fsanitize=address,undefined \
    Core/Mixer.c Core/Presets.c Tests/MixerTests.c -o .build/MixerTests
.build/MixerTests
python3 - <<'PY'
import wave
from pathlib import Path
with wave.open('Pado-demo.wav', 'wb') as wav:
    wav.setparams((2,2,48000,0,'NONE','NONE'))
    wav.writeframes(Path('.build/demo.s16le').read_bytes())
PY
./build.sh --dev
.build/PadoDev.app/Contents/MacOS/Pado --smoke
