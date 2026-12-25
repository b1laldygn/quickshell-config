// modules/bar/Clock.qml
import QtQuick
import "root:/config"
import "root:/services"

Rectangle {
    id: root

    property date now: new Date()
    property real maxW: 0

    implicitWidth: Math.max(maxW, clockText.implicitWidth) + Math.round(16 * SettingsState.scaleFactor)
    implicitHeight: clockText.implicitHeight + Math.round(8 * SettingsState.scaleFactor)
    radius: Math.round(8 * SettingsState.scaleFactor)
    color: hoverArea.containsMouse || CalendarState.visible ? Colors.hover : "transparent"
    Behavior on color { ColorAnimation { duration: 140 } }

    scale: hoverArea.pressed ? 0.95 : 1.0
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

    Text {
        id: clockText
        anchors.centerIn: parent
        text: TimeFormat.full(root.now, SettingsState.barClockSeconds)
        color: Colors.foreground
        font.pixelSize: Math.round(13 * SettingsState.scaleFactor)
        onImplicitWidthChanged: if (implicitWidth > root.maxW) root.maxW = implicitWidth
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            PopupManager.closeAllExcept("calendar")
            CalendarState.toggle()
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }
}
