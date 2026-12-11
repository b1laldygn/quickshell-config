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

usage() {
    cat <<EOF
Kullanım: $0 [seçenekler]

Seçenekler:
  --symlink         Config dosyalarını symlink ile bağla (varsayılan)
  --copy            Config dosyalarını kopyala
  --check-only      Dosya değişikliği yapmadan sadece bağımlılık & sağlık kontrolü yap
  --skip-packages   Sistem paket kurulumunu atla
  -y, --yes         Onay sorularını otomatik evet olarak yanıtla
  -h, --help        Bu yardımı göster
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --symlink)       MODE="symlink"; shift ;;
        --copy)          MODE="copy"; shift ;;
        --check-only)    MODE="check-only"; shift ;;
        --skip-packages) SKIP_PACKAGES=true; shift ;;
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

confirm() {
    local prompt="$1"
    if [[ "$ASSUME_YES" == true ]]; then
        return 0
    fi
    read -r -p "$prompt [E/h]: " ans
    [[ -z "$ans" || "$ans" =~ ^[EeYy]$ ]]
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
                qml6-module-qtquick-layouts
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
                fonts-jetbrains-mono
            )
            local missing=()
            for pkg in "${apt_pkgs[@]}"; do
                # Kaynaktan/manuel kurulmuş araçları (ör. swww) zaten binary varsa eksik sayma
                if [[ "$pkg" == "swww" ]] && command -v swww &>/dev/null; then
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
                                warn "swww apt deposunda yok. Kurmak için: cargo install swww (veya GitHub LGFae/swww releases)"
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
                ttf-jetbrains-mono-nerd
            )
            local missing=()
            for pkg in "${pacman_pkgs[@]}"; do
                # quickshell-git kuruluysa quickshell'i eksik sayma
                if [[ "$pkg" == "quickshell" ]] && (pacman -Qi quickshell &>/dev/null || pacman -Qi quickshell-git &>/dev/null); then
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

    # Nerd Font yoksa otomatik kurma seçeneği (Debian/Ubuntu vb.)
    if [[ "$SKIP_PACKAGES" == false ]] && command -v fc-list &>/dev/null; then
        if ! fc-list | grep -qi "JetBrainsMono.*Nerd"; then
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
    fi
}

