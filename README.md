# 🖥️ Hyprland & Quickshell Dotfiles

Personal Linux dotfiles featuring a custom-built **Quickshell** desktop shell and a modular **Hyprland** (0.57+ Lua & `.conf`) window manager configuration.

> 🇹🇷 Türkçe dokümantasyon için: [README.tr.md](README.tr.md)

---

## 🎬 Showcase

[![Quickshell Desktop Showcase](assets/showcase-preview.png)](assets/showcase.mp4)

> 🎥 **[Watch the full showcase video (`assets/showcase.mp4`, 1080p, 89s)](assets/showcase.mp4)** — Upgraded desktop widgets, bar-attached popups, Control Center, Overview, Launcher, dynamic wallpaper theming, card styles (`card` / `glass` / `minimal`), Displays, Power & Sleep, Clipboard, Keybinds, and Power Menu.

---

## ✨ Features

### 🔧 Top Bar
- **Workspace Indicator** — active, occupied and empty workspaces visually differentiated
- **System Monitor** — real-time CPU / RAM / Disk / GPU usage; click icon → detail panel
- **Media Controls** — MPRIS indicator; click to open the **Now Playing** popover with cover art, seekable progress bar, and multi-player switching
- **Control Center** — unified quick-settings menu (Wi-Fi, Bluetooth, DND, Notification Sounds, Volume/Brightness sliders, mini player, and quick actions)
- **Scratchpad Drawer** — top-right visual drawer listing windows hidden in Hyprland `special:*` workspaces; click to restore, right-click bar icon to stash active window
- **Weather Widget** — current weather and temperature; click for a detailed panel
- **Battery Indicator** — charge percentage and status icon
- **Notification Bell** — unread notification count; right-click to toggle Do Not Disturb
- **System Tray** — icons for background applications
- **Clock** — 12/24-hour format, optional seconds display, configurable height & opacity
- **Quick Toggles** — Audio, Bluetooth, Network, Clipboard, Wallpaper picker
- **Unified Popup System** — choose between **bar-attached** (`BarPopupSurface` with smooth fillets) or **floating** popups with customizable bar gap, coordinated by `PopupManager` so only one popup stays open at a time

---

### 🔒 Lock Screen & Idle Management
- **Built-in PAM Lock Screen** — Quickshell lock overlay (`Quickshell.Services.Pam`) with Caps Lock warning and smooth unlock animation
- **Startup Lock Toggle** — enable or disable asking for a password on session startup from **Settings → General → Security & Startup** (`lockOnStart`)
- **Hypridle Integration** — automatic lock at 5 min, display off (`DPMS off`, compatible with Hyprland 0.57+ Lua `hl.dsp.dpms`) at 5.5 min, and system suspend at 15 min
- **Optional TTY1 Autologin** — `scripts/setup-tty-autologin.sh` (or `./install.sh --tty-autologin`) replaces SDDM with TTY1 autologin + immediate lock screen on boot
- **Custom Qt6 SDDM Login Theme (`quickshell-glass`)** — Glassmorphic login screen with clock/date, session picker, keyboard layout switcher, and Caps Lock warning (`./install.sh --sddm-theme` or `./scripts/install-sddm-theme.sh`)

---

### 🖱️ Desktop Widgets
All widgets scale automatically with the **GUI scale factor** and share the same `DeskCard` styling system (`card` / `glass` / `minimal` styles and `20%–100%` opacity). Corner position is configurable per widget, and clicking a card opens its corresponding full panel.

