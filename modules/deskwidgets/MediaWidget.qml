// modules/deskwidgets/MediaWidget.qml
import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "root:/config"
import "root:/services"

Scope {
    id: root

    property var activePlayer: {
        const players = Mpris.players.values
        if (!players || players.length === 0) return null
        return players.find(p => p.isPlaying) || players[0]
    }

    function formatTime(sec) {
        const s = Math.max(0, Math.floor(Number(sec) || 0))
        const m = Math.floor(s / 60)
        const rem = s % 60
        return m + ":" + (rem < 10 ? "0" + rem : rem)
    }

    Variants {
        model: Quickshell.screens

        DeskCard {
            id: card
            property var modelData
            screen: modelData

            widgetId: "media"
            shown: SettingsState.showMediaWidget && root.activePlayer !== null
            corner: SettingsState.mediaWidgetCorner
            cardWidth: Math.round(280 * SettingsState.scaleFactor)
            clickable: true
            onClicked: {
                PopupManager.closeAllExcept("nowplaying")
                NowPlayingState.anchorX = corner.includes("right")
                    ? screen.width - cardWidth / 2 - Math.round(30 * s)
                    : cardWidth / 2 + Math.round(30 * s)
                NowPlayingState.toggle()
            }

            Timer {
                interval: 500
                repeat: true
                running: SettingsState.showMediaWidget && (root.activePlayer?.isPlaying ?? false)
                onTriggered: root.activePlayer.positionChanged()
            }

            // Üst satır: oynatıcı durumu + adı
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: Math.round(4 * card.s)
                spacing: Math.round(6 * card.s)

                Rectangle {
                    width: Math.round(7 * card.s)
                    height: width
                    radius: width / 2
                    color: (root.activePlayer?.isPlaying ?? false) ? Colors.accent : Colors.foregroundMuted
                    Behavior on color { ColorAnimation { duration: 180 } }
                }

                Text {
                    text: root.activePlayer?.identity || I18n.t("nowPlaying")
                    color: Colors.foregroundMuted
                    font.pixelSize: Math.round(10 * card.s)
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Albüm kapağı + parça bilgisi
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(12 * card.s)

                Item {
                    Layout.preferredWidth: Math.round(54 * card.s)
                    Layout.preferredHeight: Math.round(54 * card.s)

                    Rectangle {
                        id: artMask
                        anchors.fill: parent
                        radius: Math.round(10 * card.s)
                        color: "white"
                        visible: false
                        layer.enabled: true
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Math.round(10 * card.s)
                        color: Colors.surface0
                        border.color: Colors.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰎈"
                            color: Colors.accent
                            font.pixelSize: Math.round(22 * card.s)
                            font.family: "JetBrainsMono Nerd Font"
                            visible: !artImg.visible
                        }
                    }

                    Image {
                        id: artImg
                        anchors.fill: parent
                        source: root.activePlayer?.trackArtUrl || ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready && source !== ""
                        layer.enabled: true
                        layer.effect: OpacityMask { maskSource: artMask }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(2 * card.s)

                    Text {
                        text: root.activePlayer?.trackTitle || ""
                        color: Colors.foreground
                        font.pixelSize: Math.round(13 * card.s)
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.activePlayer?.trackArtist || ""
                        color: Colors.accent
                        font.pixelSize: Math.round(11 * card.s)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        visible: text !== ""
                    }
                }
            }

            // İlerleme çubuğu + süreler
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(8 * card.s)
                spacing: Math.round(4 * card.s)

                Rectangle {
                    id: progressTrack
                    Layout.fillWidth: true
                    implicitHeight: Math.round(6 * card.s)
                    radius: height / 2
                    color: Colors.surface0

                    Rectangle {
                        width: {
                            const len = root.activePlayer?.length || 0
                            if (len <= 0) return 0
                            return Math.max(0, Math.min(parent.width, parent.width * (root.activePlayer.position / len)))
                        }
                        height: parent.height
                        radius: height / 2
                        color: Colors.accent
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.topMargin: -Math.round(4 * card.s)
                        anchors.bottomMargin: -Math.round(4 * card.s)
                        enabled: root.activePlayer?.canSeek ?? false
                        cursorShape: Qt.PointingHandCursor
                        function seekAt(x) {
                            const len = root.activePlayer?.length || 0
                            if (len <= 0) return
                            const ratio = Math.max(0, Math.min(1, x / width))
                            root.activePlayer.position = ratio * len
                        }
                        onPressed: (mouse) => seekAt(mouse.x)
                        onPositionChanged: (mouse) => { if (pressed) seekAt(mouse.x) }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: root.formatTime(root.activePlayer?.position)
                        color: Colors.foregroundMuted
                        font.pixelSize: Math.round(10 * card.s)
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: root.formatTime(root.activePlayer?.length)
                        color: Colors.foregroundMuted
                        font.pixelSize: Math.round(10 * card.s)
                    }
                }
            }

            // Kontroller
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Math.round(6 * card.s)
                spacing: Math.round(16 * card.s)

                Rectangle {
                    width: Math.round(32 * card.s)
                    height: width
                    radius: width / 2
                    color: prevHover.containsMouse && (root.activePlayer?.canGoPrevious ?? false) ? Colors.hover : Colors.surface0
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        color: (root.activePlayer?.canGoPrevious ?? false) ? Colors.foreground : Colors.foregroundMuted
                        opacity: (root.activePlayer?.canGoPrevious ?? false) ? 1.0 : 0.45
                        font.pixelSize: Math.round(15 * card.s)
                        font.family: "JetBrainsMono Nerd Font"
                    }

                    MouseArea {
                        id: prevHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: (root.activePlayer?.canGoPrevious ?? false) ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (root.activePlayer?.canGoPrevious) root.activePlayer.previous()
                    }
                }

                Rectangle {
                    width: Math.round(38 * card.s)
                    height: width
                    radius: width / 2
                    color: Colors.accent
                    scale: playHover.containsMouse ? 1.07 : 1.0
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: (root.activePlayer?.isPlaying ?? false) ? "󰏤" : "󰐊"
                        color: Colors.accentText
                        font.pixelSize: Math.round(18 * card.s)
                        font.family: "JetBrainsMono Nerd Font"
                    }

                    MouseArea {
                        id: playHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activePlayer?.togglePlaying()
                    }
                }

                Rectangle {
                    width: Math.round(32 * card.s)
                    height: width
                    radius: width / 2
                    color: nextHover.containsMouse && (root.activePlayer?.canGoNext ?? false) ? Colors.hover : Colors.surface0
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        color: (root.activePlayer?.canGoNext ?? false) ? Colors.foreground : Colors.foregroundMuted
                        opacity: (root.activePlayer?.canGoNext ?? false) ? 1.0 : 0.45
                        font.pixelSize: Math.round(15 * card.s)
                        font.family: "JetBrainsMono Nerd Font"
                    }

                    MouseArea {
                        id: nextHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: (root.activePlayer?.canGoNext ?? false) ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (root.activePlayer?.canGoNext) root.activePlayer.next()
                    }
                }
            }
        }
    }
}
