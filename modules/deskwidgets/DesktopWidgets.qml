// modules/deskwidgets/DesktopWidgets.qml
import Quickshell
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"

Scope {
    Variants {
        model: Quickshell.screens

        DeskCard {
            id: card
            property var modelData
            screen: modelData

            widgetId: "weather"
            shown: SettingsState.showDesktopWidgets
            corner: SettingsState.desktopWidgetCorner
            clickable: true
            onClicked: {
                PopupManager.closeAllExcept("weather")
                WeatherPanelState.anchorX = corner.includes("right")
                    ? screen.width - cardWidth / 2 - Math.round(30 * s)
                    : cardWidth / 2 + Math.round(30 * s)
                WeatherPanelState.toggle()
            }

            // Üst satır: konum + günlük en yüksek / en düşük
            RowLayout {
                visible: WeatherState.loaded
                Layout.fillWidth: true
                spacing: Math.round(5 * card.s)

                Text {
                    visible: WeatherState.cityName !== ""
                    text: "󰍎"
                    color: Colors.accent
                    font.pixelSize: Math.round(11 * card.s)
                    font.family: "JetBrainsMono Nerd Font"
                }

                Text {
                    visible: WeatherState.cityName !== ""
                    text: WeatherState.cityName
                    color: Colors.foregroundMuted
                    font.pixelSize: Math.round(11 * card.s)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Item {
                    visible: WeatherState.cityName === ""
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: WeatherState.hasForecast
                    radius: Math.round(7 * card.s)
                    color: Qt.rgba(Colors.surface0.r, Colors.surface0.g, Colors.surface0.b, 0.75)
                    implicitWidth: hiLoText.implicitWidth + Math.round(10 * card.s)
                    implicitHeight: hiLoText.implicitHeight + Math.round(3 * card.s)

                    Text {
                        id: hiLoText
                        anchors.centerIn: parent
                        text: "↑" + Math.round(WeatherState.maxTempC) + "°  ↓" + Math.round(WeatherState.minTempC) + "°"
                        color: Colors.foregroundMuted
                        font.pixelSize: Math.round(10 * card.s)
                        font.bold: true
                    }
                }
            }

            // Ana sıcaklık satırı
            RowLayout {
                visible: WeatherState.loaded
                Layout.topMargin: Math.round(2 * card.s)
                spacing: Math.round(12 * card.s)

                Text {
                    text: WeatherState.icon
                    color: Colors.accent
                    font.pixelSize: Math.round(34 * card.s)
                    font.family: "JetBrainsMono Nerd Font"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: Math.round(WeatherState.tempC) + "°C"
                        color: Colors.foreground
                        font.pixelSize: Math.round(24 * card.s)
                        font.bold: true
                    }

                    Text {
                        text: WeatherState.condition
                        color: Colors.foregroundMuted
                        font.pixelSize: Math.round(11 * card.s)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }

            Rectangle {
                visible: WeatherState.loaded
                Layout.fillWidth: true
                Layout.topMargin: Math.round(6 * card.s)
                Layout.bottomMargin: Math.round(4 * card.s)
                implicitHeight: 1
                color: Colors.border
            }

            // Detay satırı
            RowLayout {
                visible: WeatherState.loaded
                Layout.fillWidth: true
                spacing: Math.round(10 * card.s)

                Text {
                    text: "󰔏 " + Math.round(WeatherState.feelsLikeC) + "°"
                    color: Colors.foregroundMuted
                    font.pixelSize: Math.round(10 * card.s)
                    font.family: "JetBrainsMono Nerd Font"
                    Layout.fillWidth: true
                }
                Text {
                    text: "󰖎 " + WeatherState.humidity + "%"
                    color: Colors.foregroundMuted
                    font.pixelSize: Math.round(10 * card.s)
                    font.family: "JetBrainsMono Nerd Font"
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                }
                Text {
                    text: "󰖝 " + Math.round(WeatherState.windKmh)
                    color: Colors.foregroundMuted
                    font.pixelSize: Math.round(10 * card.s)
                    font.family: "JetBrainsMono Nerd Font"
                    horizontalAlignment: Text.AlignRight
                    Layout.fillWidth: true
                }
            }

            // Saatlik tahmin şeridi (önümüzdeki 4 dilim)
            Rectangle {
                visible: WeatherState.loaded && WeatherState.hourlyForecast && WeatherState.hourlyForecast.length > 0
                Layout.fillWidth: true
                Layout.topMargin: Math.round(6 * card.s)
                Layout.bottomMargin: Math.round(4 * card.s)
                implicitHeight: 1
                color: Colors.border
            }

            RowLayout {
                visible: WeatherState.loaded && WeatherState.hourlyForecast && WeatherState.hourlyForecast.length > 0
                Layout.fillWidth: true
                spacing: Math.round(6 * card.s)

                Repeater {
                    model: WeatherState.hourlyForecast

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: slotCol.implicitHeight + Math.round(8 * card.s)
                        radius: Math.round(8 * card.s)
                        color: Qt.rgba(Colors.surface0.r, Colors.surface0.g, Colors.surface0.b, 0.55)

                        ColumnLayout {
                            id: slotCol
                            anchors.centerIn: parent
                            spacing: Math.round(1 * card.s)

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.timeLabel
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(9 * card.s)
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.icon
                                color: Colors.accent
                                font.pixelSize: Math.round(13 * card.s)
                                font.family: "JetBrainsMono Nerd Font"
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: Math.round(modelData.tempC) + "°"
                                color: Colors.foreground
                                font.pixelSize: Math.round(10 * card.s)
                                font.bold: true
                            }
                        }
                    }
                }
            }

            Text {
                visible: !WeatherState.loaded
                text: "..."
                color: Colors.foregroundMuted
                font.pixelSize: Math.round(12 * card.s)
            }
        }
    }
}
