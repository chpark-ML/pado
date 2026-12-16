#!/bin/bash
# Run every macOS check. After an intended change to the sound, run with --update-demo
# to rewrite Pado-demo.wav; otherwise a stale demo fails the run.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
clang++ -std=c++17 -Wall -Wextra -Werror Tests/WindowsTests.cpp -o .build/WindowsTests
.build/WindowsTests
# No fused multiply-add, so the demo renders the same bytes on Apple silicon and Intel.
clang -std=c11 -O2 -ffp-contract=off -Wall -Wextra -Werror -fsanitize=address,undefined \
    Core/Mixer.c Core/Presets.c Tests/MixerTests.c -o .build/MixerTests
.build/MixerTests
if [[ "${1:-}" == "--update-demo" ]]; then
    cp .build/Pado-demo.wav Pado-demo.wav
elif ! cmp -s .build/Pado-demo.wav Pado-demo.wav; then
    echo "Pado-demo.wav no longer matches the mixer. If the change is intended, run ./test.sh --update-demo." >&2
    exit 1
fi
./build.sh --dev
.build/PadoDev.app/Contents/MacOS/Pado --smoke
