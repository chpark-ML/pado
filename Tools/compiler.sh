#!/bin/bash
# Source from the project root. Work around duplicate SwiftBridging declarations
# in some CLT installations without changing the installed toolchain.
set -eu
mkdir -p .build
target="$(uname -m)-apple-macos14.0"
swift_flags=(-target "$target" -module-cache-path "$PWD/.build/Modules" -import-objc-header Core/Presets.h)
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