| Widget | Description |
|---|---|
| **DeskCard** | Shared card container with 3 styles (`card` / `glass` / `minimal`), adjustable opacity (`20%–100%`), subtle top accent bar, hover feedback, and clickable panel shortcuts |
| **DesktopWidgets (Weather)** | City, current conditions, daily high/low (`↑/↓`), feels like / humidity / wind, and a 4-slot upcoming hourly forecast strip; click to open the Weather panel |
| **ClockWidget** | Analog (60-tick dial + smooth sweep second hand) or digital clock built on `DeskCard` |
| **SystemWidget** | Live CPU & RAM usage bars with `Sparkline` history graphs, CPU temperature badge, Disk usage & uptime; click to open the System Monitor panel |
| **MediaWidget** | Rounded album cover (`OpacityMask`), player badge, drag-seekable progress bar with elapsed/total time, and hover-reactive circular controls; click to open the Now Playing panel |
| **CalendarWidget** | Interactive monthly view with previous/next month navigation and "Today" reset shortcut; click to open the full Calendar panel |

---

### 🗂️ Overview (Mission Control)
- Grid view of all windows across up to 10 workspaces
- Live window previews via `ScreencopyView`
- Drag & drop window movement between workspaces
- Hover animations, active workspace highlight
- Option to hide empty workspaces
- Right-click context menu (Move, Close)
- Keyboard shortcuts: `[1–0]` select workspace · `[Enter]` switch · `[Esc]` close · `[Drag]` move
- **True rounded corners** — wallpaper and all content clipped via `OpacityMask`

---

### 🔔 Notifications
- **Popup Notifications** — urgency color strip (low / normal / critical), app name badge, quick mute button
- **Notification Center** — history, live search bar, per-app filter pills, bulk clear
- **Do Not Disturb (DND)** — toggle from the bell icon (right-click) or Settings; allow critical override
- **Sound Effects** — system sounds played via `pw-play` / `paplay` based on notification type
- **App Muting & Blocking** — silence or completely block notifications per app

---

### 🚀 Launcher, Tools & Managers
- **App Launcher** — search & launch installed applications, calculator & URL support, full keyboard navigation
- **Audio Mixer** — per-stream volume control and input/output device selection
- **Clipboard Manager** — clipboard history with pinned items and one-click paste
- **Network Manager** — Wi-Fi network list, connect / disconnect
- **Bluetooth Manager** — paired and discovered devices, connect / disconnect
- **OSD (On-Screen Display)** — animated volume, brightness, and microphone overlays
- **Alt-Tab Switcher** — visual window switcher (`Alt+Tab` / `Alt+Shift+Tab`)
- **Keybind Viewer & Editor** — live bindings from `hyprctl binds -j` and editable bindings in Settings (`hypr/scripts/manage-keybinds.py`)
- **Screenshots** — full screen, region, and active window capture (`hypr/scripts/screenshot.sh`) saved to `~/Pictures/Screenshots/` and copied to clipboard
- **Wallpaper Picker** — thumbnail previews with `swww` / `awww` transition animations (`outer`, `fade`, `wipe`, etc.) and dynamic color extraction
- **Weather & System Monitor Panels** — detailed forecast and live CPU/RAM/Disk/GPU/Process stats

---

### ⚡ Performance (Lazy Loading)
Heavy overlays and popovers (`Overview`, `Settings`, `Launcher`, `Keybinds`, `ControlCenter`, `NowPlaying`, `Scratchpad`, etc.) are lazy-loaded on first open via `Loader`, keeping startup fast and idle memory low.

---

### ⚙️ Settings Panel
Full visual settings UI. All settings are automatically persisted to `settings.json`.

| Tab | Settings |
|---|---|
| **Appearance** | Dynamic theme, accent color, background color, bar height/opacity/elements, popup style (bar-attached / floating) & bar gap, GUI scale (70%–160%) |
| **Desktop** | Enable/disable widgets, card style (`card` / `glass` / `minimal`) & card opacity (`20%–100%`), corner positions, clock style, wallpaper directory & transitions |
| **Date & Time** | 12/24 h, seconds, date format, week start day, timezone & NTP |
| **Displays** | Monitor layout preview, enable/disable, resolution/refresh rate, position, scale, and rotation (`hypr/scripts/manage-monitors.py`) |
| **Power & Sleep** | `hypridle` status, lock before sleep, auto-lock, DPMS screen-off, and auto-suspend timeouts (`hypr/scripts/manage-idle.py`) |
| **Overview** | Workspace count, columns, live preview, hide empty |
| **Notifications** | Timeout, history limit, DND, critical override, sound effects, muted & blocked apps |
| **Shortcuts** | View and edit Hyprland keybindings |
| **General** | Language (TR/EN), popup animations, **Security & Startup** (`lockOnStart`), polling intervals, weather location |

