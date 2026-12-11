//@ pragma UseQApplication
import Quickshell
import QtQuick
import "root:/modules/bar"
import "root:/modules/notifications"
import "root:/modules/osd"
import "root:/modules/overview"
import "root:/modules/clipboard"
import "root:/services"
import "root:/modules/launcher"
import "root:/modules/powermenu"
import "root:/modules/network"
import "root:/modules/bluetooth"
import "root:/modules/audio"
import "root:/modules/keybinds"
import "root:/modules/mixer"
import "root:/modules/alttab"
import "root:/modules/deskwidgets"
import "root:/modules/settings"
import "root:/modules/scratchpad"
import "root:/modules/controlcenter"
import "root:/modules/wallpaper"
import "root:/modules/lockscreen"

ShellRoot {
    // İlk açılışa kadar ağır PanelWindow modüllerini belleğe yüklemeyen tembel yükleyici
    component LazyMod: Loader {
        property bool trigger: false
        property bool _loaded: false
        onTriggerChanged: if (trigger) _loaded = true
        active: _loaded
    }

    // ── Her zaman aktif temel bileşenler ────────────────────────────────────
    Bar {}
    NotificationDaemon {}
    Osd {}
    LockScreen {}
    DesktopWidgets {}
    ClockWidget {}
    SystemWidget {}
    MediaWidget {}
    CalendarWidget {}

    // ── IPC handler'lar (kısayollar her zaman çalışsın) ─────────────────────
    WallpaperIpc {}
    OverviewIpc {}
    ClipboardIpc {}
    LauncherIpc {}
    PowerMenuIpc {}
    NetworkIpc {}
    BluetoothIpc {}
    AudioDeviceIpc {}
    KeybindsIpc {}
    MixerIpc {}
    AltTabIpc {}
    SettingsIpc {}
    ScratchpadIpc {}
    ControlCenterIpc {}
    LockIpc {}

    // ── Lazy-loaded açılır paneller ve overlay'ler ─────────────────────────
    LazyMod { trigger: NotificationService.centerVisible; source: "root:/modules/notifications/NotificationCenter.qml" }
    LazyMod { trigger: WallpaperPickerState.visible; source: "root:/modules/wallpaper/WallpaperPicker.qml" }
    LazyMod { trigger: OverviewState.visible; source: "root:/modules/overview/Overview.qml" }
    LazyMod { trigger: ClipboardState.visible; source: "root:/modules/clipboard/ClipboardPicker.qml" }
    LazyMod { trigger: LauncherState.visible; source: "root:/modules/launcher/Launcher.qml" }
    LazyMod { trigger: PowerMenuState.visible; source: "root:/modules/powermenu/PowerMenu.qml" }
    LazyMod { trigger: NetworkState.visible; source: "root:/modules/network/NetworkList.qml" }
    LazyMod { trigger: BluetoothListState.visible; source: "root:/modules/bluetooth/BluetoothList.qml" }
    LazyMod { trigger: AudioDeviceListState.visible; source: "root:/modules/audio/AudioDeviceList.qml" }
    LazyMod { trigger: SystemInfo.panelVisible; source: "root:/modules/sysmon/SystemMonitorPanel.qml" }
    LazyMod { trigger: CalendarState.visible; source: "root:/modules/calendar/Calendar.qml" }
    LazyMod { trigger: KeybindsState.visible; source: "root:/modules/keybinds/KeybindsOverlay.qml" }
    LazyMod { trigger: AudioMixerState.visible; source: "root:/modules/mixer/AudioMixer.qml" }
    LazyMod { trigger: AltTabState.isOpen; source: "root:/modules/alttab/AltTabOverlay.qml" }
    LazyMod { trigger: WeatherPanelState.visible; source: "root:/modules/weather/WeatherPanel.qml" }
    LazyMod { trigger: SettingsState.settingsVisible; source: "root:/modules/settings/Settings.qml" }
    LazyMod { trigger: ScratchpadState.visible; source: "root:/modules/scratchpad/ScratchpadDrawer.qml" }
    LazyMod { trigger: ControlCenterState.visible; source: "root:/modules/controlcenter/ControlCenter.qml" }
    LazyMod { trigger: NowPlayingState.visible; source: "root:/modules/media/NowPlayingPanel.qml" }

    Timer {
        interval: 1500
        running: true
        repeat: false
        onTriggered: WallpaperService.restoreLastWallpaper()
    }
}
