#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./build.sh --dev
.build/PadoDev.app/Contents/MacOS/Pado --art
mkdir -p .build/Pado.iconset
for s in 16 32 128 256 512; do
    sips -z "$s" "$s" .build/Icon.png --out ".build/Pado.iconset/icon_${s}x${s}.png" >/dev/null
    sips -z "$((2*s))" "$((2*s))" .build/Icon.png --out ".build/Pado.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns .build/Pado.iconset -o Resources/Pado.icns
