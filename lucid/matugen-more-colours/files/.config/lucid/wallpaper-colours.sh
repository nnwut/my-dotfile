#!/usr/bin/env bash
# wallpaper-colours.sh <image> [dark|light]
#
# the colours the wallpaper offers as a starting point, most dominant first,
# and the accent (primary) each would give with the current scheme type and
# contrast, as json:
# [{"index": 0, "source": "#rrggbb", "primary": "#rrggbb", "hex": "#rrggbb"}, ...].
# Settings -> Colours shows them to pick from. the first four are matugen's
# own source colours (--source-color-index 0-3; its help says 0-4 but index 4
# is refused); past those, wallpaper-colours.py reads further well-separated
# colours from the picture, and then turns the main colour around the hue
# wheel (30 degrees apart) so even a one-hue picture offers varied palettes.
# every colour past matugen's four is built with `matugen color hex` instead.
# hex is the source colour to build from when the swatch is picked; an image
# with fewer stops early. nothing is rendered.

set -uo pipefail

IMAGE="${1:?usage: wallpaper-colours.sh <image> [dark|light]}"
MODE="${2:-$(cat "$HOME/.cache/current_mode" 2>/dev/null || echo dark)}"
[[ "$MODE" == "light" ]] || MODE=dark
[[ -f "$IMAGE" ]] || { echo "error: no image at $IMAGE" >&2; exit 1; }

# shellcheck source=matugen-options.sh
. "$HOME/.config/lucid/matugen-options.sh"

EXTRAS_CACHE="$HOME/.cache/lucid/wallpaper-colours"
EXTRAS_MAX=8
# hue wheel steps: 12 gives 11 turned colours, 30 degrees apart
MOODS_STEPS=12
PY="$HOME/.config/lucid/wallpaper-colours.py"

# extra_colours image exclude...: the further colours as a compact json array,
# cached per picture (path, size, mtime), exclusions and extractor version
extra_colours() {
    local image="$1" key file
    shift
    command -v python3 &>/dev/null && [[ -f "$PY" ]] || { printf '[]'; return 0; }
    key=$(printf '%s|%s|%s|%s|%s' "$image" "$(stat -c '%s %Y' "$image" 2>/dev/null)" "$*" "$EXTRAS_MAX" "$(stat -c '%Y %s' "$PY" 2>/dev/null)" | sha1sum | cut -c1-16)
    mkdir -p "$EXTRAS_CACHE"
    file="$EXTRAS_CACHE/$key.json"
    if [[ ! -s "$file" ]]; then
        python3 "$PY" "$image" "$@" --max="$EXTRAS_MAX" > "$file.$$" 2>/dev/null &&
            mv -f "$file.$$" "$file" || { rm -f "$file.$$"; printf '[]'; return 0; }
    fi
    find "$EXTRAS_CACHE" -maxdepth 1 -type f -name '*.json' -mtime +90 -delete 2>/dev/null || true
    cat "$file"
}

# moods_for base: hue turns of the colour, as a compact json array, cached per
# base, step count and extractor version
moods_for() {
    local base="$1" key file
    [[ -n "$base" ]] || { printf '[]'; return 0; }
    command -v python3 &>/dev/null && [[ -f "$PY" ]] || { printf '[]'; return 0; }
    key=$(printf 'moods|%s|%s|%s' "$base" "$MOODS_STEPS" "$(stat -c '%Y %s' "$PY" 2>/dev/null)" | sha1sum | cut -c1-16)
    mkdir -p "$EXTRAS_CACHE"
    file="$EXTRAS_CACHE/$key.json"
    if [[ ! -s "$file" ]]; then
        python3 "$PY" --moods="$MOODS_STEPS" --base="$base" > "$file.$$" 2>/dev/null &&
            mv -f "$file.$$" "$file" || { rm -f "$file.$$"; printf '[]'; return 0; }
    fi
    cat "$file"
}

TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT

