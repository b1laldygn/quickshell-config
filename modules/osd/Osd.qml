// modules/osd/Osd.qml
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: osdWindow
            property var modelData
            screen: modelData

            readonly property real s: SettingsState.scaleFactor
            readonly property bool isMutedVolume: OsdService.type === "volume" && (AudioMixerState.masterMuted || OsdService.value <= 0.001)

            property bool shown: false
            property real amount: 0

            visible: shown

            anchors { bottom: true }
            margins.bottom: Math.round(60 * s)

            implicitWidth: Math.round(240 * s)
            implicitHeight: Math.round(64 * s)
            color: "transparent"

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusiveZone: -1

            Connections {
                target: OsdService
                function onVisibleChanged() {
                    if (OsdService.visible) {
                        closeAnim.stop()
                        osdWindow.shown = true
                        openAnim.restart()
                    } else if (osdWindow.shown) {
                        openAnim.stop()
                        closeAnim.restart()
                    }
                }
            }

            NumberAnimation {
                id: openAnim
                target: osdWindow
                property: "amount"
                to: 1
                duration: 240
                easing.type: Easing.OutBack
                easing.overshoot: 1.2
            }

            NumberAnimation {
                id: closeAnim
                target: osdWindow
                property: "amount"
                to: 0
                duration: 170
                easing.type: Easing.InCubic
                onFinished: osdWindow.shown = false
            }

            Rectangle {
                id: card
                anchors.fill: parent
                radius: Math.round(14 * osdWindow.s)
                color: Colors.backgroundAlt
                border.color: osdWindow.isMutedVolume ? Colors.danger : Colors.border
                border.width: 1

                opacity: Math.max(0, Math.min(1, osdWindow.amount))
                scale: 0.90 + 0.10 * osdWindow.amount
                transform: Translate { y: (1 - osdWindow.amount) * 20 * osdWindow.s }

                Behavior on border.color { ColorAnimation { duration: 200 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(14 * osdWindow.s)
                    spacing: Math.round(12 * osdWindow.s)

                    Text {
                        text: {
                            if (OsdService.type !== "volume") return "󰃞"
                            if (osdWindow.isMutedVolume) return "󰝟"
                            return OsdService.value < 0.35 ? "󰕿" : (OsdService.value < 0.7 ? "󰖀" : "󰕾")
                        }
                        color: osdWindow.isMutedVolume ? Colors.danger : Colors.foreground
                        font.pixelSize: Math.round(18 * osdWindow.s)
                        font.family: "JetBrainsMono Nerd Font"
                        Layout.preferredWidth: Math.round(22 * osdWindow.s)
                        horizontalAlignment: Text.AlignHCenter
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(6 * osdWindow.s)
                        radius: height / 2
                        color: Colors.surface0

                        Rectangle {
                            width: parent.width * OsdService.value
                            height: parent.height
                            radius: height / 2
                            color: osdWindow.isMutedVolume ? Colors.danger : Colors.accent

                            Behavior on width {
                                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                            }
                            Behavior on color { ColorAnimation { duration: 200 } }
                        }
                    }

                    Text {
                        text: Math.round(OsdService.value * 100) + "%"
                        color: Colors.foregroundMuted
                        font.pixelSize: Math.round(11 * osdWindow.s)
                        Layout.preferredWidth: Math.round(32 * osdWindow.s)
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }
        }
    }
}
