#!/usr/bin/env bash
# Extracts dominant #RRGGBB colors from an image file ($1), one per line.

set -u

IMG="${1:-}"
if [[ -z "$IMG" || ! -f "$IMG" ]]; then
    exit 1
fi

if command -v magick &>/dev/null; then
    magick "${IMG}[0]" -alpha off -depth 8 -resize 150x150! -colors 8 -unique-colors txt:- 2>/dev/null \
        | grep -oE '#[0-9A-Fa-f]{6}' \
        | head -n 8
elif command -v convert &>/dev/null; then
    convert "${IMG}[0]" -alpha off -depth 8 -resize 150x150! -colors 8 -unique-colors txt:- 2>/dev/null \
        | grep -oE '#[0-9A-Fa-f]{6}' \
        | head -n 8
fi