SOURCES=()
PRIMARIES=()
for i in 0 1 2 3; do
    out=$(matugen image "$IMAGE" -m "$MODE" -t "$MATUGEN_SCHEME" --contrast "$MATUGEN_CONTRAST" \
        --source-color-index "$i" --dry-run --json hex -q 2>/dev/null) || break
    src=$(jq -r '.colors.source_color.default.color // empty' <<<"$out" 2>/dev/null)
    prim=$(jq -r '.colors.primary.default.color // empty' <<<"$out" 2>/dev/null)
    [[ "$src" =~ ^#[0-9a-fA-F]{6}$ ]] || break
    [[ "$prim" =~ ^#[0-9a-fA-F]{6}$ ]] || prim="$src"
    SOURCES+=("$src")
    PRIMARIES+=("$prim")
done

mapfile -t EXTRAS < <(extra_colours "$IMAGE" ${SOURCES[@]+"${SOURCES[@]}"} | jq -r '.[]' 2>/dev/null)

# the hue turns start from the main colour: matugen's most dominant, or the
# first colour read from the picture when matugen found none
BASE="${SOURCES[0]:-${EXTRAS[0]:-}}"
mapfile -t MOODS < <(moods_for "$BASE" | jq -r '.[]' 2>/dev/null)

# the accent each extra and turned colour gives with the style and contrast in
# use, in parallel
for i in "${!EXTRAS[@]}"; do
    (
        out=$(matugen color hex "${EXTRAS[$i]}" -m "$MODE" -t "$MATUGEN_SCHEME" --contrast "$MATUGEN_CONTRAST" \
            --dry-run --json hex -q 2>/dev/null) || exit 0
        prim=$(jq -r '.colors.primary.default.color // empty' <<<"$out" 2>/dev/null)
        [[ "$prim" =~ ^#[0-9a-fA-F]{6}$ ]] && printf '%s' "$prim" > "$TMP/p$i"
    ) &
done
for i in "${!MOODS[@]}"; do
    (
        out=$(matugen color hex "${MOODS[$i]}" -m "$MODE" -t "$MATUGEN_SCHEME" --contrast "$MATUGEN_CONTRAST" \
            --dry-run --json hex -q 2>/dev/null) || exit 0
        prim=$(jq -r '.colors.primary.default.color // empty' <<<"$out" 2>/dev/null)
        [[ "$prim" =~ ^#[0-9a-fA-F]{6}$ ]] && printf '%s' "$prim" > "$TMP/m$i"
    ) &
done
wait

{
    for i in "${!SOURCES[@]}"; do
        jq -n -c --argjson index "$i" --arg source "${SOURCES[$i]}" --arg primary "${PRIMARIES[$i]}" --arg hex "${SOURCES[$i]}" \
            '{index: $index, source: $source, primary: $primary, hex: $hex}'
    done
    for i in "${!EXTRAS[@]}"; do
        primary="${EXTRAS[$i]}"
        [[ -s "$TMP/p$i" ]] && primary=$(<"$TMP/p$i")
        jq -n -c --argjson index "$(( ${#SOURCES[@]} + i ))" --arg source "${EXTRAS[$i]}" --arg primary "$primary" --arg hex "${EXTRAS[$i]}" \
            '{index: $index, source: $source, primary: $primary, hex: $hex}'
    done
    for i in "${!MOODS[@]}"; do
        primary="${MOODS[$i]}"
        [[ -s "$TMP/m$i" ]] && primary=$(<"$TMP/m$i")
        jq -n -c --argjson index "$(( ${#SOURCES[@]} + ${#EXTRAS[@]} + i ))" \
            --argjson shift "$(( (i + 1) * 360 / MOODS_STEPS ))" \
            --arg source "${MOODS[$i]}" --arg primary "$primary" --arg hex "${MOODS[$i]}" \
            '{index: $index, source: $source, primary: $primary, hex: $hex, kind: "mood", shift: $shift}'
    done
} | jq -s -c .
