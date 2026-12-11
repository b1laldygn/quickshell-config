// modules/bar/ControlCenterButton.qml
import QtQuick
import "root:/config"
import "root:/services"

Rectangle {
    id: root
    readonly property real s: SettingsState.scaleFactor

    implicitWidth: Math.round(26 * s)
    implicitHeight: Math.round(26 * s)
    radius: Math.round(6 * s)
    color: hoverArea.containsMouse || ControlCenterState.visible ? Colors.hover : "transparent"
    Behavior on color { ColorAnimation { duration: 120 } }

    Text {
        anchors.centerIn: parent
        text: "󰕮"
        color: ControlCenterState.visible ? Colors.accent : Colors.foreground
        font.pixelSize: Math.round(14 * root.s)
        font.family: "JetBrainsMono Nerd Font"
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            const pos = root.mapToItem(null, root.width / 2, root.height)
            ControlCenterState.anchorX = pos.x
            NetworkState.visible = false
            AudioDeviceListState.visible = false
            BluetoothListState.visible = false
            SystemInfo.panelVisible = false
            WeatherPanelState.visible = false
            CalendarState.visible = false
            ScratchpadState.visible = false
            NowPlayingState.visible = false
            NotificationService.centerVisible = false
            ControlCenterState.toggle()
        }
    }
}
