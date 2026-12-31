#!/usr/bin/env bash
# ==============================================================================
#  Hyprland & Quickshell (myconfig) — Kurulum ve Senkronizasyon Scripti
#  Debian 13 (Trixie), Ubuntu ve Arch Linux ile uyumludur.
#  Idempotent çalışır: Aynı cihazda defalarca güvenle çalıştırılabilir.
# ==============================================================================

set -euo pipefail

# --- Renkler & Yardımcılar ----------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

info()    { printf "${BLUE}[BİLGİ]${NC} %s\n" "$*"; }
ok()      { printf "${GREEN}[TAMAM]${NC} %s\n" "$*"; }
warn()    { printf "${YELLOW}[UYARI]${NC} %s\n" "$*"; }
err()     { printf "${RED}[HATA]${NC} %s\n" "$*" >&2; }
section() { printf "\n${BOLD}${CYAN}==> %s${NC}\n" "$*"; }

# --- Argümanlar ---------------------------------------------------------------
MODE="symlink"          # symlink | copy | check-only
SKIP_PACKAGES=false
ASSUME_YES=false
TTY_AUTOLOGIN=false
TTY_AUTOLOGIN_APPLIED=false
INSTALL_SDDM_THEME=false
SKIP_SDDM=false

usage() {
    cat <<EOF
Kullanım: $0 [seçenekler]

Seçenekler:
  --symlink         Config dosyalarını symlink ile bağla (varsayılan)
  --copy            Config dosyalarını kopyala
  --check-only      Dosya değişikliği yapmadan sadece bağımlılık & sağlık kontrolü yap
  --skip-packages   Sistem paket kurulumunu atla
  --sddm-theme      Özel 'quickshell-glass' SDDM giriş temasını kur (onay sormadan)
  --skip-sddm       SDDM tema kurulumunu atla
  --tty-autologin   SDDM yerine tty1 otomatik giriş + kilit ekranlı açılışı kur
  -y, --yes         Onay sorularını otomatik evet olarak yanıtla (tty-autologin hariç)
  -h, --help        Bu yardımı göster
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --symlink)       MODE="symlink"; shift ;;
        --copy)          MODE="copy"; shift ;;
        --check-only)    MODE="check-only"; shift ;;
        --skip-packages) SKIP_PACKAGES=true; shift ;;
        --sddm-theme)    INSTALL_SDDM_THEME=true; shift ;;
        --skip-sddm)     SKIP_SDDM=true; shift ;;
        --tty-autologin) TTY_AUTOLOGIN=true; shift ;;
        -y|--yes)        ASSUME_YES=true; shift ;;
        -h|--help)       usage; exit 0 ;;
        *) err "Bilinmeyen parametre: $1"; usage; exit 1 ;;
    esac
done

# --- Konumlar -----------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QS_TARGET="$HOME/.config/quickshell/myconfig"
HYPR_TARGET="$HOME/.config/hypr"
BACKUP_STAMP="$(date +%Y%m%d-%H%M%S)"

# Repo düzenini algıla:
# 1) Doğrudan myconfig içindeyse (shell.qml burada)
# 2) Üst monorepo içindeyse (quickshell/myconfig ve hypr/ burada)
if [[ -f "$SCRIPT_DIR/shell.qml" ]]; then
    QS_SRC="$SCRIPT_DIR"
    if [[ -d "$SCRIPT_DIR/hypr" ]]; then
        HYPR_SRC="$SCRIPT_DIR/hypr"
    elif [[ -d "$(dirname "$SCRIPT_DIR")/hypr" ]]; then
        HYPR_SRC="$(dirname "$SCRIPT_DIR")/hypr"
    else
        HYPR_SRC=""
    fi
elif [[ -d "$SCRIPT_DIR/quickshell/myconfig" ]]; then
    QS_SRC="$SCRIPT_DIR/quickshell/myconfig"
    HYPR_SRC="$SCRIPT_DIR/hypr"
else
    err "Quickshell kaynak dizini (shell.qml) bulunamadı: $SCRIPT_DIR"
    exit 1
fi

