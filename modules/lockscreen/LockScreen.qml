// modules/lockscreen/LockScreen.qml
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "root:/config"
import "root:/services"

Scope {
    id: root

    WlSessionLock {
        id: sessionLock
        locked: LockState.locked

        WlSessionLockSurface {
            id: lockSurface
            color: Colors.background

            readonly property real s: SettingsState.scaleFactor
            property date now: new Date()
            property bool showPassword: false
            property bool entered: false
            property bool exitStage: false
            readonly property bool exiting: LockState.unlocking
            readonly property bool uiVisible: entered && !exitStage

            readonly property var players: Mpris.players.values
            readonly property var activePlayer: {
                if (!players || players.length === 0) return null
                const idx = Math.max(0, Math.min(NowPlayingState.selectedIndex, players.length - 1))
                return players[idx]
            }

            function greetingText() {
                const h = lockSurface.now.getHours()
                if (h >= 5 && h < 12) return I18n.t("goodMorning")
                if (h >= 12 && h < 18) return I18n.t("goodAfternoon")
                if (h >= 18 && h < 23) return I18n.t("goodEvening")
                return I18n.t("goodNight")
            }

            function batteryIcon() {
                if (Battery.charging) return "󰂄"
                const p = Battery.percentage
                if (p >= 0.9) return "󰁹"
                if (p >= 0.6) return "󰂀"
                if (p >= 0.3) return "󰁾"
                if (p >= 0.15) return "󰁻"
                return "󰁺"
            }

            Connections {
                target: LockState
                function onUnlockingChanged() {
                    if (LockState.unlocking) {
                        unlockStageTimer.restart()
                    } else {
                        unlockStageTimer.stop()
                        lockSurface.exitStage = false
                    }
                }
            }

            Timer {
                id: enterDelayTimer
                interval: 85
                running: true
                repeat: false
                onTriggered: {
                    lockSurface.entered = true
                    pwdInput.forceActiveFocus()
                }
            }

            Timer {
                id: unlockStageTimer
                interval: 240
                repeat: false
                onTriggered: lockSurface.exitStage = true
            }

            Timer {
                interval: 1000
                running: true
                repeat: true
                onTriggered: lockSurface.now = new Date()
            }

            Timer {
                interval: 500
                repeat: true
                running: lockSurface.activePlayer?.playbackState === MprisPlaybackState.Playing
                onTriggered: lockSurface.activePlayer.positionChanged()
            }

            Item {
                anchors.fill: parent
                opacity: lockSurface.exitStage ? 0.0 : (lockSurface.entered ? 1.0 : 0.0)
                Behavior on opacity {
                    NumberAnimation {
                        duration: lockSurface.exitStage ? 540 : 720
                        easing.type: Easing.OutQuint
                    }
                }

                // Boşluğa tıklayınca parola kutusuna odaklan
                MouseArea {
                    anchors.fill: parent
                    onClicked: pwdInput.forceActiveFocus()
                }

                // ── Bulanık + Hafif Zoom Efektli Duvar Kağıdı ────────────────
                Rectangle {
                    anchors.fill: parent
                    color: Colors.background
                }

                Item {
                    anchors.fill: parent
                    scale: lockSurface.uiVisible ? 1.01 : (lockSurface.exitStage ? 1.0 : 1.045)
                    Behavior on scale {
                        NumberAnimation {
                            duration: lockSurface.exitStage ? 560 : 1050
                            easing.type: Easing.OutQuint
                        }
                    }

                    Image {
                        id: bgImg
                        anchors.fill: parent
                        source: WallpaperService.currentWallpaperPath
                            ? "file://" + WallpaperService.currentWallpaperPath
                            : ""
                        sourceSize.width: lockSurface.width > 0 ? lockSurface.width : 1920
                        sourceSize.height: lockSurface.height > 0 ? lockSurface.height : 1080
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready && source !== ""
                        onStatusChanged: {
                            if (status === Image.Ready && !lockSurface.entered && enterDelayTimer.running) {
                                enterDelayTimer.interval = 24
                                enterDelayTimer.restart()
                            }
                        }
                    }

                    FastBlur {
                        anchors.fill: bgImg
                        source: bgImg
                        radius: 48
                        cached: true
                        visible: bgImg.visible
                        opacity: lockSurface.uiVisible ? 1.0 : 0.0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: lockSurface.exitStage ? 520 : 920
                                easing.type: Easing.OutQuint
                            }
                        }
                    }
                }

                // Renk derinliği sağlayan koyu vinyet + hafif yüzen ortam ışıkları
                Rectangle {
                    anchors.fill: parent
                    opacity: lockSurface.uiVisible ? 1.0 : 0.35
                    Behavior on opacity { NumberAnimation { duration: 760; easing.type: Easing.OutQuint } }
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.44)
                        }
                        GradientStop {
                            position: 0.55
                            color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.56)
                        }
                        GradientStop {
                            position: 1.0
                            color: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.78)
                        }
                    }
                }

                // Yavaşça süzülen 1. ortam vurgu küresi (sol üst -> orta)
                Item {
                    id: orb1Wrap
                    property real driftX: 0.0
                    property real driftY: 0.0
                    width: Math.round(520 * lockSurface.s)
                    height: width
                    x: lockSurface.width * (0.10 + 0.16 * driftX)
                    y: lockSurface.height * (0.06 + 0.16 * driftY)
                    opacity: lockSurface.uiVisible ? 0.16 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 360 } }

                    SequentialAnimation on driftX {
                        running: true
                        loops: Animation.Infinite
                        NumberAnimation { to: 1.0; duration: 9000; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.0; duration: 9000; easing.type: Easing.InOutSine }
                    }
                    SequentialAnimation on driftY {
                        running: true
                        loops: Animation.Infinite
                        NumberAnimation { to: 1.0; duration: 11000; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.0; duration: 11000; easing.type: Easing.InOutSine }
                    }

                    Item {
                        id: orb1Source
                        anchors.fill: parent
                        visible: false
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.48
                            height: width
                            radius: width / 2
                            color: Colors.accent
                        }
                    }
                    FastBlur {
                        anchors.fill: parent
                        source: orb1Source
                        radius: 96
                        cached: true
                    }
                }

                // Yavaşça süzülen 2. ortam vurgu küresi (sağ alt)
                Item {
                    id: orb2Wrap
                    property real driftX: 0.0
                    property real driftY: 0.0
                    width: Math.round(460 * lockSurface.s)
                    height: width
                    x: lockSurface.width * (0.58 - 0.12 * driftX)
                    y: lockSurface.height * (0.52 - 0.12 * driftY)
                    opacity: lockSurface.uiVisible ? 0.12 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 360 } }

                    SequentialAnimation on driftX {
                        running: true
                        loops: Animation.Infinite
                        NumberAnimation { to: 1.0; duration: 10500; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.0; duration: 10500; easing.type: Easing.InOutSine }
                    }
                    SequentialAnimation on driftY {
                        running: true
                        loops: Animation.Infinite
                        NumberAnimation { to: 1.0; duration: 8500; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.0; duration: 8500; easing.type: Easing.InOutSine }
                    }

                    Item {
                        id: orb2Source
                        anchors.fill: parent
                        visible: false
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.48
                            height: width
                            radius: width / 2
                            color: Colors.accent
                        }
                    }
                    FastBlur {
                        anchors.fill: parent
                        source: orb2Source
                        radius: 96
                        cached: true
                    }
                }

                // ── Üst Bilgi Çubuğu (Yukarıdan kayarak gelir) ────────────────
                RowLayout {
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: Math.round(22 * lockSurface.s)
                        leftMargin: Math.round(28 * lockSurface.s)
                        rightMargin: Math.round(28 * lockSurface.s)
                    }
                    opacity: lockSurface.uiVisible ? 1.0 : 0.0
                    transform: Translate {
                        y: lockSurface.uiVisible ? 0 : Math.round(-22 * lockSurface.s)
                        Behavior on y { NumberAnimation { duration: lockSurface.exitStage ? 500 : 820; easing.type: Easing.OutQuint } }
                    }
                    Behavior on opacity { NumberAnimation { duration: lockSurface.exitStage ? 460 : 700; easing.type: Easing.OutQuint } }

                    // Sol: Kullanıcı@Makine pill'i
                    Rectangle {
                        height: Math.round(32 * lockSurface.s)
                        width: hostRow.implicitWidth + Math.round(22 * lockSurface.s)
                        radius: height / 2
                        color: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.76)
                        border.color: Colors.border
                        border.width: 1

                        RowLayout {
                            id: hostRow
                            anchors.centerIn: parent
                            spacing: Math.round(7 * lockSurface.s)

                            Text {
                                text: "󰌽"
                                color: Colors.accent
                                font.pixelSize: Math.round(14 * lockSurface.s)
                                font.family: "JetBrainsMono Nerd Font"
                            }

                            Text {
                                text: LockState.hostname
                                    ? (LockState.username + "@" + LockState.hostname)
                                    : LockState.username
                                color: Colors.foreground
                                font.pixelSize: Math.round(12 * lockSurface.s)
                                font.family: "JetBrainsMono Nerd Font"
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Sağ: Hava Durumu + Ağ + Bluetooth + Batarya
                    Rectangle {
                        height: Math.round(32 * lockSurface.s)
                        width: statusPillRow.implicitWidth + Math.round(24 * lockSurface.s)
                        radius: height / 2
                        color: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.76)
                        border.color: Colors.border
                        border.width: 1

                        RowLayout {
                            id: statusPillRow
                            anchors.centerIn: parent
                            spacing: Math.round(12 * lockSurface.s)

                            // Hava Durumu
                            RowLayout {
                                visible: WeatherState.loaded
                                spacing: Math.round(5 * lockSurface.s)
                                Text {
                                    text: WeatherState.icon
                                    color: Colors.accent
                                    font.pixelSize: Math.round(14 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                                Text {
                                    text: Math.round(WeatherState.tempC) + "°C"
                                    color: Colors.foreground
                                    font.pixelSize: Math.round(12 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                visible: WeatherState.loaded
                                width: 1
                                height: Math.round(14 * lockSurface.s)
                                color: Colors.border
                            }

                            // Wi-Fi
                            RowLayout {
                                spacing: Math.round(5 * lockSurface.s)
                                Text {
                                    text: WifiStatus.connected ? "󰤨" : "󰤭"
                                    color: WifiStatus.connected ? Colors.accent : Colors.foregroundMuted
                                    font.pixelSize: Math.round(14 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                                Text {
                                    visible: WifiStatus.connected && WifiStatus.ssid !== ""
                                    text: WifiStatus.ssid
                                    color: Colors.foreground
                                    font.pixelSize: Math.round(11 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }

                            // Bluetooth
                            RowLayout {
                                visible: BluetoothStatus.powered
                                spacing: Math.round(3 * lockSurface.s)
                                Text {
                                    text: "󰂯"
                                    color: BluetoothStatus.connectedCount > 0 ? Colors.accent : Colors.foregroundMuted
                                    font.pixelSize: Math.round(13 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                                Text {
                                    visible: BluetoothStatus.connectedCount > 0
                                    text: String(BluetoothStatus.connectedCount)
                                    color: Colors.foreground
                                    font.pixelSize: Math.round(11 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }

                            Rectangle {
                                visible: Battery.available
                                width: 1
                                height: Math.round(14 * lockSurface.s)
                                color: Colors.border
                            }

                            // Batarya
                            RowLayout {
                                visible: Battery.available
                                spacing: Math.round(5 * lockSurface.s)
                                Text {
                                    text: lockSurface.batteryIcon()
                                    color: Battery.percentage < 0.15 && !Battery.charging
                                        ? Colors.danger
                                        : (Battery.charging ? Colors.success : Colors.foreground)
                                    font.pixelSize: Math.round(14 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                                Text {
                                    text: Math.round(Battery.percentage * 100) + "%"
                                    color: Colors.foreground
                                    font.pixelSize: Math.round(12 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }
                        }
                    }
                }

                // ── Üst Merkez: Canlı Nabızlı Büyük Saat & Tarih ──────────────
                ColumnLayout {
                    id: clockHero
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Math.round(Math.max(66 * lockSurface.s, parent.height * 0.08))
                    spacing: Math.round(4 * lockSurface.s)
                    opacity: lockSurface.uiVisible ? 1.0 : 0.0
                    scale: lockSurface.uiVisible ? 1.0 : (lockSurface.exitStage ? 0.94 : 0.94)
                    transform: Translate {
                        y: lockSurface.uiVisible ? 0 : Math.round(-28 * lockSurface.s)
                        Behavior on y { NumberAnimation { duration: lockSurface.exitStage ? 520 : 880; easing.type: Easing.OutQuint } }
                    }
                    Behavior on opacity { NumberAnimation { duration: lockSurface.exitStage ? 480 : 740; easing.type: Easing.OutQuint } }
                    Behavior on scale { NumberAnimation { duration: lockSurface.exitStage ? 520 : 880; easing.type: Easing.OutQuint } }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: Math.round(6 * lockSurface.s)

                        Text {
                            text: TimeFormat.hour(lockSurface.now)
                            color: "#F5F5F5"
                            font.pixelSize: Math.round(80 * lockSurface.s)
                            font.family: "JetBrainsMono Nerd Font"
                            font.bold: true
                        }

                        // İki nokta nefes alma animasyonu
                        Text {
                            text: ":"
                            color: Colors.accent
                            font.pixelSize: Math.round(74 * lockSurface.s)
                            font.family: "JetBrainsMono Nerd Font"
                            font.bold: true
                            opacity: (lockSurface.now.getSeconds() % 2 === 0) ? 1.0 : 0.35
                            Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.InOutQuad } }
                        }

                        Text {
                            text: TimeFormat.pad(lockSurface.now.getMinutes())
                            color: "#F5F5F5"
                            font.pixelSize: Math.round(80 * lockSurface.s)
                            font.family: "JetBrainsMono Nerd Font"
                            font.bold: true
                        }

                        ColumnLayout {
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: Math.round(14 * lockSurface.s)
                            Layout.leftMargin: Math.round(4 * lockSurface.s)
                            spacing: 0

                            Text {
                                text: TimeFormat.seconds(lockSurface.now)
                                color: Colors.accent
                                font.pixelSize: Math.round(25 * lockSurface.s)
                                font.family: "JetBrainsMono Nerd Font"
                                font.bold: true
                            }

                            Text {
                                visible: TimeFormat.suffix(lockSurface.now) !== ""
                                text: TimeFormat.suffix(lockSurface.now)
                                color: Colors.foregroundMuted
                                font.pixelSize: Math.round(13 * lockSurface.s)
                                font.family: "JetBrainsMono Nerd Font"
                                font.bold: true
                            }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: TimeFormat.dateText(lockSurface.now)
                        color: Colors.accent
                        font.pixelSize: Math.round(15 * lockSurface.s)
                        font.family: "JetBrainsMono Nerd Font"
                        font.weight: Font.Medium
                    }
                }

                // ── Merkez Glassmorphic Giriş Kartı ───────────────────────────
                Item {
                    id: authContainer
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: Math.round(30 * lockSurface.s)
                    width: Math.round(388 * lockSurface.s)
                    height: authCard.height

                    property real shakeX: 0
                    opacity: lockSurface.uiVisible ? 1.0 : 0.0
                    scale: lockSurface.uiVisible ? 1.0 : (lockSurface.exitStage ? 0.92 : 0.92)
                    transform: Translate {
                        x: authContainer.shakeX
                        y: lockSurface.uiVisible ? 0 : (lockSurface.exitStage ? Math.round(-18 * lockSurface.s) : Math.round(32 * lockSurface.s))
                        Behavior on y {
                            NumberAnimation {
                                duration: lockSurface.exitStage ? 520 : 940
                                easing.type: lockSurface.exitStage ? Easing.InOutCubic : Easing.OutQuint
                            }
                        }
                    }
                    Behavior on opacity { NumberAnimation { duration: lockSurface.exitStage ? 480 : 760; easing.type: Easing.OutQuint } }
                    Behavior on scale {
                        NumberAnimation {
                            duration: lockSurface.exitStage ? 520 : 940
                            easing.type: lockSurface.exitStage ? Easing.InOutCubic : Easing.OutQuint
                        }
                    }

                    Connections {
                        target: LockState
                        function onShakeCounterChanged() {
                            if (LockState.shakeCounter > 0) shakeAnim.restart()
                        }
                    }

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: authContainer; property: "shakeX"; to: -13; duration: 42; easing.type: Easing.OutQuad }
                        NumberAnimation { target: authContainer; property: "shakeX"; to: 13; duration: 52; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: authContainer; property: "shakeX"; to: -9; duration: 52; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: authContainer; property: "shakeX"; to: 9; duration: 52; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: authContainer; property: "shakeX"; to: -4; duration: 42; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: authContainer; property: "shakeX"; to: 0; duration: 42; easing.type: Easing.OutQuad }
                    }

                    // Kart arkası yumuşak accent parlama
                    Rectangle {
                        anchors.centerIn: authCard
                        width: authCard.width + Math.round(14 * lockSurface.s)
                        height: authCard.height + Math.round(14 * lockSurface.s)
                        radius: Math.round(26 * lockSurface.s)
                        color: "transparent"
                        border.width: 2
                        border.color: LockState.unlocking
                            ? Qt.rgba(Colors.success.r, Colors.success.g, Colors.success.b, 0.35)
                            : (LockState.authFailed
                                ? Qt.rgba(Colors.danger.r, Colors.danger.g, Colors.danger.b, 0.35)
                                : Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, pwdInput.activeFocus ? 0.22 : 0.08))
                        Behavior on border.color { ColorAnimation { duration: 200 } }
                    }

                    Rectangle {
                        id: authCard
                        width: parent.width
                        height: authCol.implicitHeight + Math.round(44 * lockSurface.s)
                        radius: Math.round(20 * lockSurface.s)
                        color: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.84)
                        border.color: LockState.unlocking
                            ? Colors.success
                            : (LockState.authFailed
                                ? Qt.rgba(Colors.danger.r, Colors.danger.g, Colors.danger.b, 0.8)
                                : Colors.border)
                        border.width: 1
                        clip: true

                        Behavior on border.color { ColorAnimation { duration: 180 } }

                        // Üst cam parıltısı (glass sheen)
                        Rectangle {
                            anchors { top: parent.top; left: parent.left; right: parent.right }
                            height: Math.round(1 * lockSurface.s)
                            color: Qt.rgba(1, 1, 1, 0.16)
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: pwdInput.forceActiveFocus()
                        }

                        ColumnLayout {
                            id: authCol
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: Math.round(22 * lockSurface.s)
                            }
                            spacing: Math.round(14 * lockSurface.s)

                            // Dönen halka efektli Kullanıcı Avatar Rozeti
                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                width: Math.round(68 * lockSurface.s)
                                height: width

                                // Dönen halka (checking sırasında döner, boştayken hafif nefes alır)
                                Canvas {
                                    id: haloCanvas
                                    anchors.fill: parent
                                    property color ringColor: LockState.unlocking
                                        ? Colors.success
                                        : (LockState.authFailed ? Colors.danger : Colors.accent)
                                    onRingColorChanged: requestPaint()
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d")
                                        ctx.reset()
                                        const cx = width / 2
                                        const cy = height / 2
                                        const r = Math.min(cx, cy) - 3
                                        ctx.lineWidth = 2.2
                                        ctx.lineCap = "round"
                                        ctx.strokeStyle = ringColor
                                        ctx.beginPath()
                                        ctx.arc(cx, cy, r, -Math.PI * 0.4, Math.PI * 0.65)
                                        ctx.stroke()
                                        ctx.globalAlpha = 0.35
                                        ctx.beginPath()
                                        ctx.arc(cx, cy, r, Math.PI * 0.8, Math.PI * 1.45)
                                        ctx.stroke()
                                    }

                                    RotationAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: LockState.checking ? 900 : 12000
                                        loops: Animation.Infinite
                                        running: true
                                    }
                                }

                                Rectangle {
                                    id: avatarBadge
                                    anchors.centerIn: parent
                                    width: Math.round(54 * lockSurface.s)
                                    height: width
                                    radius: width / 2
                                    color: LockState.unlocking
                                        ? Qt.rgba(Colors.success.r, Colors.success.g, Colors.success.b, 0.22)
                                        : (LockState.authFailed
                                            ? Qt.rgba(Colors.danger.r, Colors.danger.g, Colors.danger.b, 0.18)
                                            : Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16))
                                    border.color: LockState.unlocking
                                        ? Colors.success
                                        : (LockState.authFailed ? Colors.danger : Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.45))
                                    border.width: 1

                                    Behavior on color { ColorAnimation { duration: 180 } }
                                    Behavior on border.color { ColorAnimation { duration: 180 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: LockState.unlocking
                                            ? "󰄬"
                                            : (LockState.checking
                                                ? "󰔟"
                                                : (LockState.authFailed ? "󰌾" : LockState.username.charAt(0).toUpperCase()))
                                        color: LockState.unlocking
                                            ? Colors.success
                                            : (LockState.authFailed ? Colors.danger : Colors.accent)
                                        font.pixelSize: Math.round(22 * lockSurface.s)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.bold: true
                                    }
                                }
                            }

                            // Selamlama
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: lockSurface.greetingText() + ", " + LockState.username
                                color: Colors.foreground
                                font.pixelSize: Math.round(15 * lockSurface.s)
                                font.family: "JetBrainsMono Nerd Font"
                                font.bold: true
                            }

                            // Parola Kutusu
                            Rectangle {
                                Layout.fillWidth: true
                                height: Math.round(46 * lockSurface.s)
                                radius: Math.round(12 * lockSurface.s)
                                color: Colors.surface0
                                border.width: 2
                                border.color: LockState.unlocking
                                    ? Colors.success
                                    : (LockState.authFailed
                                        ? Colors.danger
                                        : ((pwdInput.activeFocus || LockState.checking) ? Colors.accent : Colors.border))

                                Behavior on border.color { ColorAnimation { duration: 160 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(14 * lockSurface.s)
                                    anchors.rightMargin: Math.round(8 * lockSurface.s)
                                    spacing: Math.round(8 * lockSurface.s)

                                    Text {
                                        id: keyGlyph
                                        text: "󰢏"
                                        color: LockState.unlocking
                                            ? Colors.success
                                            : (LockState.authFailed ? Colors.danger : Colors.accent)
                                        font.pixelSize: Math.round(15 * lockSurface.s)
                                        font.family: "JetBrainsMono Nerd Font"

                                        SequentialAnimation {
                                            id: keyPulse
                                            NumberAnimation { target: keyGlyph; property: "scale"; to: 1.24; duration: 75; easing.type: Easing.OutQuad }
                                            NumberAnimation { target: keyGlyph; property: "scale"; to: 1.0; duration: 110; easing.type: Easing.OutQuad }
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: I18n.t("enterPassword")
                                            color: Colors.foregroundMuted
                                            font.pixelSize: Math.round(13 * lockSurface.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                            visible: pwdInput.text.length === 0
                                        }

                                        TextInput {
                                            id: pwdInput
                                            anchors.fill: parent
                                            verticalAlignment: TextInput.AlignVCenter
                                            color: Colors.foreground
                                            selectionColor: Colors.accent
                                            selectedTextColor: Colors.accentText
                                            font.pixelSize: Math.round(13 * lockSurface.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                            echoMode: lockSurface.showPassword ? TextInput.Normal : TextInput.Password
                                            passwordCharacter: "•"
                                            passwordMaskDelay: 0
                                            enabled: !LockState.checking && !LockState.unlocking
                                            focus: true
                                            clip: true
                                            text: LockState.passwordInput

                                            onTextChanged: {
                                                if (text !== LockState.passwordInput) {
                                                    LockState.passwordInput = text
                                                    keyPulse.restart()
                                                    if (LockState.authFailed && text.length > 0) {
                                                        LockState.authFailed = false
                                                        LockState.statusMessage = ""
                                                    }
                                                }
                                            }

                                            Keys.onPressed: (event) => {
                                                if (event.key === Qt.Key_CapsLock) {
                                                    LockState.capsLockOn = !LockState.capsLockOn
                                                } else {
                                                    LockState.refreshCapsLock()
                                                }
                                            }

                                            onAccepted: LockState.submitPassword()
                                        }
                                    }

                                    // Parolayı göster/gizle
                                    Rectangle {
                                        width: Math.round(28 * lockSurface.s)
                                        height: width
                                        radius: Math.round(8 * lockSurface.s)
                                        color: eyeHover.containsMouse ? Colors.hover : "transparent"
                                        visible: LockState.passwordInput.length > 0
                                        scale: eyeHover.containsMouse ? 1.08 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 120 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: lockSurface.showPassword ? "󰈉" : "󰈈"
                                            color: Colors.foregroundMuted
                                            font.pixelSize: Math.round(14 * lockSurface.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }

                                        MouseArea {
                                            id: eyeHover
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                lockSurface.showPassword = !lockSurface.showPassword
                                                pwdInput.forceActiveFocus()
                                            }
                                        }
                                    }

                                    // Giriş / Kilidi Aç butonu
                                    Rectangle {
                                        width: Math.round(32 * lockSurface.s)
                                        height: width
                                        radius: Math.round(9 * lockSurface.s)
                                        color: LockState.unlocking
                                            ? Colors.success
                                            : ((LockState.passwordInput.length > 0 || LockState.checking) ? Colors.accent : Colors.surface1)
                                        opacity: LockState.checking ? 0.65 : 1.0
                                        scale: submitHover.containsMouse ? 1.08 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 120 } }
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: LockState.unlocking ? "󰄬" : (LockState.checking ? "󰔟" : "󰁔")
                                            color: (LockState.passwordInput.length > 0 || LockState.checking || LockState.unlocking)
                                                ? Colors.accentText
                                                : Colors.foregroundMuted
                                            font.pixelSize: Math.round(15 * lockSurface.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }

                                        MouseArea {
                                            id: submitHover
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            enabled: !LockState.checking && !LockState.unlocking
                                            onClicked: LockState.submitPassword()
                                        }
                                    }
                                }
                            }

                            // Durum / Hata / Caps Lock Uyarısı
                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: Math.round(8 * lockSurface.s)
                                visible: LockState.capsLockOn || LockState.checking || LockState.statusMessage !== ""

                                Rectangle {
                                    visible: LockState.capsLockOn
                                    height: Math.round(22 * lockSurface.s)
                                    width: capsRow.implicitWidth + Math.round(14 * lockSurface.s)
                                    radius: height / 2
                                    color: Qt.rgba(Colors.warning.r, Colors.warning.g, Colors.warning.b, 0.16)
                                    border.color: Qt.rgba(Colors.warning.r, Colors.warning.g, Colors.warning.b, 0.45)
                                    border.width: 1

                                    RowLayout {
                                        id: capsRow
                                        anchors.centerIn: parent
                                        spacing: Math.round(4 * lockSurface.s)
                                        Text {
                                            text: "󰪛"
                                            color: Colors.warning
                                            font.pixelSize: Math.round(11 * lockSurface.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }
                                        Text {
                                            text: I18n.t("capsLockOn")
                                            color: Colors.warning
                                            font.pixelSize: Math.round(10 * lockSurface.s)
                                            font.family: "JetBrainsMono Nerd Font"
                                        }
                                    }
                                }

                                Text {
                                    visible: LockState.checking || LockState.statusMessage !== ""
                                    text: LockState.checking ? I18n.t("checkingPassword") : LockState.statusMessage
                                    color: LockState.checking ? Colors.accent : Colors.danger
                                    font.pixelSize: Math.round(11 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }
                        }
                    }
                }

                // ── Alt Sol: Canlı Ekolayzırlı Etkileşimli Medya Kartı ───────
                Rectangle {
                    visible: lockSurface.activePlayer !== null
                    anchors {
                        bottom: parent.bottom
                        left: parent.left
                        bottomMargin: Math.round(24 * lockSurface.s)
                        leftMargin: Math.round(28 * lockSurface.s)
                    }
                    width: Math.round(350 * lockSurface.s)
                    height: Math.round(80 * lockSurface.s)
                    radius: Math.round(16 * lockSurface.s)
                    color: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.82)
                    border.color: Colors.border
                    border.width: 1
                    opacity: lockSurface.uiVisible ? 1.0 : 0.0
                    transform: Translate {
                        y: lockSurface.uiVisible ? 0 : Math.round(24 * lockSurface.s)
                        Behavior on y { NumberAnimation { duration: lockSurface.exitStage ? 500 : 860; easing.type: Easing.OutQuint } }
                    }
                    Behavior on opacity { NumberAnimation { duration: lockSurface.exitStage ? 460 : 720; easing.type: Easing.OutQuint } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(10 * lockSurface.s)
                        spacing: Math.round(10 * lockSurface.s)

                        // Albüm Kapağı
                        Item {
                            width: Math.round(58 * lockSurface.s)
                            height: width

                            Rectangle {
                                id: lockArtMask
                                anchors.fill: parent
                                radius: Math.round(10 * lockSurface.s)
                                color: "white"
                                visible: false
                                layer.enabled: true
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: Math.round(10 * lockSurface.s)
                                color: Colors.surface0
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰎈"
                                    color: Colors.accent
                                    font.pixelSize: Math.round(22 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                    visible: !lockArtImg.visible
                                }
                            }

                            Image {
                                id: lockArtImg
                                anchors.fill: parent
                                source: lockSurface.activePlayer?.trackArtUrl || ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                visible: status === Image.Ready && source !== ""
                                layer.enabled: true
                                layer.effect: OpacityMask { maskSource: lockArtMask }
                            }
                        }

                        // Şarkı Adı, Sanatçı & Canlı Çubuklar + İlerleme
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(3 * lockSurface.s)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(6 * lockSurface.s)

                                Text {
                                    Layout.fillWidth: true
                                    text: lockSurface.activePlayer?.trackTitle || I18n.t("noMediaPlaying")
                                    color: Colors.foreground
                                    font.pixelSize: Math.round(12 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                // Mini müzik ekolayzır çubukları
                                RowLayout {
                                    spacing: Math.round(2 * lockSurface.s)
                                    Layout.preferredHeight: Math.round(14 * lockSurface.s)
                                    Layout.alignment: Qt.AlignVCenter

                                    Repeater {
                                        model: [320, 480, 390, 520]
                                        delegate: Rectangle {
                                            id: eqBar
                                            Layout.preferredWidth: Math.round(3 * lockSurface.s)
                                            Layout.preferredHeight: Math.round(4 * lockSurface.s)
                                            Layout.alignment: Qt.AlignBottom
                                            radius: width / 2
                                            color: Colors.accent
                                            opacity: lockSurface.activePlayer?.isPlaying ? 0.95 : 0.35

                                            SequentialAnimation on Layout.preferredHeight {
                                                running: lockSurface.activePlayer?.isPlaying ?? false
                                                loops: Animation.Infinite
                                                onRunningChanged: if (!running) eqBar.Layout.preferredHeight = Math.round(4 * lockSurface.s)
                                                NumberAnimation {
                                                    to: Math.round(13 * lockSurface.s)
                                                    duration: modelData
                                                    easing.type: Easing.InOutQuad
                                                }
                                                NumberAnimation {
                                                    to: Math.round(4 * lockSurface.s)
                                                    duration: modelData
                                                    easing.type: Easing.InOutQuad
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: lockSurface.activePlayer?.trackArtist || I18n.t("unknownArtist")
                                color: Colors.accent
                                font.pixelSize: Math.round(10 * lockSurface.s)
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.topMargin: Math.round(3 * lockSurface.s)
                                height: Math.round(4 * lockSurface.s)
                                radius: height / 2
                                color: Colors.surface0

                                Rectangle {
                                    height: parent.height
                                    radius: height / 2
                                    color: Colors.accent
                                    width: {
                                        const len = lockSurface.activePlayer?.length || 0
                                        if (len <= 0) return 0
                                        return Math.max(0, Math.min(parent.width, parent.width * (lockSurface.activePlayer.position / len)))
                                    }
                                    Behavior on width { NumberAnimation { duration: 250 } }
                                }
                            }
                        }

                        // Medya Butonları (kilit açmadan kontrol)
                        RowLayout {
                            spacing: Math.round(4 * lockSurface.s)

                            Rectangle {
                                width: Math.round(28 * lockSurface.s)
                                height: width
                                radius: width / 2
                                color: lockPrevHover.containsMouse ? Colors.hover : "transparent"
                                scale: lockPrevHover.containsMouse ? 1.08 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰒮"
                                    color: lockSurface.activePlayer?.canGoPrevious ? Colors.foreground : Colors.foregroundMuted
                                    font.pixelSize: Math.round(14 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }

                                MouseArea {
                                    id: lockPrevHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (lockSurface.activePlayer?.canGoPrevious) lockSurface.activePlayer.previous()
                                        pwdInput.forceActiveFocus()
                                    }
                                }
                            }

                            Rectangle {
                                width: Math.round(32 * lockSurface.s)
                                height: width
                                radius: width / 2
                                color: Colors.accent
                                scale: lockPlayHover.containsMouse ? 1.10 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: lockSurface.activePlayer?.isPlaying ? "󰏤" : "󰐊"
                                    color: Colors.accentText
                                    font.pixelSize: Math.round(15 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }

                                MouseArea {
                                    id: lockPlayHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        lockSurface.activePlayer?.togglePlaying()
                                        pwdInput.forceActiveFocus()
                                    }
                                }
                            }

                            Rectangle {
                                width: Math.round(28 * lockSurface.s)
                                height: width
                                radius: width / 2
                                color: lockNextHover.containsMouse ? Colors.hover : "transparent"
                                scale: lockNextHover.containsMouse ? 1.08 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰒭"
                                    color: lockSurface.activePlayer?.canGoNext ? Colors.foreground : Colors.foregroundMuted
                                    font.pixelSize: Math.round(14 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }

                                MouseArea {
                                    id: lockNextHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (lockSurface.activePlayer?.canGoNext) lockSurface.activePlayer.next()
                                        pwdInput.forceActiveFocus()
                                    }
                                }
                            }
                        }
                    }
                }

                // ── Alt Sağ: Hızlı Güç Kontrolleri ────────────────────────────
                Rectangle {
                    anchors {
                        bottom: parent.bottom
                        right: parent.right
                        bottomMargin: Math.round(24 * lockSurface.s)
                        rightMargin: Math.round(28 * lockSurface.s)
                    }
                    height: Math.round(44 * lockSurface.s)
                    width: powerPillRow.implicitWidth + Math.round(16 * lockSurface.s)
                    radius: height / 2
                    color: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.82)
                    border.color: Colors.border
                    border.width: 1
                    opacity: lockSurface.uiVisible ? 1.0 : 0.0
                    transform: Translate {
                        y: lockSurface.uiVisible ? 0 : Math.round(24 * lockSurface.s)
                        Behavior on y { NumberAnimation { duration: lockSurface.exitStage ? 500 : 860; easing.type: Easing.OutQuint } }
                    }
                    Behavior on opacity { NumberAnimation { duration: lockSurface.exitStage ? 460 : 720; easing.type: Easing.OutQuint } }

                    RowLayout {
                        id: powerPillRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * lockSurface.s)

                        Repeater {
                            model: [
                                { icon: "󰤁", danger: false, cmd: ["systemctl", "suspend"] },
                                { icon: "󰑐", danger: true,  cmd: ["systemctl", "reboot"] },
                                { icon: "󰐥", danger: true,  cmd: ["systemctl", "poweroff"] }
                            ]

                            delegate: Rectangle {
                                width: Math.round(32 * lockSurface.s)
                                height: width
                                radius: width / 2
                                scale: pwrBtnHover.containsMouse ? 1.10 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120 } }
                                Behavior on color { ColorAnimation { duration: 140 } }
                                color: pwrBtnHover.containsMouse
                                    ? (modelData.danger
                                        ? Qt.rgba(Colors.danger.r, Colors.danger.g, Colors.danger.b, 0.22)
                                        : Colors.hover)
                                    : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    color: pwrBtnHover.containsMouse && modelData.danger
                                        ? Colors.danger
                                        : Colors.foreground
                                    font.pixelSize: Math.round(15 * lockSurface.s)
                                    font.family: "JetBrainsMono Nerd Font"
                                }

                                MouseArea {
                                    id: pwrBtnHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: LockState.runPower(modelData.cmd)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
