// modules/deskwidgets/CalendarWidget.qml
import Quickshell
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"

Scope {
    id: root

    property date now: new Date()
    property int viewMonth: now.getMonth()
    property int viewYear: now.getFullYear()
    readonly property bool isCurrentMonth: viewMonth === now.getMonth() && viewYear === now.getFullYear()
    readonly property var cells: buildDays(viewMonth, viewYear, now.getDate(), now.getMonth(), now.getFullYear())

    function prevMonth() {
        if (root.viewMonth === 0) {
            root.viewMonth = 11
            root.viewYear--
        } else {
            root.viewMonth--
        }
    }

    function nextMonth() {
        if (root.viewMonth === 11) {
            root.viewMonth = 0
            root.viewYear++
        } else {
            root.viewMonth++
        }
    }

    function resetToday() {
        const d = new Date()
        root.now = d
        root.viewMonth = d.getMonth()
        root.viewYear = d.getFullYear()
    }

    function buildDays(month, year, todayDay, todayMonth, todayYear) {
        const leadCount = TimeFormat.leadDays(new Date(year, month, 1).getDay())
        const daysInMonth = new Date(year, month + 1, 0).getDate()
        const daysInPrev = new Date(year, month, 0).getDate()
        const out = []

        for (let i = leadCount; i > 0; i--)
            out.push({ day: daysInPrev - i + 1, current: false, isToday: false })
        for (let d = 1; d <= daysInMonth; d++) {
            const isToday = d === todayDay && month === todayMonth && year === todayYear
            out.push({ day: d, current: true, isToday: isToday })
        }
        let next = 1
        while (out.length < 42) out.push({ day: next++, current: false, isToday: false })
        return out
    }

    Timer {
        interval: 60000
        repeat: true
        running: SettingsState.showCalendarWidget
        onTriggered: {
            const wasCurrent = root.isCurrentMonth
            const d = new Date()
            root.now = d
            if (wasCurrent) {
                root.viewMonth = d.getMonth()
                root.viewYear = d.getFullYear()
            }
        }
    }

    Variants {
        model: Quickshell.screens

        DeskCard {
            id: card
            property var modelData
            screen: modelData

            widgetId: "calendar"
            shown: SettingsState.showCalendarWidget
            corner: SettingsState.calendarWidgetCorner
            cardWidth: Math.round(256 * SettingsState.scaleFactor)
            clickable: true
            onClicked: {
                PopupManager.closeAllExcept("calendar")
                CalendarState.toggle()
            }

            // Başlık: Ay/Yıl + Bugün dönüş + Önceki/Sonraki ay okları
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(4 * card.s)

                Text {
                    text: I18n.tArr("monthNames")[root.viewMonth] + " " + root.viewYear
                    color: Colors.foreground
                    font.pixelSize: Math.round(13 * card.s)
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: !root.isCurrentMonth
                    radius: Math.round(6 * card.s)
                    color: todayHover.containsMouse
                        ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.28)
                        : Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                    implicitWidth: todayLabel.implicitWidth + Math.round(10 * card.s)
                    implicitHeight: Math.round(20 * card.s)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        id: todayLabel
                        anchors.centerIn: parent
                        text: I18n.t("backToToday")
                        color: Colors.accent
                        font.pixelSize: Math.round(9 * card.s)
                        font.bold: true
                    }

                    MouseArea {
                        id: todayHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.resetToday()
                    }
                }

                Rectangle {
                    width: Math.round(22 * card.s)
                    height: width
                    radius: Math.round(6 * card.s)
                    color: prevMonthHover.containsMouse ? Colors.hover : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "‹"
                        color: prevMonthHover.containsMouse ? Colors.foreground : Colors.foregroundMuted
                        font.pixelSize: Math.round(15 * card.s)
                        font.bold: true
                    }

                    MouseArea {
                        id: prevMonthHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.prevMonth()
                    }
                }

                Rectangle {
                    width: Math.round(22 * card.s)
                    height: width
                    radius: Math.round(6 * card.s)
                    color: nextMonthHover.containsMouse ? Colors.hover : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "›"
                        color: nextMonthHover.containsMouse ? Colors.foreground : Colors.foregroundMuted
                        font.pixelSize: Math.round(15 * card.s)
                        font.bold: true
                    }

                    MouseArea {
                        id: nextMonthHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.nextMonth()
                    }
                }
            }

            GridLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Math.round(6 * card.s)
                columns: 7
                rowSpacing: Math.round(2 * card.s)
                columnSpacing: Math.round(2 * card.s)

                Repeater {
                    model: 7

                    Text {
                        text: TimeFormat.weekdayLabel(index)
                        color: Colors.foregroundMuted
                        font.pixelSize: Math.round(9 * card.s)
                        font.bold: true
                        Layout.preferredWidth: Math.round(28 * card.s)
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                Repeater {
                    model: root.cells

                    Rectangle {
                        Layout.preferredWidth: Math.round(28 * card.s)
                        Layout.preferredHeight: Math.round(22 * card.s)
                        radius: Math.round(5 * card.s)
                        color: modelData.isToday ? Colors.accent : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.day
                            color: modelData.isToday
                                ? Colors.accentText
                                : (modelData.current ? Colors.foreground : Colors.foregroundMuted)
                            opacity: modelData.isToday || modelData.current ? 1.0 : 0.55
                            font.pixelSize: Math.round(10 * card.s)
                            font.bold: modelData.isToday
                        }
                    }
                }
            }
        }
    }
}
