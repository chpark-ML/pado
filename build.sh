#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source Tools/compiler.sh
bundle=dist/Pado.app
flags=(-O -whole-module-optimization)
if [[ "${1:-}" == "--dev" ]]; then
    bundle=.build/PadoDev.app
    flags=(-D DEVELOPMENT -Onone Tools/Art.swift Tools/Smoke.swift Tests/OutputTests.swift)
fi
mkdir -p "$bundle/Contents/"{MacOS,Resources}
cp Info.plist "$bundle/Contents/"
if [[ "${1:-}" == "--dev" ]]; then
    plutil -replace CFBundleIdentifier -string local.pado.keys.dev "$bundle/Contents/Info.plist"
    plutil -replace CFBundleName -string PadoDev "$bundle/Contents/Info.plist"
fi
cp Resources/* "$bundle/Contents/Resources/"
for source in Core/*.c; do
    clang -target "$target" -std=c11 -Wall -Wextra -Werror -O3 -c "$source" -o ".build/$(basename "$source" .c).o"
done
swiftc "${swift_flags[@]}" "${flags[@]}" App/*.swift .build/Mixer.o .build/Presets.o -o .build/Pado
cp .build/Pado "$bundle/Contents/MacOS/Pado"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
echo "$bundle"
