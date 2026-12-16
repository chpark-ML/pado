#!/bin/bash
# Build a universal, locally signed dist/Pado-macOS.zip without replacing a running
# development app.
set -euo pipefail
cd "$(dirname "$0")/.."
source Tools/compiler.sh
stage="$PWD/.build/universal"
mkdir -p dist "$stage"
for arch in arm64 x86_64; do
    compile_pado "$arch-apple-macos14.0" "$stage/Pado-$arch" -O -whole-module-optimization \
        -file-prefix-map "$PWD"=.
done
lipo -create "$stage/Pado-arm64" "$stage/Pado-x86_64" -output "$stage/Pado"
assemble_bundle "$stage/Pado.app" "$stage/Pado"
codesign --force -s - "$stage/Pado.app"
codesign --verify --all-architectures --strict "$stage/Pado.app"
lipo -archs "$stage/Pado.app/Contents/MacOS/Pado"
ditto -c -k --norsrc --keepParent "$stage/Pado.app" dist/Pado-macOS.zip
