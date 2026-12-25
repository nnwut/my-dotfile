#!/usr/bin/env bash
# install.sh — pasang mod "Lucid x Matugen: lebih banyak pilihan warna wallpaper"
# ke ~/.config. file yang akan ditimpa dicadangkan dulu.

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
TARGET="${HOME:?HOME is not set}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$HOME/.cache/lucid-matugen-more-colours-backup-$STAMP"

# path relative to $HOME, then the mode to install it with
FILES=(
    ".config/lucid/wallpaper-colours.py:755"
    ".config/lucid/wallpaper-colours.sh:755"
    ".config/lucid/matugen-options.sh:644"
    ".config/hypr/scripts/wallpaper/set-wallpaper.sh:755"
    ".config/quickshell/Prefs.qml:644"
    ".config/quickshell/lucidprefs/WallpaperColours.qml:644"
    ".config/quickshell/lucidprefs/ColoursPage.qml:644"
)

for entry in "${FILES[@]}"; do
    rel="${entry%:*}"
    mode="${entry##*:}"
    src="$HERE/files/$rel"
    dest="$TARGET/$rel"
    if [[ ! -f "$src" ]]; then
        echo "error: missing $src" >&2
        exit 1
    fi
    if [[ -e "$dest" ]]; then
        mkdir -p "$BACKUP/$(dirname "$rel")"
        cp -a "$dest" "$BACKUP/$rel"
    fi
    mkdir -p "$(dirname "$dest")"
    install -m "$mode" "$src" "$dest"
    echo "installed $rel"
done

# drop stale bytecode if any (wallpaper-colours.py isn't imported, just in case)
rm -rf "$TARGET/.config/lucid/__pycache__/wallpaper-colours."* 2>/dev/null || true

echo
echo "done. backup of replaced files: $BACKUP"
echo "Quickshell reloads QML on its own; if not, restart your Quickshell session."
echo "open Settings -> Colours to see the extra wallpaper swatches and the Smart style."
