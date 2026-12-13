#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
share="${XDG_DATA_HOME:-$HOME/.local/share}"
install -d "$share/applications" "$share/icons/hicolor/256x256/apps"
install -m 0644 "$root/packaging/linux/app.libenet.nebula.desktop" "$share/applications/"
install -m 0644 "$root/packaging/linux/app.libenet.nebula.png" "$share/icons/hicolor/256x256/apps/"
printf 'Installed LibeNet Nebula desktop entry and icon in %s
' "$share"
