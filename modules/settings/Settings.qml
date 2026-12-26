// modules/settings/Settings.qml
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"
import "root:/modules/common"

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: settingsWindow
            property var modelData
            screen: modelData

            visible: fx.shown

            PopupFx {
                id: fx
                open: SettingsState.settingsVisible
                edge: "center"
            }

            anchors { top: true; bottom: true; left: true; right: true }
            color: Qt.rgba(0.067, 0.067, 0.106, 0.8 * fx.backdropOpacity)

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: SettingsState.settingsVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            property string tab: "appearance"

            onVisibleChanged: {
                if (visible) {
                    TimeSettings.refresh()
                    if (tab === "shortcuts") refreshShortcuts()
                    if (tab === "displays") refreshMonitors()
                    if (tab === "power") refreshIdle()
                } else {
                    capturingKeys = false
                    editingLine = -1
                }
            }
            onTabChanged: {
                flick.contentY = 0
                capturingKeys = false
                if (tab === "datetime") TimeSettings.refresh()
                if (tab === "shortcuts") refreshShortcuts()
                if (tab === "displays") refreshMonitors()
                if (tab === "power") refreshIdle()
            }

            // ---- Monitör ayarları durumu ----
            property var monitorList: []
            property string monitorStatus: ""
            property bool monitorStatusIsError: false
            property var expandedModeMonitors: ({})

            property Process monitorReadProc: Process {
                command: ["sh", "-c", 'exec python3 "$HOME/.config/hypr/scripts/manage-monitors.py" list']
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            const parsed = JSON.parse(this.text.trim())
                            if (Array.isArray(parsed)) settingsWindow.monitorList = parsed
                        } catch (e) {}
                    }
                }
            }

            property Process monitorWriteProc: Process {
                command: []
                onExited: (code) => {
                    if (code === 0) {
                        settingsWindow.monitorStatusIsError = false
                        settingsWindow.monitorStatus = I18n.t("displaysSaved")
                        monitorStatusTimer.restart()
                        monitorReloadTimer.restart()
                    }
                }
            }

            property Timer monitorStatusTimer: Timer {
                interval: 3000
                onTriggered: settingsWindow.monitorStatus = ""
            }

            property Timer monitorReloadTimer: Timer {
                interval: 400
                onTriggered: settingsWindow.refreshMonitors()
            }

            function refreshMonitors() {
                if (!monitorReadProc.running) monitorReadProc.running = true
            }

            function updateMonitorField(idx, field, value) {
                const copy = settingsWindow.monitorList.map(m => Object.assign({}, m))
                if (idx < 0 || idx >= copy.length) return
                copy[idx][field] = value
                settingsWindow.monitorList = copy
            }

            function toggleShowAllModes(monName) {
                const next = Object.assign({}, settingsWindow.expandedModeMonitors)
                next[monName] = !next[monName]
                settingsWindow.expandedModeMonitors = next
            }

            function visibleModesFor(mon) {
                const all = Array.isArray(mon.availableModes) ? mon.availableModes : ["preferred"]
                if (settingsWindow.expandedModeMonitors[mon.name] || all.length <= 6) return all
                const slice = all.slice(0, 6)
                if (mon.mode && slice.indexOf(mon.mode) === -1) slice.push(mon.mode)
                return slice
            }

            function applyMonitors() {
                const connected = settingsWindow.monitorList.filter(m => m.connected !== false)
                if (connected.length > 0 && connected.every(m => m.disabled)) {
                    settingsWindow.monitorStatusIsError = true
                    settingsWindow.monitorStatus = I18n.t("displaysErrorLast")
                    monitorStatusTimer.restart()
                    return
                }
                const payload = JSON.stringify(settingsWindow.monitorList)
                monitorWriteProc.command = [
                    "python3",
                    (Quickshell.env("HOME") || "/home/bilal") + "/.config/hypr/scripts/manage-monitors.py",
                    "apply",
                    payload
                ]
                monitorWriteProc.running = true
            }

            function monitorLayoutBounds() {
                const active = settingsWindow.monitorList.filter(m => m.connected !== false && !m.disabled && m.width > 0 && m.height > 0)
                if (active.length === 0) return { minX: 0, minY: 0, width: 1920, height: 1080 }
                let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity
                for (const m of active) {
                    const effW = (m.transform === 1 || m.transform === 3) ? m.height : m.width
                    const effH = (m.transform === 1 || m.transform === 3) ? m.width : m.height
                    const sc = (m.liveScale && m.liveScale > 0) ? m.liveScale : 1
                    const w = effW / sc
                    const h = effH / sc
                    if (m.x < minX) minX = m.x
                    if (m.y < minY) minY = m.y
                    if (m.x + w > maxX) maxX = m.x + w
                    if (m.y + h > maxY) maxY = m.y + h
                }
                return { minX: minX, minY: minY, width: Math.max(1, maxX - minX), height: Math.max(1, maxY - minY) }
            }

            // ---- Güç ve uyku (hypridle) durumu ----
            property bool idleEnabled: true
            property bool idleLockBeforeSleep: true
            property bool idleLockEnabled: true
            property int idleLockTimeout: 300
            property bool idleDpmsEnabled: true
            property int idleDpmsTimeout: 330
            property bool idleSuspendEnabled: true
            property int idleSuspendTimeout: 900
            property bool idleRunning: false
            property string idleStatus: ""

            property Process idleReadProc: Process {
                command: ["sh", "-c", 'exec python3 "$HOME/.config/hypr/scripts/manage-idle.py" get']
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            const d = JSON.parse(this.text.trim())
                            if (d.idleEnabled !== undefined) settingsWindow.idleEnabled = !!d.idleEnabled
                            if (d.lockBeforeSleep !== undefined) settingsWindow.idleLockBeforeSleep = !!d.lockBeforeSleep
                            if (d.lockEnabled !== undefined) settingsWindow.idleLockEnabled = !!d.lockEnabled
                            if (d.lockTimeout !== undefined) settingsWindow.idleLockTimeout = Number(d.lockTimeout)
                            if (d.dpmsEnabled !== undefined) settingsWindow.idleDpmsEnabled = !!d.dpmsEnabled
                            if (d.dpmsTimeout !== undefined) settingsWindow.idleDpmsTimeout = Number(d.dpmsTimeout)
                            if (d.suspendEnabled !== undefined) settingsWindow.idleSuspendEnabled = !!d.suspendEnabled
                            if (d.suspendTimeout !== undefined) settingsWindow.idleSuspendTimeout = Number(d.suspendTimeout)
                            if (d.hypridleRunning !== undefined) settingsWindow.idleRunning = !!d.hypridleRunning
                        } catch (e) {}
                    }
                }
            }

            property Process idleWriteProc: Process {
                command: []
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            const d = JSON.parse(this.text.trim())
                            if (d.ok) {
                                if (d.hypridleRunning !== undefined) settingsWindow.idleRunning = !!d.hypridleRunning
                                settingsWindow.idleStatus = I18n.t("powerSaved")
                                idleStatusTimer.restart()
                            }
                        } catch (e) {}
                    }
                }
            }

            property Timer idleStatusTimer: Timer {
                interval: 3000
                onTriggered: settingsWindow.idleStatus = ""
            }

            function refreshIdle() {
                if (!idleReadProc.running) idleReadProc.running = true
            }

            function saveIdleSettings() {
                const payload = JSON.stringify({
                    idleEnabled: settingsWindow.idleEnabled,
                    lockBeforeSleep: settingsWindow.idleLockBeforeSleep,
                    lockEnabled: settingsWindow.idleLockEnabled,
                    lockTimeout: settingsWindow.idleLockTimeout,
                    dpmsEnabled: settingsWindow.idleDpmsEnabled,
                    dpmsTimeout: settingsWindow.idleDpmsTimeout,
                    suspendEnabled: settingsWindow.idleSuspendEnabled,
                    suspendTimeout: settingsWindow.idleSuspendTimeout
                })
                idleWriteProc.command = [
                    "python3",
                    (Quickshell.env("HOME") || "/home/bilal") + "/.config/hypr/scripts/manage-idle.py",
                    "set",
                    payload
                ]
                idleWriteProc.running = true
            }

            function formatIdleDuration(sec) {
                const s = Math.max(0, Math.round(sec))
                const m = Math.floor(s / 60)
                const r = s % 60
                const mUnit = I18n.t("idleMinutesShort")
                const sUnit = I18n.t("idleSecondsShort")
                if (m === 0) return r + " " + sUnit
                if (r === 0) return m + " " + mUnit
                return m + " " + mUnit + " " + r + " " + sUnit
            }

            // ---- Kısayol düzenleyici durumu ----
            property var shortcutList: []
            property string shortcutSearch: ""
            property int editingLine: -1
            property string editCombo: ""
            property string editCmd: ""
            property bool showAddShortcut: false
            property string newCombo: "SUPER + "
            property string newCmd: ""
            property string newDesc: ""
            property bool capturingKeys: false
            property string captureTarget: "edit" // "edit" | "add"
            property string shortcutStatus: ""

            property Process shortcutReadProc: Process {
                command: ["sh", "-c", 'exec python3 "$HOME/.config/hypr/scripts/manage-keybinds.py" list']
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            const parsed = JSON.parse(this.text.trim())
                            if (Array.isArray(parsed)) settingsWindow.shortcutList = parsed
                        } catch (e) {}
                    }
                }
            }

            property Process shortcutWriteProc: Process {
                command: []
                onExited: (code) => {
                    if (code === 0) {
                        settingsWindow.shortcutStatus = I18n.t("shortcutsReloaded")
                        shortcutStatusTimer.restart()
                        settingsWindow.refreshShortcuts()
                        KeybindsState.refresh()
                    }
                }
            }

            property Timer shortcutStatusTimer: Timer {
                interval: 2500
                onTriggered: settingsWindow.shortcutStatus = ""
            }

            function refreshShortcuts() {
                if (!shortcutReadProc.running) shortcutReadProc.running = true
            }

            function saveEditedShortcut(lineNum, isExec) {
                const combo = editCombo.trim()
                if (!combo) return
                const args = ["python3", (Quickshell.env("HOME") || "/home/bilal") + "/.config/hypr/scripts/manage-keybinds.py", "update", String(lineNum), combo]
                if (isExec && editCmd.trim().length > 0) args.push(editCmd.trim())
                shortcutWriteProc.command = args
                shortcutWriteProc.running = true
                editingLine = -1
                capturingKeys = false
            }

            function addNewShortcut() {
                const combo = newCombo.trim()
                const cmd = newCmd.trim()
                if (!combo || !cmd) return
                const args = ["python3", (Quickshell.env("HOME") || "/home/bilal") + "/.config/hypr/scripts/manage-keybinds.py", "add", combo, cmd]
                if (newDesc.trim().length > 0) args.push(newDesc.trim())
                shortcutWriteProc.command = args
                shortcutWriteProc.running = true
                showAddShortcut = false
                newCombo = "SUPER + "
                newCmd = ""
                newDesc = ""
                capturingKeys = false
            }

            function deleteShortcut(lineNum) {
                shortcutWriteProc.command = ["python3", (Quickshell.env("HOME") || "/home/bilal") + "/.config/hypr/scripts/manage-keybinds.py", "delete", String(lineNum)]
                shortcutWriteProc.running = true
                editingLine = -1
                capturingKeys = false
            }

            function formatCapturedCombo(event) {
                const ignoreKeys = [
                    Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Shift, Qt.Key_Control,
                    Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta
                ]
                if (ignoreKeys.indexOf(event.key) !== -1) return ""

                const mods = []
                if (event.modifiers & Qt.MetaModifier) mods.push("SUPER")
                if (event.modifiers & Qt.ControlModifier) mods.push("CTRL")
                if (event.modifiers & Qt.AltModifier) mods.push("ALT")
                if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT")

                const keyMap = {
                    [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "Return",
                    [Qt.Key_Escape]: "ESCAPE", [Qt.Key_Tab]: "Tab", [Qt.Key_Backtab]: "Tab",
                    [Qt.Key_Space]: "space", [Qt.Key_Backspace]: "BackSpace",
                    [Qt.Key_Delete]: "Delete", [Qt.Key_Left]: "left",
                    [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down",
                    [Qt.Key_Period]: "period", [Qt.Key_Comma]: "comma",
                    [Qt.Key_Slash]: "slash", [Qt.Key_Backslash]: "backslash",
                    [Qt.Key_Minus]: "minus", [Qt.Key_Equal]: "equal",
                    [Qt.Key_BracketLeft]: "bracketleft", [Qt.Key_BracketRight]: "bracketright",
                    [Qt.Key_Semicolon]: "semicolon", [Qt.Key_Apostrophe]: "apostrophe",
                    [Qt.Key_Print]: "Print", [Qt.Key_Home]: "Home", [Qt.Key_End]: "End",
                    [Qt.Key_PageUp]: "Prior", [Qt.Key_PageDown]: "Next"
                }

                let keyName = keyMap[event.key] || ""
                if (!keyName) {
                    if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F12) {
                        keyName = "F" + (event.key - Qt.Key_F1 + 1)
                    } else if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
                        keyName = String.fromCharCode(event.key)
                    } else if (event.key >= Qt.Key_A && event.key <= Qt.Key_Z) {
                        keyName = String.fromCharCode(event.key)
                    } else if (event.text && event.text.trim().length === 1) {
                        keyName = event.text.trim()
                    }
                }
                if (!keyName) return ""
                mods.push(keyName)
                return mods.join(" + ")
            }

            // ---- Seçenek listeleri (dil değişince otomatik güncellenir) ----
            property var tabDefs: [
                { key: "appearance", label: I18n.t("tabAppearance") },
                { key: "displays", label: I18n.t("tabDisplays") },
                { key: "power", label: I18n.t("tabPower") },
                { key: "desktop", label: I18n.t("tabDesktop") },
                { key: "datetime", label: I18n.t("tabDateTime") },
                { key: "overview", label: I18n.t("tabOverview") },
                { key: "notifications", label: I18n.t("notificationsTitle") },
                { key: "shortcuts", label: I18n.t("tabShortcuts") },
                { key: "general", label: I18n.t("general") }            ]
            property var displayPositionOptions: [
                { label: "0x0", key: "0x0" },
                { label: I18n.t("displayPosAuto"), key: "auto" },
                { label: I18n.t("displayPosLeft"), key: "auto-left" },
                { label: I18n.t("displayPosRight"), key: "auto-right" },
                { label: I18n.t("displayPosUp"), key: "auto-up" },
                { label: I18n.t("displayPosDown"), key: "auto-down" }
            ]
            readonly property var displayScaleOptions: [1, 1.25, 1.5, 1.75, 2]
            readonly property var displayRotationOptions: [
                { label: "0°", key: 0 },
                { label: "90°", key: 1 },
                { label: "180°", key: 2 },
                { label: "270°", key: 3 }
            ]
            readonly property var lockTimeoutPresets: [60, 120, 180, 300, 600, 900, 1800]
            readonly property var dpmsTimeoutPresets: [60, 180, 300, 330, 600, 900, 1800]
            readonly property var suspendTimeoutPresets: [300, 600, 900, 1800, 2700, 3600]
            property var cornerOptions: [
                { label: I18n.t("topLeft"), key: "top-left" },
                { label: I18n.t("topRight"), key: "top-right" },
                { label: I18n.t("bottomLeft"), key: "bottom-left" },
                { label: I18n.t("bottomRight"), key: "bottom-right" }
            ]
            property var clockStyleOptions: [
                { label: I18n.t("digital"), key: "digital" },
                { label: I18n.t("analog"), key: "analog" }
            ]
            property var languageOptions: [
                { label: "Türkçe", key: "tr" },
                { label: "English", key: "en" }
            ]
            property var timeFormatOptions: [
                { label: I18n.t("hour24"), key: "24" },
                { label: I18n.t("hour12"), key: "12" }
            ]
            property var dateFormatOptions: [
                { key: "long", label: TimeFormat.dateTextFor(new Date(), "long") },
                { key: "medium", label: TimeFormat.dateTextFor(new Date(), "medium") },
                { key: "numeric", label: TimeFormat.dateTextFor(new Date(), "numeric") },
                { key: "iso", label: TimeFormat.dateTextFor(new Date(), "iso") }
            ]
            property var popupStyleOptions: [
                { label: I18n.t("popupAttached"), key: "attached" },
                { label: I18n.t("popupFloating"), key: "floating" }
            ]
            property var popupAnimOptions: [
                { label: I18n.t("animNone"), key: "none" },
                { label: I18n.t("animFade"), key: "fade" },
                { label: I18n.t("animSlide"), key: "slide" },
                { label: I18n.t("animScale"), key: "scale" },
                { label: I18n.t("animSpring"), key: "spring" },
                { label: I18n.t("animGlide"), key: "glide" },
                { label: I18n.t("animPop"), key: "pop" },
                { label: I18n.t("animDrop"), key: "drop" }
            ]
            property var weekStartOptions: [
                { label: I18n.t("monday"), key: "mon" },
                { label: I18n.t("sunday"), key: "sun" }
            ]
            property var barToggleDefs: [
                { label: I18n.t("weather"), key: "showWeather" },
                { label: I18n.t("systemMonitor"), key: "showSystemMonitor" },
                { label: I18n.t("mediaControls"), key: "showMediaControls" },
                { label: I18n.t("battery"), key: "showBattery" },
                { label: I18n.t("notificationBell"), key: "showNotificationBell" },
                { label: I18n.t("systemTray"), key: "showSysTray" }
            ]
            property var deskWidgetDefs: [
                { label: I18n.t("weatherCard"), showKey: "showDesktopWidgets", cornerKey: "desktopWidgetCorner", hasStyle: false },
                { label: I18n.t("clockWidget"), showKey: "showClockWidget", cornerKey: "clockWidgetCorner", hasStyle: true },
                { label: I18n.t("systemWidget"), showKey: "showSystemWidget", cornerKey: "systemWidgetCorner", hasStyle: false },
                { label: I18n.t("mediaWidget"), showKey: "showMediaWidget", cornerKey: "mediaWidgetCorner", hasStyle: false },
                { label: I18n.t("calendarWidget"), showKey: "showCalendarWidget", cornerKey: "calendarWidgetCorner", hasStyle: false }
            ]
            property var deskWidgetStyleOptions: [
                { label: I18n.t("styleCard"), key: "card" },
                { label: I18n.t("styleGlass"), key: "glass" },
                { label: I18n.t("styleMinimal"), key: "minimal" }
            ]
            property var pollStepperDefs: [
                { label: I18n.t("volumePollLabel"), key: "volumePollInterval", min: 20, max: 500, step: 10 },
                { label: I18n.t("brightnessPollLabel"), key: "brightnessPollInterval", min: 20, max: 500, step: 10 },
                { label: I18n.t("weatherRefreshLabel"), key: "weatherRefreshMinutes", min: 5, max: 120, step: 5 }
            ]
            readonly property var accentPresets: ["#89b4fa", "#a6e3a1", "#f9e2af", "#f38ba8", "#cba6f7", "#94e2d5", "#fab387"]
            readonly property var backgroundPresets: ["#1e1e2e", "#11111b", "#181825", "#0f172a", "#1a1b26", "#101820", "#1c1917"]

            // ---- Küçük yeniden kullanılabilir bileşenler ----
            component ToggleSwitch: Rectangle {
                id: sw
                property bool checked: false
                signal toggled()

                implicitWidth: 40
                implicitHeight: 22
                radius: 11
                color: checked ? Colors.accent : Colors.surface0
                border.color: Colors.border
                border.width: 1

                Behavior on color { ColorAnimation { duration: 120 } }

                Rectangle {
                    width: 16
                    height: 16
                    radius: 8
                    color: "#F5F5F5"
                    anchors.verticalCenter: parent.verticalCenter
                    x: sw.checked ? sw.width - width - 3 : 3
                    Behavior on x { NumberAnimation { duration: 120 } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sw.toggled()
                }
            }

            component ToggleRow: RowLayout {
                id: toggleRow
                property string label: ""
                property bool checked: false
                signal toggled()

                Layout.fillWidth: true

                Text {
                    text: toggleRow.label
                    color: "#F5F5F5"
                    font.pixelSize: 12
                    Layout.fillWidth: true
                }

                ToggleSwitch {
                    checked: toggleRow.checked
                    onToggled: toggleRow.toggled()
                }
            }

            component ChoiceRow: Flow {
                id: choiceRow
                property var options: []
                property string current: ""
                signal chosen(string key)

                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: choiceRow.options

                    Rectangle {
                        implicitWidth: choiceText.implicitWidth + 20
                        implicitHeight: 28
                        radius: 6
                        color: choiceRow.current === modelData.key ? Colors.accent : Colors.surface0

                        Text {
                            id: choiceText
                            anchors.centerIn: parent
                            text: modelData.label
                            color: choiceRow.current === modelData.key ? Colors.accentText : "#F5F5F5"
                            font.pixelSize: 11
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: choiceRow.chosen(modelData.key)
                        }
                    }
                }
            }

            component SwatchRow: Flow {
                id: swatchRow
                property var colors: []
                property string current: ""
                signal chosen(string hex)

                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: swatchRow.colors

                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: 13
                        color: modelData
                        border.color: swatchRow.current.toLowerCase() === modelData.toLowerCase() ? "#F5F5F5" : Colors.border
                        border.width: 2

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: swatchRow.chosen(modelData)
                        }
                    }
                }
            }

            component HsvSlider: Item {
                id: hs
                property real ratio: 0
                property bool rainbow: false
                property color startColor: "#000000"
                property color endColor: "#ffffff"
                signal moved(real r)

                Layout.fillWidth: true
                implicitHeight: 18

                Gradient {
                    id: rainbowGradient
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#ff0000" }
                    GradientStop { position: 0.17; color: "#ffff00" }
                    GradientStop { position: 0.33; color: "#00ff00" }
                    GradientStop { position: 0.5; color: "#00ffff" }
                    GradientStop { position: 0.67; color: "#0000ff" }
                    GradientStop { position: 0.83; color: "#ff00ff" }
                    GradientStop { position: 1.0; color: "#ff0000" }
                }

                Gradient {
                    id: plainGradient
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: hs.startColor }
                    GradientStop { position: 1.0; color: hs.endColor }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 10
                    radius: 5
                    border.color: Colors.border
                    border.width: 1
                    gradient: hs.rainbow ? rainbowGradient : plainGradient
                }

                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    color: "#F5F5F5"
                    border.color: "#66000000"
                    border.width: 1
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(1, hs.ratio)) * (hs.width - width)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor

                    function update(mx) {
                        hs.moved(Math.max(0, Math.min(1, (mx - 7) / (hs.width - 14))))
                    }

                    onPressed: (mouse) => update(mouse.x)
                    onPositionChanged: (mouse) => { if (pressed) update(mouse.x) }
                }
            }

            component ColorPicker: ColumnLayout {
                id: picker
                property string value: "#89b4fa"
                property real maxBrightness: 1.0
                signal picked(string hex)

                property real hue: 0
                property real sat: 0
                property real bri: 0
                property string lastEmitted: ""

                Layout.fillWidth: true
                spacing: 8

                function h2(x) {
                    return Math.round(Math.max(0, Math.min(1, x)) * 255).toString(16).padStart(2, "0")
                }

                function hexOf(h, s, v) {
                    const c = Qt.hsva(h, s, v, 1)
                    return "#" + h2(c.r) + h2(c.g) + h2(c.b)
                }

                readonly property string hexNow: hexOf(hue, sat, bri)

                function syncFromHex(hex) {
                    const c = Qt.color(hex)
                    if (c.hsvSaturation > 0 && c.hsvValue > 0) hue = c.hsvHue
                    sat = c.hsvSaturation
                    bri = Math.min(c.hsvValue, maxBrightness)
                }

                function commit() {
                    picker.lastEmitted = picker.hexNow
                    picker.picked(picker.hexNow)
                }

                onValueChanged: {
                    if (picker.value.toLowerCase() !== picker.lastEmitted) picker.syncFromHex(picker.value)
                }
                Component.onCompleted: syncFromHex(value)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 6
                        color: picker.hexNow
                        border.color: Colors.border
                        border.width: 1
                    }

                    Rectangle {
                        implicitWidth: 100
                        implicitHeight: 28
                        radius: 6
                        color: Colors.surface0
                        border.color: hexInput.activeFocus ? Colors.accent : Colors.border
                        border.width: 1

                        TextInput {
                            id: hexInput
                            anchors.fill: parent
                            anchors.margins: 6
                            verticalAlignment: TextInput.AlignVCenter
                            color: "#F5F5F5"
                            font.pixelSize: 12
                            maximumLength: 7
                            selectByMouse: true
                            text: picker.hexNow

                            onTextEdited: {
                                const m = text.match(/^#?([0-9a-fA-F]{6})$/)
                                if (m) {
                                    picker.syncFromHex("#" + m[1])
                                    picker.commit()
                                }
                            }
                        }
                    }
                }

                HsvSlider {
                    rainbow: true
                    ratio: picker.hue
                    onMoved: (r) => { picker.hue = r; picker.commit() }
                }

                HsvSlider {
                    ratio: picker.sat
                    startColor: Qt.hsva(picker.hue, 0, 1, 1)
                    endColor: Qt.hsva(picker.hue, 1, 1, 1)
                    onMoved: (r) => { picker.sat = r; picker.commit() }
                }

                HsvSlider {
                    ratio: picker.maxBrightness > 0 ? picker.bri / picker.maxBrightness : 0
                    startColor: "#000000"
                    endColor: Qt.hsva(picker.hue, picker.sat, picker.maxBrightness, 1)
                    onMoved: (r) => { picker.bri = r * picker.maxBrightness; picker.commit() }
                }
            }

            component StepperRow: ColumnLayout {
                id: stepper
                property string label: ""
                property string settingKey: ""
                property real minValue: 0
                property real maxValue: 100
                property real stepValue: 1
                property string unit: ""

                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: stepper.label
                        color: "#F5F5F5"
                        font.pixelSize: 12
                        Layout.fillWidth: true
                    }
                    Text {
                        text: SettingsState[stepper.settingKey] + (stepper.unit ? (" " + stepper.unit) : "")
                        color: Colors.foregroundMuted
                        font.pixelSize: 11
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: 6
                        color: Colors.surface0

                        Text { anchors.centerIn: parent; text: "−"; color: "#F5F5F5"; font.pixelSize: 14 }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsState[stepper.settingKey] = Math.max(stepper.minValue, SettingsState[stepper.settingKey] - stepper.stepValue)
                                SettingsState.save()
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 6
                        radius: 3
                        color: Colors.surface0

                        Rectangle {
                            width: parent.width * ((SettingsState[stepper.settingKey] - stepper.minValue) / (stepper.maxValue - stepper.minValue))
                            height: parent.height
                            radius: 3
                            color: Colors.accent
                        }
                    }

                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: 6
                        color: Colors.surface0

                        Text { anchors.centerIn: parent; text: "+"; color: "#F5F5F5"; font.pixelSize: 14 }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsState[stepper.settingKey] = Math.min(stepper.maxValue, SettingsState[stepper.settingKey] + stepper.stepValue)
                                SettingsState.save()
                            }
                        }
                    }
                }
            }

            component FieldBox: Rectangle {
                id: fb
                property alias text: input.text
                property string placeholder: ""
                readonly property bool focused: input.activeFocus
                signal accepted()
                signal edited()

                Layout.fillWidth: true
                implicitHeight: 30
                radius: 6
                color: Colors.surface0
                border.color: input.activeFocus ? Colors.accent : Colors.border
                border.width: 1

                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: "#F5F5F5"
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true
                    onAccepted: fb.accepted()
                    onTextEdited: fb.edited()
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text.length === 0
                    text: fb.placeholder
                    color: Colors.foregroundMuted
                    font.pixelSize: 12
                }
            }

            component SectionTitle: Text {
                color: Colors.accent
                font.pixelSize: 13
                font.bold: true
            }

            component SubLabel: Text {
                color: Colors.foregroundMuted
                font.pixelSize: 10
            }

            component Divider: Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Colors.border
            }

            // ---- Ekran ----
            Item {
                id: rootFocusItem
                anchors.fill: parent
                focus: settingsWindow.visible
                Keys.onEscapePressed: {
                    if (settingsWindow.capturingKeys) {
                        settingsWindow.capturingKeys = false
                    } else {
                        SettingsState.settingsVisible = false
                    }
                }
                Keys.onPressed: (event) => {
                    if (!settingsWindow.capturingKeys) return
                    if (event.key === Qt.Key_Escape) {
                        settingsWindow.capturingKeys = false
                        event.accepted = true
                        return
                    }
                    const combo = settingsWindow.formatCapturedCombo(event)
                    if (combo !== "") {
                        if (settingsWindow.captureTarget === "add") {
                            settingsWindow.newCombo = combo
                        } else {
                            settingsWindow.editCombo = combo
                        }
                        settingsWindow.capturingKeys = false
                    }
                    event.accepted = true
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: SettingsState.settingsVisible = false
                }

                Rectangle {
                    anchors.centerIn: parent
                    opacity: fx.cardOpacity
                    scale: fx.cardScale
                    transform: Translate { x: fx.cardX; y: fx.cardY }
                    width: Math.min(Math.round(780 * SettingsState.scaleFactor), parent.width * 0.95)
                    height: Math.min(Math.round(700 * SettingsState.scaleFactor), parent.height * 0.95)
                    radius: 16
                    color: Colors.backgroundAlt
                    border.color: Colors.border
                    border.width: 1

                    MouseArea { anchors.fill: parent; onClicked: {} }

                    Row {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 16

                        // ---------- SOL MENÜ ----------
                        ColumnLayout {
                            width: 150
                            height: parent.height
                            spacing: 6

                            Text {
                                text: I18n.t("settings")
                                color: "#F5F5F5"
                                font.pixelSize: 18
                                font.bold: true
                                Layout.bottomMargin: 10
                            }

                            Repeater {
                                model: settingsWindow.tabDefs

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    radius: 8
                                    color: settingsWindow.tab === modelData.key
                                        ? Colors.accent
                                        : (tabHover.containsMouse ? Colors.hover : "transparent")

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: settingsWindow.tab === modelData.key ? Colors.accentText : "#F5F5F5"
                                        font.pixelSize: 12
                                    }

                                    MouseArea {
                                        id: tabHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: settingsWindow.tab = modelData.key
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // Dikey Çizgi
                        Rectangle {
                            width: 1
                            height: parent.height
                            color: Colors.border
                        }

                        // ---------- İÇERİK (FLICKABLE) ----------
                        Flickable {
                            id: flick
                            width: parent.width - 150 - 1 - 32 // Toplam genişlik - sol menü - çizgi - boşluklar
                            height: parent.height
                            contentWidth: width
                            contentHeight: col.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: col
                                width: flick.width
                                spacing: 18
                                // =============== GÖRÜNÜM ===============
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: settingsWindow.tab === "appearance"
                                    spacing: 18

                                    // ---- Tema ----
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        SectionTitle { text: I18n.t("theme") }

                                        ToggleRow {
                                            label: I18n.t("dynamicTheme")
                                            checked: SettingsState.useDynamicTheme
                                            onToggled: {
                                                SettingsState.useDynamicTheme = !SettingsState.useDynamicTheme
                                                if (!SettingsState.useDynamicTheme) {
                                                    SettingsState.applyFixedTheme()
                                                } else if (WallpaperService.currentWallpaperPath) {
                                                    DynamicTheme.generateFromWallpaper(WallpaperService.currentWallpaperPath)
                                                }
                                                SettingsState.save()
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            visible: !SettingsState.useDynamicTheme
                                            spacing: 10

                                            SubLabel { text: I18n.t("accentColor") }

                                            SwatchRow {
                                                colors: settingsWindow.accentPresets
                                                current: SettingsState.fixedAccentColor
                                                onChosen: (hex) => {
                                                    SettingsState.fixedAccentColor = hex
                                                    SettingsState.applyFixedTheme()
                                                    SettingsState.save()
                                                }
                                            }

                                            ColorPicker {
                                                value: SettingsState.fixedAccentColor
                                                onPicked: (hex) => {
                                                    SettingsState.fixedAccentColor = hex
                                                    SettingsState.applyFixedTheme()
                                                    SettingsState.save()
                                                }
                                            }

                                            SubLabel {
                                                text: I18n.t("backgroundColor")
                                                Layout.topMargin: 6
                                            }

                                            SubLabel { text: I18n.t("darkOnlyHint") }

                                            SwatchRow {
                                                colors: settingsWindow.backgroundPresets
                                                current: SettingsState.fixedBackgroundColor
                                                onChosen: (hex) => {
                                                    SettingsState.fixedBackgroundColor = hex
                                                    SettingsState.applyFixedTheme()
                                                    SettingsState.save()
                                                }
                                            }

                                            ColorPicker {
                                                maxBrightness: 0.35
                                                value: SettingsState.fixedBackgroundColor
                                                onPicked: (hex) => {
                                                    SettingsState.fixedBackgroundColor = hex
                                                    SettingsState.applyFixedTheme()
                                                    SettingsState.save()
                                                }
                                            }
                                        }
                                    }

                                    Divider {}

                                    // ---- Bar ----
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        SectionTitle { text: I18n.t("guiScaleSection") }

                                        StepperRow {
                                            label: I18n.t("guiScale")
                                            settingKey: "guiScale"
                                            minValue: 75
                                            maxValue: 150
                                            stepValue: 5
                                            unit: "%"
                                        }

                                        SectionTitle {
                                            text: I18n.t("barAppearance")
                                            Layout.topMargin: 6
                                        }

                                        StepperRow {
                                            label: I18n.t("barHeight")
                                            settingKey: "barHeight"
                                            minValue: 28
                                            maxValue: 44
                                            stepValue: 2
                                            unit: "px"
                                        }

                                        StepperRow {
                                            label: I18n.t("barOpacity")
                                            settingKey: "barOpacity"
                                            minValue: 30
                                            maxValue: 100
                                            stepValue: 5
                                            unit: "%"
                                        }

                                        SubLabel { text: I18n.t("popupStyleLabel") }

                                        ChoiceRow {
                                            options: settingsWindow.popupStyleOptions
                                            current: SettingsState.popupStyle
                                            onChosen: (key) => {
                                                SettingsState.popupStyle = key
                                                SettingsState.save()
                                            }
                                        }

                                        StepperRow {
                                            visible: SettingsState.popupStyle === "floating"
                                            label: I18n.t("popupBarGap")
                                            settingKey: "popupBarGap"
                                            minValue: 0
                                            maxValue: 24
                                            stepValue: 2
                                            unit: "px"
                                        }

                                        SectionTitle {
                                            text: I18n.t("barWidgets")
                                            Layout.topMargin: 6
                                        }

                                        Repeater {
                                            model: settingsWindow.barToggleDefs

                                            ToggleRow {
                                                label: modelData.label
                                                checked: SettingsState[modelData.key]
                                                onToggled: {
                                                    SettingsState[modelData.key] = !SettingsState[modelData.key]
                                                    SettingsState.save()
                                                }
                                            }
                                        }
                                    }

                                    Divider {}

                                    // ---- Duvar kağıdı ----
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        SectionTitle { text: I18n.t("wallpaperSection") }

                                        SubLabel { text: I18n.t("wallpaperFolder") }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8

                                            FieldBox {
                                                id: wpField
                                                placeholder: "~/Pictures/wallpaper"
                                                onAccepted: {
                                                    SettingsState.wallpaperDir = text.trim()
                                                    SettingsState.save()
                                                }
                                            }

                                            Binding {
                                                target: wpField
                                                property: "text"
                                                value: SettingsState.wallpaperDir
                                                when: !wpField.focused
                                            }

                                            Rectangle {
                                                implicitWidth: applyText.implicitWidth + 20
                                                implicitHeight: 30
                                                radius: 6
                                                color: Colors.accent

                                                Text {
                                                    id: applyText
                                                    anchors.centerIn: parent
                                                    text: I18n.t("apply")
                                                    color: Colors.accentText
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        SettingsState.wallpaperDir = wpField.text.trim()
                                                        SettingsState.save()
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            text: WallpaperThumbs.imageCount < 0
                                                ? I18n.t("folderNotFound")
                                                : WallpaperThumbs.imageCount + " " + I18n.t("imagesFound")
                                            color: WallpaperThumbs.imageCount < 0 ? Colors.danger : Colors.foregroundMuted
                                            font.pixelSize: 10
                                        }
                                    }
                                }

                                // =============== MASAÜSTÜ ===============
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: settingsWindow.tab === "desktop"
                                    spacing: 16

                                    SectionTitle { text: I18n.t("desktopWidgets") }

                                    SubLabel { text: I18n.t("deskWidgetStyle") }

                                    ChoiceRow {
                                        options: settingsWindow.deskWidgetStyleOptions
                                        current: SettingsState.desktopWidgetStyle
                                        onChosen: (key) => {
                                            SettingsState.desktopWidgetStyle = key
                                            SettingsState.save()
                                        }
                                    }

                                    StepperRow {
                                        label: I18n.t("deskWidgetOpacity")
                                        settingKey: "desktopWidgetOpacity"
                                        minValue: 20
                                        maxValue: 100
                                        stepValue: 5
                                        unit: "%"
                                    }

                                    Divider {}

                                    Repeater {
                                        model: settingsWindow.deskWidgetDefs

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 8

                                            ToggleRow {
                                                label: modelData.label
                                                checked: SettingsState[modelData.showKey]
                                                onToggled: {
                                                    SettingsState[modelData.showKey] = !SettingsState[modelData.showKey]
                                                    SettingsState.save()
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                visible: SettingsState[modelData.showKey]
                                                spacing: 8

                                                SubLabel {
                                                    text: I18n.t("clockStyle")
                                                    visible: modelData.hasStyle
                                                }

                                                ChoiceRow {
                                                    visible: modelData.hasStyle
                                                    options: settingsWindow.clockStyleOptions
                                                    current: SettingsState.clockStyle
                                                    onChosen: (key) => {
                                                        SettingsState.clockStyle = key
                                                        SettingsState.save()
                                                    }
                                                }

                                                SubLabel { text: I18n.t("position") }

                                                ChoiceRow {
                                                    options: settingsWindow.cornerOptions
                                                    current: SettingsState[modelData.cornerKey]
                                                    onChosen: (key) => {
                                                        SettingsState[modelData.cornerKey] = key
                                                        SettingsState.save()
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // =============== TARİH VE SAAT ===============
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: settingsWindow.tab === "datetime"
                                    spacing: 14

                                    SectionTitle { text: I18n.t("timeSection") }

                                    SubLabel { text: I18n.t("timeFormat") }

                                    ChoiceRow {
                                        options: settingsWindow.timeFormatOptions
                                        current: SettingsState.use24h ? "24" : "12"
                                        onChosen: (key) => {
                                            SettingsState.use24h = (key === "24")
                                            SettingsState.save()
                                        }
                                    }

                                    ToggleRow {
                                        label: I18n.t("barClockSeconds")
                                        checked: SettingsState.barClockSeconds
                                        onToggled: {
                                            SettingsState.barClockSeconds = !SettingsState.barClockSeconds
                                            SettingsState.save()
                                        }
                                    }

                                    ToggleRow {
                                        label: I18n.t("deskClockSeconds")
                                        checked: SettingsState.deskClockSeconds
                                        onToggled: {
                                            SettingsState.deskClockSeconds = !SettingsState.deskClockSeconds
                                            SettingsState.save()
                                        }
                                    }

                                    SubLabel { text: I18n.t("dateFormat") }

                                    ChoiceRow {
                                        options: settingsWindow.dateFormatOptions
                                        current: SettingsState.dateFormat
                                        onChosen: (key) => {
                                            SettingsState.dateFormat = key
                                            SettingsState.save()
                                        }
                                    }

                                    SubLabel { text: I18n.t("weekStart") }

                                    ChoiceRow {
                                        options: settingsWindow.weekStartOptions
                                        current: SettingsState.weekStart
                                        onChosen: (key) => {
                                            SettingsState.weekStart = key
                                            SettingsState.save()
                                        }
                                    }

                                    Divider {}

                                    // ---- Saat dilimi ve NTP ----
                                    ColumnLayout {
                                        id: tzBox
                                        Layout.fillWidth: true
                                        spacing: 8

                                        property string filterText: ""
                                        readonly property var matches: {
                                            const q = filterText.toLowerCase().trim()
                                            if (q === "") return []
                                            return TimeSettings.timezones.filter(z => z.toLowerCase().includes(q)).slice(0, 8)
                                        }

                                        SectionTitle { text: I18n.t("timezone") }

                                        Text {
                                            text: I18n.t("currentLabel") + ": " + (TimeSettings.currentTimezone || "-")
                                            color: Colors.foregroundMuted
                                            font.pixelSize: 11
                                        }

                                        FieldBox {
                                            placeholder: I18n.t("searchTimezone")
                                            onEdited: tzBox.filterText = text
                                        }

                                        Repeater {
                                            model: tzBox.matches

                                            Rectangle {
                                                Layout.fillWidth: true
                                                implicitHeight: 28
                                                radius: 6
                                                color: modelData === TimeSettings.currentTimezone
                                                    ? Colors.accent
                                                    : (zoneHover.containsMouse ? Colors.hover : Colors.surface0)

                                                Text {
                                                    anchors.left: parent.left
                                                    anchors.leftMargin: 10
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: modelData
                                                    color: modelData === TimeSettings.currentTimezone ? Colors.accentText : "#F5F5F5"
                                                    font.pixelSize: 11
                                                }

                                                MouseArea {
                                                    id: zoneHover
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: TimeSettings.setTimezone(modelData)
                                                }
                                            }
                                        }

                                        ToggleRow {
                                            Layout.topMargin: 6
                                            label: I18n.t("autoTime")
                                            checked: TimeSettings.ntpEnabled
                                            onToggled: TimeSettings.setNtp(!TimeSettings.ntpEnabled)
                                        }

                                        Text {
                                            visible: TimeSettings.message !== ""
                                            Layout.fillWidth: true
                                            wrapMode: Text.WordWrap
                                            text: TimeSettings.message
                                                + (TimeSettings.message.toLowerCase().includes("authentic")
                                                    ? "\n" + I18n.t("polkitHint") : "")
                                            color: Colors.danger
                                            font.pixelSize: 10
                                        }
                                    }
                                }
// =============== GENEL BAKIŞ ===============
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: settingsWindow.tab === "overview"
                                    spacing: 14

                                    SectionTitle { text: I18n.t("overviewSection") }

                                    StepperRow {
                                        label: I18n.t("overviewWorkspaceCount")
                                        settingKey: "overviewWorkspaceCount"
                                        minValue: 3
                                        maxValue: 10
                                        stepValue: 1
                                    }

                                    StepperRow {
                                        label: I18n.t("overviewColumns")
                                        settingKey: "overviewColumns"
                                        minValue: 2
                                        maxValue: 5
                                        stepValue: 1
                                    }

                                    StepperRow {
                                        label: I18n.t("overviewCellWidth")
                                        settingKey: "overviewCellWidth"
                                        minValue: 160
                                        maxValue: 300
                                        stepValue: 20
                                    }

                                    ToggleRow {
                                        label: I18n.t("overviewHideEmpty")
                                        checked: SettingsState.overviewHideEmpty
                                        onToggled: {
                                            SettingsState.overviewHideEmpty = !SettingsState.overviewHideEmpty
                                            SettingsState.save()
                                        }
                                    }

                                    ToggleRow {
                                        label: I18n.t("overviewLivePreview")
                                        checked: SettingsState.overviewLivePreview
                                        onToggled: {
                                            SettingsState.overviewLivePreview = !SettingsState.overviewLivePreview
                                            SettingsState.save()
                                        }
                                    }

                                    ToggleRow {
                                        label: I18n.t("overviewShowCaption")
                                        checked: SettingsState.overviewShowCaption
                                        onToggled: {
                                            SettingsState.overviewShowCaption = !SettingsState.overviewShowCaption
                                            SettingsState.save()
                                        }
                                    }
                                }
                                // =============== BİLDİRİMLER ===============
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: settingsWindow.tab === "notifications"
                                    spacing: 14

                                    SectionTitle { text: I18n.t("notificationsTitle") }

                                    StepperRow {
                                        label: I18n.t("notifTimeout")
                                        settingKey: "notificationTimeout"
                                        minValue: 2
                                        maxValue: 15
                                        stepValue: 1
                                    }

                                    SubLabel { text: I18n.t("notifTimeoutHint") }

                                    StepperRow {
                                        label: I18n.t("notifHistoryLimit")
                                        settingKey: "notificationHistoryLimit"
                                        minValue: 10
                                        maxValue: 200
                                        stepValue: 10
                                    }

                                    // ---- Rahatsız Etmeyin (DND) ----
                                    SectionTitle { text: I18n.t("dndLabel") }

                                    ToggleRow {
                                        label: I18n.t("dndLabel")
                                        checked: SettingsState.dndEnabled
                                        onToggled: {
                                            SettingsState.dndEnabled = !SettingsState.dndEnabled
                                            SettingsState.save()
                                        }
                                    }

                                    SubLabel { text: I18n.t("dndHint") }

                                    ToggleRow {
                                        label: I18n.t("dndAllowCritical")
                                        checked: SettingsState.dndAllowCritical
                                        onToggled: {
                                            SettingsState.dndAllowCritical = !SettingsState.dndAllowCritical
                                            SettingsState.save()
                                        }
                                    }

                                    // ---- Bildirim Sesleri ----
                                    SectionTitle { text: I18n.t("notifSounds") }

                                    ToggleRow {
                                        label: I18n.t("notifSounds")
                                        checked: SettingsState.notificationSounds
                                        onToggled: {
                                            SettingsState.notificationSounds = !SettingsState.notificationSounds
                                            SettingsState.save()
                                        }
                                    }

                                    SubLabel { text: I18n.t("notifSoundsHint") }

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Rectangle {
                                            Layout.preferredHeight: 32
                                            Layout.preferredWidth: testBtnRow.implicitWidth + 24
                                            radius: 6
                                            color: testBtnHover.containsMouse ? Colors.accent : Colors.surface0
                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            RowLayout {
                                                id: testBtnRow
                                                anchors.centerIn: parent
                                                spacing: 8
                                                Text {
                                                    text: "󰐊"
                                                    color: testBtnHover.containsMouse ? Colors.accentText : "#F5F5F5"
                                                    font.pixelSize: 13
                                                    font.family: "JetBrainsMono Nerd Font"
                                                }
                                                Text {
                                                    text: I18n.t("testSound")
                                                    color: testBtnHover.containsMouse ? Colors.accentText : "#F5F5F5"
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                            }

                                            MouseArea {
                                                id: testBtnHover
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: NotificationService.playSound("normal")
                                            }
                                        }
                                    }

                                    // ---- Uygulama Filtreleri ----
                                    SectionTitle { text: I18n.t("notifFilters") }

                                    // Sessize Alınan Uygulamalar
                                    Text {
                                        text: I18n.t("mutedApps")
                                        color: "#F5F5F5"
                                        font.pixelSize: 13
                                        font.bold: true
                                    }
                                    SubLabel { text: I18n.t("mutedAppsHint") }

                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        visible: (SettingsState.mutedApps || []).length > 0

                                        Repeater {
                                            model: SettingsState.mutedApps || []
                                            Rectangle {
                                                radius: 6
                                                color: Colors.surface0
                                                implicitWidth: mutedTagRow.implicitWidth + 14
                                                implicitHeight: 26

                                                RowLayout {
                                                    id: mutedTagRow
                                                    anchors.centerIn: parent
                                                    spacing: 6
                                                    Text {
                                                        text: "󰝟 " + modelData
                                                        color: "#F5F5F5"
                                                        font.pixelSize: 11
                                                    }
                                                    Text {
                                                        text: "✕"
                                                        color: Colors.danger
                                                        font.pixelSize: 10
                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: NotificationService.unmuteApp(modelData)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 32
                                            radius: 6
                                            color: Colors.surface0
                                            border.color: muteInput.activeFocus ? Colors.accent : Colors.border
                                            border.width: 1

                                            TextInput {
                                                id: muteInput
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: "#F5F5F5"
                                                font.pixelSize: 12
                                                clip: true
                                                selectByMouse: true
                                                onAccepted: {
                                                    if (text.trim() !== "") {
                                                        NotificationService.muteApp(text.trim())
                                                        text = ""
                                                    }
                                                }
                                            }

                                            Text {
                                                visible: muteInput.text === "" && !muteInput.activeFocus
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: parent.left
                                                anchors.leftMargin: 8
                                                text: I18n.t("addAppPlaceholder")
                                                color: Colors.foregroundMuted
                                                font.pixelSize: 11
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 32
                                            Layout.preferredHeight: 32
                                            radius: 6
                                            color: muteAddHover.containsMouse ? Colors.accent : Colors.surface0
                                            Text {
                                                anchors.centerIn: parent
                                                text: "+"
                                                color: muteAddHover.containsMouse ? Colors.accentText : "#F5F5F5"
                                                font.pixelSize: 16
                                                font.bold: true
                                            }
                                            MouseArea {
                                                id: muteAddHover
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (muteInput.text.trim() !== "") {
                                                        NotificationService.muteApp(muteInput.text.trim())
                                                        muteInput.text = ""
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Engellenen Uygulamalar (Kara Liste)
                                    Text {
                                        Layout.topMargin: 8
                                        text: I18n.t("blockedApps")
                                        color: "#F5F5F5"
                                        font.pixelSize: 13
                                        font.bold: true
                                    }
                                    SubLabel { text: I18n.t("blockedAppsHint") }

                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        visible: (SettingsState.blockedApps || []).length > 0

                                        Repeater {
                                            model: SettingsState.blockedApps || []
                                            Rectangle {
                                                radius: 6
                                                color: Colors.surface0
                                                implicitWidth: blockTagRow.implicitWidth + 14
                                                implicitHeight: 26

                                                RowLayout {
                                                    id: blockTagRow
                                                    anchors.centerIn: parent
                                                    spacing: 6
                                                    Text {
                                                        text: "󰅙 " + modelData
                                                        color: "#F5F5F5"
                                                        font.pixelSize: 11
                                                    }
                                                    Text {
                                                        text: "✕"
                                                        color: Colors.danger
                                                        font.pixelSize: 10
                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: NotificationService.unblockApp(modelData)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 32
                                            radius: 6
                                            color: Colors.surface0
                                            border.color: blockInput.activeFocus ? Colors.accent : Colors.border
                                            border.width: 1

                                            TextInput {
                                                id: blockInput
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: "#F5F5F5"
                                                font.pixelSize: 12
                                                clip: true
                                                selectByMouse: true
                                                onAccepted: {
                                                    if (text.trim() !== "") {
                                                        NotificationService.blockApp(text.trim())
                                                        text = ""
                                                    }
                                                }
                                            }

                                            Text {
                                                visible: blockInput.text === "" && !blockInput.activeFocus
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: parent.left
                                                anchors.leftMargin: 8
                                                text: I18n.t("addAppPlaceholder")
                                                color: Colors.foregroundMuted
                                                font.pixelSize: 11
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 32
                                            Layout.preferredHeight: 32
                                            radius: 6
                                            color: blockAddHover.containsMouse ? Colors.accent : Colors.surface0
                                            Text {
                                                anchors.centerIn: parent
                                                text: "+"
                                                color: blockAddHover.containsMouse ? Colors.accentText : "#F5F5F5"
                                                font.pixelSize: 16
                                                font.bold: true
                                            }
                                            MouseArea {
                                                id: blockAddHover
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (blockInput.text.trim() !== "") {
                                                        NotificationService.blockApp(blockInput.text.trim())
                                                        blockInput.text = ""
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // =============== KISAYOLLAR ===============
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: settingsWindow.tab === "shortcuts"
                                    spacing: 12

                                    SectionTitle { text: I18n.t("shortcutsSection") }

                                    SubLabel {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        text: I18n.t("shortcutsHint")
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        FieldBox {
                                            id: shortcutSearchField
                                            placeholder: I18n.t("shortcutSearch")
                                            onEdited: settingsWindow.shortcutSearch = text
                                        }

                                        Rectangle {
                                            implicitWidth: addScTxt.implicitWidth + 20
                                            implicitHeight: 30
                                            radius: 6
                                            color: Colors.accent

                                            Text {
                                                id: addScTxt
                                                anchors.centerIn: parent
                                                text: "+ " + I18n.t("addShortcut")
                                                color: Colors.accentText
                                                font.pixelSize: 11
                                                font.bold: true
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    settingsWindow.showAddShortcut = !settingsWindow.showAddShortcut
                                                    settingsWindow.capturingKeys = false
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        visible: settingsWindow.shortcutStatus !== ""
                                        text: settingsWindow.shortcutStatus
                                        color: Colors.accent
                                        font.pixelSize: 11
                                        font.bold: true
                                    }

                                    // Yeni kısayol ekleme kutusu
                                    Rectangle {
                                        Layout.fillWidth: true
                                        visible: settingsWindow.showAddShortcut
                                        implicitHeight: addBoxCol.implicitHeight + 20
                                        radius: 10
                                        color: Colors.surface0
                                        border.color: Colors.accent
                                        border.width: 1

                                        ColumnLayout {
                                            id: addBoxCol
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 8

                                            SubLabel { text: I18n.t("shortcutCombo") }
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8

                                                FieldBox {
                                                    id: newComboField
                                                    text: settingsWindow.newCombo
                                                    placeholder: "SUPER + K"
                                                    onEdited: settingsWindow.newCombo = text
                                                }

                                                Rectangle {
                                                    implicitWidth: capNewTxt.implicitWidth + 16
                                                    implicitHeight: 30
                                                    radius: 6
                                                    color: (settingsWindow.capturingKeys && settingsWindow.captureTarget === "add")
                                                        ? Colors.accent : Colors.backgroundAlt
                                                    border.color: Colors.border
                                                    border.width: 1

                                                    Text {
                                                        id: capNewTxt
                                                        anchors.centerIn: parent
                                                        text: (settingsWindow.capturingKeys && settingsWindow.captureTarget === "add")
                                                            ? I18n.t("pressKeys") : I18n.t("captureKeysBtn")
                                                        color: (settingsWindow.capturingKeys && settingsWindow.captureTarget === "add")
                                                            ? Colors.accentText : "#F5F5F5"
                                                        font.pixelSize: 11
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            settingsWindow.captureTarget = "add"
                                                            settingsWindow.capturingKeys = !settingsWindow.capturingKeys
                                                            rootFocusItem.forceActiveFocus()
                                                        }
                                                    }
                                                }
                                            }

                                            SubLabel { text: I18n.t("shortcutCmd") }
                                            FieldBox {
                                                text: settingsWindow.newCmd
                                                placeholder: "foot"
                                                onEdited: settingsWindow.newCmd = text
                                            }

                                            SubLabel { text: I18n.t("shortcutDesc") }
                                            FieldBox {
                                                text: settingsWindow.newDesc
                                                placeholder: "Terminal"
                                                onEdited: settingsWindow.newDesc = text
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8
                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    implicitWidth: cancelAddTxt.implicitWidth + 18
                                                    implicitHeight: 28
                                                    radius: 6
                                                    color: Colors.backgroundAlt
                                                    Text {
                                                        id: cancelAddTxt
                                                        anchors.centerIn: parent
                                                        text: I18n.t("cancelBtn")
                                                        color: "#F5F5F5"
                                                        font.pixelSize: 11
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            settingsWindow.showAddShortcut = false
                                                            settingsWindow.capturingKeys = false
                                                        }
                                                    }
                                                }

                                                Rectangle {
                                                    implicitWidth: saveAddTxt.implicitWidth + 18
                                                    implicitHeight: 28
                                                    radius: 6
                                                    color: Colors.accent
                                                    Text {
                                                        id: saveAddTxt
                                                        anchors.centerIn: parent
                                                        text: I18n.t("saveBtn")
                                                        color: Colors.accentText
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: settingsWindow.addNewShortcut()
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Kısayol listesi
                                    Repeater {
                                        model: settingsWindow.shortcutList.filter(item => {
                                            const q = settingsWindow.shortcutSearch.toLowerCase().trim()
                                            if (q === "") return true
                                            return (item.combo + " " + item.label + " " + item.execCmd + " " + item.action).toLowerCase().includes(q)
                                        })

                                        Rectangle {
                                            id: scRow
                                            Layout.fillWidth: true
                                            readonly property bool isEditing: settingsWindow.editingLine === modelData.line
                                            implicitHeight: scRowCol.implicitHeight + 16
                                            radius: 8
                                            color: Colors.surface0
                                            border.color: isEditing ? Colors.accent : Colors.border
                                            border.width: 1

                                            ColumnLayout {
                                                id: scRowCol
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                spacing: 8

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 10

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 2

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.label
                                                            color: "#F5F5F5"
                                                            font.pixelSize: 12
                                                            font.bold: true
                                                            elide: Text.ElideRight
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.isExec ? modelData.execCmd : modelData.action
                                                            color: Colors.foregroundMuted
                                                            font.pixelSize: 10
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    Rectangle {
                                                        implicitWidth: comboBadgeTxt.implicitWidth + 16
                                                        implicitHeight: 26
                                                        radius: 6
                                                        color: Colors.backgroundAlt
                                                        border.color: Colors.border
                                                        border.width: 1

                                                        Text {
                                                            id: comboBadgeTxt
                                                            anchors.centerIn: parent
                                                            text: modelData.combo
                                                            color: Colors.accent
                                                            font.pixelSize: 11
                                                            font.bold: true
                                                        }
                                                    }

                                                    Rectangle {
                                                        implicitWidth: editRowTxt.implicitWidth + 14
                                                        implicitHeight: 26
                                                        radius: 6
                                                        color: scRow.isEditing ? Colors.accent : Colors.hover

                                                        Text {
                                                            id: editRowTxt
                                                            anchors.centerIn: parent
                                                            text: scRow.isEditing ? I18n.t("cancelBtn") : I18n.t("editBtn")
                                                            color: scRow.isEditing ? Colors.accentText : "#F5F5F5"
                                                            font.pixelSize: 11
                                                        }

                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                settingsWindow.capturingKeys = false
                                                                if (scRow.isEditing) {
                                                                    settingsWindow.editingLine = -1
                                                                } else {
                                                                    settingsWindow.editingLine = modelData.line
                                                                    settingsWindow.editCombo = modelData.combo
                                                                    settingsWindow.editCmd = modelData.execCmd
                                                                }
                                                            }
                                                        }
                                                    }
                                                }

                                                // Satır içi düzenleme alanı
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    visible: scRow.isEditing
                                                    spacing: 6

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 8

                                                        FieldBox {
                                                            text: settingsWindow.editCombo
                                                            placeholder: "SUPER + T"
                                                            onEdited: settingsWindow.editCombo = text
                                                        }

                                                        Rectangle {
                                                            implicitWidth: capEditTxt.implicitWidth + 14
                                                            implicitHeight: 30
                                                            radius: 6
                                                            color: (settingsWindow.capturingKeys && settingsWindow.captureTarget === "edit")
                                                                ? Colors.accent : Colors.backgroundAlt
                                                            border.color: Colors.border
                                                            border.width: 1

                                                            Text {
                                                                id: capEditTxt
                                                                anchors.centerIn: parent
                                                                text: (settingsWindow.capturingKeys && settingsWindow.captureTarget === "edit")
                                                                    ? I18n.t("pressKeys") : I18n.t("captureKeysBtn")
                                                                color: (settingsWindow.capturingKeys && settingsWindow.captureTarget === "edit")
                                                                    ? Colors.accentText : "#F5F5F5"
                                                                font.pixelSize: 11
                                                            }

                                                            MouseArea {
                                                                anchors.fill: parent
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    settingsWindow.captureTarget = "edit"
                                                                    settingsWindow.capturingKeys = !settingsWindow.capturingKeys
                                                                    rootFocusItem.forceActiveFocus()
                                                                }
                                                            }
                                                        }
                                                    }

                                                    FieldBox {
                                                        visible: modelData.isExec
                                                        text: settingsWindow.editCmd
                                                        placeholder: I18n.t("shortcutCmd")
                                                        onEdited: settingsWindow.editCmd = text
                                                    }

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 8

                                                        Rectangle {
                                                            visible: modelData.isExec
                                                            implicitWidth: delScTxt.implicitWidth + 14
                                                            implicitHeight: 26
                                                            radius: 6
                                                            color: Colors.danger

                                                            Text {
                                                                id: delScTxt
                                                                anchors.centerIn: parent
                                                                text: I18n.t("deleteBtn")
                                                                color: "#ffffff"
                                                                font.pixelSize: 11
                                                                font.bold: true
                                                            }

                                                            MouseArea {
                                                                anchors.fill: parent
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: settingsWindow.deleteShortcut(modelData.line)
                                                            }
                                                        }

                                                        Item { Layout.fillWidth: true }

                                                        Rectangle {
                                                            implicitWidth: saveScTxt.implicitWidth + 18
                                                            implicitHeight: 26
                                                            radius: 6
                                                            color: Colors.accent

                                                            Text {
                                                                id: saveScTxt
                                                                anchors.centerIn: parent
                                                                text: I18n.t("saveBtn")
                                                                color: Colors.accentText
                                                                font.pixelSize: 11
                                                                font.bold: true
                                                            }

                                                            MouseArea {
                                                                anchors.fill: parent
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: settingsWindow.saveEditedShortcut(modelData.line, modelData.isExec)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // =============== EKRANLAR ===============
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: settingsWindow.tab === "displays"
                                    spacing: 14

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        SectionTitle {
                                            text: I18n.t("displaysSection")
                                            Layout.fillWidth: true
                                        }

                                        Rectangle {
                                            implicitWidth: monRefTxt.implicitWidth + 16
                                            implicitHeight: 28
                                            radius: 6
                                            color: Colors.surface0
                                            border.color: Colors.border
                                            border.width: 1

                                            Text {
                                                id: monRefTxt
                                                anchors.centerIn: parent
                                                text: I18n.t("refresh")
                                                color: "#F5F5F5"
                                                font.pixelSize: 11
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: settingsWindow.refreshMonitors()
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: monApplyTxt.implicitWidth + 20
                                            implicitHeight: 28
                                            radius: 6
                                            color: Colors.accent

                                            Text {
                                                id: monApplyTxt
                                                anchors.centerIn: parent
                                                text: I18n.t("displayApplySave")
                                                color: Colors.accentText
                                                font.pixelSize: 11
                                                font.bold: true
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: settingsWindow.applyMonitors()
                                            }
                                        }
                                    }

                                    SubLabel {
                                        text: I18n.t("displaysHint")
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        visible: settingsWindow.monitorStatus !== ""
                                        text: settingsWindow.monitorStatus
                                        color: settingsWindow.monitorStatusIsError ? Colors.danger : Colors.accent
                                        font.pixelSize: 11
                                        font.bold: true
                                    }

                                    // Görsel ekran yerleşimi önizlemesi
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 130
                                        radius: 10
                                        color: Colors.surface0
                                        border.color: Colors.border
                                        border.width: 1
                                        visible: settingsWindow.monitorList.length > 0

                                        Item {
                                            id: layoutCanvas
                                            anchors.fill: parent
                                            anchors.margins: 14

                                            property var bounds: settingsWindow.monitorLayoutBounds()
                                            property real scaleRatio: Math.min(
                                                (width - 8) / Math.max(1, bounds.width),
                                                (height - 8) / Math.max(1, bounds.height)
                                            )
                                            property real offsetX: (width - bounds.width * scaleRatio) / 2
                                            property real offsetY: (height - bounds.height * scaleRatio) / 2

                                            Repeater {
                                                model: settingsWindow.monitorList.filter(m => m.connected !== false && !m.disabled && m.width > 0 && m.height > 0)

                                                Rectangle {
                                                    readonly property real effW: (modelData.transform === 1 || modelData.transform === 3) ? modelData.height : modelData.width
                                                    readonly property real effH: (modelData.transform === 1 || modelData.transform === 3) ? modelData.width : modelData.height
                                                    readonly property real sc: (modelData.liveScale && modelData.liveScale > 0) ? modelData.liveScale : 1
                                                    x: layoutCanvas.offsetX + (modelData.x - layoutCanvas.bounds.minX) * layoutCanvas.scaleRatio
                                                    y: layoutCanvas.offsetY + (modelData.y - layoutCanvas.bounds.minY) * layoutCanvas.scaleRatio
                                                    width: Math.max(40, (effW / sc) * layoutCanvas.scaleRatio - 4)
                                                    height: Math.max(30, (effH / sc) * layoutCanvas.scaleRatio - 4)
                                                    radius: 6
                                                    color: modelData.focused ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.25) : Colors.backgroundAlt
                                                    border.color: modelData.focused ? Colors.accent : Colors.border
                                                    border.width: modelData.focused ? 2 : 1

                                                    Column {
                                                        anchors.centerIn: parent
                                                        spacing: 2

                                                        Text {
                                                            anchors.horizontalCenter: parent.horizontalCenter
                                                            text: modelData.name
                                                            color: "#F5F5F5"
                                                            font.pixelSize: 11
                                                            font.bold: true
                                                        }

                                                        Text {
                                                            anchors.horizontalCenter: parent.horizontalCenter
                                                            text: modelData.width + "×" + modelData.height + " @" + Math.round(modelData.refreshRate) + "Hz"
                                                            color: Colors.foregroundMuted
                                                            font.pixelSize: 9
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        visible: settingsWindow.monitorList.length === 0
                                        text: I18n.t("noDisplaysFound")
                                        color: Colors.foregroundMuted
                                        font.pixelSize: 12
                                    }

                                    // Her monitör için ayar kartı
                                    Repeater {
                                        model: settingsWindow.monitorList

                                        Rectangle {
                                            id: monCard
                                            required property var modelData
                                            required property int index

                                            Layout.fillWidth: true
                                            implicitHeight: monCardCol.implicitHeight + 24
                                            radius: 10
                                            color: Colors.surface0
                                            border.color: modelData.focused ? Colors.accent : Colors.border
                                            border.width: 1

                                            ColumnLayout {
                                                id: monCardCol
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: 10

                                                // Başlık satırı
                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 10

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 2

                                                        RowLayout {
                                                            spacing: 8

                                                            Text {
                                                                text: monCard.modelData.name
                                                                color: "#F5F5F5"
                                                                font.pixelSize: 14
                                                                font.bold: true
                                                            }

                                                            Rectangle {
                                                                visible: monCard.modelData.connected === false
                                                                implicitWidth: discTxt.implicitWidth + 10
                                                                implicitHeight: 18
                                                                radius: 4
                                                                color: Colors.backgroundAlt
                                                                border.color: Colors.border
                                                                border.width: 1
                                                                Text {
                                                                    id: discTxt
                                                                    anchors.centerIn: parent
                                                                    text: I18n.t("displayDisconnected")
                                                                    color: Colors.foregroundMuted
                                                                    font.pixelSize: 9
                                                                }
                                                            }

                                                            Text {
                                                                visible: monCard.modelData.connected !== false && monCard.modelData.width > 0
                                                                text: monCard.modelData.width + "×" + monCard.modelData.height + " @ " + Math.round(monCard.modelData.refreshRate) + "Hz"
                                                                color: Colors.accent
                                                                font.pixelSize: 11
                                                                font.bold: true
                                                            }
                                                        }

                                                        Text {
                                                            visible: (monCard.modelData.description || "") !== ""
                                                            text: monCard.modelData.description || ""
                                                            color: Colors.foregroundMuted
                                                            font.pixelSize: 10
                                                            elide: Text.ElideRight
                                                            Layout.fillWidth: true
                                                        }
                                                    }

                                                    Text {
                                                        text: I18n.t("displayEnabled")
                                                        color: Colors.foregroundMuted
                                                        font.pixelSize: 11
                                                    }

                                                    ToggleSwitch {
                                                        checked: !monCard.modelData.disabled
                                                        onToggled: settingsWindow.updateMonitorField(monCard.index, "disabled", !monCard.modelData.disabled)
                                                    }
                                                }

                                                // Etkinse detay ayarları
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    visible: !monCard.modelData.disabled
                                                    spacing: 10

                                                    Divider {}

                                                    // Çözünürlük ve yenileme hızı
                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        SubLabel {
                                                            text: I18n.t("displayResolution")
                                                            Layout.fillWidth: true
                                                        }
                                                        Text {
                                                            visible: (monCard.modelData.availableModes || []).length > 6
                                                            text: settingsWindow.expandedModeMonitors[monCard.modelData.name]
                                                                ? I18n.t("displayShowLessModes")
                                                                : (I18n.t("displayShowAllModes") + " (" + (monCard.modelData.availableModes || []).length + ")")
                                                            color: Colors.accent
                                                            font.pixelSize: 10
                                                            MouseArea {
                                                                anchors.fill: parent
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: settingsWindow.toggleShowAllModes(monCard.modelData.name)
                                                            }
                                                        }
                                                    }

                                                    Flow {
                                                        Layout.fillWidth: true
                                                        spacing: 6

                                                        Repeater {
                                                            model: settingsWindow.visibleModesFor(monCard.modelData)

                                                            Rectangle {
                                                                readonly property bool selected: monCard.modelData.mode === modelData
                                                                implicitWidth: modePillTxt.implicitWidth + 16
                                                                implicitHeight: 26
                                                                radius: 6
                                                                color: selected ? Colors.accent : Colors.backgroundAlt
                                                                border.color: selected ? Colors.accent : Colors.border
                                                                border.width: 1

                                                                Text {
                                                                    id: modePillTxt
                                                                    anchors.centerIn: parent
                                                                    text: modelData === "preferred" ? I18n.t("displayPreferred") : modelData
                                                                    color: selected ? Colors.accentText : "#F5F5F5"
                                                                    font.pixelSize: 11
                                                                }

                                                                MouseArea {
                                                                    anchors.fill: parent
                                                                    cursorShape: Qt.PointingHandCursor
                                                                    onClicked: settingsWindow.updateMonitorField(monCard.index, "mode", modelData)
                                                                }
                                                            }
                                                        }
                                                    }

                                                    // Konum
                                                    SubLabel { text: I18n.t("displayPosition") }

                                                    Flow {
                                                        Layout.fillWidth: true
                                                        spacing: 6

                                                        Repeater {
                                                            model: settingsWindow.displayPositionOptions

                                                            Rectangle {
                                                                readonly property bool selected: monCard.modelData.position === modelData.key
                                                                implicitWidth: posPillTxt.implicitWidth + 16
                                                                implicitHeight: 26
                                                                radius: 6
                                                                color: selected ? Colors.accent : Colors.backgroundAlt
                                                                border.color: selected ? Colors.accent : Colors.border
                                                                border.width: 1

                                                                Text {
                                                                    id: posPillTxt
                                                                    anchors.centerIn: parent
                                                                    text: modelData.label
                                                                    color: selected ? Colors.accentText : "#F5F5F5"
                                                                    font.pixelSize: 11
                                                                }

                                                                MouseArea {
                                                                    anchors.fill: parent
                                                                    cursorShape: Qt.PointingHandCursor
                                                                    onClicked: settingsWindow.updateMonitorField(monCard.index, "position", modelData.key)
                                                                }
                                                            }
                                                        }
                                                    }

                                                    FieldBox {
                                                        text: monCard.modelData.position || ""
                                                        placeholder: I18n.t("displayCustomPos")
                                                        onEdited: settingsWindow.updateMonitorField(monCard.index, "position", text.trim())
                                                    }

                                                    // Ölçek ve Döndürme yan yana
                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 14

                                                        ColumnLayout {
                                                            Layout.fillWidth: true
                                                            spacing: 6

                                                            SubLabel { text: I18n.t("displayScale") }

                                                            Flow {
                                                                Layout.fillWidth: true
                                                                spacing: 6

                                                                Repeater {
                                                                    model: settingsWindow.displayScaleOptions

                                                                    Rectangle {
                                                                        readonly property bool selected: Math.abs((monCard.modelData.scale || 1) - modelData) < 0.01
                                                                        implicitWidth: scPillTxt.implicitWidth + 14
                                                                        implicitHeight: 26
                                                                        radius: 6
                                                                        color: selected ? Colors.accent : Colors.backgroundAlt
                                                                        border.color: selected ? Colors.accent : Colors.border
                                                                        border.width: 1

                                                                        Text {
                                                                            id: scPillTxt
                                                                            anchors.centerIn: parent
                                                                            text: modelData + "x"
                                                                            color: selected ? Colors.accentText : "#F5F5F5"
                                                                            font.pixelSize: 11
                                                                        }

                                                                        MouseArea {
                                                                            anchors.fill: parent
                                                                            cursorShape: Qt.PointingHandCursor
                                                                            onClicked: settingsWindow.updateMonitorField(monCard.index, "scale", modelData)
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }

                                                        ColumnLayout {
                                                            Layout.fillWidth: true
                                                            spacing: 6

                                                            SubLabel { text: I18n.t("displayRotation") }

                                                            Flow {
                                                                Layout.fillWidth: true
                                                                spacing: 6

                                                                Repeater {
                                                                    model: settingsWindow.displayRotationOptions

                                                                    Rectangle {
                                                                        readonly property bool selected: (monCard.modelData.transform || 0) === modelData.key
                                                                        implicitWidth: rotPillTxt.implicitWidth + 14
                                                                        implicitHeight: 26
                                                                        radius: 6
                                                                        color: selected ? Colors.accent : Colors.backgroundAlt
                                                                        border.color: selected ? Colors.accent : Colors.border
                                                                        border.width: 1

                                                                        Text {
                                                                            id: rotPillTxt
                                                                            anchors.centerIn: parent
                                                                            text: modelData.label
                                                                            color: selected ? Colors.accentText : "#F5F5F5"
                                                                            font.pixelSize: 11
                                                                        }

                                                                        MouseArea {
                                                                            anchors.fill: parent
                                                                            cursorShape: Qt.PointingHandCursor
                                                                            onClicked: settingsWindow.updateMonitorField(monCard.index, "transform", modelData.key)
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

                                // =============== GÜÇ VE UYKU ===============
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: settingsWindow.tab === "power"
                                    spacing: 14

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        SectionTitle {
                                            text: I18n.t("powerSection")
                                            Layout.fillWidth: true
                                        }

                                        Rectangle {
                                            implicitWidth: idleBadgeTxt.implicitWidth + 14
                                            implicitHeight: 24
                                            radius: 12
                                            color: settingsWindow.idleRunning
                                                ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.2)
                                                : Colors.surface0
                                            border.color: settingsWindow.idleRunning ? Colors.accent : Colors.border
                                            border.width: 1

                                            Text {
                                                id: idleBadgeTxt
                                                anchors.centerIn: parent
                                                text: settingsWindow.idleRunning ? I18n.t("idleServiceRunning") : I18n.t("idleServiceStopped")
                                                color: settingsWindow.idleRunning ? Colors.accent : Colors.foregroundMuted
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: idleSaveTxt.implicitWidth + 20
                                            implicitHeight: 28
                                            radius: 6
                                            color: Colors.accent

                                            Text {
                                                id: idleSaveTxt
                                                anchors.centerIn: parent
                                                text: I18n.t("displayApplySave")
                                                color: Colors.accentText
                                                font.pixelSize: 11
                                                font.bold: true
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: settingsWindow.saveIdleSettings()
                                            }
                                        }
                                    }

                                    SubLabel {
                                        text: I18n.t("powerHint")
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        visible: settingsWindow.idleStatus !== ""
                                        text: settingsWindow.idleStatus
                                        color: Colors.accent
                                        font.pixelSize: 11
                                        font.bold: true
                                    }

                                    ToggleRow {
                                        label: I18n.t("idleServiceLabel")
                                        checked: settingsWindow.idleEnabled
                                        onToggled: settingsWindow.idleEnabled = !settingsWindow.idleEnabled
                                    }

                                    ToggleRow {
                                        label: I18n.t("lockBeforeSleep")
                                        checked: settingsWindow.idleLockBeforeSleep
                                        onToggled: settingsWindow.idleLockBeforeSleep = !settingsWindow.idleLockBeforeSleep
                                    }

                                    SubLabel { text: I18n.t("lockBeforeSleepHint") }

                                    Divider {}

                                    // 1) Otomatik ekran kilitleme
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: lockCardCol.implicitHeight + 20
                                        radius: 10
                                        color: Colors.surface0
                                        border.color: Colors.border
                                        border.width: 1
                                        opacity: settingsWindow.idleEnabled ? 1.0 : 0.5

                                        ColumnLayout {
                                            id: lockCardCol
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 8

                                            ToggleRow {
                                                label: I18n.t("autoLockLabel")
                                                checked: settingsWindow.idleLockEnabled
                                                onToggled: settingsWindow.idleLockEnabled = !settingsWindow.idleLockEnabled
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                visible: settingsWindow.idleLockEnabled
                                                spacing: 8

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 8

                                                    SubLabel {
                                                        text: I18n.t("idleTimeoutLabel") + ": " + settingsWindow.formatIdleDuration(settingsWindow.idleLockTimeout)
                                                        Layout.fillWidth: true
                                                    }

                                                    Rectangle {
                                                        implicitWidth: 26; implicitHeight: 24; radius: 6; color: Colors.backgroundAlt; border.color: Colors.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: "−"; color: "#F5F5F5"; font.pixelSize: 13 }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: settingsWindow.idleLockTimeout = Math.max(30, settingsWindow.idleLockTimeout - 30)
                                                        }
                                                    }

                                                    Rectangle {
                                                        implicitWidth: 26; implicitHeight: 24; radius: 6; color: Colors.backgroundAlt; border.color: Colors.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: "+"; color: "#F5F5F5"; font.pixelSize: 13 }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: settingsWindow.idleLockTimeout = Math.min(7200, settingsWindow.idleLockTimeout + 30)
                                                        }
                                                    }
                                                }

                                                Flow {
                                                    Layout.fillWidth: true
                                                    spacing: 6
                                                    Repeater {
                                                        model: settingsWindow.lockTimeoutPresets
                                                        Rectangle {
                                                            readonly property bool selected: settingsWindow.idleLockTimeout === modelData
                                                            implicitWidth: lpTxt.implicitWidth + 14; implicitHeight: 26; radius: 6
                                                            color: selected ? Colors.accent : Colors.backgroundAlt
                                                            border.color: selected ? Colors.accent : Colors.border; border.width: 1
                                                            Text {
                                                                id: lpTxt; anchors.centerIn: parent
                                                                text: settingsWindow.formatIdleDuration(modelData)
                                                                color: selected ? Colors.accentText : "#F5F5F5"; font.pixelSize: 11
                                                            }
                                                            MouseArea {
                                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                                onClicked: settingsWindow.idleLockTimeout = modelData
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // 2) Ekran kapanma süresi (DPMS)
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: dpmsCardCol.implicitHeight + 20
                                        radius: 10
                                        color: Colors.surface0
                                        border.color: Colors.border
                                        border.width: 1
                                        opacity: settingsWindow.idleEnabled ? 1.0 : 0.5

                                        ColumnLayout {
                                            id: dpmsCardCol
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 8

                                            ToggleRow {
                                                label: I18n.t("autoScreenOffLabel")
                                                checked: settingsWindow.idleDpmsEnabled
                                                onToggled: settingsWindow.idleDpmsEnabled = !settingsWindow.idleDpmsEnabled
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                visible: settingsWindow.idleDpmsEnabled
                                                spacing: 8

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 8

                                                    SubLabel {
                                                        text: I18n.t("idleTimeoutLabel") + ": " + settingsWindow.formatIdleDuration(settingsWindow.idleDpmsTimeout)
                                                        Layout.fillWidth: true
                                                    }

                                                    Rectangle {
                                                        implicitWidth: 26; implicitHeight: 24; radius: 6; color: Colors.backgroundAlt; border.color: Colors.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: "−"; color: "#F5F5F5"; font.pixelSize: 13 }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: settingsWindow.idleDpmsTimeout = Math.max(30, settingsWindow.idleDpmsTimeout - 30)
                                                        }
                                                    }

                                                    Rectangle {
                                                        implicitWidth: 26; implicitHeight: 24; radius: 6; color: Colors.backgroundAlt; border.color: Colors.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: "+"; color: "#F5F5F5"; font.pixelSize: 13 }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: settingsWindow.idleDpmsTimeout = Math.min(7200, settingsWindow.idleDpmsTimeout + 30)
                                                        }
                                                    }
                                                }

                                                Flow {
                                                    Layout.fillWidth: true
                                                    spacing: 6
                                                    Repeater {
                                                        model: settingsWindow.dpmsTimeoutPresets
                                                        Rectangle {
                                                            readonly property bool selected: settingsWindow.idleDpmsTimeout === modelData
                                                            implicitWidth: dpTxt.implicitWidth + 14; implicitHeight: 26; radius: 6
                                                            color: selected ? Colors.accent : Colors.backgroundAlt
                                                            border.color: selected ? Colors.accent : Colors.border; border.width: 1
                                                            Text {
                                                                id: dpTxt; anchors.centerIn: parent
                                                                text: settingsWindow.formatIdleDuration(modelData)
                                                                color: selected ? Colors.accentText : "#F5F5F5"; font.pixelSize: 11
                                                            }
                                                            MouseArea {
                                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                                onClicked: settingsWindow.idleDpmsTimeout = modelData
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // 3) Uyku modu süresi (Suspend)
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: suspCardCol.implicitHeight + 20
                                        radius: 10
                                        color: Colors.surface0
                                        border.color: Colors.border
                                        border.width: 1
                                        opacity: settingsWindow.idleEnabled ? 1.0 : 0.5

                                        ColumnLayout {
                                            id: suspCardCol
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 8

                                            ToggleRow {
                                                label: I18n.t("autoSuspendLabel")
                                                checked: settingsWindow.idleSuspendEnabled
                                                onToggled: settingsWindow.idleSuspendEnabled = !settingsWindow.idleSuspendEnabled
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                visible: settingsWindow.idleSuspendEnabled
                                                spacing: 8

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 8

                                                    SubLabel {
                                                        text: I18n.t("idleTimeoutLabel") + ": " + settingsWindow.formatIdleDuration(settingsWindow.idleSuspendTimeout)
                                                        Layout.fillWidth: true
                                                    }

                                                    Rectangle {
                                                        implicitWidth: 26; implicitHeight: 24; radius: 6; color: Colors.backgroundAlt; border.color: Colors.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: "−"; color: "#F5F5F5"; font.pixelSize: 13 }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: settingsWindow.idleSuspendTimeout = Math.max(60, settingsWindow.idleSuspendTimeout - 60)
                                                        }
                                                    }

                                                    Rectangle {
                                                        implicitWidth: 26; implicitHeight: 24; radius: 6; color: Colors.backgroundAlt; border.color: Colors.border; border.width: 1
                                                        Text { anchors.centerIn: parent; text: "+"; color: "#F5F5F5"; font.pixelSize: 13 }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: settingsWindow.idleSuspendTimeout = Math.min(14400, settingsWindow.idleSuspendTimeout + 60)
                                                        }
                                                    }
                                                }

                                                Flow {
                                                    Layout.fillWidth: true
                                                    spacing: 6
                                                    Repeater {
                                                        model: settingsWindow.suspendTimeoutPresets
                                                        Rectangle {
                                                            readonly property bool selected: settingsWindow.idleSuspendTimeout === modelData
                                                            implicitWidth: spTxt.implicitWidth + 14; implicitHeight: 26; radius: 6
                                                            color: selected ? Colors.accent : Colors.backgroundAlt
                                                            border.color: selected ? Colors.accent : Colors.border; border.width: 1
                                                            Text {
                                                                id: spTxt; anchors.centerIn: parent
                                                                text: settingsWindow.formatIdleDuration(modelData)
                                                                color: selected ? Colors.accentText : "#F5F5F5"; font.pixelSize: 11
                                                            }
                                                            MouseArea {
                                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                                onClicked: settingsWindow.idleSuspendTimeout = modelData
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // =============== GENEL ===============
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: settingsWindow.tab === "general"
                                    spacing: 14

                                    SectionTitle { text: I18n.t("language") }

                                    ChoiceRow {
                                        options: settingsWindow.languageOptions
                                        current: SettingsState.language
                                        onChosen: (key) => {
                                            SettingsState.language = key
                                            SettingsState.save()
                                        }
                                    }

                                    Divider {}

                                    SectionTitle { text: I18n.t("popupAnimSection") }

                                    ChoiceRow {
                                        options: settingsWindow.popupAnimOptions
                                        current: SettingsState.popupAnimation
                                        onChosen: (key) => {
                                            SettingsState.popupAnimation = key
                                            SettingsState.save()
                                        }
                                    }

                                    StepperRow {
                                        label: I18n.t("popupAnimDuration")
                                        settingKey: "popupAnimDuration"
                                        minValue: 80
                                        maxValue: 500
                                        stepValue: 20
                                    }

                                    SubLabel { text: I18n.t("popupStyleLabel") }

                                    ChoiceRow {
                                        options: settingsWindow.popupStyleOptions
                                        current: SettingsState.popupStyle
                                        onChosen: (key) => {
                                            SettingsState.popupStyle = key
                                            SettingsState.save()
                                        }
                                    }

                                    StepperRow {
                                        visible: SettingsState.popupStyle === "floating"
                                        label: I18n.t("popupBarGap")
                                        settingKey: "popupBarGap"
                                        minValue: 0
                                        maxValue: 24
                                        stepValue: 2
                                        unit: "px"
                                    }

                                    Divider {}

                                    SectionTitle { text: I18n.t("securitySection") }

                                    ToggleRow {
                                        label: I18n.t("lockOnStart")
                                        checked: SettingsState.lockOnStart
                                        onToggled: {
                                            SettingsState.lockOnStart = !SettingsState.lockOnStart
                                            SettingsState.save()
                                        }
                                    }

                                    SubLabel { text: I18n.t("lockOnStartHint") }

                                    Divider {}

                                    SectionTitle { text: I18n.t("general") }

                                    Repeater {
                                        model: settingsWindow.pollStepperDefs

                                        StepperRow {
                                            label: modelData.label
                                            settingKey: modelData.key
                                            minValue: modelData.min
                                            maxValue: modelData.max
                                            stepValue: modelData.step
                                        }
                                    }

                                    Divider {}

                                    SectionTitle { text: I18n.t("weatherLocation") }

                                    SubLabel { text: I18n.t("weatherLocationHint") }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        FieldBox {
                                            id: weatherLocField
                                            placeholder: I18n.t("weatherLocationPlaceholder")
                                            onAccepted: {
                                                SettingsState.weatherLocation = text.trim()
                                                SettingsState.save()
                                            }
                                        }

                                        Binding {
                                            target: weatherLocField
                                            property: "text"
                                            value: SettingsState.weatherLocation
                                            when: !weatherLocField.focused
                                        }

                                        Rectangle {
                                            implicitWidth: weatherApplyTxt.implicitWidth + 20
                                            implicitHeight: 30
                                            radius: 6
                                            color: Colors.accent

                                            Text {
                                                id: weatherApplyTxt
                                                anchors.centerIn: parent
                                                text: I18n.t("apply")
                                                color: Colors.accentText
                                                font.pixelSize: 11
                                                font.bold: true
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    SettingsState.weatherLocation = weatherLocField.text.trim()
                                                    SettingsState.save()
                                                }
                                            }
                                        }
                                    }

                                    SubLabel {
                                        visible: WeatherState.cityName !== ""
                                        text: I18n.t("currentLabel") + ": " + WeatherState.cityName + " (" + Math.round(WeatherState.tempC) + "°C)"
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