---

## 📂 Project Structure

```text
quickshell-config/
├── shell.qml                   # Main entry point (with LazyMod loader)
├── install.sh                  # Automated idempotent setup & health-check script
├── settings.json               # Persisted settings
├── hyprland-quickshell.desktop # Wayland session desktop entry
├── assets/                     # Showcase video & README preview image
│   ├── showcase.mp4            # Full 1080p desktop showcase recording
│   └── showcase-preview.png    # Poster thumbnail for README
├── config/
│   └── Colors.qml              # Color palette (dynamic theme support)
├── hypr/                       # Hyprland configuration & helper scripts
│   ├── hyprland-quickshell.lua # Primary Hyprland 0.57+ Lua configuration
│   ├── hyprland-quickshell.conf# Classic .conf fallback
│   ├── hypridle.conf           # Idle lock, DPMS off & suspend rules
│   ├── hyprlock.conf           # Hyprlock fallback configuration
│   └── scripts/
│       ├── screenshot.sh       # Full / region / window screenshot helper
│       ├── toggle-float.sh     # Smart per-app floating window toggle
│       ├── manage-keybinds.py  # Keybind parser & editor backend
│       ├── manage-monitors.py  # Monitor layout reader & writer (Lua + .conf)
│       ├── manage-idle.py      # Hypridle timeout reader & writer
│       ├── extract-colors.sh   # Wallpaper color extractor (ImageMagick)
│       ├── make-wallpaper-thumbs.sh # Thumbnail generator
│       └── hyprlock-status.sh  # Lockscreen status helper
├── sddm/
│   └── quickshell-glass/       # Custom Qt6 glassmorphic SDDM login theme
│       ├── Main.qml            # Theme UI
│       ├── theme.conf          # Colors, wallpaper, locale & blur settings
│       ├── metadata.desktop    # Theme metadata (QtVersion=6)
│       └── backgrounds/        # Default wallpaper asset
├── scripts/
│   ├── install-sddm-theme.sh   # SDDM theme installer, preview & revert helper
│   └── setup-tty-autologin.sh  # Optional SDDM -> TTY1 autologin setup
├── services/                   # Singleton services & state management
│   ├── SettingsState.qml       # All settings, GUI scale, persistence
│   ├── LockState.qml           # PAM lock screen & startup lock logic
│   ├── NotificationService.qml # DND, sound effects, mute/block logic
│   ├── WallpaperService.qml    # Wallpaper management (swww / awww)
│   ├── DynamicTheme.qml        # Auto color extraction & foot/hyprlock sync
│   ├── SystemInfo.qml          # CPU/RAM/Disk/GPU polling
│   ├── WeatherState.qml        # Weather API (wttr.in)
│   ├── TimeSettings.qml        # Timezone & NTP management
│   ├── AudioMixerState.qml     # Audio mixer state
│   ├── AudioDeviceListState.qml# Audio devices
│   ├── BluetoothStatus.qml     # Bluetooth state
│   ├── BluetoothListState.qml  # Bluetooth device list
│   ├── NetworkState.qml        # Network state
│   ├── ClipboardState.qml      # Clipboard & pinned items state
│   ├── KeybindsState.qml       # Keybind list state
│   ├── ScratchpadState.qml     # Hyprland special workspace tracking
│   ├── PopupManager.qml        # Single-active-popup coordinator
│   ├── I18n.qml                # Internationalization (TR/EN)
│   └── ...                     # Additional UI state singletons
└── modules/                    # UI modules
    ├── bar/                    # Top bar components
    ├── lockscreen/             # PAM lock screen overlay & IPC
    ├── controlcenter/          # Unified Control Center
    ├── media/                  # Now Playing popover
    ├── scratchpad/             # Visual scratchpad drawer
    ├── deskwidgets/            # Desktop widgets (DeskCard, Sparkline, Clock, System, Media, Weather, Calendar)
    ├── overview/               # Mission Control view
    ├── notifications/          # Notification popups, center & daemon
    ├── settings/               # Settings panel
    ├── sysmon/                 # System monitor panel
    ├── launcher/               # App launcher
    ├── audio/                  # Audio device list
    ├── mixer/                  # Audio mixer
    ├── bluetooth/              # Bluetooth manager
    ├── network/                # Network manager
    ├── clipboard/              # Clipboard manager
    ├── wallpaper/              # Wallpaper picker
    ├── weather/                # Weather panel
    ├── calendar/               # Calendar
    ├── osd/                    # On-Screen Display
    ├── alttab/                 # Alt-Tab switcher
    ├── keybinds/               # Keybind viewer
    ├── powermenu/              # Power menu
    └── common/
        ├── BarPopupSurface.qml # Bar-attached fillet / floating popup surface
        └── PopupFx.qml         # Shared popup animation component
```

