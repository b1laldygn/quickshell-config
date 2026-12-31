# 🖥️ Hyprland & Quickshell Dotfiles

Tamamen özel yapım bir **Quickshell** masaüstü kabuğu ve modüler **Hyprland** (0.57+ Lua & `.conf`) pencere yöneticisi yapılandırması içeren kişisel Linux dotfiles koleksiyonu.

> 🇬🇧 English documentation: [README.md](README.md)

---

## 🎬 Tanıtım

[![Quickshell Masaüstü Tanıtımı](assets/showcase-preview.png)](assets/showcase.mp4)

> 🎥 **[Tam tanıtım videosunu izle (`assets/showcase.mp4`, 1080p, 89 sn)](assets/showcase.mp4)** — Geliştirilmiş masaüstü widget'ları, bar'a yapışık açılır paneller, Kontrol Merkezi, Overview, Launcher, dinamik duvar kağıdı teması, kart stilleri (`card` / `glass` / `minimal`), Ekranlar, Güç ve Uyku, Pano, Kısayollar ve Güç Menüsü.

---

## ✨ Özellikler

### 🔧 Top Bar
- **Çalışma Alanı (Workspace) Göstergesi** — aktif, dolu ve boş workspace'ler görsel olarak ayrıştırılmış
- **Sistem Monitörü** — CPU / RAM / Disk / GPU anlık kullanım; bar simgesine tıkla → detay panel açılır
- **Medya Kontrolleri** — MPRIS göstergesi; tıklayınca kapak fotoğrafı, sarılabilir ilerleme çubuğu ve oynatıcı seçicili **Şimdi Çalıyor (Now Playing)** kartı açılır
- **Birleşik Kontrol Merkezi** — Wi-Fi, Bluetooth, DND, Bildirim Sesleri, Ses/Parlaklık kaydırıcıları, mini medya özeti ve hızlı sistem eylemleri tek menüde
- **Görsel Scratchpad Çekmecesi** — Sağ üst köşeden açılan çekmecede Hyprland `special:*` çalışma alanındaki gizli pencereleri listeler; tıkla geri getir, bar ikonuna sağ tıkla aktif pencereyi sakla
- **Hava Durumu** — açık hava durumu, sıcaklık; tıklayınca detay paneli açılır
- **Pil Göstergesi** — şarj yüzdesi ve durum simgesi
- **Bildirim Zili** — okunmamış bildirim sayısı, sağ tık ile Rahatsız Etme (DND) modunu aç/kapat
- **Sistem Tepsisi (SysTray)** — arka planda çalışan uygulamaların simgeleri
- **Saat** — 12/24 saat formatı, saniye gösterimi, bar yüksekliği ve opaklık ayarlanabilir
- **Hızlı Geçiş Düğmeleri (QuickToggles)** — Ses, Bluetooth, Ağ, Pano, Duvar Kağıdı seçici
- **Birleşik Açılır Panel Sistemi** — **bar'a yapışık** (`BarPopupSurface`, yumuşak köşe geçişli) veya **yüzen** stil seçimi, ayarlanabilir bar boşluğu ve `PopupManager` ile tek aktif panel koordinasyonu

---

### 🔒 Kilit Ekranı ve Boşta Bekleme (Idle) Yönetimi
- **Dahili PAM Kilit Ekranı** — `Quickshell.Services.Pam` tabanlı kilit ekranı, Caps Lock uyarısı ve akıcı kilit açma animasyonu
- **Açılışta Şifre Ayarı** — **Ayarlar → Genel → Güvenlik ve Açılış** altından oturum başlangıcında şifre sorulup sorulmayacağını (`lockOnStart`) açıp kapatabilme
- **Hypridle Entegrasyonu** — 5 dakikada ekran kilitleme, 5.5 dakikada ekranı kapatma (`DPMS off`, Hyprland 0.57+ Lua `hl.dsp.dpms` uyumlu) ve 15 dakikada sistemi uyku moduna alma (`systemctl suspend`)
- **İsteğe Bağlı TTY1 Otomatik Giriş** — `scripts/setup-tty-autologin.sh` (veya `./install.sh --tty-autologin`) ile SDDM yerine tty1 otomatik giriş + açılışta kilit ekranı kurulumu
- **Özel Qt6 SDDM Giriş Teması (`quickshell-glass`)** — Cam efektli, saat/tarih, oturum seçici, klavye düzeni (`TR`) ve Caps Lock uyarılı SDDM teması (`./install.sh --sddm-theme` veya `./scripts/install-sddm-theme.sh`)

