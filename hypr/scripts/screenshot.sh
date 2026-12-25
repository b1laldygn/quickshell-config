#!/usr/bin/env bash
# Ekran görüntüsü alma scripti (Hyprland + grim + slurp + wl-copy)
# Kullanım: screenshot.sh [full|region|window]

set -euo pipefail

MODE="${1:-full}"
PIC_DIR="${XDG_PICTURES_DIR:-$HOME/Pictures}"
OUT_DIR="$PIC_DIR/Screenshots"
mkdir -p "$OUT_DIR"

FILE="$OUT_DIR/screenshot_$(date +%Y-%m-%d_%H-%M-%S).png"

case "$MODE" in
    full)
        grim "$FILE"
        ;;
    region)
        GEOM="$(slurp 2>/dev/null || true)"
        [[ -z "$GEOM" ]] && exit 0
        grim -g "$GEOM" "$FILE"
        ;;
    window)
        WIN_JSON="$(hyprctl activewindow -j 2>/dev/null || true)"
        GEOM="$(printf '%s' "$WIN_JSON" | jq -r 'select(.at != null and .size != null) | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"' 2>/dev/null || true)"
        if [[ -z "$GEOM" || "$GEOM" == "null" ]]; then
            notify-send -u low "Ekran Görüntüsü" "Aktif pencere bulunamadı."
            exit 1
        fi
        grim -g "$GEOM" "$FILE"
        ;;
    *)
        echo "Kullanım: $0 [full|region|window]" >&2
        exit 1
        ;;
esac

if [[ -f "$FILE" ]]; then
    wl-copy < "$FILE"
    notify-send -i "$FILE" "Ekran Görüntüsü Alındı" "Panoya kopyalandı ve kaydedildi:\n$FILE"
fi