SDDM_THEME_NAME="quickshell-glass"
SDDM_THEME_SRC="$QS_SRC/sddm/$SDDM_THEME_NAME"
SDDM_INSTALLER="$QS_SRC/scripts/install-sddm-theme.sh"
SDDM_SYSTEM_DIR="/usr/share/sddm/themes/$SDDM_THEME_NAME"
SDDM_SYSTEM_CONF="/etc/sddm.conf.d/10-theme.conf"

confirm() {
    local prompt="$1"
    if [[ "$ASSUME_YES" == true ]]; then
        return 0
    fi
    read -r -p "$prompt [E/h]: " ans
    [[ -z "$ans" || "$ans" =~ ^[EeYy]$ ]]
}

has_cmd() {
    local cmd
    for cmd in "$@"; do
        if command -v "$cmd" &>/dev/null; then
            return 0
        fi
    done
    return 1
}

has_nerd_font() {
    command -v fc-list &>/dev/null && fc-list | grep -i "JetBrainsMono.*Nerd" >/dev/null
}

# --- 1. Dağıtım Algılama & Paket Kurulumu -------------------------------------
detect_distro() {
    if [[ -f /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        echo "${ID:-unknown}|${ID_LIKE:-}"
    else
        echo "unknown|"
    fi
}

install_packages() {
    section "Sistem Paketleri Kontrol Ediliyor"
    local raw_distro distro_id distro_like family="unknown"
    raw_distro="$(detect_distro)"
    distro_id="${raw_distro%%|*}"
    distro_like="${raw_distro#*|}"
    info "Algılanan dağıtım: $distro_id"

    if [[ "$SKIP_PACKAGES" == true ]]; then
        warn "--skip-packages seçili, paket kurulumu atlandı."
        return 0
    fi

    if [[ "$distro_id" =~ ^(debian|ubuntu|pop|linuxmint|kali)$ || "$distro_like" =~ (debian|ubuntu) ]]; then
        family="debian"
    elif [[ "$distro_id" =~ ^(arch|endeavouros|cachyos|manjaro|garuda|arcolinux)$ || "$distro_like" =~ arch ]]; then
        family="arch"
    elif command -v pacman &>/dev/null; then
        family="arch"
    elif command -v apt-get &>/dev/null; then
        family="debian"
    fi

    case "$family" in
        debian)
            local apt_pkgs=(
                hyprland
                quickshell
                hypridle
                swww
                foot
                thunar
                wl-clipboard
                cliphist
                grim
                slurp
                brightnessctl
                curl
                jq
                imagemagick
                python3
                qml6-module-qt5compat-graphicaleffects
                qml6-module-qtquick-effects
                qml6-module-qtquick-layouts
                qml6-module-qt-labs-folderlistmodel
                network-manager
                network-manager-gnome
                bluez
                blueman
                pipewire
                pipewire-pulse
                wireplumber
                pulseaudio-utils
                playerctl
                qt5ct
                libnotify-bin
                xdg-desktop-portal-hyprland
                sound-theme-freedesktop
                libglib2.0-bin
                fonts-jetbrains-mono
            )
            local missing=()
            for pkg in "${apt_pkgs[@]}"; do
                # swww veya awww zaten binary olarak varsa swww paketini eksik sayma
                if [[ "$pkg" == "swww" ]] && has_cmd swww awww; then
                    continue
                fi
                if ! dpkg -s "$pkg" &>/dev/null; then
                    missing+=("$pkg")
                fi
            done

            if [[ ${#missing[@]} -eq 0 ]]; then
                ok "Tüm APT paketleri zaten kurulu."
            else
                warn "Eksik APT paketleri (${#missing[@]}): ${missing[*]}"
                if confirm "Eksik paketler apt ile kurulsun mu?"; then
                    sudo apt-get update
                    # Sistemde olmayan paketler kurulumu durdurmasın diye ayır
                    local available=() unavailable=()
                    for pkg in "${missing[@]}"; do
                        if apt-cache show "$pkg" &>/dev/null; then
                            available+=("$pkg")
                        else
                            unavailable+=("$pkg")
                        fi
                    done
                    if [[ ${#available[@]} -gt 0 ]]; then
                        sudo apt-get install -y "${available[@]}"
                        ok "APT paketleri kuruldu."
                    fi
                    for pkg in "${unavailable[@]}"; do
                        if [[ "$pkg" == "swww" ]]; then
                            if command -v cargo &>/dev/null && confirm "swww apt deposunda yok. cargo ile kurulsun mu?"; then
                                cargo install swww
                                ok "swww cargo ile kuruldu."
                            else
                                warn "swww apt deposunda yok. Kurmak için: cargo install swww (veya GitHub LGFae/swww / awww)"
                            fi
                        else
                            warn "Depoda bulunamadı (elle kurulmalı): $pkg"
                        fi
                    done
                fi
            fi
            ;;

        arch)
            local aur_helper=""
            if command -v yay &>/dev/null; then
                aur_helper="yay"
            elif command -v paru &>/dev/null; then
                aur_helper="paru"
            fi

            local pacman_pkgs=(
                hyprland
                quickshell
                hypridle
                swww
                foot
                thunar
                wl-clipboard
                cliphist
                grim
                slurp
                brightnessctl
                curl
                jq
                imagemagick
                python
                qt6-5compat
                qt6-declarative
                networkmanager
                nm-connection-editor
                bluez
                bluez-utils
                blueman
                pipewire
                pipewire-pulse
                wireplumber
                libpulse
                playerctl
                qt5ct
                libnotify
                xdg-desktop-portal-hyprland
                sound-theme-freedesktop
                glib2
                ttf-jetbrains-mono-nerd
            )
            local missing=()
            for pkg in "${pacman_pkgs[@]}"; do
                # quickshell-git kuruluysa quickshell'i eksik sayma
                if [[ "$pkg" == "quickshell" ]] && (pacman -Qi quickshell &>/dev/null || pacman -Qi quickshell-git &>/dev/null); then
                    continue
                fi
                # swww yerine awww (veya swww-git) kuruluysa eksik sayma
                if [[ "$pkg" == "swww" ]] && (has_cmd swww awww || pacman -Qi awww &>/dev/null || pacman -Qi swww-git &>/dev/null); then
                    continue
                fi
                if ! pacman -Qi "$pkg" &>/dev/null; then
                    missing+=("$pkg")
                fi
            done

            if [[ ${#missing[@]} -eq 0 ]]; then
                ok "Tüm Arch paketleri zaten kurulu."
            else
                warn "Eksik paketler (${#missing[@]}): ${missing[*]}"
                local repo_pkgs=() aur_pkgs=()
                for pkg in "${missing[@]}"; do
                    if pacman -Si "$pkg" &>/dev/null; then
                        repo_pkgs+=("$pkg")
                    else
                        aur_pkgs+=("$pkg")
                    fi
                done

                if [[ ${#repo_pkgs[@]} -gt 0 ]] && confirm "Resmi repo paketleri pacman ile kurulsun mu? (${repo_pkgs[*]})"; then
                    sudo pacman -S --needed --noconfirm "${repo_pkgs[@]}"
                    ok "Pacman paketleri kuruldu."
                fi

                if [[ ${#aur_pkgs[@]} -gt 0 ]]; then
                    if [[ -n "$aur_helper" ]]; then
                        if confirm "AUR paketleri $aur_helper ile kurulsun mu? (${aur_pkgs[*]})"; then
                            "$aur_helper" -S --needed --noconfirm "${aur_pkgs[@]}"
                            ok "AUR paketleri ($aur_helper) kuruldu."
                        fi
                    else
                        warn "AUR paketleri için yay/paru bulunamadı: ${aur_pkgs[*]}"
                    fi
                fi
            fi
            ;;

        *)
            warn "Otomatik paket kurulumu '$distro_id' için tanımlı değil. Gerekli araçları elle kurun."
            ;;
    esac

    # Nerd Font yoksa GitHub'dan kurma seçeneği
    if command -v fc-list &>/dev/null && ! has_nerd_font; then
        if command -v curl &>/dev/null && command -v tar &>/dev/null; then
            if confirm "JetBrainsMono Nerd Font eksik. GitHub'dan ~/.local/share/fonts içine kurulsun mu?"; then
                local font_dir="$HOME/.local/share/fonts/JetBrainsMonoNerd"
                mkdir -p "$font_dir"
                if curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz" | tar -xJf - -C "$font_dir"; then
                    fc-cache -f "$HOME/.local/share/fonts" &>/dev/null || true
                    ok "JetBrainsMono Nerd Font kuruldu."
                else
                    warn "Nerd Font indirilemedi, elle kurabilirsiniz."
                fi
            fi
        fi
    fi
}

# --- 2. Yapılandırma Yerleştirme (Güvenli & Yedeklemeli) ----------------------
deploy_dir() {
    local src="$1"
    local dst="$2"
    local label="$3"
    local backup=""

    # Kaynak ve hedef aynı fiziksel dizinse hiçbir şey yapma
    if [[ -e "$dst" ]]; then
        local src_real dst_real
        src_real="$(readlink -f "$src")"
        dst_real="$(readlink -f "$dst")"
        if [[ "$src_real" == "$dst_real" ]]; then
            ok "$label zaten yerinde ve aktif ($dst)."
            return 0
        fi
    fi

    mkdir -p "$(dirname "$dst")"

    if [[ -L "$dst" ]]; then
        rm -f "$dst"
    elif [[ -d "$dst" ]]; then
        backup="${dst}.bak.${BACKUP_STAMP}"
        warn "Mevcut $label yedekleniyor -> $backup"
        mv "$dst" "$backup"
    fi

    if [[ "$MODE" == "symlink" ]]; then
        ln -s "$src" "$dst"
        ok "$label symlink oluşturuldu: $dst -> $src"
        if [[ -n "$backup" ]]; then
            for keep in settings.json pinned_clipboard.json; do
                if [[ -f "$backup/$keep" && ! -f "$src/$keep" ]]; then
                    cp "$backup/$keep" "$src/$keep"
                    info "Kişisel veri korundu: $keep"
                elif [[ -f "$backup/$keep" && -f "$src/$keep" ]]; then
                    info "Eski $keep yedeği korundu: $backup/$keep"
                fi
            done
        fi
    else
        cp -a "$src" "$dst"
        ok "$label kopyalandı: $dst"
        if [[ -n "$backup" ]]; then
            for keep in settings.json pinned_clipboard.json; do
                if [[ -f "$backup/$keep" ]]; then
                    cp "$backup/$keep" "$dst/$keep"
                    info "Kişisel veri korundu: $keep"
                fi
            done
        fi
    fi
}

deploy_configs() {
    section "Config Dosyaları Yerleştiriliyor ($MODE)"
    if [[ "$MODE" == "check-only" ]]; then
        info "--check-only aktif, dosya yerleştirme atlandı."
        return 0
    fi

    deploy_dir "$QS_SRC" "$QS_TARGET" "Quickshell (myconfig)"

    if [[ -n "$HYPR_SRC" && -d "$HYPR_SRC" ]]; then
        deploy_dir "$HYPR_SRC" "$HYPR_TARGET" "Hyprland"
    else
        info "Ayrı Hyprland kaynak klasörü bulunamadı, mevcut $HYPR_TARGET korunuyor."
    fi
}

# --- 3. İzinler, Servisler ve Dizinler ----------------------------------------
setup_environment() {
    section "İzinler, Dizinler ve Servisler"

    # Varsayılan duvar kağıdı, ekran görüntüsü, cache ve foot dizinleri
    mkdir -p "$HOME/Pictures/wallpaper"
    mkdir -p "$HOME/Pictures/Screenshots"
    mkdir -p "$HOME/.cache/quickshell/wallpaper-thumbs"
    mkdir -p "$HOME/.config/foot"

    # Yeni sistemde foot.ini yoksa dinamik renk dosyasını dahil eden temel foot.ini oluştur
    if [[ ! -f "$HOME/.config/foot/foot.ini" ]]; then
        cat > "$HOME/.config/foot/foot.ini" <<EOF
[main]
include=$HOME/.config/foot/colors-dynamic.ini
font=JetBrainsMono Nerd Font:size=11
EOF
        ok "Varsayılan foot.ini oluşturuldu (colors-dynamic.ini dahil)."
    fi

    # Hyprland & Quickshell script çalıştırma izinleri (.sh ve .py)
    if [[ -d "$HYPR_TARGET/scripts" ]]; then
        find -L "$HYPR_TARGET/scripts" -maxdepth 1 -type f \( -name "*.sh" -o -name "*.py" \) -exec chmod +x {} + 2>/dev/null || true
        ok "Hyprland script izinleri ayarlandı."
    fi
    if [[ -d "$QS_TARGET/scripts" ]]; then
        find -L "$QS_TARGET/scripts" -maxdepth 1 -type f \( -name "*.sh" -o -name "*.py" \) -exec chmod +x {} + 2>/dev/null || true
        ok "Quickshell script izinleri ayarlandı."
    fi

    # .desktop girişi — Ekran Yöneticisi (SDDM, GDM, LightDM)
    local desktop_name="hyprland-quickshell.desktop"
    local hypr_exec
    if command -v start-hyprland &>/dev/null; then
        hypr_exec="$(command -v start-hyprland) -- --config $HYPR_TARGET/hyprland-quickshell.lua"
    else
        hypr_exec="Hyprland -c $HYPR_TARGET/hyprland-quickshell.lua"
    fi

    local desktop_content="[Desktop Entry]
Name=Hyprland (Quickshell)
Comment=Hyprland Wayland Compositor with Quickshell (Lua config)
Exec=$hypr_exec
Type=Application
DesktopNames=Hyprland
Keywords=tiling;wayland;hyprland;quickshell;"

    local user_sessions_dir="$HOME/.local/share/wayland-sessions"
    local system_sessions_dir="/usr/share/wayland-sessions"

    mkdir -p "$user_sessions_dir"
    printf '%s\n' "$desktop_content" > "$user_sessions_dir/$desktop_name"
    ok ".desktop oluşturuldu (kullanıcı): $user_sessions_dir/$desktop_name"

    if confirm "Sistem geneli .desktop kurulsun mu? (sudo gerektirir — SDDM/GDM/LightDM için)"; then
        sudo mkdir -p "$system_sessions_dir"
        printf '%s\n' "$desktop_content" | sudo tee "$system_sessions_dir/$desktop_name" > /dev/null
        ok ".desktop oluşturuldu (sistem): $system_sessions_dir/$desktop_name"
    else
        info "Sistem .desktop atlandı. Kullanıcı konumu ekran yöneticisi tarafından okunabiliyorsa yeterlidir."
    fi

    # SDDM yerine tty1 autologin + Quickshell kilit ekranlı açılış (yalnızca açıkça istenirse)
    if [[ -x "$QS_TARGET/scripts/setup-tty-autologin.sh" ]]; then
        local run_tty_autologin=false
        if [[ "$TTY_AUTOLOGIN" == true ]]; then
            run_tty_autologin=true
        elif [[ "$ASSUME_YES" == false ]]; then
            read -r -p "SDDM devre dışı bırakılıp tty1 otomatik giriş + Quickshell kilit ekranlı açılış kurulsun mu? [e/H]: " tty_ans
            if [[ "$tty_ans" =~ ^[EeYy]$ ]]; then
                run_tty_autologin=true
            fi
        fi

        if [[ "$run_tty_autologin" == true ]]; then
            "$QS_TARGET/scripts/setup-tty-autologin.sh"
            TTY_AUTOLOGIN_APPLIED=true
        else
            info "tty1 otomatik giriş kurulumu atlandı (kurmak için: --tty-autologin veya $QS_TARGET/scripts/setup-tty-autologin.sh)."
        fi
    fi

    # Kullanıcı PipeWire & sistem servisleri
    if command -v systemctl &>/dev/null; then
        for svc in pipewire pipewire-pulse wireplumber; do
            if systemctl --user list-unit-files "${svc}.service" &>/dev/null; then
                systemctl --user enable --now "${svc}.service" &>/dev/null || true
            fi
        done
        ok "PipeWire / WirePlumber kullanıcı servisleri kontrol edildi."

        for sys_svc in NetworkManager bluetooth; do
            if systemctl list-unit-files "${sys_svc}.service" &>/dev/null; then
                if ! systemctl is-active --quiet "$sys_svc"; then
                    warn "Sistem servisi aktif değil: $sys_svc (etkinleştirmek için: sudo systemctl enable --now $sys_svc)"
                fi
            fi
        done
    fi
}

# --- 4. Özel SDDM Teması (quickshell-glass) -----------------------------------
setup_sddm_theme() {
    section "SDDM Giriş Ekranı Teması ($SDDM_THEME_NAME)"

    if [[ "$SKIP_SDDM" == true ]]; then
        info "--skip-sddm seçili, SDDM tema kurulumu atlandı."
        return 0
    fi

    local installer="$SDDM_INSTALLER"
    if [[ ! -x "$installer" && -x "$QS_TARGET/scripts/install-sddm-theme.sh" ]]; then
        installer="$QS_TARGET/scripts/install-sddm-theme.sh"
    fi

    if [[ ! -d "$SDDM_THEME_SRC" || ! -f "$installer" ]]; then
        info "SDDM tema dosyaları bulunamadı, bu adım atlandı."
        return 0
    fi

    if [[ "$TTY_AUTOLOGIN_APPLIED" == true && "$INSTALL_SDDM_THEME" == false ]]; then
        info "tty1 otomatik giriş etkinleştirildiği için SDDM tema kurulumu atlandı."
        return 0
    fi

    local sddm_present=false
    if command -v sddm &>/dev/null; then
        sddm_present=true
    elif command -v systemctl &>/dev/null && systemctl list-unit-files sddm.service 2>/dev/null | grep -q "sddm.service"; then
        sddm_present=true
    fi

    if [[ "$INSTALL_SDDM_THEME" == true ]]; then
        bash "$installer"
    elif [[ "$sddm_present" == true ]] && confirm "Özel '$SDDM_THEME_NAME' SDDM giriş teması kurulsun mu? (sudo gerektirir)"; then
        bash "$installer"
    else
        info "SDDM tema kurulumu atlandı."
        info "  Önizleme: $installer --preview"
        info "  Kurulum : $installer  (veya: ./install.sh --sddm-theme)"
    fi
}

# --- 5. Sağlık & Bağımlılık Kontrolü ------------------------------------------
find_qml_import_dir() {
    local rel="$1"
    local base=""
    if command -v qtpaths6 &>/dev/null; then
        base="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || true)"
    elif command -v qmake6 &>/dev/null; then
        base="$(qmake6 -query QT_INSTALL_QML 2>/dev/null || true)"
    fi
    if [[ -n "$base" && -d "$base/$rel" ]]; then
        return 0
    fi
    local candidate
    for candidate in /usr/lib/qt6/qml/"$rel" /usr/lib64/qt6/qml/"$rel" /usr/lib/*/qt6/qml/"$rel"; do
        if [[ -d "$candidate" ]]; then
            return 0
        fi
    done
    return 1
}

health_check() {
    section "Bağımlılık ve Sağlık Kontrolü"

    local required_cmds=(hyprctl quickshell hypridle foot thunar nmcli bluetoothctl pactl wpctl brightnessctl wl-copy wl-paste cliphist curl jq python3 grim slurp playerctl gsettings)
    local missing_cmds=()
    local c
    for c in "${required_cmds[@]}"; do
        if ! command -v "$c" &>/dev/null; then
            missing_cmds+=("$c")
        fi
    done

    has_cmd Hyprland hyprland        || missing_cmds+=("Hyprland")
    has_cmd swww-daemon awww-daemon  || missing_cmds+=("swww-daemon/awww-daemon")
    has_cmd magick convert           || missing_cmds+=("imagemagick")
    has_cmd pw-play paplay           || missing_cmds+=("pw-play/paplay")

    if [[ ${#missing_cmds[@]} -eq 0 ]]; then
        ok "Tüm gerekli CLI araçları mevcut."
    else
        warn "Eksik komutlar: ${missing_cmds[*]}"
    fi

    # QML modülleri
    if find_qml_import_dir "Qt5Compat/GraphicalEffects"; then
        ok "Qt5Compat.GraphicalEffects QML modülü kurulu."
    else
        warn "Qt5Compat.GraphicalEffects bulunamadı! Blur/maske efektleri için kurulum önerilir."
    fi

    if find_qml_import_dir "QtQuick/Effects"; then
        ok "QtQuick.Effects QML modülü kurulu."
    else
        warn "QtQuick.Effects bulunamadı! SDDM teması blur efektleri için kurulum önerilir."
    fi

    if find_qml_import_dir "Qt/labs/folderlistmodel"; then
        ok "Qt.labs.folderlistmodel QML modülü kurulu."
    else
        warn "Qt.labs.folderlistmodel bulunamadı! Duvar kağıdı tarayıcısı için kurulum önerilir."
    fi

    # Bildirim sesleri
    if [[ -f /usr/share/sounds/freedesktop/stereo/message-new-instant.oga ]]; then
        ok "Freedesktop bildirim sesleri mevcut."
    else
        warn "Bildirim sesleri bulunamadı (/usr/share/sounds/freedesktop/stereo). sound-theme-freedesktop önerilir."
    fi

    # Font kontrolü
    if command -v fc-list &>/dev/null; then
        if has_nerd_font; then
            ok "JetBrainsMono Nerd Font kurulu."
        else
            warn "JetBrainsMono Nerd Font bulunamadı! İkonların düzgün görünmesi için kurmanız önerilir."
        fi
    fi

    # SDDM teması durumu
    if [[ -f "$SDDM_THEME_SRC/Main.qml" ]]; then
        ok "Repo SDDM teması mevcut ($SDDM_THEME_SRC/Main.qml)."
    else
        warn "Repo SDDM teması bulunamadı ($SDDM_THEME_SRC/Main.qml)."
    fi

    if command -v sddm &>/dev/null; then
        if command -v sddm-greeter-qt6 &>/dev/null; then
            ok "sddm-greeter-qt6 kurulu."
        else
            warn "sddm-greeter-qt6 bulunamadı! Qt6 SDDM teması için gereklidir."
        fi

        if [[ -f "$SDDM_SYSTEM_DIR/Main.qml" && -f "$SDDM_SYSTEM_CONF" ]]; then
            ok "SDDM '$SDDM_THEME_NAME' teması sistemde kurulu ($SDDM_SYSTEM_DIR)."
        else
            info "SDDM '$SDDM_THEME_NAME' teması henüz sisteme kurulmamış (kurmak için: ./scripts/install-sddm-theme.sh)."
        fi
    fi

    # QML sözdizimi / blok dengesi kontrolü
    local qml_root="$QS_TARGET"
    if [[ ! -d "$qml_root" ]]; then
        qml_root="$QS_SRC"
    fi

    if command -v python3 &>/dev/null && [[ -d "$qml_root" ]]; then
        local bad=0
        while IFS= read -r -d '' qml; do
            if ! python3 - "$qml" <<'PY'
import sys

text = open(sys.argv[1], encoding="utf-8").read()
depth = 0
i = 0
n = len(text)
in_str = None
in_regex = False
in_regex_class = False
in_line_comment = False
in_block_comment = False
prev_sig = ""

while i < n:
    ch = text[i]
    nxt = text[i + 1] if i + 1 < n else ""

    if in_line_comment:
        if ch == "\n":
            in_line_comment = False
    elif in_block_comment:
        if ch == "*" and nxt == "/":
            in_block_comment = False
            i += 1
    elif in_str:
        if ch == "\\":
            i += 1
        elif ch == in_str:
            in_str = None
            prev_sig = '"'
    elif in_regex:
        if ch == "\\":
            i += 1
        elif ch == "[":
            in_regex_class = True
        elif ch == "]":
            in_regex_class = False
        elif ch == "/" and not in_regex_class:
            in_regex = False
            prev_sig = "/"
        elif ch == "\n":
            in_regex = False
    else:
        if ch == "/" and nxt == "/":
            in_line_comment = True
            i += 1
        elif ch == "/" and nxt == "*":
            in_block_comment = True
            i += 1
        elif ch == "/" and prev_sig in ("", "(", "=", ",", ":", "[", "!", "&", "|", "?", "{", "}", ";", "\n"):
            in_regex = True
        elif ch in ('"', "'", "`"):
            in_str = ch
        elif ch == "{":
            depth += 1
            prev_sig = "{"
        elif ch == "}":
            depth -= 1
            if depth < 0:
                raise SystemExit(1)
            prev_sig = "}"
        elif not ch.isspace():
            prev_sig = ch
    i += 1

if depth != 0:
    raise SystemExit(1)
PY
            then
                err "Sözdizimi dengesi hatası: $qml"
                bad=$((bad + 1))
            fi
        done < <(find -L "$qml_root" -name "*.qml" -print0)

        if [[ $bad -eq 0 ]]; then
            ok "Tüm QML dosyaları parantez/blok kontrolünden geçti."
        else
            err "$bad QML dosyasında sözdizimi sorunu tespit edildi!"
            return 1
        fi
    fi

    # Python yardımcı script sözdizimi kontrolü (__pycache__ oluşturmadan)
    local py_root="$HYPR_TARGET/scripts"
    if [[ ! -d "$py_root" && -n "$HYPR_SRC" && -d "$HYPR_SRC/scripts" ]]; then
        py_root="$HYPR_SRC/scripts"
    fi
    if command -v python3 &>/dev/null && [[ -d "$py_root" ]]; then
        local py_bad=0
        local py_checked=0
        local pyfile
        for pyname in manage-keybinds.py manage-monitors.py manage-idle.py; do
            pyfile="$py_root/$pyname"
            if [[ -f "$pyfile" ]]; then
                py_checked=$((py_checked + 1))
                if ! python3 -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read())' "$pyfile" 2>/dev/null; then
                    err "Python sözdizimi hatası: $pyfile"
                    py_bad=$((py_bad + 1))
                fi
            fi
        done
        if [[ $py_checked -gt 0 ]]; then
            if [[ $py_bad -eq 0 ]]; then
                ok "Tüm Python yardımcı scriptleri ($py_checked) sözdizimi kontrolünden geçti."
            else
                err "$py_bad Python scriptinde sözdizimi sorunu tespit edildi!"
                return 1
            fi
        fi
    fi

    # Hyprland & Quickshell giriş dosyası kontrolü
    if [[ -f "$QS_TARGET/shell.qml" ]]; then
        ok "Quickshell giriş dosyası mevcut ($QS_TARGET/shell.qml)."
    else
        warn "shell.qml hedefte bulunamadı ($QS_TARGET/shell.qml)."
    fi

    if [[ -f "$HYPR_TARGET/hyprland-quickshell.lua" ]]; then
        ok "Hyprland Lua yapılandırması mevcut ($HYPR_TARGET/hyprland-quickshell.lua)."
    else
        warn "hyprland-quickshell.lua bulunamadı ($HYPR_TARGET/hyprland-quickshell.lua)."
    fi

    if [[ -f "$HYPR_TARGET/hyprland-quickshell.conf" ]]; then
        ok "Hyprland Quickshell yapılandırması mevcut ($HYPR_TARGET/hyprland-quickshell.conf)."
    else
        warn "hyprland-quickshell.conf bulunamadı ($HYPR_TARGET/hyprland-quickshell.conf)."
    fi

    if [[ -f "$HYPR_TARGET/hypridle.conf" ]]; then
        ok "Hypridle yapılandırması mevcut ($HYPR_TARGET/hypridle.conf)."
    else
        warn "hypridle.conf bulunamadı ($HYPR_TARGET/hypridle.conf)."
    fi
}

# --- Ana Akış -----------------------------------------------------------------
main() {
    printf "${BOLD}🖥️  Hyprland & Quickshell (myconfig) Kurulum Scripti${NC}\n"
    install_packages
    deploy_configs
    if [[ "$MODE" != "check-only" ]]; then
        setup_environment
        setup_sddm_theme
    fi
    health_check

    section "Kurulum Tamamlandı"
    printf "Quickshell'i başlatmak veya yenilemek için:\n"
    printf "  ${GREEN}quickshell -c myconfig${NC}   (veya çalışan oturumda: ${GREEN}qs reload${NC})\n"
    printf "SDDM temasını önizlemek için:\n"
    printf "  ${GREEN}./scripts/install-sddm-theme.sh --preview${NC}\n"
}

main
