#!/usr/bin/env bash
# ==============================================================================
#  Quickshell Glass — Qt6 SDDM Giriş Ekranı Teması Kurulum/Önizleme Scripti
#  Idempotent çalışır. Mevcut oturumu kapatmamak için sddm yeniden başlatılmaz.
# ==============================================================================

set -euo pipefail

# --- Renkler & Yardımcılar ----------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { printf "${BLUE}[BİLGİ]${NC} %s\n" "$*"; }
ok()   { printf "${GREEN}[TAMAM]${NC} %s\n" "$*"; }
warn() { printf "${YELLOW}[UYARI]${NC} %s\n" "$*"; }
err()  { printf "${RED}[HATA]${NC} %s\n" "$*" >&2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_NAME="quickshell-glass"
THEME_SRC="$SCRIPT_DIR/../sddm/$THEME_NAME"
TARGET_DIR="/usr/share/sddm/themes/$THEME_NAME"
CONF_DIR="/etc/sddm.conf.d"
CONF_FILE="$CONF_DIR/10-theme.conf"

ACTION="install"     # install | preview | revert
CUSTOM_WALLPAPER=""
CURSOR_OVERRIDE=""

usage() {
    cat <<EOF
Kullanım: $0 [seçenekler]

Seçenekler:
  --preview           Temayı sudo olmadan sddm-greeter-qt6 test penceresinde önizle
  --wallpaper <yol>   Özel duvar kağıdı kullan (backgrounds/wallpaper.png olarak kopyalanır)
  --cursor <isim>     Otomatik algılanan imleç temasını ez (ör. Adwaita, Bibata-Original-Ice)
  --revert            Kurulu temayı ve $CONF_FILE ayarını kaldır
  -h, --help          Bu yardımı göster
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --preview)
            ACTION="preview"
            shift
            ;;
        --wallpaper)
            if [[ $# -lt 2 ]]; then
                err "--wallpaper için bir dosya yolu belirtmelisiniz."
                exit 1
            fi
            CUSTOM_WALLPAPER="$2"
            shift 2
            ;;
        --cursor)
            if [[ $# -lt 2 ]]; then
                err "--cursor için bir imleç teması adı belirtmelisiniz."
                exit 1
            fi
            CURSOR_OVERRIDE="$2"
            shift 2
            ;;
        --revert)
            ACTION="revert"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            err "Bilinmeyen parametre: $1"
            usage
            exit 1
            ;;
    esac
done

detect_cursor_theme() {
    if [[ -n "$CURSOR_OVERRIDE" ]]; then
        echo "$CURSOR_OVERRIDE"
        return 0
    fi
    if [[ -d /usr/share/icons/Bibata-Original-Ice/cursors ]]; then
        echo "Bibata-Original-Ice"
    elif [[ -d /usr/share/icons/breeze_cursors/cursors ]]; then
        echo "breeze_cursors"
    elif [[ -d /usr/share/icons/Adwaita/cursors ]]; then
        echo "Adwaita"
    else
        echo "Adwaita"
    fi
}

if [[ "$ACTION" == "revert" ]]; then
    info "SDDM '$THEME_NAME' teması kaldırılıyor..."
    sudo rm -f "$CONF_FILE"
    sudo rm -rf "$TARGET_DIR"
    ok "Tema ve $CONF_FILE kaldırıldı."
    info "Değişiklik bir sonraki oturum kapatma veya yeniden başlatmada geçerli olur (sddm yeniden başlatılmadı)."
    exit 0
fi

if [[ ! -d "$THEME_SRC" ]]; then
    err "Tema kaynak dizini bulunamadı: $THEME_SRC"
    exit 1
fi
THEME_SRC="$(cd "$THEME_SRC" && pwd)"

for req_file in Main.qml metadata.desktop theme.conf; do
    if [[ ! -f "$THEME_SRC/$req_file" ]]; then
        err "Eksik tema dosyası: $THEME_SRC/$req_file"
        exit 1
    fi
done

if [[ "$ACTION" == "preview" ]]; then
    if ! command -v sddm-greeter-qt6 &>/dev/null; then
        err "sddm-greeter-qt6 bulunamadı. Önizleme için sddm (Qt6) kurulu olmalıdır."
        exit 1
    fi
    info "Tema test penceresinde açılıyor: $THEME_SRC"
    exec sddm-greeter-qt6 --test-mode --theme "$THEME_SRC"
fi

if [[ -n "$CUSTOM_WALLPAPER" && ! -f "$CUSTOM_WALLPAPER" ]]; then
    err "Belirtilen duvar kağıdı bulunamadı: $CUSTOM_WALLPAPER"
    exit 1
fi

CURSOR_THEME="$(detect_cursor_theme)"

info "SDDM teması kuruluyor: $TARGET_DIR"
sudo rm -rf "$TARGET_DIR"
sudo mkdir -p "$TARGET_DIR/backgrounds"

sudo cp "$THEME_SRC/Main.qml" "$TARGET_DIR/Main.qml"
sudo cp "$THEME_SRC/metadata.desktop" "$TARGET_DIR/metadata.desktop"
sudo cp "$THEME_SRC/theme.conf" "$TARGET_DIR/theme.conf"
if [[ -d "$THEME_SRC/backgrounds" ]]; then
    sudo cp -r "$THEME_SRC/backgrounds/." "$TARGET_DIR/backgrounds/"
fi

if [[ -n "$CUSTOM_WALLPAPER" ]]; then
    sudo cp "$CUSTOM_WALLPAPER" "$TARGET_DIR/backgrounds/wallpaper.png"
    info "Özel duvar kağıdı uygulandı: $CUSTOM_WALLPAPER"
fi

sudo chown -R root:root "$TARGET_DIR"
sudo find "$TARGET_DIR" -type d -exec chmod 755 {} +
sudo find "$TARGET_DIR" -type f -exec chmod 644 {} +

sudo mkdir -p "$CONF_DIR"
sudo tee "$CONF_FILE" > /dev/null <<EOF
[Theme]
Current=$THEME_NAME
CursorTheme=$CURSOR_THEME
CursorSize=24
Font=JetBrainsMono Nerd Font
EOF
sudo chmod 644 "$CONF_FILE"

if [[ -f /etc/sddm.conf ]] && grep -Eq '^[[:space:]]*Current[[:space:]]*=' /etc/sddm.conf; then
    warn "/etc/sddm.conf içinde aktif bir 'Current=' satırı tespit edildi; $CONF_FILE ayarını ezebilir."
fi

ok "SDDM teması kuruldu: $TARGET_DIR"
ok "SDDM yapılandırması yazıldı: $CONF_FILE (imleç: $CURSOR_THEME)"
info "Yeni giriş ekranı bir sonraki oturum kapatma veya yeniden başlatmada aktif olacak."
info "(Mevcut oturumunuzu kapatmamak için sddm servisi yeniden başlatılmadı.)"
