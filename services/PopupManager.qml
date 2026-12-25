// services/PopupManager.qml
pragma Singleton
import QtQuick
import "root:/services"

QtObject {
    // keep: açık kalacak panelin adı (network, audio, bluetooth, sysmon, weather, calendar,
    //       scratchpad, nowplaying, controlcenter, mixer, notifications)
    function closeAllExcept(keep) {
        if (keep !== "network") NetworkState.visible = false
        if (keep !== "audio") AudioDeviceListState.visible = false
        if (keep !== "bluetooth") BluetoothListState.visible = false
        if (keep !== "sysmon") SystemInfo.panelVisible = false
        if (keep !== "weather") WeatherPanelState.visible = false
        if (keep !== "calendar") CalendarState.visible = false
        if (keep !== "scratchpad") ScratchpadState.visible = false
        if (keep !== "nowplaying") NowPlayingState.visible = false
        if (keep !== "controlcenter") ControlCenterState.visible = false
        if (keep !== "mixer") AudioMixerState.visible = false
        if (keep !== "notifications") NotificationService.centerVisible = false
    }
}
