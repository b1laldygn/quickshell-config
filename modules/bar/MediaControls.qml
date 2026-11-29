// modules/bar/MediaControls.qml
import QtQuick
import Quickshell.Services.Mpris
import "root:/config"
import "root:/services"

Rectangle {
    id: root
    readonly property real s: SettingsState.scaleFactor

    property var activePlayer: {
        const players = Mpris.players.values
        if (players.length === 0) return null
        const playing = players.find(p => p.isPlaying)
        return playing || players[0]
    }

    property bool hasPlayer: activePlayer !== null

    visible: hasPlayer
    implicitWidth: Math.round(26 * s)
    implicitHeight: Math.round(26 * s)
    radius: Math.round(6 * s)
    color: hoverArea.containsMouse || NowPlayingState.visible ? Colors.hover : "transparent"

    Behavior on color { ColorAnimation { duration: 120 } }

    function openNowPlaying() {
        const pos = root.mapToItem(null, root.width / 2, root.height)
        NowPlayingState.anchorX = pos.x
        NetworkState.visible = false
        AudioDeviceListState.visible = false
        BluetoothListState.visible = false
        SystemInfo.panelVisible = false
        WeatherPanelState.visible = false
        CalendarState.visible = false
        ScratchpadState.visible = false
        ControlCenterState.visible = false
        NowPlayingState.toggle()
    }

    Text {
        anchors.centerIn: parent
        text: "󰝚"
        color: NowPlayingState.visible ? Colors.accent : Colors.foreground
        font.pixelSize: Math.round(14 * root.s)
        font.family: "JetBrainsMono Nerd Font"
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                root.openNowPlaying()
            } else {
                root.activePlayer?.togglePlaying()
            }
        }
    }
}
