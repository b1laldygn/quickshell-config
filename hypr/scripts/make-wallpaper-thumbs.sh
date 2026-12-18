#!/usr/bin/env bash
# Generates JPEG thumbnails in $2 for image files in $1.
# Prints image count to stdout, or -1 if source directory does not exist.

set -u

SOURCE_DIR="${1:-}"
THUMB_DIR="${2:-}"

if [[ -z "$SOURCE_DIR" || ! -d "$SOURCE_DIR" ]]; then
    echo "-1"
    exit 0
fi

if [[ -z "$THUMB_DIR" ]]; then
    echo "0"
    exit 0
fi

mkdir -p "$THUMB_DIR"

declare -A valid_thumbs=()
count=0

while IFS= read -r -d '' img; do
    base="$(basename "$img")"
    thumb="$THUMB_DIR/${base}.jpg"
    valid_thumbs["${base}.jpg"]=1
    ((count++))

    if [[ ! -f "$thumb" || "$img" -nt "$thumb" ]]; then
        if command -v magick &>/dev/null; then
            magick "${img}[0]" -auto-orient -thumbnail "480x320>" -quality 85 "$thumb" 2>/dev/null || true
        elif command -v convert &>/dev/null; then
            convert "${img}[0]" -auto-orient -thumbnail "480x320>" -quality 85 "$thumb" 2>/dev/null || true
        elif command -v vipsthumbnail &>/dev/null; then
            vipsthumbnail "$img" -s 480x320 -o "$thumb" 2>/dev/null || true
        elif command -v ffmpeg &>/dev/null; then
            ffmpeg -y -v error -i "$img" -vframes 1 -vf "scale='min(480,iw)':-1" "$thumb" 2>/dev/null || true
        fi
    fi
done < <(find "$SOURCE_DIR" -maxdepth 1 \( -type f -o -type l \) \( \
    -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \
    -o -iname "*.webp" -o -iname "*.bmp" -o -iname "*.gif" \
\) -print0 2>/dev/null)

# Remove stale thumbnails from previous folders or deleted images
while IFS= read -r -d '' existing; do
    tbase="$(basename "$existing")"
    if [[ -z "${valid_thumbs[$tbase]+_}" ]]; then
        rm -f "$existing"
    fi
done < <(find "$THUMB_DIR" -maxdepth 1 -type f -name "*.jpg" -print0 2>/dev/null)

echo "$count"
