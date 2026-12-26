// modules/deskwidgets/SystemWidget.qml
import Quickshell
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"

Scope {
    component UsageRow: ColumnLayout {
        id: row
        property string label: ""
        property real value: 0
        property string detail: ""
        property var history: []
        property bool showSparkline: false

        readonly property real s: SettingsState.scaleFactor
        readonly property color barColor: row.value > 0.85
            ? Colors.danger
            : (row.value > 0.70 ? Colors.warning : Colors.accent)

        Layout.fillWidth: true
        spacing: Math.round(3 * s)

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: row.label
                color: Colors.foreground
                font.pixelSize: Math.round(11 * row.s)
                font.bold: true
                Layout.fillWidth: true
            }
            Text {
                text: row.detail
                color: Colors.foregroundMuted
                font.pixelSize: Math.round(10 * row.s)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.round(6 * row.s)
            radius: Math.round(3 * row.s)
            color: Colors.surface0

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, row.value))
                height: parent.height
                radius: Math.round(3 * row.s)
                color: row.barColor
                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 220 } }
            }
        }

        Sparkline {
            visible: row.showSparkline && row.history && row.history.length >= 2
            Layout.fillWidth: true
            Layout.topMargin: Math.round(2 * row.s)
            implicitHeight: Math.round(20 * row.s)
            values: row.history
            lineColor: row.barColor
        }
    }

    Variants {
        model: Quickshell.screens

        DeskCard {
            id: card
            property var modelData
            screen: modelData

            widgetId: "system"
            shown: SettingsState.showSystemWidget
            corner: SettingsState.systemWidgetCorner
            clickable: true
            onClicked: {
                PopupManager.closeAllExcept("sysmon")
                SystemInfo.anchorX = corner.includes("right")
                    ? screen.width - cardWidth / 2 - Math.round(30 * s)
                    : cardWidth / 2 + Math.round(30 * s)
                SystemInfo.togglePanel()
            }

            readonly property color tempColor: SystemInfo.cpuTempC >= 85
                ? Colors.danger
                : (SystemInfo.cpuTempC >= 75 ? Colors.warning : Colors.accent)

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: Math.round(4 * card.s)
                spacing: Math.round(8 * card.s)

                Text {
                    text: I18n.t("systemStatus")
                    color: Colors.foreground
                    font.pixelSize: Math.round(14 * card.s)
                    font.bold: true
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: SystemInfo.cpuTempC > 0
                    radius: Math.round(8 * card.s)
                    color: Qt.rgba(card.tempColor.r, card.tempColor.g, card.tempColor.b, 0.16)
                    border.color: Qt.rgba(card.tempColor.r, card.tempColor.g, card.tempColor.b, 0.35)
                    border.width: 1
                    implicitWidth: tempText.implicitWidth + Math.round(12 * card.s)
                    implicitHeight: tempText.implicitHeight + Math.round(4 * card.s)

                    Text {
                        id: tempText
                        anchors.centerIn: parent
                        text: "󰔏 " + Math.round(SystemInfo.cpuTempC) + "°C"
                        color: card.tempColor
                        font.pixelSize: Math.round(10 * card.s)
                        font.bold: true
                        font.family: "JetBrainsMono Nerd Font"
                    }
                }
            }

            UsageRow {
                label: "CPU"
                value: SystemInfo.cpuUsage
                detail: Math.round(SystemInfo.cpuUsage * 100) + "%"
                history: SystemInfo.cpuHistory
                showSparkline: true
            }

            UsageRow {
                Layout.topMargin: Math.round(5 * card.s)
                label: "RAM"
                value: SystemInfo.memUsage
                detail: SystemInfo.memUsedGb.toFixed(1) + " / " + SystemInfo.memTotalGb.toFixed(1) + " GB"
                history: SystemInfo.memHistory
                showSparkline: true
            }

            UsageRow {
                Layout.topMargin: Math.round(5 * card.s)
                label: "Disk"
                value: SystemInfo.diskUsage
                detail: SystemInfo.diskUsed + " / " + SystemInfo.diskTotal
            }

            Text {
                Layout.topMargin: Math.round(6 * card.s)
                text: "󰅐 " + SystemInfo.uptime
                color: Colors.foregroundMuted
                font.pixelSize: Math.round(10 * card.s)
                font.family: "JetBrainsMono Nerd Font"
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }
}
