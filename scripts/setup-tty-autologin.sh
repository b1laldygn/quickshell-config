#!/usr/bin/env bash
# SDDM'i devre dışı bırakıp tty1 autologin + Hyprland (Quickshell kilit ekranlı) açılışı ayarlar.
# Geri almak için: ./setup-tty-autologin.sh --revert

set -euo pipefail

USER_NAME="${SUDO_USER:-$USER}"
TARGET_HOME="$(getent passwd "$USER_NAME" | cut -d: -f6)"
TARGET_HOME="${TARGET_HOME:-$HOME}"
HYPR_CONF="$TARGET_HOME/.config/hypr/hyprland-quickshell.conf"
DROPIN_DIR="/etc/systemd/system/getty@tty1.service.d"
DROPIN_FILE="$DROPIN_DIR/autologin.conf"
BASH_PROFILE="$TARGET_HOME/.bash_profile"

if [[ "${1:-}" == "--revert" ]]; then
    echo "==> SDDM geri yükleniyor..."
    sudo rm -f "$DROPIN_FILE"
    sudo rmdir "$DROPIN_DIR" 2>/dev/null || true
    sudo systemctl enable sddm
    sudo systemctl daemon-reload
    echo "[TAMAM] SDDM tekrar etkinleştirildi. (~/.bash_profile içindeki tty1 bloğunu istersen silebilirsin.)"
    exit 0
fi

echo "==> 1/3: SDDM devre dışı bırakılıyor..."
if systemctl is-enabled sddm &>/dev/null; then
    sudo systemctl disable sddm
    echo "[TAMAM] sddm devre dışı bırakıldı."
else
    echo "[BİLGİ] sddm zaten devre dışı."
fi

echo "==> 2/3: tty1 otomatik giriş (getty@tty1) ayarlanıyor ($USER_NAME)..."
sudo mkdir -p "$DROPIN_DIR"
sudo tee "$DROPIN_FILE" > /dev/null <<EOF
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin $USER_NAME --noclear %I \$TERM
EOF
sudo systemctl daemon-reload
echo "[TAMAM] $DROPIN_FILE oluşturuldu."

echo "==> 3/3: ~/.bash_profile içine tty1 Hyprland başlatıcısı ekleniyor..."
MARKER="# >>> hyprland-quickshell-autostart >>>"
if [[ -f "$BASH_PROFILE" ]] && grep -qF "$MARKER" "$BASH_PROFILE"; then
    echo "[BİLGİ] ~/.bash_profile zaten güncel."
else
    if [[ -f "$BASH_PROFILE" ]]; then
        cp "$BASH_PROFILE" "${BASH_PROFILE}.bak.$(date +%Y%m%d%H%M%S)"
    fi
    cat >> "$BASH_PROFILE" <<EOF

$MARKER
if [ -f "\$HOME/.bashrc" ]; then
    . "\$HOME/.bashrc"
fi
if [ -z "\${DISPLAY:-}" ] && [ -z "\${WAYLAND_DISPLAY:-}" ] && [ "\$(tty)" = "/dev/tty1" ]; then
    exec Hyprland -c "$HYPR_CONF"
fi
# <<< hyprland-quickshell-autostart <<<
EOF
    chown "$USER_NAME:$USER_NAME" "$BASH_PROFILE" 2>/dev/null || true
    echo "[TAMAM] $BASH_PROFILE güncellendi."
fi

echo ""
echo "Hazır! Yeniden başlattığında:"
echo "  1. Sistem tty1'den otomatik oturum açacak"
echo "  2. Hyprland + Quickshell başlayacak"
echo "  3. Quickshell açılır açılmaz kilit ekranı şifre isteyecek."
echo ""
echo "Geri almak istersen: $0 --revert"
