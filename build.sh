#!/bin/bash
# Build dist/Pado.app for this Mac, or .build/PadoDev.app with --dev.
set -euo pipefail
cd "$(dirname "$0")"
source Tools/compiler.sh
if [[ "${1:-}" == "--dev" ]]; then
    bundle=.build/PadoDev.app
    compile_pado "$native_target" .build/PadoDev -D DEVELOPMENT -Onone \
        Tools/Art.swift Tools/Smoke.swift Tests/OutputTests.swift Tests/InputAccessTests.swift Tests/PointerTests.swift
    assemble_bundle "$bundle" .build/PadoDev
    plutil -replace CFBundleIdentifier -string local.pado.keys.dev "$bundle/Contents/Info.plist"
    plutil -replace CFBundleName -string PadoDev "$bundle/Contents/Info.plist"
else
    bundle=dist/Pado.app
    compile_pado "$native_target" .build/Pado -D SOURCE_BUILD -O -whole-module-optimization
    assemble_bundle "$bundle" .build/Pado
    plutil -replace CFBundleIdentifier -string local.pado.keys.source "$bundle/Contents/Info.plist"
    plutil -replace CFBundleName -string "Pado Source" "$bundle/Contents/Info.plist"
    plutil -replace CFBundleDisplayName -string "Pado Source" "$bundle/Contents/Info.plist"
fi
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
echo "$bundle"
