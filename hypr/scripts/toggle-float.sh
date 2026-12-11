#!/usr/bin/env bash
# Toggle floating and apply per-app pixel dimensions when switching to float mode.

set -euo pipefail

win_json="$(hyprctl activewindow -j 2>/dev/null || true)"
[[ -z "$win_json" || "$win_json" == "null" ]] && exit 0

is_floating="$(printf '%s' "$win_json" | jq -r '.floating // false')"
win_class="$(printf '%s' "$win_json" | jq -r '.class // ""')"

# Zaten float ise doğrudan tile moda döndür
if [[ "$is_floating" == "true" ]]; then
    hyprctl dispatch togglefloating >/dev/null
    exit 0
fi

# Uygulamaya göre hedef piksel boyutları (Genişlik Yükseklik)
case "$win_class" in
    foot|kitty|Alacritty|wezterm|org.wezfurlong.wezterm|ghostty|com.mitchellh.ghostty)
        target_w=860
        target_h=540
        ;;
    thunar|Thunar|nemo|dolphin|org.gnome.Nautilus)
        target_w=1000
        target_h=640
        ;;
    pavucontrol|org.pulseaudio.pavucontrol|blueman-manager|nm-connection-editor)
        target_w=780
        target_h=520
        ;;
    *)
        target_w=960
        target_h=600
        ;;
esac

# Aktif monitör çözünürlüğünü aşmayı engelle (güvenlik sınırı: %90)
mon_dims="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | "\((.width / .scale) | floor) \((.height / .scale) | floor)"' | head -n1 || true)"
if [[ -n "$mon_dims" ]]; then
    read -r mon_w mon_h <<< "$mon_dims"
    max_w=$(( mon_w * 90 / 100 ))
    max_h=$(( mon_h * 88 / 100 ))
    (( target_w > max_w )) && target_w=$max_w
    (( target_h > max_h )) && target_h=$max_h
fi

hyprctl --batch "dispatch togglefloating ; dispatch resizeactive exact ${target_w} ${target_h} ; dispatch centerwindow" >/dev/null