# --- 2. Yapılandırma Yerleştirme (Güvenli & Yedeklemeli) ----------------------
deploy_dir() {
    local src="$1"
    local dst="$2"
    local label="$3"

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
        local backup="${dst}.bak.${BACKUP_STAMP}"
        warn "Mevcut $label yedekleniyor -> $backup"
        mv "$dst" "$backup"
        # Kişisel state dosyalarını yeni hedefe koru
        for keep in settings.json pinned_clipboard.json; do
            if [[ -f "$backup/$keep" && ! -f "$src/$keep" ]]; then
                cp "$backup/$keep" "$src/$keep"
                info "Kişisel veri korundu: $keep"
            fi
        done
    fi

    if [[ "$MODE" == "symlink" ]]; then
        ln -s "$src" "$dst"
        ok "$label symlink oluşturuldu: $dst -> $src"
    else
        cp -a "$src" "$dst"
        ok "$label kopyalandı: $dst"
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

    # Varsayılan duvar kağıdı & cache klasörleri
    mkdir -p "$HOME/Pictures/wallpaper"
    mkdir -p "$HOME/.cache/quickshell/wallpaper-thumbs"
    mkdir -p "$HOME/.config/foot"

    # Yeni sistemde foot.ini yoksa dinamik renk dosyasını dahil eden temel foot.ini oluştur
    if [[ ! -f "$HOME/.config/foot/foot.ini" ]]; then
        cat > "$HOME/.config/foot/foot.ini" <<'EOF'
[main]
include=~/.config/foot/colors-dynamic.ini
font=JetBrainsMono Nerd Font:size=11
EOF
        ok "Varsayılan foot.ini oluşturuldu (colors-dynamic.ini dahil)."
    fi

    # Hyprland & Quickshell script çalıştırma izinleri
    if [[ -d "$HYPR_TARGET/scripts" ]]; then
        chmod +x "$HYPR_TARGET/scripts/"*.sh 2>/dev/null || true
        ok "Hyprland script izinleri ayarlandı."
    fi
    if [[ -d "$QS_TARGET/scripts" ]]; then
        chmod +x "$QS_TARGET/scripts/"*.sh 2>/dev/null || true
        ok "Quickshell script izinleri ayarlandı."
    fi

    # .desktop girişi — Ekran Yöneticisi (SDDM, GDM, LightDM)
    local desktop_name="hyprland-quickshell.desktop"
    local desktop_content="[Desktop Entry]
Name=Hyprland (Quickshell)
Comment=Hyprland Wayland Compositor with Quickshell and custom config
Exec=Hyprland -c $HYPR_TARGET/hyprland-quickshell.conf
Type=Application
DesktopNames=Hyprland
Keywords=tiling;wayland;hyprland;quickshell;"

    local user_sessions_dir="$HOME/.local/share/wayland-sessions"
    local system_sessions_dir="/usr/share/wayland-sessions"

    mkdir -p "$user_sessions_dir"
    echo "$desktop_content" > "$user_sessions_dir/$desktop_name"
    ok ".desktop oluşturuldu (kullanıcı): $user_sessions_dir/$desktop_name"

    if confirm "Sistem geneli .desktop kurulsun mu? (sudo gerektirir — SDDM/GDM/LightDM için)"; then
        echo "$desktop_content" | sudo tee "$system_sessions_dir/$desktop_name" > /dev/null
        ok ".desktop oluşturuldu (sistem): $system_sessions_dir/$desktop_name"
    else
        info "Sistem .desktop atlandı. Kullanıcı konumu ekran yöneticisi tarafından okunabiliyorsa yeterlidir."
    fi

    # SDDM yerine tty1 autologin + Quickshell kilit ekranlı açılış
    if [[ -x "$QS_TARGET/scripts/setup-tty-autologin.sh" ]]; then
        if confirm "SDDM devre dışı bırakılıp tty1 otomatik giriş + Quickshell kilit ekranlı açılış kurulsun mu?"; then
            "$QS_TARGET/scripts/setup-tty-autologin.sh"
        else
            info "tty1 otomatik giriş kurulumu atlandı (elle kurmak için: $QS_TARGET/scripts/setup-tty-autologin.sh)."
        fi
    fi

    # Kullanıcı PipeWire servisleri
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

# --- 4. Sağlık & Bağımlılık Kontrolü ------------------------------------------
health_check() {
    section "Bağımlılık ve Sağlık Kontrolü"

    local required_cmds=(hyprland quickshell hypridle swww-daemon foot thunar nmcli bluetoothctl pactl wpctl brightnessctl wl-copy cliphist curl jq python3 grim slurp)
    local missing_cmds=()
    for c in "${required_cmds[@]}"; do
        if ! command -v "$c" &>/dev/null; then
            missing_cmds+=("$c")
        fi
    done

    if ! command -v magick &>/dev/null && ! command -v convert &>/dev/null; then
        missing_cmds+=("imagemagick")
    fi

    if [[ ${#missing_cmds[@]} -eq 0 ]]; then
        ok "Tüm CLI araçları mevcut."
    else
        warn "Eksik komutlar: ${missing_cmds[*]}"
    fi

    if [[ -d /usr/lib/x86_64-linux-gnu/qt6/qml/Qt5Compat/GraphicalEffects ]] || [[ -d /usr/lib/qt6/qml/Qt5Compat/GraphicalEffects ]]; then
        ok "Qt5Compat.GraphicalEffects QML modülü kurulu."
    else
        warn "Qt5Compat.GraphicalEffects bulunamadı! Blur/maske efektleri için kurulum önerilir."
    fi

    # Font kontrolü
    if command -v fc-list &>/dev/null; then
        if fc-list | grep -qi "JetBrainsMono.*Nerd"; then
            ok "JetBrainsMono Nerd Font kurulu."
        else
            warn "JetBrainsMono Nerd Font bulunamadı! İkonların düzgün görünmesi için kurmanız önerilir."
        fi
    fi

    # QML sözdizimi / blok dengesi kontrolü
    if command -v python3 &>/dev/null && [[ -d "$QS_TARGET" ]]; then
        local bad=0
        while IFS= read -r -d '' qml; do
            if ! python3 -c "
import sys
t = open(sys.argv[1], encoding='utf-8').read()
if t.count('{') != t.count('}'):
    raise SystemExit(1)
" "$qml" 2>/dev/null; then
                err "Sözdizimi dengesi hatası: $qml"
                bad=$((bad + 1))
            fi
        done < <(find "$QS_TARGET" -name "*.qml" -print0)

        if [[ $bad -eq 0 ]]; then
            ok "Tüm QML dosyaları parantez/blok kontrolünden geçti."
        else
            err "$bad QML dosyasında sözdizimi sorunu tespit edildi!"
            return 1
        fi
    fi

    # Hyprland config kontrolü
    if [[ -f "$HYPR_TARGET/hyprland-quickshell.conf" ]]; then
        ok "Hyprland Quickshell yapılandırması mevcut ($HYPR_TARGET/hyprland-quickshell.conf)."
    else
        warn "hyprland-quickshell.conf bulunamadı ($HYPR_TARGET/hyprland-quickshell.conf)."
    fi
}

# --- Ana Akış -----------------------------------------------------------------
main() {
    printf "${BOLD}🖥️  Hyprland & Quickshell (myconfig) Kurulum Scripti${NC}\n"
    install_packages
    deploy_configs
    if [[ "$MODE" != "check-only" ]]; then
        setup_environment
    fi
    health_check

    section "Kurulum Tamamlandı"
    printf "Quickshell'i başlatmak veya yenilemek için:\n"
    printf "  ${GREEN}quickshell -c myconfig${NC}   (veya çalışan oturumda: ${GREEN}qs reload${NC})\n"
}

main
