// services/OsdService.qml
pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property bool visible: false
    property string type: "volume"
    property real value: 0

    // Sistem parlaklık durumu (donanım tuşları için OSD + ControlCenter senkronu)
    property real brightness: 0.5
    property bool brightnessDragging: false
    property bool _brightnessInitialized: false

    property Timer hideTimer: Timer {
        interval: 1500
        onTriggered: root.visible = false
    }

    function show(t, v) {
        root.type = t
        root.value = Math.max(0, Math.min(1, v))
        root.visible = true
        hideTimer.restart()
    }

    property Process brightnessSetProc: Process {
        onExited: if (!brightnessGetProc.running) brightnessGetProc.running = true
    }

    property Timer brightnessDebounce: Timer {
        interval: 80
        onTriggered: {
            const pct = Math.round(root.brightness * 100)
            brightnessSetProc.command = ["brightnessctl", "set", pct + "%"]
            brightnessSetProc.running = true
        }
    }

    property Process brightnessGetProc: Process {
        command: ["brightnessctl", "-m", "info"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split(",")
                if (parts.length > 3 && !root.brightnessDragging) {
                    const newVal = parseInt(parts[3]) / 100
                    if (!isNaN(newVal)) {
                        const clamped = Math.max(0, Math.min(1, newVal))
                        if (root._brightnessInitialized && Math.abs(clamped - root.brightness) > 0.005) {
                            root.brightness = clamped
                            root.show("brightness", clamped)
                        } else {
                            root.brightness = clamped
                        }
                        root._brightnessInitialized = true
                    }
                }
            }
        }
    }

    property Timer brightnessPollTimer: Timer {
        interval: Math.max(250, SettingsState.brightnessPollInterval)
        running: true
        repeat: true
        onTriggered: {
            if (!root.brightnessDragging && !brightnessDebounce.running && !brightnessGetProc.running) {
                brightnessGetProc.running = true
            }
        }
    }

    function refreshBrightness() {
        if (!brightnessGetProc.running) brightnessGetProc.running = true
    }

    function setBrightness(val, showOsd) {
        const clamped = Math.max(0, Math.min(1, val))
        root.brightness = clamped
        if (showOsd) root.show("brightness", clamped)
        brightnessDebounce.restart()
    }
}
