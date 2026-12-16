#!/bin/bash
# Source from the project root. Defines the macOS compiler flags and the build steps
# that build.sh and Tools/release-mac.sh share.
set -eu
mkdir -p .build
native_target="$(uname -m)-apple-macos14.0"
swift_flags=(-module-name Pado -module-cache-path "$PWD/.build/Modules" -import-objc-header Core/Presets.h)
# Work around duplicate SwiftBridging declarations in some CLT installations
# without changing the installed toolchain.
headers="$(dirname "$(xcrun --find swiftc)")/../include/swift"
if [[ -f "$headers/module.modulemap" && -f "$headers/bridging.modulemap" ]] &&
   grep -q 'module SwiftBridging' "$headers/module.modulemap" &&
   grep -q 'module SwiftBridging' "$headers/bridging.modulemap"; then
    printf '\n' > .build/empty.modulemap
    cat > .build/overlay.yaml <<YAML
{ 'version': 0, 'roots': [
  { 'type': 'file', 'name': '$(cd "$headers" && pwd -P)/module.modulemap', 'external-contents': '$PWD/.build/empty.modulemap' }
] }
YAML
    swift_flags+=(-vfsoverlay "$PWD/.build/overlay.yaml")
fi

# compile_pado TARGET OUTPUT [SWIFTC FLAGS...]: links Core/*.c and App/*.swift into OUTPUT.
compile_pado() {
    local target=$1 output=$2 objects=() source object
    shift 2
    for source in Core/*.c; do
        object="$output-$(basename "$source" .c).o"
        clang -target "$target" -std=c11 -Wall -Wextra -Werror -O3 -c "$source" -o "$object"
        objects+=("$object")
    done
    swiftc -target "$target" "${swift_flags[@]}" "$@" App/*.swift "${objects[@]}" -o "$output"
}

# assemble_bundle BUNDLE EXECUTABLE: lays out the app bundle around EXECUTABLE.
assemble_bundle() {
    mkdir -p "$1/Contents/MacOS" "$1/Contents/Resources"
    cp Info.plist "$1/Contents/"
    # A reused development or release bundle may still contain retired presets.
    find "$1/Contents/Resources" -type f -name '*.bank' -delete
    cp Resources/* "$1/Contents/Resources/"
    cp "$2" "$1/Contents/MacOS/Pado"
}
