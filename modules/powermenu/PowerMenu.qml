// modules/powermenu/PowerMenu.qml
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"
import "root:/modules/common"

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: powerWindow
            property var modelData
            screen: modelData

            visible: fx.shown

            PopupFx {
                id: fx
                open: PowerMenuState.visible
            }

            anchors { top: true; bottom: true; left: true; right: true }
            color: Qt.rgba(0.067, 0.067, 0.106, 0.80 * fx.cardOpacity)

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: PowerMenuState.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            function close() { PowerMenuState.visible = false }

            Item {
                anchors.fill: parent
                focus: PowerMenuState.visible
                Keys.onEscapePressed: powerWindow.close()

                MouseArea { anchors.fill: parent; onClicked: powerWindow.close() }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 20
                    opacity: fx.cardOpacity
                    scale: fx.cardScale
                    transform: Translate { y: fx.cardY }

                    Repeater {
                        model: [
                            { icon: "󰤄", label: I18n.t("powerLock"),     action: "lock", cmd: [] },
                            { icon: "󰤁", label: I18n.t("powerSleep"),    action: "",     cmd: ["systemctl", "suspend"] },
                            { icon: "󰑐", label: I18n.t("powerRestart"),  action: "",     cmd: ["systemctl", "reboot"] },
                            { icon: "󰐥", label: I18n.t("powerShutdown"), action: "",     cmd: ["systemctl", "poweroff"] },
                            { icon: "󰍃", label: I18n.t("powerLogout"),   action: "",     cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] }
                        ]

                        delegate: Rectangle {
                            width: 110; height: 130
                            radius: 14
                            color: hoverArea.containsMouse ? Colors.accent : Colors.surface0
                            border.color: Colors.border
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 120 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 8
                                Text {
                                    text: modelData.icon
                                    font.pixelSize: 34
                                    color: "#F5F5F5"
                                    Layout.alignment: Qt.AlignHCenter
                                }
                                Text {
                                    text: modelData.label
                                    font.pixelSize: 12
                                    color: hoverArea.containsMouse ? Colors.accentText : "#F5F5F5"
                                    Layout.alignment: Qt.AlignHCenter
                                }
                            }

                            MouseArea {
                                id: hoverArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    powerWindow.close()
                                    if (modelData.action === "lock") {
                                        LockState.lock()
                                    } else {
                                        confirmProcess.command = modelData.cmd
                                        confirmProcess.running = true
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Process { id: confirmProcess }
        }
    }
}