---

### 🖱️ Masaüstü Widgetları
Tüm widgetlar **GUI ölçek faktörüne** göre otomatik büyür/küçülür ve ortak `DeskCard` tasarım sistemini (`card` / `glass` / `minimal` stilleri ve `%20–100` şeffaflık) paylaşır. Köşe konumları ayarlanabilir; kartlara tıklandığında ilgili tam panel açılır.

| Widget | Açıklama |
|---|---|
| **DeskCard** | 3 stilli (`card` / `glass` / `minimal`), şeffaflık ayarlı (`%20–100`), üst vurgu çizgili, hover tepkili ve tıklanabilir ortak kart kapsayıcısı |
| **DesktopWidgets (Hava Durumu)** | Şehir, güncel durum, günlük en yüksek/düşük (`↑/↓`), hissedilen / nem / rüzgar ve önümüzdeki 4 üç saatlik tahmin şeridi; tıklayınca Hava Durumu paneli açılır |
| **ClockWidget** | `DeskCard` üzerinde analog (60'lık kadran + akıcı saniye ibresi) veya dijital saat |
| **SystemWidget** | `Sparkline` geçmiş grafikli canlı CPU & RAM çubukları, CPU sıcaklık rozeti, Disk ve çalışma süresi; tıklayınca Sistem Monitörü paneli açılır |
| **MediaWidget** | Yuvarlatılmış albüm kapağı (`OpacityMask`), oynatıcı rozeti, geçen/toplam süreli sürüklenebilir ilerleme çubuğu ve hover tepkili dairesel kontroller; tıklayınca Şimdi Çalıyor paneli açılır |
| **CalendarWidget** | Önceki/sonraki ay gezintili ve "Bugün" dönüş kısayollu etkileşimli aylık takvim; tıklayınca tam Takvim paneli açılır |

---

### 🗂️ Overview (Mission Control)
- 10 workspace'in tüm pencereleri tek ekranda grid görünümü
- Canlı pencere önizlemesi (`ScreencopyView`)
- Sürükle-bırak ile pencere taşıma
- Hover animasyonu, aktif workspace vurgusu
- Boş workspace gizleme seçeneği
- Sağ tık bağlam menüsü (Taşı, Kapat)
- Klavye kısayolları: `[1–0]` workspace seç · `[Enter]` geç · `[Esc]` kapat · `[Drag]` taşı
- **Gerçek yuvarlak köşeler** — `OpacityMask` ile wallpaper da dahil tüm içerik kırpılır

---

### 🔔 Bildirimler
- **Bildirim Popup'ları** — urgency renkli şerit (düşük/normal/kritik), uygulama adı rozeti, hızlı sessize al
- **Bildirim Merkezi** — geçmiş, canlı arama çubuğu, uygulama filtre pill'leri, toplu temizle
- **DND (Rahatsız Etme)** — bar zilinden sağ tık veya ayarlardan; kritik bildirimlere izin ver seçeneği
- **Ses Efektleri** — bildirim tipine göre `pw-play` / `paplay` ile sistem sesi çalma
- **Uygulama Sessize Alma & Engelleme** — uygulama bazlı sessize alma veya tamamen engelleme

---

### 🚀 Başlatıcı, Araçlar ve Yöneticiler
- **Uygulama Başlatıcı (Launcher)** — uygulama arama, hesap makinesi & URL desteği, tam klavye navigasyonu
- **Ses Mikseri (Audio Mixer)** — aktif ses akışları için ayrı ayrı ses seviyesi ve giriş/çıkış cihazı seçimi
- **Pano Yöneticisi (Clipboard)** — pano geçmişi, sabitleme (pin) ve tek tık ile yapıştırma
- **Ağ & Bluetooth Yöneticisi** — Wi-Fi ağları ve Bluetooth cihazları için bağlan/ayır arayüzü
- **OSD (On-Screen Display)** — ses, parlaklık ve mikrofon değişiminde animasyonlu gösterge
- **Alt-Tab Geçiş** — görsel pencere geçişi (`Alt+Tab` / `Alt+Shift+Tab`)
- **Keybind Görüntüleyici & Düzenleyici** — `hyprctl binds -j` üzerinden canlı kısayolları okuma ve Ayarlar içinden düzenleme (`hypr/scripts/manage-keybinds.py`)
- **Ekran Görüntüsü** — tam ekran, seçili alan ve aktif pencere yakalama (`hypr/scripts/screenshot.sh`); `~/Pictures/Screenshots/` dizinine kaydeder, panoya kopyalar ve bildirim gösterir
- **Duvar Kağıdı Seçici** — küçük resim önizlemeli seçici, `swww` / `awww` geçiş animasyonları (`outer`, `fade`, `wipe` vb.) ve otomatik tema rengi çıkarma
- **Hava Durumu & Sistem Monitörü Panelleri** — günlük tahmin ve canlı CPU/RAM/Disk/GPU/süreç istatistikleri

---

### ⚡ Performans (Lazy Loading)
Ağır paneller ve overlay'ler (`Overview`, `Settings`, `Launcher`, `Keybinds`, `ControlCenter`, `NowPlaying`, `Scratchpad` vb.) `Loader` ile yalnızca ilk açılışta belleğe yüklenir; açılış hızı artar, boşta bellek kullanımı düşer.

---

### ⚙️ Ayarlar Paneli
Kapsamlı görsel ayar arayüzü. Tüm ayarlar `settings.json` dosyasına otomatik olarak kaydedilir.

| Sekme | Ayarlar |
|---|---|
| **Görünüm** | Dinamik tema, accent rengi, arka plan rengi, bar yüksekliği/opaklığı/elemanları, açılır panel stili (bar'a yapışık / yüzen) ve bar boşluğu, GUI ölçeği (%70–%160) |
| **Masaüstü** | Widget aç/kapat, kart stili (`card` / `glass` / `minimal`) ve kart şeffaflığı (`%20–100`), köşe konumları, saat stili, duvar kağıdı dizini ve geçiş efektleri |
| **Saat & Tarih** | 12/24 saat, saniye, tarih formatı, haftanın başlangıcı, saat dilimi & NTP |
| **Ekranlar** | Monitör yerleşim önizlemesi, etkinleştirme/devre dışı bırakma, çözünürlük/yenileme hızı, konum, ölçek ve döndürme (`hypr/scripts/manage-monitors.py`) |
| **Güç ve Uyku** | `hypridle` durumu, uykudan önce kilit, otomatik kilit, DPMS ekran kapatma ve otomatik uyku süreleri (`hypr/scripts/manage-idle.py`) |
| **Overview** | Workspace sayısı, sütun sayısı, canlı önizleme, boş gizle |
| **Bildirimler** | Süre, geçmiş limiti, DND, kritik izni, ses efektleri, sessize alınan & engellenen uygulamalar |
| **Kısayollar** | Hyprland kısayollarını görüntüleme ve düzenleme |
| **Genel** | Dil (TR/EN), popup animasyonları, **Güvenlik ve Açılış** (`lockOnStart`), yoklama aralıkları, hava durumu konumu |

---

## 📂 Proje Yapısı

```text
quickshell-config/
├── shell.qml                   # Ana giriş noktası (LazyMod loader ile)
├── install.sh                  # Otomatik, idempotent kurulum ve sağlık kontrolü scripti
├── settings.json               # Kalıcı ayarlar
├── hyprland-quickshell.desktop # Wayland oturum giriş dosyası
├── assets/                     # Tanıtım videosu ve README önizleme görseli
│   ├── showcase.mp4            # 1080p masaüstü tanıtım kaydı
│   └── showcase-preview.png    # README için önizleme karesi
├── config/
│   └── Colors.qml              # Renk paleti (dinamik tema desteği)
├── hypr/                       # Hyprland yapılandırması ve yardımcı scriptler
│   ├── hyprland-quickshell.lua # Ana Hyprland 0.57+ Lua yapılandırması
│   ├── hyprland-quickshell.conf# Klasik .conf yedeği
│   ├── hypridle.conf           # Boşta kilit, DPMS kapatma ve uyku kuralları
│   ├── hyprlock.conf           # Hyprlock yedek yapılandırması
│   └── scripts/
│       ├── screenshot.sh       # Tam ekran / alan / pencere ekran görüntüsü
│       ├── toggle-float.sh     # Uygulama bazlı akıllı float pencere geçişi
│       ├── manage-keybinds.py  # Kısayol okuma ve düzenleme aracı
│       ├── manage-monitors.py  # Monitör yerleşimi okuma/yazma aracı (Lua + .conf)
│       ├── manage-idle.py      # Hypridle süreleri okuma/yazma aracı
│       ├── extract-colors.sh   # Duvar kağıdından renk çıkarma (ImageMagick)
│       ├── make-wallpaper-thumbs.sh # Küçük resim üretici
│       └── hyprlock-status.sh  # Kilit ekranı durum scripti
├── sddm/
│   └── quickshell-glass/       # Özel Qt6 glassmorphic SDDM giriş teması
│       ├── Main.qml            # Tema arayüzü
│       ├── theme.conf          # Renkler, duvar kağıdı, dil ve blur ayarları
│       ├── metadata.desktop    # Tema tanımı (QtVersion=6)
│       └── backgrounds/        # Varsayılan arka plan görseli
├── scripts/
│   ├── install-sddm-theme.sh   # SDDM teması kurulum, önizleme ve geri alma scripti
│   └── setup-tty-autologin.sh  # İsteğe bağlı SDDM -> TTY1 otomatik giriş kurulumu
├── services/                   # Singleton servisler & state yönetimi
│   ├── SettingsState.qml       # Tüm ayarlar, GUI ölçeği, persist
│   ├── LockState.qml           # PAM kilit ekranı & açılış kilidi mantığı
│   ├── NotificationService.qml # DND, ses efektleri, engelleme/sessize alma
│   ├── WallpaperService.qml    # Duvar kağıdı yönetimi (swww / awww)
│   ├── DynamicTheme.qml        # Otomatik renk çıkarma & foot/hyprlock senkronu
│   ├── SystemInfo.qml          # CPU/RAM/Disk/GPU polling
│   ├── WeatherState.qml        # Hava durumu API (wttr.in)
│   ├── TimeSettings.qml        # Saat dilimi & NTP yönetimi
│   ├── AudioMixerState.qml     # Ses mikseri state
│   ├── AudioDeviceListState.qml# Ses cihazları
│   ├── BluetoothStatus.qml     # Bluetooth state
│   ├── BluetoothListState.qml  # Bluetooth cihaz listesi
│   ├── NetworkState.qml        # Ağ state
│   ├── ClipboardState.qml      # Pano & sabitlenmiş öğeler
│   ├── KeybindsState.qml       # Keybind listesi state
│   ├── ScratchpadState.qml     # Hyprland special workspace takibi
│   ├── PopupManager.qml        # Tek aktif açılır panel koordinatörü
│   ├── I18n.qml                # Çoklu dil (TR/EN)
│   └── ...                     # Diğer UI state singleton'ları
└── modules/                    # UI modülleri
    ├── bar/                    # Top bar elemanları
    ├── lockscreen/             # PAM kilit ekranı & IPC
    ├── controlcenter/          # Birleşik Kontrol Merkezi
    ├── media/                  # Şimdi Çalıyor kartı
    ├── scratchpad/             # Görsel scratchpad çekmecesi
    ├── deskwidgets/            # Masaüstü widgetları (DeskCard, Sparkline, Clock, System, Media, Weather, Calendar)
    ├── overview/               # Mission Control görünümü
    ├── notifications/          # Bildirim popup, merkez & daemon
    ├── settings/               # Ayarlar paneli
    ├── sysmon/                 # Sistem monitörü paneli
    ├── launcher/               # Uygulama başlatıcı
    ├── audio/                  # Ses cihaz listesi
    ├── mixer/                  # Ses mikseri
    ├── bluetooth/              # Bluetooth yöneticisi
    ├── network/                # Ağ yöneticisi
    ├── clipboard/              # Pano yöneticisi
    ├── wallpaper/              # Duvar kağıdı seçici
    ├── weather/                # Hava durumu paneli
    ├── calendar/               # Takvim
    ├── osd/                    # On-Screen Display
    ├── alttab/                 # Alt-Tab geçişi
    ├── keybinds/               # Keybind görüntüleyici
    ├── powermenu/              # Güç menüsü
    └── common/
        ├── BarPopupSurface.qml # Bar'a yapışık / yüzen popup yüzeyi
        └── PopupFx.qml         # Paylaşımlı popup animasyonu
```

---

## 🚀 Kurulum

### Gereksinimler

```bash
# Çekirdek
hyprland quickshell hypridle swww (veya awww) foot thunar

# Araçlar & Servisler
wl-clipboard cliphist grim slurp brightnessctl curl jq imagemagick python3
network-manager network-manager-gnome bluez blueman
pipewire pipewire-pulse wireplumber pulseaudio-utils playerctl qt5ct
sound-theme-freedesktop xdg-desktop-portal-hyprland

# Qt6 QML Modülleri & Fontlar
# Qt5Compat.GraphicalEffects, Qt.labs.folderlistmodel, JetBrainsMono Nerd Font
```

### Otomatik Kurulum (`install.sh`)

**Debian / Ubuntu** (`apt`) ve **Arch Linux** (`pacman` + `yay`/`paru`) destekler. Aynı cihazda defalarca güvenle çalıştırılabilir (tarihli yedek alır; `settings.json` ve `pinned_clipboard.json` dosyalarını korur):

```bash
# 1. Repoyu klonla
git clone https://github.com/b1laldygn/quickshell-config.git ~/.config/quickshell/myconfig
cd ~/.config/quickshell/myconfig

# 2. Kurulum scriptini çalıştır
./install.sh

# Faydalı parametreler:
./install.sh -y                              # Paket/.desktop/font onaylarını otomatik ver
./install.sh --copy                          # Symlink yerine dosyaları kopyala
./install.sh --sddm-theme                    # Özel 'quickshell-glass' SDDM temasını kur
./install.sh --skip-sddm                     # SDDM tema kurulumunu atla
./install.sh --tty-autologin                 # SDDM yerine TTY1 otomatik giriş + kilit ekranı kur
./install.sh --check-only --skip-packages    # Sadece bağımlılık ve QML kontrolü yap
./scripts/install-sddm-theme.sh --preview    # SDDM temasını sudo olmadan test penceresinde önizle

# 3. Quickshell'i başlat veya yenile
quickshell -c myconfig
# veya
qs reload
```

---

## ⌨️ Varsayılan Kısayollar

> `hypr/hyprland-quickshell.lua` içinde tanımlıdır (**Ayarlar → Kısayollar** üzerinden düzenlenebilir).

| Kısayol | Eylem |
|---|---|
| `Super + T` | Terminal aç (`foot`) |
| `Super + E` | Dosya yöneticisi (`thunar`) |
| `Super + D` | Uygulama başlatıcı |
| `Super + A` | Overview (Mission Control) aç/kapat |
| `Alt + Tab` | Alt-Tab pencere geçişi |
| `Super + L` | Ekranı kilitle |
| `Super + S` | Ekran görüntüsü (Tam ekran) |
| `Super + Shift + S` | Ekran görüntüsü (Seçili alan) |
| `Super + Ctrl + S` | Ekran görüntüsü (Aktif pencere) |
| `Super + V` | Pano yöneticisi |
| `Super + W` | Duvar kağıdı seçici |
| `Super + .` | Keybind görüntüleyici |
| `Super + ,` | Ayarlar paneli |
| `Super + Esc` | Güç menüsü |
| `Super + Space` | Pencereyi yüzdür (Floating) |
| `Super + F` | Tam ekran |
| `Super + Q` | Aktif pencereyi kapat |

---

## 📄 Lisans

MIT Lisansı — dilediğiniz gibi kullanın, fork edin ve katkı ekleyin.
