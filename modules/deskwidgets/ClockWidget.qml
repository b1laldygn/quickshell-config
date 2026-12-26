// modules/deskwidgets/ClockWidget.qml
import Quickshell
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"

Scope {
    Variants {
        model: Quickshell.screens

        DeskCard {
            id: clockCard
            property var modelData
            screen: modelData

            widgetId: "clock"
            shown: SettingsState.showClockWidget
            corner: SettingsState.clockWidgetCorner

            readonly property bool isAnalog: SettingsState.clockStyle === "analog"
            readonly property bool showSecs: SettingsState.deskClockSeconds
            property date now: new Date()

            cardWidth: isAnalog
                ? Math.round(212 * s)
                : Math.max(Math.round(220 * s), digitalCol.implicitWidth + Math.round(48 * s))

            Timer {
                interval: (clockCard.isAnalog && clockCard.showSecs) ? 100 : 1000
                running: SettingsState.showClockWidget
                repeat: true
                onTriggered: clockCard.now = new Date()
            }

            // ---------------- DİJİTAL ----------------
            ColumnLayout {
                id: digitalCol
                visible: !clockCard.isAnalog
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(2 * clockCard.s)

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Math.round(6 * clockCard.s)

                    Text {
                        text: TimeFormat.hm(clockCard.now)
                        color: Colors.foreground
                        font.pixelSize: Math.round(54 * clockCard.s)
                        font.bold: true
                    }

                    ColumnLayout {
                        visible: clockCard.showSecs || TimeFormat.suffix(clockCard.now) !== ""
                        Layout.alignment: Qt.AlignBottom
                        Layout.bottomMargin: Math.round(10 * clockCard.s)
                        spacing: 0

                        Text {
                            visible: clockCard.showSecs
                            text: TimeFormat.seconds(clockCard.now)
                            color: Colors.accent
                            font.pixelSize: Math.round(21 * clockCard.s)
                            font.bold: true
                            Layout.preferredWidth: Math.round(32 * clockCard.s)
                        }

                        Text {
                            visible: text !== ""
                            text: TimeFormat.suffix(clockCard.now)
                            color: Colors.foregroundMuted
                            font.pixelSize: Math.round(13 * clockCard.s)
                            font.bold: true
                        }
                    }
                }

                Text {
                    text: TimeFormat.dateText(clockCard.now)
                    color: Colors.foregroundMuted
                    font.pixelSize: Math.round(13 * clockCard.s)
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            // ---------------- ANALOG ----------------
            ColumnLayout {
                id: analogCol
                visible: clockCard.isAnalog
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Math.round(4 * clockCard.s)
                spacing: Math.round(8 * clockCard.s)

                Item {
                    id: face
                    Layout.preferredWidth: Math.round(156 * clockCard.s)
                    Layout.preferredHeight: Math.round(156 * clockCard.s)
                    Layout.alignment: Qt.AlignHCenter

                    // Dış kadran
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.45)
                        border.color: Colors.border
                        border.width: Math.max(1, Math.round(2 * clockCard.s))
                    }

                    // İç ince halka
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: Math.round(12 * clockCard.s)
                        radius: width / 2
                        color: "transparent"
                        border.color: Qt.rgba(Colors.foregroundMuted.r, Colors.foregroundMuted.g, Colors.foregroundMuted.b, 0.14)
                        border.width: 1
                    }

                    // 60'lık kadran çizgileri
                    Repeater {
                        model: 60

                        Item {
                            anchors.fill: parent
                            rotation: index * 6

                            readonly property bool isQuarter: index % 15 === 0
                            readonly property bool isHour: index % 5 === 0

                            Rectangle {
                                width: isQuarter
                                    ? Math.max(2, Math.round(3 * clockCard.s))
                                    : (isHour ? Math.max(2, Math.round(2 * clockCard.s)) : 1)
                                height: isQuarter
                                    ? Math.round(10 * clockCard.s)
                                    : (isHour ? Math.round(7 * clockCard.s) : Math.round(4 * clockCard.s))
                                radius: 1
                                color: isQuarter
                                    ? Colors.accent
                                    : (isHour ? Colors.foreground : Colors.foregroundMuted)
                                opacity: isHour ? 1.0 : 0.35
                                x: (parent.width - width) / 2
                                y: Math.round(6 * clockCard.s)
                            }
                        }
                    }

                    // Akrep
                    Item {
                        anchors.fill: parent
                        rotation: (clockCard.now.getHours() % 12) * 30 + clockCard.now.getMinutes() * 0.5

                        Rectangle {
                            width: Math.max(2, Math.round(5 * clockCard.s))
                            height: face.height * 0.24
                            radius: width / 2
                            color: Colors.foreground
                            x: (parent.width - width) / 2
                            y: parent.height / 2 - height
                        }
                    }

                    // Yelkovan
                    Item {
                        anchors.fill: parent
                        rotation: clockCard.now.getMinutes() * 6 + clockCard.now.getSeconds() * 0.1

                        Rectangle {
                            width: Math.max(2, Math.round(3.5 * clockCard.s))
                            height: face.height * 0.36
                            radius: width / 2
                            color: Colors.foreground
                            x: (parent.width - width) / 2
                            y: parent.height / 2 - height
                        }
                    }

                    // Akıcı saniye ibresi
                    Item {
                        visible: clockCard.showSecs
                        anchors.fill: parent
                        rotation: (clockCard.now.getSeconds() + clockCard.now.getMilliseconds() / 1000.0) * 6

                        Rectangle {
                            width: Math.max(1, Math.round(2 * clockCard.s))
                            height: face.height * 0.42 + Math.round(14 * clockCard.s)
                            radius: 1
                            color: Colors.accent
                            x: (parent.width - width) / 2
                            y: parent.height / 2 - face.height * 0.42
                        }
                    }

                    // Merkez pim (katmanlı)
                    Rectangle {
                        width: Math.round(10 * clockCard.s)
                        height: width
                        radius: width / 2
                        color: Colors.accent
                        anchors.centerIn: parent
                    }

                    Rectangle {
                        width: Math.round(4 * clockCard.s)
                        height: width
                        radius: width / 2
                        color: Colors.backgroundAlt
                        anchors.centerIn: parent
                    }
                }

                Text {
                    text: TimeFormat.dateText(clockCard.now)
                    color: Colors.foregroundMuted
                    font.pixelSize: Math.round(12 * clockCard.s)
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }
    }
}
