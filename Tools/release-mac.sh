#!/bin/bash
# Build a universal local signature without replacing a running development app.
set -euo pipefail
cd "$(dirname "$0")/.."
source Tools/compiler.sh
stage="$PWD/.build/universal"
bundle="$stage/Pado.app"
mkdir -p dist "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp Info.plist "$bundle/Contents/"
cp Resources/* "$bundle/Contents/Resources/"
for arch in arm64 x86_64; do
    target="$arch-apple-macos14.0"
    swift_flags[1]="$target"
    clang -target "$target" -std=c11 -O3 -c Core/Mixer.c -o "$stage/Mixer-$arch.o"
    clang -target "$target" -std=c11 -O3 -c Core/Presets.c -o "$stage/Presets-$arch.o"
    swiftc "${swift_flags[@]}" -module-name Pado -O -whole-module-optimization \
        -file-prefix-map "$PWD"=. App/*.swift "$stage/Mixer-$arch.o" "$stage/Presets-$arch.o" -o "$stage/Pado-$arch"
done
lipo -create "$stage/Pado-arm64" "$stage/Pado-x86_64" -output "$bundle/Contents/MacOS/Pado"
codesign --force -s - "$bundle"
codesign --verify --all-architectures --strict "$bundle"
lipo -archs "$bundle/Contents/MacOS/Pado"
ditto -c -k --norsrc --keepParent "$bundle" dist/Pado-macOS.zip
