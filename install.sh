#!/bin/bash
# Pado for macOS. Installs for this user only.
set -euo pipefail

install_pado() {
    local base='https://github.com/chpark-ML/pado/releases/download/v1.5.0'
    local expected='96c5eb22e52d2ff87dcda7f3f51e6f89837b73f82224f2b37a07631a84356f43'
    local root="${PADO_INSTALL_DIR:-$HOME/Applications}"
    local app="$root/Pado.app"
    if [[ $(uname -s) != Darwin || $(sw_vers -productVersion | cut -d. -f1) -lt 14 ]]; then
        echo 'Pado requires macOS 14 or newer.' >&2
        return 1
    fi
    mkdir -p "$root"
    if [[ -L "$app" ]] || { [[ -e "$app" ]] && [[ $(/usr/bin/plutil -extract CFBundleIdentifier raw -o - "$app/Contents/Info.plist" 2>/dev/null) != local.pado.keys ]]; }; then
        echo "Not replacing an unrelated file at $app" >&2
        return 1
    fi
    if [[ -e "$app" ]] && /bin/ps -axo comm= | /usr/bin/grep -Fx "$app/Contents/MacOS/Pado" >/dev/null; then
        echo 'Quit Pado from its menu before updating.' >&2
        return 1
    fi
    work=$(mktemp -d "$root/.pado-install.XXXXXXXX")
    trap 'rm -rf -- "$work"' EXIT
    curl -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 12 --max-time 90 --retry 2 "$base/Pado-macOS.zip" -o "$work/Pado.zip"
    if [[ $(/usr/bin/shasum -a 256 "$work/Pado.zip" | cut -d' ' -f1) != "$expected" ]]; then
        echo 'Pado checksum mismatch.' >&2
        return 1
    fi
    /usr/bin/ditto -x -k "$work/Pado.zip" "$work"
    /usr/bin/codesign --verify --strict --all-architectures "$work/Pado.app"
    if [[ -e "$app" ]]; then mv "$app" "$work/old.app"; fi
    if ! mv "$work/Pado.app" "$app"; then
        if [[ -d "$work/old.app" ]]; then
            trap - EXIT
            mv "$work/old.app" "$app"
        fi
        return 1
    fi
    echo "Installed Pado 1.5.0 at $app"
    if [[ ${PADO_NO_LAUNCH:-0} != 1 ]]; then /usr/bin/open "$app" --args --show; fi
}

install_pado