---

## 🚀 Getting Started

### Prerequisites

```bash
# Core
hyprland quickshell hypridle swww (or awww) foot thunar

# Utilities & Backends
wl-clipboard cliphist grim slurp brightnessctl curl jq imagemagick python3
network-manager network-manager-gnome bluez blueman
pipewire pipewire-pulse wireplumber pulseaudio-utils playerctl qt5ct
sound-theme-freedesktop xdg-desktop-portal-hyprland

# Qt6 QML Modules & Fonts
# Qt5Compat.GraphicalEffects, Qt.labs.folderlistmodel, JetBrainsMono Nerd Font
```

### Automated Installation (`install.sh`)

Supports **Debian / Ubuntu** (`apt`) and **Arch Linux** (`pacman` + `yay`/`paru`). Safe to run repeatedly on the same machine (creates timestamped backups and preserves `settings.json` & `pinned_clipboard.json`):

```bash
# 1. Clone the repository
git clone https://github.com/b1laldygn/quickshell-config.git ~/.config/quickshell/myconfig
cd ~/.config/quickshell/myconfig

# 2. Run the setup script
./install.sh

# Useful flags:
./install.sh -y                              # Auto-confirm package/desktop/font prompts
./install.sh --copy                          # Copy files instead of symlinking
./install.sh --sddm-theme                    # Install the custom 'quickshell-glass' SDDM theme
./install.sh --skip-sddm                     # Skip SDDM theme installation
./install.sh --tty-autologin                 # Replace SDDM with TTY1 autologin + lock screen
./install.sh --check-only --skip-packages    # Verify dependencies & QML syntax only
./scripts/install-sddm-theme.sh --preview    # Preview the SDDM theme without sudo

# 3. Launch or reload Quickshell
quickshell -c myconfig
# or
qs reload
```

---

## ⌨️ Default Keybindings

> Defined in `hypr/hyprland-quickshell.lua` (editable via **Settings → Shortcuts**).

| Shortcut | Action |
|---|---|
| `Super + T` | Open terminal (`foot`) |
| `Super + E` | Open file manager (`thunar`) |
| `Super + D` | App launcher |
| `Super + A` | Toggle Overview (Mission Control) |
| `Alt + Tab` | Alt-Tab window switcher |
| `Super + L` | Lock screen |
| `Super + S` | Screenshot (Full screen) |
| `Super + Shift + S` | Screenshot (Region) |
| `Super + Ctrl + S` | Screenshot (Active window) |
| `Super + V` | Clipboard manager |
| `Super + W` | Wallpaper picker |
| `Super + .` | Keybind viewer |
| `Super + ,` | Settings panel |
| `Super + Esc` | Power menu |
| `Super + Space` | Toggle floating window |
| `Super + F` | Toggle fullscreen |
| `Super + Q` | Close active window |

---

## 📄 License

Distributed under the MIT License. Use, fork, and contribute freely.
