// modules/media/NowPlayingPanel.qml
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "root:/config"
import "root:/services"
import "root:/modules/common"

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: npWindow
            property var modelData
            screen: modelData

            visible: fx.shown

            PopupFx {
                id: fx
                open: NowPlayingState.visible
            }

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: NowPlayingState.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            readonly property var players: Mpris.players.values
            readonly property var activePlayer: {
                if (!players || players.length === 0) return null
                const idx = Math.max(0, Math.min(NowPlayingState.selectedIndex, players.length - 1))
                return players[idx]
            }

            function formatTime(sec) {
                const s = Math.max(0, Math.floor(sec || 0))
                const m = Math.floor(s / 60)
                const rem = s % 60
                return m + ":" + (rem < 10 ? "0" + rem : rem)
            }

            Timer {
                interval: 500
                repeat: true
                running: NowPlayingState.visible && npWindow.activePlayer?.playbackState === MprisPlaybackState.Playing
                onTriggered: npWindow.activePlayer.positionChanged()
            }

            Item {
                anchors.fill: parent
                focus: NowPlayingState.visible
                Keys.onEscapePressed: NowPlayingState.visible = false

                MouseArea {
                    anchors.fill: parent
                    onClicked: NowPlayingState.visible = false
                }

                Rectangle {
                    id: card
                    readonly property real s: SettingsState.scaleFactor
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: Math.round((SettingsState.barHeight + 8) * s)
                    anchors.leftMargin: Math.max(8, Math.min(NowPlayingState.anchorX - width / 2, parent.width - width - 8))
                    width: Math.round(350 * s)
                    height: mainCol.implicitHeight + Math.round(28 * s)
                    radius: Math.round(16 * s)
                    opacity: fx.cardOpacity
                    scale: fx.cardScale
                    transformOrigin: Item.Top
                    transform: Translate { y: fx.cardY }
                    color: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.96)
                    border.color: Colors.border
                    border.width: 1

                    MouseArea { anchors.fill: parent; onClicked: {} }

                    ColumnLayout {
                        id: mainCol
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            margins: Math.round(14 * card.s)
                        }
                        spacing: Math.round(12 * card.s)

                        // ── Başlık & Oynatıcı Seçici ─────────────────────────
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(8 * card.s)

                            Rectangle {
                                width: Math.round(26 * card.s)
                                height: width
                                radius: Math.round(8 * card.s)
                                color: Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰝚"
                                    color: Colors.accent
                                    font.pixelSize: Math.round(14 * card.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }

                            Text {
                                text: I18n.t("nowPlaying")
                                color: Colors.foreground
                                font.pixelSize: Math.round(14 * card.s)
                                font.bold: true
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                width: Math.round(24 * card.s)
                                height: width
                                radius: Math.round(6 * card.s)
                                color: closeHover.containsMouse ? Qt.rgba(Colors.danger.r, Colors.danger.g, Colors.danger.b, 0.18) : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    color: closeHover.containsMouse ? Colors.danger : Colors.foregroundMuted
                                    font.pixelSize: Math.round(11 * card.s)
                                }

                                MouseArea {
                                    id: closeHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NowPlayingState.visible = false
                                }
                            }
                        }

                        // Birden fazla oynatıcı varsa seçici pill'ler
                        Flickable {
                            visible: npWindow.players && npWindow.players.length > 1
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(26 * card.s)
                            contentWidth: playerRow.implicitWidth
                            contentHeight: height
                            clip: true

                            Row {
                                id: playerRow
                                spacing: Math.round(6 * card.s)

                                Repeater {
                                    model: npWindow.players

                                    Rectangle {
                                        readonly property bool isSel: NowPlayingState.selectedIndex === index
                                        height: Math.round(24 * card.s)
                                        width: pName.implicitWidth + Math.round(16 * card.s)
                                        radius: height / 2
                                        color: isSel ? Colors.accent : (pHover.containsMouse ? Colors.hover : Colors.surface0)

                                        Text {
                                            id: pName
                                            anchors.centerIn: parent
                                            text: modelData.identity || ("Player " + (index + 1))
                                            color: isSel ? Colors.accentText : Colors.foreground
                                            font.pixelSize: Math.round(10 * card.s)
                                            font.bold: isSel
                                        }

                                        MouseArea {
                                            id: pHover
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: NowPlayingState.selectedIndex = index
                                        }
                                    }
                                }
                            }
                        }

                        // ── Boş Durum ────────────────────────────────────────
                        Rectangle {
                            visible: !npWindow.activePlayer
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(110 * card.s)
                            radius: Math.round(12 * card.s)
                            color: Colors.surface0

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Math.round(6 * card.s)
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "󰝛"
                                    color: Colors.foregroundMuted
                                    font.pixelSize: Math.round(26 * card.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: I18n.t("noMediaPlaying")
                                    color: Colors.foregroundMuted
                                    font.pixelSize: Math.round(12 * card.s)
                                    font.italic: true
                                }
                            }
                        }

                        // ── Medya Kartı ──────────────────────────────────────
                        ColumnLayout {
                            visible: npWindow.activePlayer !== null
                            Layout.fillWidth: true
                            spacing: Math.round(12 * card.s)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(12 * card.s)

                                // Yuvarlak Albüm Kapağı
                                Item {
                                    width: Math.round(82 * card.s)
                                    height: width

                                    Rectangle {
                                        id: artMask
                                        anchors.fill: parent
                                        radius: Math.round(12 * card.s)
                                        color: "white"
                                        visible: false
                                        layer.enabled: true
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.round(12 * card.s)
                                        color: Colors.surface0

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰎈"
                                            color: Colors.accent
                                            font.pixelSize: Math.round(28 * card.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                            visible: !artImg.visible
                                        }
                                    }

                                    Image {
                                        id: artImg
                                        anchors.fill: parent
                                        source: npWindow.activePlayer?.trackArtUrl || ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        visible: status === Image.Ready && source !== ""
                                        layer.enabled: true
                                        layer.effect: OpacityMask { maskSource: artMask }
                                    }
                                }

                                // Şarkı Bilgisi
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(3 * card.s)

                                    Text {
                                        Layout.fillWidth: true
                                        text: npWindow.activePlayer?.trackTitle || I18n.t("noMediaPlaying")
                                        color: Colors.foreground
                                        font.pixelSize: Math.round(14 * card.s)
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: npWindow.activePlayer?.trackArtist || I18n.t("unknownArtist")
                                        color: Colors.accent
                                        font.pixelSize: Math.round(12 * card.s)
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: (npWindow.activePlayer?.trackAlbum || "") !== ""
                                        text: npWindow.activePlayer?.trackAlbum || ""
                                        color: Colors.foregroundMuted
                                        font.pixelSize: Math.round(10 * card.s)
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        visible: (npWindow.activePlayer?.identity || "") !== ""
                                        height: Math.round(18 * card.s)
                                        width: idTxt.implicitWidth + Math.round(10 * card.s)
                                        radius: Math.round(5 * card.s)
                                        color: Colors.surface0
                                        Layout.topMargin: Math.round(2 * card.s)

                                        Text {
                                            id: idTxt
                                            anchors.centerIn: parent
                                            text: npWindow.activePlayer?.identity || ""
                                            color: Colors.foregroundMuted
                                            font.pixelSize: Math.round(9 * card.s)
                                        }
                                    }
                                }
                            }

                            // Seek Çubuğu + Zaman
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(4 * card.s)

                                Rectangle {
                                    id: progressTrack
                                    Layout.fillWidth: true
                                    height: Math.round(7 * card.s)
                                    radius: height / 2
                                    color: Colors.surface0

                                    Rectangle {
                                        height: parent.height
                                        radius: height / 2
                                        color: Colors.accent
                                        width: {
                                            const len = npWindow.activePlayer?.length || 0
                                            if (len <= 0) return 0
                                            return Math.max(0, Math.min(parent.width, parent.width * (npWindow.activePlayer.position / len)))
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        enabled: npWindow.activePlayer?.canSeek ?? false
                                        function seekAt(x) {
                                            const len = npWindow.activePlayer?.length || 0
                                            if (len <= 0) return
                                            const ratio = Math.max(0, Math.min(1, x / width))
                                            npWindow.activePlayer.position = ratio * len
                                        }
                                        onPressed: (mouse) => seekAt(mouse.x)
                                        onPositionChanged: (mouse) => { if (pressed) seekAt(mouse.x) }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: npWindow.formatTime(npWindow.activePlayer?.position)
                                        color: Colors.foregroundMuted
                                        font.pixelSize: Math.round(10 * card.s)
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: npWindow.formatTime(npWindow.activePlayer?.length)
                                        color: Colors.foregroundMuted
                                        font.pixelSize: Math.round(10 * card.s)
                                    }
                                }
                            }

                            // Kontroller
                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: Math.round(18 * card.s)

                                Rectangle {
                                    width: Math.round(36 * card.s)
                                    height: width
                                    radius: width / 2
                                    color: prevHover.containsMouse ? Colors.hover : Colors.surface0

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰒮"
                                        color: npWindow.activePlayer?.canGoPrevious ? Colors.foreground : Colors.foregroundMuted
                                        font.pixelSize: Math.round(16 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    MouseArea {
                                        id: prevHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (npWindow.activePlayer?.canGoPrevious) npWindow.activePlayer.previous()
                                    }
                                }

                                Rectangle {
                                    width: Math.round(46 * card.s)
                                    height: width
                                    radius: width / 2
                                    color: Colors.accent
                                    scale: playHover.containsMouse ? 1.07 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: npWindow.activePlayer?.isPlaying ? "󰏤" : "󰐊"
                                        color: Colors.accentText
                                        font.pixelSize: Math.round(20 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    MouseArea {
                                        id: playHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: npWindow.activePlayer?.togglePlaying()
                                    }
                                }

                                Rectangle {
                                    width: Math.round(36 * card.s)
                                    height: width
                                    radius: width / 2
                                    color: nextHover.containsMouse ? Colors.hover : Colors.surface0

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰒭"
                                        color: npWindow.activePlayer?.canGoNext ? Colors.foreground : Colors.foregroundMuted
                                        font.pixelSize: Math.round(16 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    MouseArea {
                                        id: nextHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (npWindow.activePlayer?.canGoNext) npWindow.activePlayer.next()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
