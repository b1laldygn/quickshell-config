// modules/controlcenter/ControlCenter.qml
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"
import "root:/modules/common"

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: ccWindow
            property var modelData
            screen: modelData

            visible: fx.shown

            PopupFx {
                id: fx
                open: ControlCenterState.visible
            }

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: ControlCenterState.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            property real brightness: 0.5
            property bool brightnessDragging: false
            property real localVolume: AudioMixerState.masterVolume
            property bool volumeDragging: false

            Connections {
                target: AudioMixerState
                function onMasterVolumeChanged() {
                    if (!ccWindow.volumeDragging) ccWindow.localVolume = AudioMixerState.masterVolume
                }
            }

            readonly property var activePlayer: {
                const players = Mpris.players.values
                if (!players || players.length === 0) return null
                const playing = players.find(p => p.isPlaying)
                return playing || players[0]
            }

            Process {
                id: brightReadProc
                command: ["brightnessctl", "-m", "info"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const parts = this.text.trim().split(",")
                        if (parts.length > 3 && !ccWindow.brightnessDragging) {
                            const val = parseInt(parts[3]) / 100
                            if (!isNaN(val)) ccWindow.brightness = Math.max(0, Math.min(1, val))
                        }
                    }
                }
            }

            Process {
                id: brightSetProc
            }

            Timer {
                id: brightDebounce
                interval: 80
                onTriggered: {
                    const pct = Math.round(ccWindow.brightness * 100)
                    brightSetProc.command = ["brightnessctl", "set", pct + "%"]
                    brightSetProc.running = true
                }
            }

            onVisibleChanged: {
                if (visible) {
                    if (!brightReadProc.running) brightReadProc.running = true
                    AudioMixerState.refreshMaster()
                    ccWindow.localVolume = AudioMixerState.masterVolume
                }
            }
            Component.onCompleted: {
                if (visible) {
                    if (!brightReadProc.running) brightReadProc.running = true
                    AudioMixerState.refreshMaster()
                    ccWindow.localVolume = AudioMixerState.masterVolume
                }
            }

            Item {
                anchors.fill: parent
                focus: ControlCenterState.visible
                Keys.onEscapePressed: ControlCenterState.visible = false

                MouseArea {
                    anchors.fill: parent
                    onClicked: ControlCenterState.visible = false
                }

                Rectangle {
                    id: card
                    readonly property real s: SettingsState.scaleFactor
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: Math.round((SettingsState.barHeight + 8) * s)
                    anchors.leftMargin: Math.max(8, Math.min(ControlCenterState.anchorX - width / 2, parent.width - width - 8))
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
                        spacing: Math.round(10 * card.s)

                        // ── Başlık ───────────────────────────────────────────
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
                                    text: "󰕮"
                                    color: Colors.accent
                                    font.pixelSize: Math.round(14 * card.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }

                            Text {
                                text: I18n.t("controlCenter")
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
                                    onClicked: ControlCenterState.visible = false
                                }
                            }
                        }

                        // ── 2x2 Hızlı Toggle Kartları ────────────────────────
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: Math.round(8 * card.s)
                            rowSpacing: Math.round(8 * card.s)

                            // Wi-Fi
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(52 * card.s)
                                radius: Math.round(11 * card.s)
                                color: WifiStatus.connected
                                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.18)
                                    : (wifiTileMouse.containsMouse ? Colors.hover : Colors.surface0)
                                border.color: WifiStatus.connected ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.5) : Colors.border
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: Math.round(10 * card.s)
                                    spacing: Math.round(8 * card.s)

                                    Text {
                                        text: WifiStatus.connected ? "󰖩" : "󰖪"
                                        color: WifiStatus.connected ? Colors.accent : Colors.foregroundMuted
                                        font.pixelSize: Math.round(16 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Text {
                                            text: "Wi-Fi"
                                            color: Colors.foreground
                                            font.pixelSize: Math.round(11 * card.s)
                                            font.bold: true
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: WifiStatus.connected ? WifiStatus.ssid : I18n.t("notConnected")
                                            color: WifiStatus.connected ? Colors.accent : Colors.foregroundMuted
                                            font.pixelSize: Math.round(9 * card.s)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        text: "›"
                                        color: Colors.foregroundMuted
                                        font.pixelSize: Math.round(14 * card.s)
                                    }
                                }

                                MouseArea {
                                    id: wifiTileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        NetworkState.anchorX = ControlCenterState.anchorX
                                        ControlCenterState.visible = false
                                        NetworkState.visible = true
                                    }
                                }
                            }

                            // Bluetooth
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(52 * card.s)
                                radius: Math.round(11 * card.s)
                                color: BluetoothStatus.powered
                                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.18)
                                    : (btTileMouse.containsMouse ? Colors.hover : Colors.surface0)
                                border.color: BluetoothStatus.powered ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.5) : Colors.border
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: Math.round(10 * card.s)
                                    spacing: Math.round(8 * card.s)

                                    Text {
                                        text: !BluetoothStatus.powered ? "󰂲" : (BluetoothStatus.connectedCount > 0 ? "󰂱" : "󰂯")
                                        color: BluetoothStatus.powered ? Colors.accent : Colors.foregroundMuted
                                        font.pixelSize: Math.round(16 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Text {
                                            text: "Bluetooth"
                                            color: Colors.foreground
                                            font.pixelSize: Math.round(11 * card.s)
                                            font.bold: true
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: !BluetoothStatus.powered ? "Off" : (BluetoothStatus.connectedCount > 0 ? BluetoothStatus.connectedCount + " " + I18n.t("connected") : "On")
                                            color: BluetoothStatus.powered ? Colors.accent : Colors.foregroundMuted
                                            font.pixelSize: Math.round(9 * card.s)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Rectangle {
                                        width: Math.round(20 * card.s)
                                        height: width
                                        radius: Math.round(5 * card.s)
                                        color: btSubMouse.containsMouse ? Colors.hover : "transparent"
                                        z: 2

                                        Text {
                                            anchors.centerIn: parent
                                            text: "›"
                                            color: Colors.foregroundMuted
                                            font.pixelSize: Math.round(14 * card.s)
                                        }

                                        MouseArea {
                                            id: btSubMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                BluetoothListState.anchorX = ControlCenterState.anchorX
                                                ControlCenterState.visible = false
                                                BluetoothListState.visible = true
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: btTileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothStatus.togglePower()
                                }
                            }

                            // Rahatsız Etme (DND)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(46 * card.s)
                                radius: Math.round(11 * card.s)
                                color: SettingsState.dndEnabled
                                    ? Qt.rgba(Colors.warning.r, Colors.warning.g, Colors.warning.b, 0.18)
                                    : (dndMouse.containsMouse ? Colors.hover : Colors.surface0)
                                border.color: SettingsState.dndEnabled ? Qt.rgba(Colors.warning.r, Colors.warning.g, Colors.warning.b, 0.55) : Colors.border
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: Math.round(10 * card.s)
                                    spacing: Math.round(8 * card.s)

                                    Text {
                                        text: SettingsState.dndEnabled ? "󰂛" : "󰂚"
                                        color: SettingsState.dndEnabled ? Colors.warning : Colors.foregroundMuted
                                        font.pixelSize: Math.round(15 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: I18n.t("dndMode")
                                        color: Colors.foreground
                                        font.pixelSize: Math.round(11 * card.s)
                                        font.bold: SettingsState.dndEnabled
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: dndMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.toggleDnd()
                                }
                            }

                            // Bildirim Sesleri
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(46 * card.s)
                                radius: Math.round(11 * card.s)
                                color: SettingsState.notificationSounds
                                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.18)
                                    : (sndMouse.containsMouse ? Colors.hover : Colors.surface0)
                                border.color: SettingsState.notificationSounds ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.5) : Colors.border
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: Math.round(10 * card.s)
                                    spacing: Math.round(8 * card.s)

                                    Text {
                                        text: SettingsState.notificationSounds ? "󰂞" : "󰂛"
                                        color: SettingsState.notificationSounds ? Colors.accent : Colors.foregroundMuted
                                        font.pixelSize: Math.round(15 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: I18n.t("notifSoundsShort")
                                        color: Colors.foreground
                                        font.pixelSize: Math.round(11 * card.s)
                                        font.bold: SettingsState.notificationSounds
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: sndMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SettingsState.notificationSounds = !SettingsState.notificationSounds
                                }
                            }
                        }

                        // ── Ses & Parlaklık Slider Kartı ─────────────────────
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: slidersCol.implicitHeight + Math.round(18 * card.s)
                            radius: Math.round(12 * card.s)
                            color: Colors.surface0

                            ColumnLayout {
                                id: slidersCol
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    margins: Math.round(10 * card.s)
                                }
                                spacing: Math.round(10 * card.s)

                                // Ses Slider
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(4 * card.s)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(6 * card.s)

                                        Text {
                                            text: AudioMixerState.masterMuted ? "󰝟" : "󰕾"
                                            color: AudioMixerState.masterMuted ? Colors.danger : Colors.accent
                                            font.pixelSize: Math.round(14 * card.s)
                                            font.family: "JetBrainsMono Nerd Font"

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: AudioMixerState.toggleMasterMute()
                                            }
                                        }

                                        Text {
                                            text: I18n.t("systemVolume")
                                            color: Colors.foreground
                                            font.pixelSize: Math.round(11 * card.s)
                                            font.bold: true
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: AudioMixerState.masterMuted ? I18n.t("muted") : Math.round(ccWindow.localVolume * 100) + "%"
                                            color: AudioMixerState.masterMuted ? Colors.danger : Colors.accent
                                            font.pixelSize: Math.round(10 * card.s)
                                            font.bold: true
                                        }

                                        Text {
                                            text: "›"
                                            color: Colors.foregroundMuted
                                            font.pixelSize: Math.round(13 * card.s)

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    AudioDeviceListState.anchorX = ControlCenterState.anchorX
                                                    ControlCenterState.visible = false
                                                    AudioDeviceListState.visible = true
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: Math.round(8 * card.s)
                                        radius: height / 2
                                        color: Colors.hover

                                        Rectangle {
                                            width: parent.width * Math.max(0, Math.min(1, ccWindow.localVolume))
                                            height: parent.height
                                            radius: height / 2
                                            color: AudioMixerState.masterMuted ? Colors.foregroundMuted : Colors.accent
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            function updateVol(x) {
                                                const r = Math.max(0, Math.min(1, x / width))
                                                ccWindow.localVolume = r
                                                AudioMixerState.setMasterVolume(Math.round(r * 100))
                                            }
                                            onPressed: (m) => { ccWindow.volumeDragging = true; updateVol(m.x) }
                                            onPositionChanged: (m) => { if (pressed) updateVol(m.x) }
                                            onReleased: { ccWindow.volumeDragging = false; AudioMixerState.refreshMaster() }
                                        }
                                    }
                                }

                                // Parlaklık Slider
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(4 * card.s)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(6 * card.s)

                                        Text {
                                            text: "󰃞"
                                            color: Colors.accent
                                            font.pixelSize: Math.round(14 * card.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }

                                        Text {
                                            text: I18n.t("brightness")
                                            color: Colors.foreground
                                            font.pixelSize: Math.round(11 * card.s)
                                            font.bold: true
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: Math.round(ccWindow.brightness * 100) + "%"
                                            color: Colors.accent
                                            font.pixelSize: Math.round(10 * card.s)
                                            font.bold: true
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: Math.round(8 * card.s)
                                        radius: height / 2
                                        color: Colors.hover

                                        Rectangle {
                                            width: parent.width * Math.max(0, Math.min(1, ccWindow.brightness))
                                            height: parent.height
                                            radius: height / 2
                                            color: Colors.accent
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            function updateBright(x) {
                                                const r = Math.max(0, Math.min(1, x / width))
                                                ccWindow.brightness = r
                                                brightDebounce.restart()
                                            }
                                            onPressed: (m) => { ccWindow.brightnessDragging = true; updateBright(m.x) }
                                            onPositionChanged: (m) => { if (pressed) updateBright(m.x) }
                                            onReleased: { ccWindow.brightnessDragging = false }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Mini Now Playing Kartı ───────────────────────────
                        Rectangle {
                            visible: ccWindow.activePlayer !== null
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(52 * card.s)
                            radius: Math.round(11 * card.s)
                            color: mediaTileHover.containsMouse ? Colors.hover : Colors.surface0

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: Math.round(8 * card.s)
                                spacing: Math.round(10 * card.s)

                                Rectangle {
                                    width: Math.round(34 * card.s)
                                    height: width
                                    radius: Math.round(7 * card.s)
                                    color: Colors.backgroundAlt
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: ccWindow.activePlayer?.trackArtUrl || ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        visible: status === Image.Ready && source !== ""
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰝚"
                                        color: Colors.accent
                                        font.pixelSize: Math.round(15 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                        visible: (ccWindow.activePlayer?.trackArtUrl || "") === ""
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: ccWindow.activePlayer?.trackTitle || ""
                                        color: Colors.foreground
                                        font.pixelSize: Math.round(11 * card.s)
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: ccWindow.activePlayer?.trackArtist || I18n.t("unknownArtist")
                                        color: Colors.foregroundMuted
                                        font.pixelSize: Math.round(9 * card.s)
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    width: Math.round(28 * card.s)
                                    height: width
                                    radius: width / 2
                                    color: Colors.accent
                                    z: 2

                                    Text {
                                        anchors.centerIn: parent
                                        text: ccWindow.activePlayer?.isPlaying ? "󰏤" : "󰐊"
                                        color: Colors.accentText
                                        font.pixelSize: Math.round(13 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ccWindow.activePlayer?.togglePlaying()
                                    }
                                }
                            }

                            MouseArea {
                                id: mediaTileHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    NowPlayingState.anchorX = ControlCenterState.anchorX
                                    ControlCenterState.visible = false
                                    NowPlayingState.visible = true
                                }
                            }
                        }

                        // ── Alt Hızlı Eylemler ───────────────────────────────
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(6 * card.s)

                            Repeater {
                                model: [
                                    { icon: "󰒓", action: "settings" },
                                    { icon: "󰌌", action: "keybinds" },
                                    { icon: "󰘸", action: "scratchpad" },
                                    { icon: "󰐥", action: "power" }
                                ]

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(32 * card.s)
                                    radius: Math.round(8 * card.s)
                                    color: actHover.containsMouse
                                        ? (modelData.action === "power" ? Qt.rgba(Colors.danger.r, Colors.danger.g, Colors.danger.b, 0.22) : Colors.hover)
                                        : Colors.surface0

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.icon
                                        color: actHover.containsMouse && modelData.action === "power" ? Colors.danger : Colors.foreground
                                        font.pixelSize: Math.round(14 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    MouseArea {
                                        id: actHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ControlCenterState.visible = false
                                            if (modelData.action === "settings") SettingsState.visible = true
                                            else if (modelData.action === "keybinds") KeybindsState.toggle()
                                            else if (modelData.action === "scratchpad") ScratchpadState.toggle()
                                            else if (modelData.action === "power") PowerMenuState.visible = true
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
}
