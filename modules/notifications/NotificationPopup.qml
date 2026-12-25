// modules/notifications/NotificationPopup.qml
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"

Rectangle {
    id: card
    property var notification

    readonly property bool isCritical: card.notification?.urgency === 2
    readonly property string appName: (card.notification?.appName || "Bildirim").trim()

    width: Math.round(340 * SettingsState.scaleFactor)
    implicitHeight: content.implicitHeight + (actionsRow.visible ? actionsRow.implicitHeight + 8 : 0) + Math.round(24 * SettingsState.scaleFactor)
    radius: Math.round(10 * SettingsState.scaleFactor)
    color: Colors.backgroundAlt
    border.color: isCritical ? Colors.danger : Colors.border
    border.width: isCritical ? 2 : 1

    // ---- Animasyon durumu ----
    property real xOffset: 64
    property real life: 1
    property bool dismissing: false
    readonly property int lifeMs: (card.notification && card.notification.expireTimeout > 0)
        ? card.notification.expireTimeout : SettingsState.notificationTimeout * 1000

    opacity: 0
    scale: 0.94
    transform: Translate { x: card.xOffset }

    function dismissAnimated() {
        if (dismissing) return
        dismissing = true
        exitAnim.start()
    }

    Component.onCompleted: enterAnim.start()

    ParallelAnimation {
        id: enterAnim
        NumberAnimation { target: card; property: "xOffset"; to: 0; duration: 280; easing.type: Easing.OutQuint }
        NumberAnimation { target: card; property: "opacity"; to: 1; duration: 240; easing.type: Easing.OutQuint }
        NumberAnimation { target: card; property: "scale"; to: 1; duration: 280; easing.type: Easing.OutQuint }
    }

    SequentialAnimation {
        id: exitAnim
        ParallelAnimation {
            NumberAnimation { target: card; property: "xOffset"; to: 72; duration: 180; easing.type: Easing.InCubic }
            NumberAnimation { target: card; property: "opacity"; to: 0; duration: 180; easing.type: Easing.InCubic }
            NumberAnimation { target: card; property: "scale"; to: 0.94; duration: 180; easing.type: Easing.InCubic }
        }
        ScriptAction { script: if (card.notification) NotificationService.dismiss(card.notification.id) }
    }

    HoverHandler { id: cardHover }

    // Otomatik kapatma: üzerine gelince duraklar
    NumberAnimation {
        id: lifeAnim
        target: card
        property: "life"
        from: 1
        to: 0
        duration: Math.max(500, card.lifeMs)
        running: card.notification && card.notification.urgency !== 2 && !card.dismissing
        onFinished: card.dismissAnimated()
    }

    Connections {
        target: cardHover
        function onHoveredChanged() {
            if (!lifeAnim.running) return
            if (cardHover.hovered) lifeAnim.pause()
            else lifeAnim.resume()
        }
    }

    // Geri sayım çubuğu
    Rectangle {
        visible: !card.isCritical
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: card.radius
        anchors.bottomMargin: 2
        height: 2
        radius: 1
        width: Math.max(0, (parent.width - card.radius * 2) * card.life)
        color: Colors.accent
        opacity: 0.7
    }

    // (otomatik kapatma lifeAnim ile yapılıyor)

    // Sol aciliyet renk şeridi
    Rectangle {
        width: Math.round(4 * SettingsState.scaleFactor)
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: Math.round(3 * SettingsState.scaleFactor)
        radius: Math.round(2 * SettingsState.scaleFactor)
        color: isCritical
            ? Colors.danger
            : (card.notification?.urgency === 0 ? Colors.surface0 : Colors.accent)
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Math.round(12 * SettingsState.scaleFactor)
        anchors.leftMargin: Math.round(16 * SettingsState.scaleFactor)
        spacing: Math.round(8 * SettingsState.scaleFactor)

        RowLayout {
            id: content
            Layout.fillWidth: true
            spacing: Math.round(10 * SettingsState.scaleFactor)

            Image {
                source: card.notification?.image || ""
                visible: source !== ""
                Layout.preferredWidth: Math.round(36 * SettingsState.scaleFactor)
                Layout.preferredHeight: Math.round(36 * SettingsState.scaleFactor)
                fillMode: Image.PreserveAspectFit
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(2 * SettingsState.scaleFactor)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: card.appName
                        color: Colors.accent
                        font.pixelSize: Math.round(11 * SettingsState.scaleFactor)
                        font.bold: true
                    }

                    Text {
                        visible: card.isCritical
                        text: "󰅚 " + I18n.t("criticalNotice")
                        color: Colors.danger
                        font.pixelSize: Math.round(10 * SettingsState.scaleFactor)
                        font.bold: true
                        font.family: "JetBrainsMono Nerd Font"
                    }

                    Item { Layout.fillWidth: true }
                }

                Text {
                    text: card.notification?.summary || ""
                    color: Colors.foreground
                    font.pixelSize: Math.round(13 * SettingsState.scaleFactor)
                    font.bold: true
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                Text {
                    text: card.notification?.body || ""
                    color: Colors.foregroundMuted
                    font.pixelSize: Math.round(11 * SettingsState.scaleFactor)
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }

            // Hızlı Eylemler (Sessize Al & Kapat)
            RowLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 4

                // Uygulamayı Sessize Al butonu
                Rectangle {
                    width: Math.round(22 * SettingsState.scaleFactor)
                    height: Math.round(22 * SettingsState.scaleFactor)
                    radius: Math.round(4 * SettingsState.scaleFactor)
                    color: muteHover.containsMouse ? Colors.hover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰝟"
                        color: muteHover.containsMouse ? Colors.accent : Colors.foregroundMuted
                        font.pixelSize: Math.round(12 * SettingsState.scaleFactor)
                        font.family: "JetBrainsMono Nerd Font"
                    }

                    MouseArea {
                        id: muteHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            NotificationService.muteApp(card.appName)
                            card.dismissAnimated()
                        }
                    }
                }

                // Kapat Butonu
                Rectangle {
                    width: Math.round(22 * SettingsState.scaleFactor)
                    height: Math.round(22 * SettingsState.scaleFactor)
                    radius: Math.round(4 * SettingsState.scaleFactor)
                    color: closeHover.containsMouse ? Colors.hover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: closeHover.containsMouse ? Colors.danger : Colors.foregroundMuted
                        font.pixelSize: Math.round(12 * SettingsState.scaleFactor)
                    }

                    MouseArea {
                        id: closeHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.dismissAnimated()
                    }
                }
            }
        }

        RowLayout {
            id: actionsRow
            Layout.fillWidth: true
            spacing: Math.round(8 * SettingsState.scaleFactor)
            visible: card.notification && card.notification.actions && card.notification.actions.length > 0

            Repeater {
                model: card.notification ? card.notification.actions : []

                delegate: Rectangle {
                    radius: Math.round(6 * SettingsState.scaleFactor)
                    color: actionHover.containsMouse ? Colors.accent : Colors.surface0
                    Layout.preferredHeight: Math.round(28 * SettingsState.scaleFactor)
                    Layout.preferredWidth: actionLabel.implicitWidth + Math.round(20 * SettingsState.scaleFactor)

                    Behavior on color { ColorAnimation { duration: 100 } }

                    Text {
                        id: actionLabel
                        anchors.centerIn: parent
                        text: modelData.text
                        color: actionHover.containsMouse ? Colors.accentText : "#F5F5F5"
                        font.pixelSize: Math.round(11 * SettingsState.scaleFactor)
                    }

                    MouseArea {
                        id: actionHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            modelData.invoke()
                            card.dismissAnimated()
                        }
                    }
                }
            }
        }
    }
}
