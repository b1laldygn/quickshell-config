#!/usr/bin/env bash
# Helper script for hyprlock widgets — reads Quickshell settings.json for language & 24h sync.

set -u

SETTINGS_FILE="$HOME/.config/quickshell/myconfig/settings.json"
LANG_CODE="en"
USE_24H="true"

if [[ -f "$SETTINGS_FILE" ]] && command -v jq &>/dev/null; then
    LANG_CODE="$(jq -r '.language // "en"' "$SETTINGS_FILE" 2>/dev/null || echo "en")"
    USE_24H="$(jq -r 'if .use24h == false then "false" else "true" end' "$SETTINGS_FILE" 2>/dev/null || echo "true")"
fi

case "${1:-}" in
    --time)
        if [[ "$USE_24H" == "true" ]]; then
            date +"%H:%M"
        else
            date +"%I:%M %p"
        fi
        ;;

    --date)
        if [[ "$LANG_CODE" == "tr" ]]; then
            read -r dow dom mon yr <<< "$(date +"%u %e %m %Y")"
            days=("" "Pazartesi" "Salı" "Çarşamba" "Perşembe" "Cuma" "Cumartesi" "Pazar")
            months=("" "Ocak" "Şubat" "Mart" "Nisan" "Mayıs" "Haziran" "Temmuz" "Ağustos" "Eylül" "Ekim" "Kasım" "Aralık")
            printf "%d %s %s, %s\n" "${dom// /}" "${months[$((10#$mon))]}" "${days[$dow]}" "$yr"
        else
            date +"%A, %B %-d, %Y"
        fi
        ;;

    --greeting)
        hr=$((10#$(date +%H)))
        if [[ "$LANG_CODE" == "tr" ]]; then
            if (( hr >= 5 && hr < 12 )); then msg="Günaydın"
            elif (( hr >= 12 && hr < 18 )); then msg="İyi günler"
            elif (( hr >= 18 && hr < 23 )); then msg="İyi akşamlar"
            else msg="İyi geceler"
            fi
        else
            if (( hr >= 5 && hr < 12 )); then msg="Good morning"
            elif (( hr >= 12 && hr < 18 )); then msg="Good afternoon"
            elif (( hr >= 18 && hr < 23 )); then msg="Good evening"
            else msg="Good night"
            fi
        fi
        printf "󰌾  %s, %s\n" "$msg" "$USER"
        ;;

    --placeholder)
        if [[ "$LANG_CODE" == "tr" ]]; then
            echo "󰢏  Parola girin..."
        else
            echo "󰢏  Enter password..."
        fi
        ;;

    --media)
        if command -v playerctl &>/dev/null; then
            status="$(playerctl status 2>/dev/null || true)"
            if [[ "$status" == "Playing" || "$status" == "Paused" ]]; then
                icon="󰎈"
                [[ "$status" == "Paused" ]] && icon="󰏤"
                meta="$(playerctl metadata --format '{{artist}} — {{title}}' 2>/dev/null || true)"
                meta="${meta# — }"
                if [[ -n "$meta" ]]; then
                    if (( ${#meta} > 46 )); then
                        meta="${meta:0:43}..."
                    fi
                    printf "%s  %s\n" "$icon" "$meta"
                fi
            fi
        fi
        ;;

    --status)
        parts=()

        # Ağ durumu (nmcli)
        if command -v nmcli &>/dev/null; then
            nm_out="$(nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null || true)"
            if [[ -n "$nm_out" ]]; then
                wifi="$(printf '%s\n' "$nm_out" | awk -F: '$1=="wifi" && $2=="connected" {print $3; exit}')"
                eth="$(printf '%s\n' "$nm_out" | awk -F: '$1=="ethernet" && $2=="connected" {print "OK"; exit}')"
                if [[ -n "$wifi" ]]; then
                    parts+=("󰤨  $wifi")
                elif [[ -n "$eth" ]]; then
                    parts+=("󰈀  Ethernet")
                else
                    parts+=("󰤭  Offline")
                fi
            fi
        fi

        # Batarya durumu (/sys/class/power_supply)
        bat_dir=""
        for d in /sys/class/power_supply/BAT*; do
            [[ -d "$d" ]] && { bat_dir="$d"; break; }
        done
        if [[ -n "$bat_dir" && -f "$bat_dir/capacity" ]]; then
            cap="$(cat "$bat_dir/capacity" 2>/dev/null || true)"
            st="$(cat "$bat_dir/status" 2>/dev/null || true)"
            if [[ -n "$cap" ]]; then
                if [[ "$st" == "Charging" || "$st" == "Full" ]]; then
                    bicon="󰂄"
                elif (( cap >= 80 )); then bicon="󰁹"
                elif (( cap >= 60 )); then bicon="󰂀"
                elif (( cap >= 40 )); then bicon="󰁾"
                elif (( cap >= 20 )); then bicon="󰁼"
                else bicon="󰁺"
                fi
                parts+=("$bicon ${cap}%")
            fi
        fi

        if (( ${#parts[@]} > 0 )); then
            local_out=""
            for i in "${!parts[@]}"; do
                (( i > 0 )) && local_out+="   •   "
                local_out+="${parts[$i]}"
            done
            printf "%s\n" "$local_out"
        fi
        ;;
esac
