import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "root:/config"

RowLayout {
    id: root
    property string screenName: ""
    spacing: 6

    // Bu monitördeki en yüksek dolu / odaklı çalışma alanına göre dinamik sayı (5-10)
    readonly property int wsCount: {
        let maxId = 5
        const vals = Hyprland.workspaces.values
        for (let i = 0; i < vals.length; i++) {
            const w = vals[i]
            if (w.id > 0 && w.lastIpcObject?.monitor === root.screenName) maxId = Math.max(maxId, w.id)
        }
        const fw = Hyprland.focusedWorkspace
        if (fw && fw.id > 0 && fw.lastIpcObject?.monitor === root.screenName) maxId = Math.max(maxId, fw.id)
        return Math.min(10, maxId)
    }

    Repeater {
        model: root.wsCount

        Rectangle {
            id: wsButton
            property int wsId: index + 1
            property bool hovered: false

            property bool isOccupied: {
                const ws = Hyprland.workspaces.values.find(
                    w => w.id === wsId && w.lastIpcObject?.monitor === root.screenName
                )
                return ws !== undefined
            }

            property bool isActive: {
                const fw = Hyprland.focusedWorkspace
                return fw?.id === wsId && fw?.lastIpcObject?.monitor === root.screenName
            }

            implicitWidth: isActive ? 30 : 24
            implicitHeight: 20
            radius: 6
            color: isActive ? Colors.accent : (hovered ? Colors.hover : (isOccupied ? Colors.active : "transparent"))
            border.color: Colors.border
            border.width: isOccupied && !isActive ? 1 : 0

            Behavior on implicitWidth {
                NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
            }

            Behavior on color {
                ColorAnimation { duration: 180 }
            }

            scale: mouse.pressed ? 0.90 : (isActive ? 1.05 : (hovered ? 1.03 : 1.0))
            Behavior on scale {
                NumberAnimation { duration: 180; easing.type: Easing.OutBack }
            }

            Text {
                anchors.centerIn: parent
                text: wsButton.wsId
                color: wsButton.isActive ? Colors.accentText : Colors.foreground
                font.pixelSize: 12
                font.bold: wsButton.isActive
                Behavior on color { ColorAnimation { duration: 180 } }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onEntered: wsButton.hovered = true
                onExited: wsButton.hovered = false
                onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsButton.wsId + " })")
            }
        }
    }

    // Fare tekerleği ile çalışma alanları arasında geçiş
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (event) => {
            const dir = event.angleDelta.y > 0 ? "e-1" : "e+1"
            Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + dir + "\" })")
        }
    }
}
