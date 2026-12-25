// modules/bar/Bar.qml
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "root:/modules/bar"
import "root:/config"
import "root:/services"

Scope {
    id: root

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bar
            property var modelData
            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }
            implicitHeight: Math.round(SettingsState.barHeight * SettingsState.scaleFactor)
            color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, SettingsState.barOpacity / 100)

            // Alt ince çizgi
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                visible: SettingsState.popupStyle !== "attached"
                color: Qt.rgba(Colors.border.r, Colors.border.g, Colors.border.b, 0.45)
            }

            // Sol: Kontrol Merkezi + durum özetleri
            RowLayout {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                ControlCenterButton {}

                BatteryIndicator {
                    visible: SettingsState.showBattery && Battery.available
                }

                SystemMonitor {
                    visible: SettingsState.showSystemMonitor
                }

                WeatherWidget {
                    visible: SettingsState.showWeather && WeatherState.loaded
                }

                MediaControls {
                    id: mediaControls
                    visible: SettingsState.showMediaControls && mediaControls.hasPlayer
                }
            }

            // Orta: saat (mutlak ortalanmış)
            Clock {
                anchors.centerIn: parent
            }

            // Sağ: bildirim zili, sistem tepsisi ve workspace'ler
            RowLayout {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                NotificationBell {
                    visible: SettingsState.showNotificationBell
                }

                ScratchpadButton {}

                SysTray {
                    trayWindow: bar
                    visible: SettingsState.showSysTray
                }

                Workspaces { screenName: bar.modelData.name }
            }
        }
    }
}