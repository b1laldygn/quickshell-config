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

            // ── Sayfa & Ortak Durum ──────────────────────────────────────────
            property string page: "main"   // "main" | "wifi" | "bluetooth" | "audio"
            property real localVolume: AudioMixerState.masterVolume
            property bool volumeDragging: false

            // Wi-Fi alt sayfası durumu
            property string selectedSsid: ""
            property bool showWifiPass: false
            property bool wifiConnectFailed: false
            property var savedConnections: []

            // Bluetooth alt sayfası durumu
            property var btDevices: []
            property string btBusyMac: ""

            // Ses cihazları alt sayfası durumu
            property var audioSinks: []
            property var audioSources: []

            Connections {
                target: AudioMixerState
                function onMasterVolumeChanged() {
                    if (!ccWindow.volumeDragging) ccWindow.localVolume = AudioMixerState.masterVolume
                }
            }

            Connections {
                target: ControlCenterState
                function onVisibleChanged() {
                    if (ControlCenterState.visible) {
                        ccWindow.page = "main"
                        ccWindow.showWifiPass = false
                        ccWindow.wifiConnectFailed = false
                    }
                }
            }

            readonly property var activePlayer: {
                const players = Mpris.players.values
                if (!players || players.length === 0) return null
                const playing = players.find(p => p.isPlaying)
                return playing || players[0]
            }

            function signalIcon(sig) {
                if (sig >= 75) return "󰤨"
                if (sig >= 50) return "󰤥"
                if (sig >= 25) return "󰤢"
                return "󰤟"
            }

            function openSubPage(target) {
                page = target
                if (target === "wifi") refreshWifi()
                else if (target === "bluetooth") refreshBt()
                else if (target === "audio") {
                    refreshAudio()
                    AudioMixerState.refreshMaster()
                    AudioMixerState.refresh()
                }
            }

            function refreshWifi() {
                NetworkState.scanning = true
                if (!wifiScanProc.running) wifiScanProc.running = true
                if (!wifiSavedProc.running) wifiSavedProc.running = true
            }

            function attemptWifiConnect() {
                const isSaved = savedConnections.includes(selectedSsid)
                wifiConnectProc.command = isSaved
                    ? ["nmcli", "connection", "up", selectedSsid]
                    : ["nmcli", "device", "wifi", "connect", selectedSsid]
                wifiConnectFailed = false
                wifiConnectProc.running = true
            }

            function attemptWifiWithPassword() {
                wifiConnectProc.command = ["nmcli", "device", "wifi", "connect", selectedSsid, "password", wifiPassInput.text]
                wifiConnectFailed = false
                wifiConnectProc.running = true
                showWifiPass = false
                wifiPassInput.text = ""
            }

            function refreshBt() {
                if (!btPairedProc.running) btPairedProc.running = true
            }

            function toggleBtDevice(dev) {
                btBusyMac = dev.mac
                btActionProc.command = dev.connected
                    ? ["bluetoothctl", "disconnect", dev.mac]
                    : ["bluetoothctl", "connect", dev.mac]
                btActionProc.running = true
            }

            function parseWpctlSection(text, sectionName, stopNames) {
                const startIdx = text.indexOf(sectionName)
                if (startIdx === -1) return []
                let endIdx = text.length
                for (const n of stopNames) {
                    const idx = text.indexOf(n, startIdx + sectionName.length)
                    if (idx !== -1 && idx < endIdx) endIdx = idx
                }
                const lines = text.slice(startIdx, endIdx).split("\n")
                const devices = []
                for (const line of lines) {
                    const m = line.match(/(\*)?\s*(\d+)\.\s+(.+?)\s+\[vol:/)
                    if (m) devices.push({ id: m[2], name: m[3].trim(), isDefault: m[1] === "*" })
                }
                return devices
            }

            function refreshAudio() {
                if (!wpctlStatusProc.running) wpctlStatusProc.running = true
            }

            function setDefaultAudio(id) {
                wpctlSetProc.command = ["wpctl", "set-default", id]
                wpctlSetProc.running = true
            }

            onVisibleChanged: {
                if (visible) {
                    OsdService.refreshBrightness()
                    AudioMixerState.refreshMaster()
                    ccWindow.localVolume = AudioMixerState.masterVolume
                }
            }
            Component.onCompleted: {
                if (visible) {
                    OsdService.refreshBrightness()
                    AudioMixerState.refreshMaster()
                    ccWindow.localVolume = AudioMixerState.masterVolume
                }
            }

            // ── Arka Plan İşlemleri ──────────────────────────────────────────
            Process {
                id: wifiScanProc
                command: ["nmcli", "-t", "-f", "SSID,SECURITY,SIGNAL,IN-USE", "device", "wifi", "list", "--rescan", "yes"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const lines = this.text.trim().split("\n").filter(l => l.length > 0)
                        const seen = new Set()
                        const list = []
                        for (const line of lines) {
                            const parts = line.split(":")
                            const ssid = parts[0]
                            if (!ssid || seen.has(ssid)) continue
                            seen.add(ssid)
                            list.push({
                                ssid: ssid,
                                security: parts[1],
                                signal: parseInt(parts[2]) || 0,
                                inUse: parts[3] === "*"
                            })
                        }
                        list.sort((a, b) => (b.inUse - a.inUse) || (b.signal - a.signal))
                        NetworkState.networks = list
                        NetworkState.scanning = false
                    }
                }
            }

            Process {
                id: wifiSavedProc
                command: ["nmcli", "-t", "-f", "NAME", "connection", "show"]
                stdout: StdioCollector {
                    onStreamFinished: ccWindow.savedConnections = this.text.trim().split("\n").filter(l => l.length > 0)
                }
            }

            Process {
                id: wifiConnectProc
                onExited: (code) => {
                    if (code !== 0) {
                        ccWindow.wifiConnectFailed = true
                        ccWindow.showWifiPass = true
                    } else {
                        ccWindow.wifiConnectFailed = false
                    }
                    ccWindow.refreshWifi()
                }
            }

            Process {
                id: btPairedProc
                command: ["bluetoothctl", "devices", "Paired"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const lines = this.text.trim().split("\n").filter(l => l.length > 0)
                        ccWindow.btDevices = lines.map(line => {
                            const parts = line.split(" ")
                            return { mac: parts[1], name: parts.slice(2).join(" "), connected: false }
                        })
                        if (!btConnectedProc.running) btConnectedProc.running = true
                    }
                }
            }

            Process {
                id: btConnectedProc
                command: ["bluetoothctl", "devices", "Connected"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const lines = this.text.trim().split("\n").filter(l => l.length > 0)
                        const connectedMacs = new Set(lines.map(l => l.split(" ")[1]))
                        ccWindow.btDevices = ccWindow.btDevices.map(d => ({
                            mac: d.mac,
                            name: d.name,
                            connected: connectedMacs.has(d.mac)
                        }))
                    }
                }
            }

            Process {
                id: btActionProc
                onExited: {
                    ccWindow.btBusyMac = ""
                    ccWindow.refreshBt()
                }
            }

            Process {
                id: wpctlStatusProc
                command: ["wpctl", "status"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        ccWindow.audioSinks = ccWindow.parseWpctlSection(
                            this.text, "Sinks:", ["Sink endpoints:", "Sources:", "Source endpoints:", "Filters:"])
                        ccWindow.audioSources = ccWindow.parseWpctlSection(
                            this.text, "Sources:", ["Source endpoints:", "Filters:"])
                    }
                }
            }

            Process {
                id: wpctlSetProc
                onExited: {
                    ccWindow.refreshAudio()
                    AudioMixerState.refreshMaster()
                }
            }

            Process { id: extToolProc }

            // ── Pencere İçeriği ──────────────────────────────────────────────
            Item {
                anchors.fill: parent
                focus: ControlCenterState.visible
                Keys.onEscapePressed: {
                    if (ccWindow.page !== "main") ccWindow.page = "main"
                    else ControlCenterState.visible = false
                }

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
                    width: Math.round(356 * s)
                    height: ccWindow.page === "main"
                        ? (mainCol.implicitHeight + Math.round(28 * s))
                        : Math.round(430 * s)
                    radius: Math.round(16 * s)
                    opacity: fx.cardOpacity
                    scale: fx.cardScale
                    transformOrigin: Item.Top
                    transform: Translate { y: fx.cardY }
                    color: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.96)
                    border.color: Colors.border
                    border.width: 1

                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    MouseArea { anchors.fill: parent; onClicked: {} }

                    // ── Ortak Üst Başlık ─────────────────────────────────────
                    RowLayout {
                        id: headerRow
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            margins: Math.round(14 * card.s)
                        }
                        spacing: Math.round(8 * card.s)

                        // Geri butonu (alt sayfalarda) veya Kontrol Merkezi ikonu
                        Rectangle {
                            width: Math.round(26 * card.s)
                            height: width
                            radius: Math.round(8 * card.s)
                            color: ccWindow.page !== "main" && backHover.containsMouse
                                ? Colors.hover
                                : Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)

                            Text {
                                anchors.centerIn: parent
                                text: ccWindow.page === "main" ? "󰕮" : "‹"
                                color: Colors.accent
                                font.pixelSize: Math.round((ccWindow.page === "main" ? 14 : 18) * card.s)
                                font.family: "JetBrainsMono Nerd Font"
                                font.bold: ccWindow.page !== "main"
                            }

                            MouseArea {
                                id: backHover
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: ccWindow.page !== "main"
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    ccWindow.showWifiPass = false
                                    ccWindow.wifiConnectFailed = false
                                    ccWindow.page = "main"
                                }
                            }
                        }

                        Text {
                            text: ccWindow.page === "wifi"
                                ? I18n.t("wifiNetworks")
                                : (ccWindow.page === "bluetooth"
                                    ? "Bluetooth"
                                    : (ccWindow.page === "audio" ? I18n.t("audioDevices") : I18n.t("controlCenter")))
                            color: Colors.foreground
                            font.pixelSize: Math.round(14 * card.s)
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        // Wi-Fi tarama göstergesi
                        Text {
                            visible: ccWindow.page === "wifi" && NetworkState.scanning
                            text: I18n.t("scanning")
                            color: Colors.accent
                            font.pixelSize: Math.round(10 * card.s)
                        }

                        // Gelişmiş ayar aracı butonu (Wi-Fi / Bluetooth alt sayfasında)
                        Rectangle {
                            visible: ccWindow.page === "wifi" || ccWindow.page === "bluetooth"
                            width: Math.round(24 * card.s)
                            height: width
                            radius: Math.round(6 * card.s)
                            color: extHover.containsMouse ? Colors.hover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "󰒓"
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(13 * card.s)
                                font.family: "JetBrainsMono Nerd Font"
                            }

                            MouseArea {
                                id: extHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    extToolProc.command = ccWindow.page === "wifi"
                                        ? ["nm-connection-editor"]
                                        : ["blueman-manager"]
                                    extToolProc.running = true
                                    ControlCenterState.visible = false
                                }
                            }
                        }

                        // Yenile butonu (alt sayfalarda)
                        Rectangle {
                            visible: ccWindow.page !== "main"
                            width: Math.round(24 * card.s)
                            height: width
                            radius: Math.round(6 * card.s)
                            color: refHover.containsMouse ? Colors.hover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "󰑓"
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(13 * card.s)
                                font.family: "JetBrainsMono Nerd Font"
                            }

                            MouseArea {
                                id: refHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ccWindow.openSubPage(ccWindow.page)
                            }
                        }

                        // Kapat butonu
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

                    // ════════════════════════════════════════════════════════
                    // SAYFA 1: ANA KONTROL MERKEZİ
                    // ════════════════════════════════════════════════════════
                    ColumnLayout {
                        id: mainCol
                        visible: ccWindow.page === "main"
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            margins: Math.round(14 * card.s)
                        }
                        spacing: Math.round(10 * card.s)

                        // Üst başlık boşluğu
                        Item { Layout.preferredHeight: Math.round(26 * card.s) }

                        // ── 2x2 Hızlı Toggle Kartları ────────────────────────
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: Math.round(8 * card.s)
                            rowSpacing: Math.round(8 * card.s)

                            // Wi-Fi (tıklayınca Kontrol Merkezi içinde Wi-Fi listesi açılır)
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
                                        font.pixelSize: Math.round(15 * card.s)
                                    }
                                }

                                MouseArea {
                                    id: wifiTileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ccWindow.openSubPage("wifi")
                                }
                            }

                            // Bluetooth (sol ikon: aç/kapat, kart/›: cihaz listesi)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(52 * card.s)
                                radius: Math.round(11 * card.s)
                                color: BluetoothStatus.powered
                                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.18)
                                    : (btTileMouse.containsMouse ? Colors.hover : Colors.surface0)
                                border.color: BluetoothStatus.powered ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.5) : Colors.border
                                border.width: 1

                                MouseArea {
                                    id: btTileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ccWindow.openSubPage("bluetooth")
                                }

                                RowLayout {
                                    z: 2
                                    anchors.fill: parent
                                    anchors.margins: Math.round(8 * card.s)
                                    spacing: Math.round(6 * card.s)

                                    Rectangle {
                                        width: Math.round(30 * card.s)
                                        height: width
                                        radius: Math.round(8 * card.s)
                                        color: btPowerMouse.containsMouse
                                            ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.25)
                                            : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: !BluetoothStatus.powered ? "󰂲" : (BluetoothStatus.connectedCount > 0 ? "󰂱" : "󰂯")
                                            color: BluetoothStatus.powered ? Colors.accent : Colors.foregroundMuted
                                            font.pixelSize: Math.round(16 * card.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }

                                        MouseArea {
                                            id: btPowerMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: BluetoothStatus.togglePower()
                                        }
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

                                    Text {
                                        text: "›"
                                        color: Colors.foregroundMuted
                                        font.pixelSize: Math.round(15 * card.s)
                                    }
                                }
                            }

                            // Rahatsız Etme (DND)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(46 * card.s)
                                radius: Math.round(11 * card.s)
                                color: SettingsState.dndEnabled
                                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.18)
                                    : (dndMouse.containsMouse ? Colors.hover : Colors.surface0)
                                border.color: SettingsState.dndEnabled ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.55) : Colors.border
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: Math.round(10 * card.s)
                                    spacing: Math.round(8 * card.s)

                                    Text {
                                        text: SettingsState.dndEnabled ? "󰂛" : "󰂚"
                                        color: SettingsState.dndEnabled ? Colors.accent : Colors.foregroundMuted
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

                                        Rectangle {
                                            width: Math.round(24 * card.s)
                                            height: Math.round(20 * card.s)
                                            radius: Math.round(6 * card.s)
                                            color: audioSubHover.containsMouse ? Colors.hover : "transparent"

                                            Text {
                                                anchors.centerIn: parent
                                                text: "›"
                                                color: Colors.foregroundMuted
                                                font.pixelSize: Math.round(14 * card.s)
                                            }

                                            MouseArea {
                                                id: audioSubHover
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ccWindow.openSubPage("audio")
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
                                            onPressed: (m) => { ccWindow.volumeDragging = true; AudioMixerState.anyDragging = true; updateVol(m.x) }
                                            onPositionChanged: (m) => { if (pressed) updateVol(m.x) }
                                            onReleased: { ccWindow.volumeDragging = false; AudioMixerState.anyDragging = false; AudioMixerState.refreshMaster() }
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
                                            text: Math.round(OsdService.brightness * 100) + "%"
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
                                            width: parent.width * Math.max(0, Math.min(1, OsdService.brightness))
                                            height: parent.height
                                            radius: height / 2
                                            color: Colors.accent
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            function updateBright(x) {
                                                OsdService.setBrightness(x / width, false)
                                            }
                                            onPressed: (m) => { OsdService.brightnessDragging = true; updateBright(m.x) }
                                            onPositionChanged: (m) => { if (pressed) updateBright(m.x) }
                                            onReleased: { OsdService.brightnessDragging = false }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Mini Now Playing Kartı ───────────────────────────
                        Rectangle {
                            visible: ccWindow.activePlayer !== null
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(54 * card.s)
                            radius: Math.round(11 * card.s)
                            color: mediaTileHover.containsMouse ? Colors.hover : Colors.surface0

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

                            RowLayout {
                                z: 2
                                anchors.fill: parent
                                anchors.margins: Math.round(8 * card.s)
                                spacing: Math.round(8 * card.s)

                                Rectangle {
                                    width: Math.round(36 * card.s)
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

                                RowLayout {
                                    spacing: Math.round(4 * card.s)
                                    z: 2

                                    Rectangle {
                                        width: Math.round(24 * card.s)
                                        height: width
                                        radius: width / 2
                                        color: "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰒮"
                                            color: ccWindow.activePlayer?.canGoPrevious ? Colors.foreground : Colors.foregroundMuted
                                            font.pixelSize: Math.round(13 * card.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (ccWindow.activePlayer?.canGoPrevious) ccWindow.activePlayer.previous()
                                        }
                                    }

                                    Rectangle {
                                        width: Math.round(28 * card.s)
                                        height: width
                                        radius: width / 2
                                        color: Colors.accent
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

                                    Rectangle {
                                        width: Math.round(24 * card.s)
                                        height: width
                                        radius: width / 2
                                        color: "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰒭"
                                            color: ccWindow.activePlayer?.canGoNext ? Colors.foreground : Colors.foregroundMuted
                                            font.pixelSize: Math.round(13 * card.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (ccWindow.activePlayer?.canGoNext) ccWindow.activePlayer.next()
                                        }
                                    }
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
                                            if (modelData.action === "settings") SettingsState.settingsVisible = true
                                            else if (modelData.action === "keybinds") KeybindsState.toggle()
                                            else if (modelData.action === "scratchpad") ScratchpadState.toggle()
                                            else if (modelData.action === "power") PowerMenuState.visible = true
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ════════════════════════════════════════════════════════
                    // SAYFA 2: WI-FI AĞLARI (KONTROL MERKEZİ İÇİNDE)
                    // ════════════════════════════════════════════════════════
                    ColumnLayout {
                        visible: ccWindow.page === "wifi"
                        anchors {
                            top: headerRow.bottom
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            margins: Math.round(14 * card.s)
                            topMargin: Math.round(10 * card.s)
                        }
                        spacing: Math.round(8 * card.s)

                        ListView {
                            id: wifiListView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: Math.round(4 * card.s)
                            model: NetworkState.networks

                            delegate: Rectangle {
                                width: wifiListView.width
                                height: Math.round(42 * card.s)
                                radius: Math.round(9 * card.s)
                                color: modelData.inUse
                                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.14)
                                    : (wifiItemMouse.containsMouse ? Colors.hover : Colors.surface0)
                                border.color: modelData.inUse ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.45) : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(10 * card.s)
                                    anchors.rightMargin: Math.round(10 * card.s)
                                    spacing: Math.round(8 * card.s)

                                    Text {
                                        text: ccWindow.signalIcon(modelData.signal)
                                        color: modelData.inUse ? Colors.accent : Colors.foreground
                                        font.pixelSize: Math.round(14 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    Text {
                                        text: modelData.ssid
                                        color: modelData.inUse ? Colors.accent : Colors.foreground
                                        font.pixelSize: Math.round(12 * card.s)
                                        font.bold: modelData.inUse
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        visible: modelData.inUse
                                        height: Math.round(18 * card.s)
                                        width: wifiConnTxt.implicitWidth + Math.round(10 * card.s)
                                        radius: height / 2
                                        color: Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.22)

                                        Text {
                                            id: wifiConnTxt
                                            anchors.centerIn: parent
                                            text: I18n.t("connected")
                                            color: Colors.accent
                                            font.pixelSize: Math.round(9 * card.s)
                                            font.bold: true
                                        }
                                    }

                                    Text {
                                        visible: modelData.security !== "--"
                                        text: "󰌾"
                                        color: Colors.foregroundMuted
                                        font.pixelSize: Math.round(11 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }
                                }

                                MouseArea {
                                    id: wifiItemMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.inUse) return
                                        ccWindow.selectedSsid = modelData.ssid
                                        ccWindow.showWifiPass = false
                                        ccWindow.wifiConnectFailed = false

                                        const isOpen = modelData.security === "--"
                                        const isSaved = ccWindow.savedConnections.includes(modelData.ssid)
                                        if (isOpen || isSaved) ccWindow.attemptWifiConnect()
                                        else ccWindow.showWifiPass = true
                                    }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: wifiListView.count === 0 && !NetworkState.scanning
                                text: I18n.t("noNetworks")
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(12 * card.s)
                                font.italic: true
                            }
                        }

                        // Wi-Fi parola giriş alanı
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: ccWindow.showWifiPass
                            spacing: Math.round(6 * card.s)

                            Text {
                                visible: ccWindow.wifiConnectFailed
                                text: I18n.t("connectFailedMessage")
                                color: Colors.danger
                                font.pixelSize: Math.round(10 * card.s)
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(6 * card.s)

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: Math.round(32 * card.s)
                                    radius: Math.round(8 * card.s)
                                    color: Colors.surface0
                                    border.color: wifiPassInput.activeFocus ? Colors.accent : Colors.border
                                    border.width: 1

                                    TextInput {
                                        id: wifiPassInput
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(10 * card.s)
                                        anchors.rightMargin: Math.round(10 * card.s)
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: Colors.foreground
                                        font.pixelSize: Math.round(12 * card.s)
                                        echoMode: TextInput.Password
                                        clip: true
                                        focus: ccWindow.page === "wifi" && ccWindow.showWifiPass
                                        Keys.onReturnPressed: ccWindow.attemptWifiWithPassword()
                                    }

                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(10 * card.s)
                                        verticalAlignment: Text.AlignVCenter
                                        text: I18n.t("passwordPlaceholder")
                                        color: Colors.foregroundMuted
                                        font.pixelSize: Math.round(12 * card.s)
                                        visible: wifiPassInput.text.length === 0
                                    }
                                }

                                Rectangle {
                                    height: Math.round(32 * card.s)
                                    width: wifiConnBtnTxt.implicitWidth + Math.round(18 * card.s)
                                    radius: Math.round(8 * card.s)
                                    color: wifiConnBtnMouse.containsMouse ? Colors.accent : Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.22)

                                    Text {
                                        id: wifiConnBtnTxt
                                        anchors.centerIn: parent
                                        text: I18n.t("connect")
                                        color: wifiConnBtnMouse.containsMouse ? Colors.accentText : Colors.accent
                                        font.pixelSize: Math.round(11 * card.s)
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: wifiConnBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ccWindow.attemptWifiWithPassword()
                                    }
                                }
                            }
                        }
                    }

                    // ════════════════════════════════════════════════════════
                    // SAYFA 3: BLUETOOTH CİHAZLARI (KONTROL MERKEZİ İÇİNDE)
                    // ════════════════════════════════════════════════════════
                    ColumnLayout {
                        visible: ccWindow.page === "bluetooth"
                        anchors {
                            top: headerRow.bottom
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            margins: Math.round(14 * card.s)
                            topMargin: Math.round(10 * card.s)
                        }
                        spacing: Math.round(8 * card.s)

                        // Güç anahtarı
                        Rectangle {
                            Layout.fillWidth: true
                            height: Math.round(38 * card.s)
                            radius: Math.round(10 * card.s)
                            color: BluetoothStatus.powered
                                ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                                : Colors.surface0
                            border.color: BluetoothStatus.powered ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.45) : Colors.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(12 * card.s)
                                anchors.rightMargin: Math.round(12 * card.s)
                                Text {
                                    text: BluetoothStatus.powered ? "󰂯  Bluetooth: On" : "󰂲  Bluetooth: Off"
                                    color: BluetoothStatus.powered ? Colors.accent : Colors.foregroundMuted
                                    font.pixelSize: Math.round(12 * card.s)
                                    font.bold: true
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: BluetoothStatus.powered ? "ON" : "OFF"
                                    color: BluetoothStatus.powered ? Colors.accent : Colors.foregroundMuted
                                    font.pixelSize: Math.round(10 * card.s)
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: BluetoothStatus.togglePower()
                            }
                        }

                        ListView {
                            id: btListView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: Math.round(5 * card.s)
                            model: ccWindow.btDevices

                            delegate: Rectangle {
                                width: btListView.width
                                height: Math.round(48 * card.s)
                                radius: Math.round(9 * card.s)
                                color: modelData.connected
                                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.14)
                                    : (btDevMouse.containsMouse ? Colors.hover : Colors.surface0)
                                border.color: modelData.connected ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.45) : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(10 * card.s)
                                    anchors.rightMargin: Math.round(10 * card.s)
                                    spacing: Math.round(10 * card.s)

                                    Text {
                                        text: modelData.connected ? "󰂱" : "󰂯"
                                        color: modelData.connected ? Colors.accent : Colors.foreground
                                        font.pixelSize: Math.round(15 * card.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(1 * card.s)

                                        Text {
                                            text: modelData.name
                                            color: modelData.connected ? Colors.accent : Colors.foreground
                                            font.pixelSize: Math.round(12 * card.s)
                                            font.bold: modelData.connected
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: modelData.connected ? I18n.t("connected") : I18n.t("notConnected")
                                            color: Colors.foregroundMuted
                                            font.pixelSize: Math.round(10 * card.s)
                                        }
                                    }

                                    Text {
                                        visible: ccWindow.btBusyMac === modelData.mac
                                        text: "..."
                                        color: Colors.accent
                                        font.pixelSize: Math.round(12 * card.s)
                                        font.bold: true
                                    }
                                }

                                MouseArea {
                                    id: btDevMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    enabled: ccWindow.btBusyMac === ""
                                    onClicked: ccWindow.toggleBtDevice(modelData)
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: btListView.count === 0
                                text: I18n.t("noPairedDevices")
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(12 * card.s)
                                font.italic: true
                            }
                        }
                    }

                    // ════════════════════════════════════════════════════════
                    // SAYFA 4: SES CİHAZLARI VE MİKSER (KONTROL MERKEZİ İÇİNDE)
                    // ════════════════════════════════════════════════════════
                    Flickable {
                        visible: ccWindow.page === "audio"
                        anchors {
                            top: headerRow.bottom
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            margins: Math.round(14 * card.s)
                            topMargin: Math.round(10 * card.s)
                        }
                        contentWidth: width
                        contentHeight: audioSubCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: audioSubCol
                            width: parent.width
                            spacing: Math.round(10 * card.s)

                            // Çıkış Cihazları
                            Text {
                                text: I18n.t("output")
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(11 * card.s)
                                font.bold: true
                            }

                            Repeater {
                                model: ccWindow.audioSinks
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    height: Math.round(36 * card.s)
                                    radius: Math.round(8 * card.s)
                                    color: modelData.isDefault
                                        ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                                        : (sinkHover.containsMouse ? Colors.hover : Colors.surface0)
                                    border.color: modelData.isDefault ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.45) : "transparent"
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(10 * card.s)
                                        anchors.rightMargin: Math.round(10 * card.s)
                                        spacing: Math.round(8 * card.s)

                                        Text {
                                            text: modelData.isDefault ? "󰕾" : "󰓃"
                                            color: modelData.isDefault ? Colors.accent : Colors.foregroundMuted
                                            font.pixelSize: Math.round(13 * card.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            color: modelData.isDefault ? Colors.accent : Colors.foreground
                                            font.pixelSize: Math.round(11 * card.s)
                                            font.bold: modelData.isDefault
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: sinkHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ccWindow.setDefaultAudio(modelData.id)
                                    }
                                }
                            }

                            // Giriş Cihazları
                            Text {
                                text: I18n.t("input")
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(11 * card.s)
                                font.bold: true
                            }

                            Repeater {
                                model: ccWindow.audioSources
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    height: Math.round(36 * card.s)
                                    radius: Math.round(8 * card.s)
                                    color: modelData.isDefault
                                        ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                                        : (srcHover.containsMouse ? Colors.hover : Colors.surface0)
                                    border.color: modelData.isDefault ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.45) : "transparent"
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(10 * card.s)
                                        anchors.rightMargin: Math.round(10 * card.s)
                                        spacing: Math.round(8 * card.s)

                                        Text {
                                            text: modelData.isDefault ? "󰍬" : "󰍭"
                                            color: modelData.isDefault ? Colors.accent : Colors.foregroundMuted
                                            font.pixelSize: Math.round(13 * card.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            color: modelData.isDefault ? Colors.accent : Colors.foreground
                                            font.pixelSize: Math.round(11 * card.s)
                                            font.bold: modelData.isDefault
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: srcHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ccWindow.setDefaultAudio(modelData.id)
                                    }
                                }
                            }

                            // Uygulama Ses Mikseri
                            Text {
                                text: I18n.t("appVolumes")
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(11 * card.s)
                                font.bold: true
                            }

                            Text {
                                visible: AudioMixerState.streams.length === 0
                                text: I18n.t("noAppsPlaying")
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(11 * card.s)
                                font.italic: true
                            }

                            Repeater {
                                model: AudioMixerState.streams
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    height: Math.round(50 * card.s)
                                    radius: Math.round(8 * card.s)
                                    color: Colors.surface0

                                    property real localStreamVol: modelData.volume
                                    property bool draggingStream: false

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: Math.round(8 * card.s)
                                        spacing: Math.round(5 * card.s)

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: Math.round(6 * card.s)

                                            Text {
                                                text: modelData.muted ? "󰝟" : "󰕾"
                                                color: modelData.muted ? Colors.danger : Colors.accent
                                                font.pixelSize: Math.round(12 * card.s)
                                                font.family: "JetBrainsMono Nerd Font"
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: AudioMixerState.toggleMute(modelData.id)
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.appName
                                                color: Colors.foreground
                                                font.pixelSize: Math.round(11 * card.s)
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                text: modelData.muted ? I18n.t("muted") : Math.round(localStreamVol * 100) + "%"
                                                color: Colors.foregroundMuted
                                                font.pixelSize: Math.round(10 * card.s)
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: Math.round(6 * card.s)
                                            radius: height / 2
                                            color: Colors.hover

                                            Rectangle {
                                                width: parent.width * Math.max(0, Math.min(1, localStreamVol))
                                                height: parent.height
                                                radius: height / 2
                                                color: modelData.muted ? Colors.foregroundMuted : Colors.accent
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                function upd(x) {
                                                    const r = Math.max(0, Math.min(1, x / width))
                                                    localStreamVol = r
                                                    AudioMixerState.setVolume(modelData.id, Math.round(r * 100))
                                                }
                                                onPressed: (m) => { draggingStream = true; AudioMixerState.anyDragging = true; upd(m.x) }
                                                onPositionChanged: (m) => { if (pressed) upd(m.x) }
                                                onReleased: { draggingStream = false; AudioMixerState.anyDragging = false; AudioMixerState.refresh() }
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
}
