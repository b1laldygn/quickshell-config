// Quickshell Glass - Modern Qt6 SDDM Theme
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

Item {
    id: root
    width: 1920
    height: 1080
    focus: true

    // ── Config Helpers ──────────────────────────────────────────────
    function cfgStr(key, fallback) {
        if (typeof config === "undefined" || !config) return fallback
        const v = config[key]
        if (v === undefined || v === null) return fallback
        const s = String(v).trim()
        return s !== "" ? s : fallback
    }

    function cfgBool(key, fallback) {
        const v = cfgStr(key, "")
        if (v === "") return fallback
        return v.toLowerCase() === "true" || v === "1" || v.toLowerCase() === "yes"
    }

    function cfgNum(key, fallback) {
        const v = cfgStr(key, "")
        if (v === "") return fallback
        const n = Number(v)
        return isNaN(n) ? fallback : n
    }

    readonly property string themeLocale: cfgStr("Locale", "tr").toLowerCase()
    readonly property string uiFont: cfgStr("FontFamily", "JetBrainsMono Nerd Font")
    readonly property bool use24h: cfgBool("Use24Hour", true)
    readonly property bool showSeconds: cfgBool("ShowClockSeconds", true)
    readonly property real blurAmount: Math.max(0.0, Math.min(1.0, cfgNum("BlurAmount", 0.72)))
    readonly property string bgSource: cfgStr("Background", "backgrounds/wallpaper.png")

    readonly property color cBg: cfgStr("BackgroundColor", "#061527")
    readonly property color cCard: cfgStr("CardColor", "#051120")
    readonly property color cSurface: cfgStr("SurfaceColor", "#0b2c44")
    readonly property color cFg: cfgStr("ForegroundColor", "#eef3f8")
    readonly property color cFgMuted: cfgStr("ForegroundMutedColor", "#8fa3b8")
    readonly property color cAccent: cfgStr("AccentColor", "#28ABE6")
    readonly property color cAccent2: cfgStr("AccentColor2", "#f44e9b")
    readonly property color cBorder: cfgStr("BorderColor", "#243141")
    readonly property color cDanger: cfgStr("DangerColor", "#f38ba8")
    readonly property color cSuccess: cfgStr("SuccessColor", "#a6e3a1")
    readonly property color cWarning: cfgStr("WarningColor", "#f9e2af")

    readonly property real accentLum: 0.299 * cAccent.r + 0.587 * cAccent.g + 0.114 * cAccent.b
    readonly property color cAccentText: accentLum > 0.52 ? "#051120" : "#ffffff"

    readonly property real s: (width > 0 && height > 0)
        ? Math.max(0.85, Math.min(1.25, Math.min(width / 1920, height / 1080) * 1.05))
        : 1.0
    readonly property bool isPrimary: (typeof primaryScreen !== "undefined") ? Boolean(primaryScreen) : true

    // ── State ───────────────────────────────────────────────────────
    property date now: new Date()
    property bool entered: false
    property bool checking: false
    property bool unlocked: false
    property bool authFailed: false
    property bool showPassword: false
    property bool sessionMenuOpen: false
    property string statusMessage: ""
    property string hoveredPowerLabel: ""
    property real shakeX: 0

    readonly property int userCount: (typeof userModel !== "undefined" && userModel) ? userModel.count : 0
    property int userIndex: {
        if (typeof userModel === "undefined" || !userModel || userModel.count <= 0) return 0
        if (userModel.lastIndex >= 0 && userModel.lastIndex < userModel.count) return userModel.lastIndex
        return 0
    }

    readonly property int sessionCount: (typeof sessionModel !== "undefined" && sessionModel) ? sessionModel.count : 0
    property int sessionIndex: {
        if (typeof sessionModel === "undefined" || !sessionModel || sessionModel.count <= 0) return 0
        if (sessionModel.lastIndex >= 0 && sessionModel.lastIndex < sessionModel.count) return sessionModel.lastIndex
        return 0
    }

    readonly property string currentUserName: {
        if (userCount > 0 && userListView.currentItem && userListView.currentItem.uName !== "") {
            return userListView.currentItem.uName
        }
        if (userCount === 0 && fallbackUserInput.text.trim() !== "") {
            return fallbackUserInput.text.trim()
        }
        if (typeof userModel !== "undefined" && userModel && userModel.lastUser) {
            return String(userModel.lastUser)
        }
        return ""
    }

    readonly property string currentDisplayName: {
        if (userCount > 0 && userListView.currentItem && userListView.currentItem.uRealName !== "") {
            return userListView.currentItem.uRealName
        }
        return currentUserName
    }

    readonly property string currentSessionName: {
        if (sessionCount > 0 && sessionListView.currentItem && sessionListView.currentItem.sName !== "") {
            return sessionListView.currentItem.sName
        }
        return trText("sessionFallback")
    }

    readonly property int layoutCount: (typeof keyboard !== "undefined" && keyboard && keyboard.layouts)
        ? keyboard.layouts.length
        : 0
    readonly property string currentLayoutCode: {
        if (layoutCount <= 0) return ""
        const idx = Math.max(0, Math.min(layoutCount - 1, keyboard.currentLayout))
        const item = keyboard.layouts[idx]
        return (item && item.shortName) ? String(item.shortName).toUpperCase() : ""
    }
    readonly property bool capsLockOn: (typeof keyboard !== "undefined" && keyboard) ? Boolean(keyboard.capsLock) : false

    readonly property string hostNameText: (typeof sddm !== "undefined" && sddm && sddm.hostName) ? String(sddm.hostName) : ""
    readonly property bool canSuspend: (typeof sddm !== "undefined" && sddm) ? Boolean(sddm.canSuspend) : false
    readonly property bool canReboot: (typeof sddm !== "undefined" && sddm) ? Boolean(sddm.canReboot) : false
    readonly property bool canPowerOff: (typeof sddm !== "undefined" && sddm) ? Boolean(sddm.canPowerOff) : false

    // ── Hidden Model Trackers (safe Qt6 model access) ───────────────
    ListView {
        id: userListView
        visible: false
        width: 1
        height: 1
        model: (typeof userModel !== "undefined") ? userModel : null
        currentIndex: root.userIndex
        delegate: Item {
            required property int index
            required property var model
            readonly property string uName: (model.name !== undefined && model.name !== null) ? String(model.name) : ""
            readonly property string uRealName: (model.realName !== undefined && model.realName !== null) ? String(model.realName) : ""
            readonly property string uIcon: (model.icon !== undefined && model.icon !== null) ? String(model.icon) : ""
        }
    }

    ListView {
        id: sessionListView
        visible: false
        width: 1
        height: 1
        model: (typeof sessionModel !== "undefined") ? sessionModel : null
        currentIndex: root.sessionIndex
        delegate: Item {
            required property int index
            required property var model
            readonly property string sName: (model.name !== undefined && model.name !== null) ? String(model.name) : ""
        }
    }

    // ── Localization & Formatting ───────────────────────────────────
    function trText(key) {
        const isTr = themeLocale.startsWith("tr")
        const tr = {
            goodMorning: "Günaydın",
            goodAfternoon: "İyi günler",
            goodEvening: "İyi akşamlar",
            goodNight: "İyi geceler",
            enterPassword: "Parolanızı girin...",
            enterUsername: "Kullanıcı adı",
            checking: "Doğrulanıyor...",
            loginFailed: "Hatalı parola, tekrar deneyin",
            loginSuccess: "Giriş başarılı",
            capsLockOn: "Caps Lock açık",
            sessionFallback: "Oturum",
            hintLogin: "Giriş",
            hintSession: "Oturum",
            hintClear: "Temizle",
            suspend: "Uyku",
            reboot: "Yeniden Başlat",
            powerOff: "Kapat"
        }
        const en = {
            goodMorning: "Good morning",
            goodAfternoon: "Good afternoon",
            goodEvening: "Good evening",
            goodNight: "Good night",
            enterPassword: "Enter your password...",
            enterUsername: "Username",
            checking: "Authenticating...",
            loginFailed: "Incorrect password, try again",
            loginSuccess: "Welcome back",
            capsLockOn: "Caps Lock is on",
            sessionFallback: "Session",
            hintLogin: "Login",
            hintSession: "Session",
            hintClear: "Clear",
            suspend: "Suspend",
            reboot: "Reboot",
            powerOff: "Power Off"
        }
        const dict = isTr ? tr : en
        return dict[key] !== undefined ? dict[key] : key
    }

    function pad2(n) {
        return n < 10 ? ("0" + n) : String(n)
    }

    function formattedHour(d) {
        const h = d.getHours()
        if (use24h) return pad2(h)
        const h12 = h % 12 === 0 ? 12 : h % 12
        return pad2(h12)
    }

    function hourSuffix(d) {
        if (use24h) return ""
        return d.getHours() >= 12 ? "PM" : "AM"
    }

    function formattedDate(d) {
        if (themeLocale.startsWith("tr")) {
            const days = ["Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi"]
            const months = ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
                            "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"]
            return days[d.getDay()] + ", " + d.getDate() + " " + months[d.getMonth()] + " " + d.getFullYear()
        }
        const daysEn = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        const monthsEn = ["January", "February", "March", "April", "May", "June",
                          "July", "August", "September", "October", "November", "December"]
        return daysEn[d.getDay()] + ", " + monthsEn[d.getMonth()] + " " + d.getDate() + ", " + d.getFullYear()
    }

    function greetingText() {
        const h = now.getHours()
        if (h >= 5 && h < 12) return trText("goodMorning")
        if (h >= 12 && h < 18) return trText("goodAfternoon")
        if (h >= 18 && h < 23) return trText("goodEvening")
        return trText("goodNight")
    }

    function focusPrimaryInput() {
        if (userCount === 0 && fallbackUserInput.text.trim() === "") {
            fallbackUserInput.forceActiveFocus()
        } else {
            pwdInput.forceActiveFocus()
        }
    }

    function cycleUser(delta) {
        if (userCount <= 1) return
        userIndex = (userIndex + delta + userCount) % userCount
        authFailed = false
        statusMessage = ""
        focusPrimaryInput()
    }

    function cycleLayout() {
        if (layoutCount <= 1) return
        keyboard.currentLayout = (keyboard.currentLayout + 1) % layoutCount
        focusPrimaryInput()
    }

    function doLogin() {
        if (checking || unlocked) return
        const uname = currentUserName
        if (uname === "") {
            statusMessage = trText("enterUsername")
            focusPrimaryInput()
            return
        }
        sessionMenuOpen = false
        checking = true
        authFailed = false
        statusMessage = ""
        if (typeof sddm !== "undefined" && sddm) {
            sddm.login(uname, pwdInput.text, sessionIndex)
        }
    }

    // ── SDDM Signals ────────────────────────────────────────────────
    Connections {
        target: sddm
        function onLoginSucceeded() {
            root.checking = false
            root.unlocked = true
            root.authFailed = false
            root.statusMessage = root.trText("loginSuccess")
        }
        function onLoginFailed() {
            root.checking = false
            root.unlocked = false
            root.authFailed = true
            root.statusMessage = root.trText("loginFailed")
            pwdInput.text = ""
            shakeAnim.restart()
            root.focusPrimaryInput()
        }
        function onInformationMessage(message) {
            root.checking = false
            root.statusMessage = String(message)
        }
    }

    // ── Timers ──────────────────────────────────────────────────────
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Timer {
        id: enterTimer
        interval: 40
        running: false
        repeat: false
        onTriggered: {
            root.entered = true
            root.focusPrimaryInput()
        }
    }

    // ── Global Shortcuts ────────────────────────────────────────────
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_F1) {
            if (root.sessionCount > 0) {
                root.sessionMenuOpen = !root.sessionMenuOpen
                event.accepted = true
            }
        } else if (event.key === Qt.Key_Escape) {
            if (root.sessionMenuOpen) {
                root.sessionMenuOpen = false
            } else {
                pwdInput.text = ""
                root.authFailed = false
                root.statusMessage = ""
            }
            root.focusPrimaryInput()
            event.accepted = true
        }
    }

    Component.onCompleted: {
        enterTimer.start()
        root.focusPrimaryInput()
    }

    // ── Base Background ─────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        color: root.cBg
    }

    // ── Blurred Wallpaper + Subtle Entrance Zoom ────────────────────
    Item {
        anchors.fill: parent
        clip: true

        Item {
            anchors.fill: parent
            scale: root.entered ? 1.01 : 1.045
            Behavior on scale {
                NumberAnimation { duration: 1050; easing.type: Easing.OutQuint }
            }

            Image {
                id: bgImg
                anchors.fill: parent
                source: root.bgSource
                sourceSize.width: root.width > 0 ? root.width : 1920
                sourceSize.height: root.height > 0 ? root.height : 1080
                fillMode: Image.PreserveAspectCrop
                smooth: true
                asynchronous: false
                visible: false
            }

            MultiEffect {
                anchors.fill: bgImg
                source: bgImg
                visible: bgImg.status === Image.Ready
                blurEnabled: true
                blurMax: 64
                blur: root.blurAmount
                autoPaddingEnabled: false
                opacity: root.entered ? 1.0 : 0.0
                Behavior on opacity {
                    NumberAnimation { duration: 920; easing.type: Easing.OutQuint }
                }
            }
        }

        // Gradient Vignette
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(root.cBg.r, root.cBg.g, root.cBg.b, 0.40) }
                GradientStop { position: 0.55; color: Qt.rgba(root.cBg.r, root.cBg.g, root.cBg.b, 0.56) }
                GradientStop { position: 1.0; color: Qt.rgba(root.cCard.r, root.cCard.g, root.cCard.b, 0.80) }
            }
        }

        // Ambient Drifting Orb 1 (Top-Left, Accent Blue)
        Item {
            property real driftX: 0.0
            property real driftY: 0.0
            width: Math.round(540 * root.s)
            height: width
            x: root.width * (0.08 + 0.16 * driftX)
            y: root.height * (0.04 + 0.16 * driftY)
            opacity: root.entered ? 0.15 : 0.0
            Behavior on opacity { NumberAnimation { duration: 900 } }

            SequentialAnimation on driftX {
                running: true
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: 9500; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.0; duration: 9500; easing.type: Easing.InOutSine }
            }
            SequentialAnimation on driftY {
                running: true
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: 11500; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.0; duration: 11500; easing.type: Easing.InOutSine }
            }

            Rectangle {
                id: orb1Shape
                anchors.centerIn: parent
                width: parent.width * 0.52
                height: width
                radius: width / 2
                color: root.cAccent
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: parent
                source: orb1Shape
                blurEnabled: true
                blurMax: 64
                blur: 1.0
                autoPaddingEnabled: false
            }
        }

        // Ambient Drifting Orb 2 (Bottom-Right, Accent Magenta)
        Item {
            property real driftX: 0.0
            property real driftY: 0.0
            width: Math.round(480 * root.s)
            height: width
            x: root.width * (0.58 - 0.13 * driftX)
            y: root.height * (0.48 - 0.14 * driftY)
            opacity: root.entered ? 0.11 : 0.0
            Behavior on opacity { NumberAnimation { duration: 1000 } }

            SequentialAnimation on driftX {
                running: true
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: 10500; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.0; duration: 10500; easing.type: Easing.InOutSine }
            }
            SequentialAnimation on driftY {
                running: true
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: 8800; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.0; duration: 8800; easing.type: Easing.InOutSine }
            }

            Rectangle {
                id: orb2Shape
                anchors.centerIn: parent
                width: parent.width * 0.52
                height: width
                radius: width / 2
                color: root.cAccent2
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: parent
                source: orb2Shape
                blurEnabled: true
                blurMax: 64
                blur: 1.0
                autoPaddingEnabled: false
            }
        }
    }

    // Click anywhere on background to dismiss dropdown & refocus input
    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.sessionMenuOpen = false
            root.focusPrimaryInput()
        }
    }

    // ── Main Content (Primary Monitor) ──────────────────────────────
    Item {
        anchors.fill: parent
        visible: root.isPrimary

        // ── Top Floating Pill Bar ───────────────────────────────────
        Item {
            z: 200
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                topMargin: Math.round(22 * root.s)
                leftMargin: Math.round(28 * root.s)
                rightMargin: Math.round(28 * root.s)
            }
            height: Math.round(36 * root.s)
            opacity: root.entered ? 1.0 : 0.0
            transform: Translate {
                y: root.entered ? 0 : Math.round(-22 * root.s)
                Behavior on y { NumberAnimation { duration: 820; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }

            // Left: User@Host Pill
            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: Math.round(34 * root.s)
                width: hostRow.implicitWidth + Math.round(24 * root.s)
                radius: height / 2
                color: Qt.rgba(root.cCard.r, root.cCard.g, root.cCard.b, 0.78)
                border.color: root.cBorder
                border.width: 1

                RowLayout {
                    id: hostRow
                    anchors.centerIn: parent
                    spacing: Math.round(8 * root.s)

                    Text {
                        text: "󰣇"
                        color: root.cAccent
                        font.pixelSize: Math.round(14 * root.s)
                        font.family: root.uiFont
                    }

                    Text {
                        text: {
                            const u = root.currentUserName || "login"
                            return root.hostNameText !== "" ? (u + "@" + root.hostNameText) : u
                        }
                        color: root.cFg
                        font.pixelSize: Math.round(12 * root.s)
                        font.family: root.uiFont
                        font.weight: Font.Medium
                    }
                }
            }

            // Right: Session Selector + Keyboard Layout Pills
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(10 * root.s)

                // Session Selector Pill
                Item {
                    id: sessionPillWrap
                    visible: root.sessionCount > 0
                    width: sessionPill.width
                    height: sessionPill.height

                    Rectangle {
                        id: sessionPill
                        height: Math.round(34 * root.s)
                        width: sessionRow.implicitWidth + Math.round(24 * root.s)
                        radius: height / 2
                        color: (sessionPillHover.containsMouse || root.sessionMenuOpen)
                            ? Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.90)
                            : Qt.rgba(root.cCard.r, root.cCard.g, root.cCard.b, 0.78)
                        border.color: root.sessionMenuOpen
                            ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.65)
                            : root.cBorder
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        RowLayout {
                            id: sessionRow
                            anchors.centerIn: parent
                            spacing: Math.round(7 * root.s)

                            Text {
                                text: "󰖲"
                                color: root.cAccent
                                font.pixelSize: Math.round(13 * root.s)
                                font.family: root.uiFont
                            }

                            Text {
                                text: root.currentSessionName
                                color: root.cFg
                                font.pixelSize: Math.round(12 * root.s)
                                font.family: root.uiFont
                                font.weight: Font.Medium
                            }

                            Text {
                                text: root.sessionMenuOpen ? "󰅃" : "󰅀"
                                color: root.cFgMuted
                                font.pixelSize: Math.round(13 * root.s)
                                font.family: root.uiFont
                            }
                        }

                        MouseArea {
                            id: sessionPillHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.sessionMenuOpen = !root.sessionMenuOpen
                                if (!root.sessionMenuOpen) root.focusPrimaryInput()
                            }
                        }
                    }

                    // Glassmorphic Session Dropdown Menu
                    Rectangle {
                        id: sessionDropdown
                        visible: root.sessionMenuOpen
                        anchors.top: sessionPill.bottom
                        anchors.topMargin: Math.round(8 * root.s)
                        anchors.right: sessionPill.right
                        width: Math.max(sessionPill.width, Math.round(230 * root.s))
                        height: sessionMenuCol.implicitHeight + Math.round(12 * root.s)
                        radius: Math.round(14 * root.s)
                        color: Qt.rgba(root.cCard.r, root.cCard.g, root.cCard.b, 0.94)
                        border.color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.35)
                        border.width: 1

                        Rectangle {
                            anchors { top: parent.top; left: parent.left; right: parent.right }
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.14)
                        }

                        ColumnLayout {
                            id: sessionMenuCol
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: Math.round(6 * root.s)
                            }
                            spacing: Math.round(3 * root.s)

                            Repeater {
                                model: (typeof sessionModel !== "undefined") ? sessionModel : null
                                delegate: Rectangle {
                                    required property int index
                                    required property var model
                                    readonly property bool isSelected: index === root.sessionIndex

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(34 * root.s)
                                    radius: Math.round(9 * root.s)
                                    color: itemHover.containsMouse
                                        ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.22)
                                        : (isSelected ? Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.72) : "transparent")
                                    Behavior on color { ColorAnimation { duration: 110 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(12 * root.s)
                                        anchors.rightMargin: Math.round(12 * root.s)
                                        spacing: Math.round(8 * root.s)

                                        Text {
                                            text: isSelected ? "󰄬" : "󰖲"
                                            color: isSelected ? root.cAccent : root.cFgMuted
                                            font.pixelSize: Math.round(13 * root.s)
                                            font.family: root.uiFont
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: (model.name !== undefined && model.name !== null) ? String(model.name) : ""
                                            color: isSelected ? root.cFg : root.cFgMuted
                                            font.pixelSize: Math.round(12 * root.s)
                                            font.family: root.uiFont
                                            font.weight: isSelected ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: itemHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.sessionIndex = index
                                            root.sessionMenuOpen = false
                                            root.focusPrimaryInput()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Keyboard Layout Pill
                Rectangle {
                    visible: root.layoutCount > 0 && root.currentLayoutCode !== ""
                    height: Math.round(34 * root.s)
                    width: layoutRow.implicitWidth + Math.round(22 * root.s)
                    radius: height / 2
                    color: layoutHover.containsMouse
                        ? Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.90)
                        : Qt.rgba(root.cCard.r, root.cCard.g, root.cCard.b, 0.78)
                    border.color: root.cBorder
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 140 } }

                    RowLayout {
                        id: layoutRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.s)

                        Text {
                            text: "󰌌"
                            color: root.cAccent
                            font.pixelSize: Math.round(13 * root.s)
                            font.family: root.uiFont
                        }

                        Text {
                            text: root.currentLayoutCode
                            color: root.cFg
                            font.pixelSize: Math.round(12 * root.s)
                            font.family: root.uiFont
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: layoutHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: root.layoutCount > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.cycleLayout()
                    }
                }
            }
        }

        // ── Upper Center: Hero Clock & Date ─────────────────────────
        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.round(Math.max(70 * root.s, parent.height * 0.09))
            spacing: Math.round(4 * root.s)
            opacity: root.entered ? 1.0 : 0.0
            scale: root.entered ? 1.0 : 0.94
            transform: Translate {
                y: root.entered ? 0 : Math.round(-28 * root.s)
                Behavior on y { NumberAnimation { duration: 880; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 740; easing.type: Easing.OutQuint } }
            Behavior on scale { NumberAnimation { duration: 880; easing.type: Easing.OutQuint } }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(6 * root.s)

                Text {
                    text: root.formattedHour(root.now)
                    color: "#F5F5F5"
                    font.pixelSize: Math.round(78 * root.s)
                    font.family: root.uiFont
                    font.bold: true
                }

                Text {
                    text: ":"
                    color: root.cAccent
                    font.pixelSize: Math.round(72 * root.s)
                    font.family: root.uiFont
                    font.bold: true
                    opacity: (root.now.getSeconds() % 2 === 0) ? 1.0 : 0.35
                    Behavior on opacity {
                        NumberAnimation { duration: 350; easing.type: Easing.InOutQuad }
                    }
                }

                Text {
                    text: root.pad2(root.now.getMinutes())
                    color: "#F5F5F5"
                    font.pixelSize: Math.round(78 * root.s)
                    font.family: root.uiFont
                    font.bold: true
                }

                ColumnLayout {
                    visible: root.showSeconds || root.hourSuffix(root.now) !== ""
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: Math.round(14 * root.s)
                    Layout.leftMargin: Math.round(4 * root.s)
                    spacing: 0

                    Text {
                        visible: root.showSeconds
                        text: root.pad2(root.now.getSeconds())
                        color: root.cAccent
                        font.pixelSize: Math.round(24 * root.s)
                        font.family: root.uiFont
                        font.bold: true
                    }

                    Text {
                        visible: root.hourSuffix(root.now) !== ""
                        text: root.hourSuffix(root.now)
                        color: root.cFgMuted
                        font.pixelSize: Math.round(12 * root.s)
                        font.family: root.uiFont
                        font.bold: true
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.formattedDate(root.now)
                color: root.cAccent
                font.pixelSize: Math.round(15 * root.s)
                font.family: root.uiFont
                font.weight: Font.Medium
            }
        }

        // ── Centered Glassmorphic Auth Card ─────────────────────────
        Item {
            id: authContainer
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Math.round(34 * root.s)
            width: Math.round(396 * root.s)
            height: authCard.height
            opacity: root.entered ? 1.0 : 0.0
            scale: root.entered ? 1.0 : 0.92
            transform: Translate {
                x: root.shakeX
                y: root.entered ? 0 : Math.round(32 * root.s)
                Behavior on y { NumberAnimation { duration: 940; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 760; easing.type: Easing.OutQuint } }
            Behavior on scale { NumberAnimation { duration: 940; easing.type: Easing.OutQuint } }

            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: root; property: "shakeX"; to: -13; duration: 42; easing.type: Easing.OutQuad }
                NumberAnimation { target: root; property: "shakeX"; to: 13; duration: 52; easing.type: Easing.InOutQuad }
                NumberAnimation { target: root; property: "shakeX"; to: -9; duration: 52; easing.type: Easing.InOutQuad }
                NumberAnimation { target: root; property: "shakeX"; to: 9; duration: 52; easing.type: Easing.InOutQuad }
                NumberAnimation { target: root; property: "shakeX"; to: -4; duration: 42; easing.type: Easing.InOutQuad }
                NumberAnimation { target: root; property: "shakeX"; to: 0; duration: 42; easing.type: Easing.OutQuad }
            }

            // Outer Soft Glow Border
            Rectangle {
                anchors.centerIn: authCard
                width: authCard.width + Math.round(14 * root.s)
                height: authCard.height + Math.round(14 * root.s)
                radius: Math.round(26 * root.s)
                color: "transparent"
                border.width: 2
                border.color: root.unlocked
                    ? Qt.rgba(root.cSuccess.r, root.cSuccess.g, root.cSuccess.b, 0.36)
                    : (root.authFailed
                        ? Qt.rgba(root.cDanger.r, root.cDanger.g, root.cDanger.b, 0.36)
                        : Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b,
                                  (pwdInput.activeFocus || fallbackUserInput.activeFocus) ? 0.24 : 0.09))
                Behavior on border.color { ColorAnimation { duration: 200 } }
            }

            // Main Glass Card
            Rectangle {
                id: authCard
                width: parent.width
                height: authCol.implicitHeight + Math.round(48 * root.s)
                radius: Math.round(20 * root.s)
                color: Qt.rgba(root.cCard.r, root.cCard.g, root.cCard.b, 0.84)
                border.color: root.unlocked
                    ? root.cSuccess
                    : (root.authFailed
                        ? Qt.rgba(root.cDanger.r, root.cDanger.g, root.cDanger.b, 0.82)
                        : root.cBorder)
                border.width: 1
                clip: true
                Behavior on border.color { ColorAnimation { duration: 180 } }

                // Top 1px glass sheen
                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.16)
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        root.sessionMenuOpen = false
                        root.focusPrimaryInput()
                    }
                }

                ColumnLayout {
                    id: authCol
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: Math.round(24 * root.s)
                    }
                    spacing: Math.round(14 * root.s)

                    // Rotating Halo + User Avatar Badge
                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: Math.round(72 * root.s)
                        Layout.preferredHeight: Math.round(72 * root.s)

                        Canvas {
                            id: haloCanvas
                            anchors.fill: parent
                            property color ringColor: root.unlocked
                                ? root.cSuccess
                                : (root.authFailed ? root.cDanger : root.cAccent)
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
                                ctx.strokeStyle = String(ringColor)
                                ctx.globalAlpha = 1.0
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
                                duration: root.checking ? 900 : 12000
                                loops: Animation.Infinite
                                running: true
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.round(56 * root.s)
                            height: width
                            radius: width / 2
                            color: root.unlocked
                                ? Qt.rgba(root.cSuccess.r, root.cSuccess.g, root.cSuccess.b, 0.22)
                                : (root.authFailed
                                    ? Qt.rgba(root.cDanger.r, root.cDanger.g, root.cDanger.b, 0.18)
                                    : Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.16))
                            border.color: root.unlocked
                                ? root.cSuccess
                                : (root.authFailed
                                    ? root.cDanger
                                    : Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.45))
                            border.width: 1
                            Behavior on color { ColorAnimation { duration: 180 } }
                            Behavior on border.color { ColorAnimation { duration: 180 } }

                            Text {
                                anchors.centerIn: parent
                                text: {
                                    if (root.unlocked) return "󰄬"
                                    if (root.checking) return "󰔟"
                                    if (root.authFailed) return "󰌾"
                                    const nm = root.currentDisplayName || root.currentUserName
                                    return nm.length > 0 ? nm.charAt(0).toUpperCase() : "󰀄"
                                }
                                color: root.unlocked
                                    ? root.cSuccess
                                    : (root.authFailed ? root.cDanger : root.cAccent)
                                font.pixelSize: Math.round(23 * root.s)
                                font.family: root.uiFont
                                font.bold: true
                            }
                        }
                    }

                    // Greeting + Optional Multi-User Switcher
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: Math.round(10 * root.s)

                        Rectangle {
                            visible: root.userCount > 1
                            Layout.preferredWidth: Math.round(26 * root.s)
                            Layout.preferredHeight: Math.round(26 * root.s)
                            radius: width / 2
                            color: prevUserHover.containsMouse
                                ? Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.9)
                                : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "󰅁"
                                color: prevUserHover.containsMouse ? root.cAccent : root.cFgMuted
                                font.pixelSize: Math.round(15 * root.s)
                                font.family: root.uiFont
                            }

                            MouseArea {
                                id: prevUserHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.cycleUser(-1)
                            }
                        }

                        Text {
                            text: root.currentDisplayName !== ""
                                ? (root.greetingText() + ", " + root.currentDisplayName)
                                : root.greetingText()
                            color: root.cFg
                            font.pixelSize: Math.round(15 * root.s)
                            font.family: root.uiFont
                            font.bold: true
                        }

                        Rectangle {
                            visible: root.userCount > 1
                            Layout.preferredWidth: Math.round(26 * root.s)
                            Layout.preferredHeight: Math.round(26 * root.s)
                            radius: width / 2
                            color: nextUserHover.containsMouse
                                ? Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.9)
                                : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "󰅂"
                                color: nextUserHover.containsMouse ? root.cAccent : root.cFgMuted
                                font.pixelSize: Math.round(15 * root.s)
                                font.family: root.uiFont
                            }

                            MouseArea {
                                id: nextUserHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.cycleUser(1)
                            }
                        }
                    }

                    // Fallback Username Input (only if userModel is empty)
                    Rectangle {
                        visible: root.userCount === 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(44 * root.s)
                        radius: Math.round(12 * root.s)
                        color: root.cSurface
                        border.width: 2
                        border.color: fallbackUserInput.activeFocus ? root.cAccent : root.cBorder
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(14 * root.s)
                            anchors.rightMargin: Math.round(14 * root.s)
                            spacing: Math.round(8 * root.s)

                            Text {
                                text: "󰀄"
                                color: root.cAccent
                                font.pixelSize: Math.round(15 * root.s)
                                font.family: root.uiFont
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: root.trText("enterUsername")
                                    color: root.cFgMuted
                                    font.pixelSize: Math.round(13 * root.s)
                                    font.family: root.uiFont
                                    visible: fallbackUserInput.text.length === 0
                                }

                                TextInput {
                                    id: fallbackUserInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.cFg
                                    selectionColor: root.cAccent
                                    selectedTextColor: root.cAccentText
                                    font.pixelSize: Math.round(13 * root.s)
                                    font.family: root.uiFont
                                    enabled: !root.checking && !root.unlocked
                                    clip: true
                                    KeyNavigation.tab: pwdInput
                                    onAccepted: pwdInput.forceActiveFocus()
                                }
                            }
                        }
                    }

                    // Password Input Box
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(46 * root.s)
                        radius: Math.round(12 * root.s)
                        color: root.cSurface
                        border.width: 2
                        border.color: root.unlocked
                            ? root.cSuccess
                            : (root.authFailed
                                ? root.cDanger
                                : ((pwdInput.activeFocus || root.checking) ? root.cAccent : root.cBorder))
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(14 * root.s)
                            anchors.rightMargin: Math.round(8 * root.s)
                            spacing: Math.round(8 * root.s)

                            Text {
                                id: keyGlyph
                                text: "󰢏"
                                color: root.unlocked
                                    ? root.cSuccess
                                    : (root.authFailed ? root.cDanger : root.cAccent)
                                font.pixelSize: Math.round(15 * root.s)
                                font.family: root.uiFont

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
                                    text: root.trText("enterPassword")
                                    color: root.cFgMuted
                                    font.pixelSize: Math.round(13 * root.s)
                                    font.family: root.uiFont
                                    visible: pwdInput.text.length === 0
                                }

                                TextInput {
                                    id: pwdInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.cFg
                                    selectionColor: root.cAccent
                                    selectedTextColor: root.cAccentText
                                    font.pixelSize: Math.round(13 * root.s)
                                    font.family: root.uiFont
                                    echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                    passwordCharacter: "•"
                                    passwordMaskDelay: 0
                                    enabled: !root.checking && !root.unlocked
                                    focus: true
                                    clip: true

                                    onTextChanged: {
                                        if (text.length > 0) {
                                            keyPulse.restart()
                                            if (root.authFailed) {
                                                root.authFailed = false
                                                root.statusMessage = ""
                                            }
                                        }
                                    }

                                    Keys.onPressed: (event) => {
                                        if (event.key === Qt.Key_F1) {
                                            if (root.sessionCount > 0) {
                                                root.sessionMenuOpen = !root.sessionMenuOpen
                                                event.accepted = true
                                            }
                                        } else if (event.key === Qt.Key_Escape) {
                                            if (root.sessionMenuOpen) {
                                                root.sessionMenuOpen = false
                                            } else {
                                                pwdInput.text = ""
                                                root.authFailed = false
                                                root.statusMessage = ""
                                            }
                                            event.accepted = true
                                        }
                                    }

                                    onAccepted: root.doLogin()
                                }
                            }

                            // Show / Hide Password Toggle
                            Rectangle {
                                visible: pwdInput.text.length > 0
                                Layout.preferredWidth: Math.round(28 * root.s)
                                Layout.preferredHeight: Math.round(28 * root.s)
                                radius: Math.round(8 * root.s)
                                color: eyeHover.containsMouse
                                    ? Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.20)
                                    : "transparent"
                                scale: eyeHover.containsMouse ? 1.08 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.showPassword ? "󰈉" : "󰈈"
                                    color: root.cFgMuted
                                    font.pixelSize: Math.round(14 * root.s)
                                    font.family: root.uiFont
                                }

                                MouseArea {
                                    id: eyeHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.showPassword = !root.showPassword
                                        pwdInput.forceActiveFocus()
                                    }
                                }
                            }

                            // Submit Button
                            Rectangle {
                                Layout.preferredWidth: Math.round(32 * root.s)
                                Layout.preferredHeight: Math.round(32 * root.s)
                                radius: Math.round(9 * root.s)
                                color: root.unlocked
                                    ? root.cSuccess
                                    : ((pwdInput.text.length > 0 || root.checking)
                                        ? root.cAccent
                                        : Qt.rgba(root.cFgMuted.r, root.cFgMuted.g, root.cFgMuted.b, 0.24))
                                opacity: root.checking ? 0.7 : 1.0
                                scale: submitHover.containsMouse ? 1.08 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120 } }
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.unlocked ? "󰄬" : (root.checking ? "󰔟" : "󰁔")
                                    color: (pwdInput.text.length > 0 || root.checking || root.unlocked)
                                        ? root.cAccentText
                                        : root.cFgMuted
                                    font.pixelSize: Math.round(15 * root.s)
                                    font.family: root.uiFont
                                }

                                MouseArea {
                                    id: submitHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    enabled: !root.checking && !root.unlocked
                                    onClicked: root.doLogin()
                                }
                            }
                        }
                    }

                    // Status / Caps Lock / Error Row
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: Math.round(8 * root.s)
                        visible: root.capsLockOn || root.checking || root.statusMessage !== ""

                        Rectangle {
                            visible: root.capsLockOn
                            Layout.preferredHeight: Math.round(22 * root.s)
                            Layout.preferredWidth: capsRow.implicitWidth + Math.round(14 * root.s)
                            radius: height / 2
                            color: Qt.rgba(root.cWarning.r, root.cWarning.g, root.cWarning.b, 0.16)
                            border.color: Qt.rgba(root.cWarning.r, root.cWarning.g, root.cWarning.b, 0.45)
                            border.width: 1

                            RowLayout {
                                id: capsRow
                                anchors.centerIn: parent
                                spacing: Math.round(4 * root.s)

                                Text {
                                    text: "󰪛"
                                    color: root.cWarning
                                    font.pixelSize: Math.round(11 * root.s)
                                    font.family: root.uiFont
                                }

                                Text {
                                    text: root.trText("capsLockOn")
                                    color: root.cWarning
                                    font.pixelSize: Math.round(10 * root.s)
                                    font.family: root.uiFont
                                }
                            }
                        }

                        Text {
                            visible: root.checking || root.statusMessage !== ""
                            text: root.checking ? root.trText("checking") : root.statusMessage
                            color: root.unlocked
                                ? root.cSuccess
                                : (root.checking ? root.cAccent : root.cDanger)
                            font.pixelSize: Math.round(11 * root.s)
                            font.family: root.uiFont
                        }
                    }
                }
            }
        }

        // ── Bottom Left: Shortcut Hints Pill ────────────────────────
        Rectangle {
            anchors {
                bottom: parent.bottom
                left: parent.left
                bottomMargin: Math.round(24 * root.s)
                leftMargin: Math.round(28 * root.s)
            }
            height: Math.round(36 * root.s)
            width: hintsRow.implicitWidth + Math.round(26 * root.s)
            radius: height / 2
            color: Qt.rgba(root.cCard.r, root.cCard.g, root.cCard.b, 0.72)
            border.color: root.cBorder
            border.width: 1
            opacity: root.entered ? 0.92 : 0.0
            transform: Translate {
                y: root.entered ? 0 : Math.round(24 * root.s)
                Behavior on y { NumberAnimation { duration: 860; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 720; easing.type: Easing.OutQuint } }

            RowLayout {
                id: hintsRow
                anchors.centerIn: parent
                spacing: Math.round(12 * root.s)

                Row {
                    spacing: Math.round(5 * root.s)
                    Text { text: "Enter"; color: root.cAccent; font.pixelSize: Math.round(11 * root.s); font.family: root.uiFont; font.bold: true }
                    Text { text: root.trText("hintLogin"); color: root.cFgMuted; font.pixelSize: Math.round(11 * root.s); font.family: root.uiFont }
                }

                Text { text: "•"; color: root.cBorder; font.pixelSize: Math.round(11 * root.s); font.family: root.uiFont }

                Row {
                    spacing: Math.round(5 * root.s)
                    Text { text: "F1"; color: root.cAccent; font.pixelSize: Math.round(11 * root.s); font.family: root.uiFont; font.bold: true }
                    Text { text: root.trText("hintSession"); color: root.cFgMuted; font.pixelSize: Math.round(11 * root.s); font.family: root.uiFont }
                }

                Text { text: "•"; color: root.cBorder; font.pixelSize: Math.round(11 * root.s); font.family: root.uiFont }

                Row {
                    spacing: Math.round(5 * root.s)
                    Text { text: "Esc"; color: root.cAccent; font.pixelSize: Math.round(11 * root.s); font.family: root.uiFont; font.bold: true }
                    Text { text: root.trText("hintClear"); color: root.cFgMuted; font.pixelSize: Math.round(11 * root.s); font.family: root.uiFont }
                }
            }
        }

        // ── Bottom Right: Power Pill & Floating Tooltip ─────────────
        Item {
            id: powerWrap
            visible: root.canSuspend || root.canReboot || root.canPowerOff
            anchors {
                bottom: parent.bottom
                right: parent.right
                bottomMargin: Math.round(24 * root.s)
                rightMargin: Math.round(28 * root.s)
            }
            width: powerPill.width
            height: powerPill.height
            opacity: root.entered ? 1.0 : 0.0
            transform: Translate {
                y: root.entered ? 0 : Math.round(24 * root.s)
                Behavior on y { NumberAnimation { duration: 860; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 720; easing.type: Easing.OutQuint } }

            // Tooltip Pill
            Rectangle {
                visible: opacity > 0.01
                opacity: root.hoveredPowerLabel !== "" ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 140 } }
                anchors.bottom: powerPill.top
                anchors.bottomMargin: Math.round(8 * root.s)
                anchors.right: powerPill.right
                height: Math.round(26 * root.s)
                width: tooltipText.implicitWidth + Math.round(20 * root.s)
                radius: height / 2
                color: Qt.rgba(root.cCard.r, root.cCard.g, root.cCard.b, 0.92)
                border.color: root.cBorder
                border.width: 1

                Text {
                    id: tooltipText
                    anchors.centerIn: parent
                    text: root.hoveredPowerLabel
                    color: root.cFg
                    font.pixelSize: Math.round(11 * root.s)
                    font.family: root.uiFont
                    font.weight: Font.Medium
                }
            }

            Rectangle {
                id: powerPill
                height: Math.round(44 * root.s)
                width: powerRow.implicitWidth + Math.round(16 * root.s)
                radius: height / 2
                color: Qt.rgba(root.cCard.r, root.cCard.g, root.cCard.b, 0.82)
                border.color: root.cBorder
                border.width: 1

                RowLayout {
                    id: powerRow
                    anchors.centerIn: parent
                    spacing: Math.round(6 * root.s)

                    // Suspend
                    Rectangle {
                        visible: root.canSuspend
                        Layout.preferredWidth: Math.round(32 * root.s)
                        Layout.preferredHeight: Math.round(32 * root.s)
                        radius: width / 2
                        scale: suspendHover.containsMouse ? 1.10 : 1.0
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 140 } }
                        color: suspendHover.containsMouse
                            ? Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.95)
                            : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "󰤁"
                            color: suspendHover.containsMouse ? root.cAccent : root.cFg
                            font.pixelSize: Math.round(15 * root.s)
                            font.family: root.uiFont
                        }

                        MouseArea {
                            id: suspendHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.hoveredPowerLabel = root.trText("suspend")
                            onExited: if (root.hoveredPowerLabel === root.trText("suspend")) root.hoveredPowerLabel = ""
                            onClicked: sddm.suspend()
                        }
                    }

                    // Reboot
                    Rectangle {
                        visible: root.canReboot
                        Layout.preferredWidth: Math.round(32 * root.s)
                        Layout.preferredHeight: Math.round(32 * root.s)
                        radius: width / 2
                        scale: rebootHover.containsMouse ? 1.10 : 1.0
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 140 } }
                        color: rebootHover.containsMouse
                            ? Qt.rgba(root.cWarning.r, root.cWarning.g, root.cWarning.b, 0.22)
                            : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            color: rebootHover.containsMouse ? root.cWarning : root.cFg
                            font.pixelSize: Math.round(15 * root.s)
                            font.family: root.uiFont
                        }

                        MouseArea {
                            id: rebootHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.hoveredPowerLabel = root.trText("reboot")
                            onExited: if (root.hoveredPowerLabel === root.trText("reboot")) root.hoveredPowerLabel = ""
                            onClicked: sddm.reboot()
                        }
                    }

                    // Power Off
                    Rectangle {
                        visible: root.canPowerOff
                        Layout.preferredWidth: Math.round(32 * root.s)
                        Layout.preferredHeight: Math.round(32 * root.s)
                        radius: width / 2
                        scale: powerOffHover.containsMouse ? 1.10 : 1.0
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 140 } }
                        color: powerOffHover.containsMouse
                            ? Qt.rgba(root.cDanger.r, root.cDanger.g, root.cDanger.b, 0.22)
                            : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "󰐥"
                            color: powerOffHover.containsMouse ? root.cDanger : root.cFg
                            font.pixelSize: Math.round(15 * root.s)
                            font.family: root.uiFont
                        }

                        MouseArea {
                            id: powerOffHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.hoveredPowerLabel = root.trText("powerOff")
                            onExited: if (root.hoveredPowerLabel === root.trText("powerOff")) root.hoveredPowerLabel = ""
                            onClicked: sddm.powerOff()
                        }
                    }
                }
            }
        }
    }
}
