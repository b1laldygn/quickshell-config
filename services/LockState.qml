// services/LockState.qml
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

QtObject {
    id: root

    property bool locked: false
    property bool unlocking: false
    property bool checking: false
    property bool authFailed: false
    property int failedAttempts: 0
    property int shakeCounter: 0
    property string statusMessage: ""
    property string passwordInput: ""
    property bool capsLockOn: false
    property string username: Quickshell.env("USER") || "user"
    property string hostname: ""
    property string pamConfig: "login"
    property string _pendingPassword: ""
    property bool _bootLockRequested: false

    function tryBootLock() {
        if (root._bootLockRequested && SettingsState.loaded) {
            root._bootLockRequested = false
            if (SettingsState.lockOnStart) {
                root.lock()
            }
        }
    }

    property Connections settingsConn: Connections {
        target: SettingsState
        function onLoadedChanged() {
            root.tryBootLock()
        }
    }

    // Başlangıçta en uygun PAM profilini, makine adını ve açılış kilidini tespit et
    property Process initProc: Process {
        command: [
            "sh", "-c",
            "uname -n; " +
            "if [ -f /etc/pam.d/hyprlock ]; then echo hyprlock; elif [ -f /etc/pam.d/swaylock ]; then echo swaylock; else echo login; fi; " +
            "if [ \"${QUICKSHELL_LOCK_ON_START:-0}\" = \"1\" ] && [ -n \"${XDG_RUNTIME_DIR:-}\" ] && [ ! -f \"$XDG_RUNTIME_DIR/qs-boot-locked\" ]; then : > \"$XDG_RUNTIME_DIR/qs-boot-locked\"; echo lock; else echo ok; fi"
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n")
                if (lines[0]) root.hostname = lines[0].trim()
                if (lines[1]) root.pamConfig = lines[1].trim()
                if (lines[2] && lines[2].trim() === "lock") {
                    root._bootLockRequested = true
                    root.tryBootLock()
                }
            }
        }
    }

    property Process capsProc: Process {
        command: [
            "sh", "-c",
            "cat /sys/class/leds/*capslock*/brightness 2>/dev/null | grep -q '^1' && echo 1 || echo 0"
        ]
        stdout: StdioCollector {
            onStreamFinished: root.capsLockOn = (this.text.trim() === "1")
        }
    }

    property Process powerProc: Process { command: [] }

    property Timer pamRestartTimer: Timer {
        interval: 80
        repeat: false
        onTriggered: {
            if (root.locked && !pamCtx.active) {
                pamCtx.active = true
            }
        }
    }

    property Timer unlockFinishTimer: Timer {
        interval: 820
        repeat: false
        onTriggered: {
            root.unlocking = false
            root.locked = false
        }
    }

    property PamContext pam: PamContext {
        id: pamCtx
        config: root.pamConfig
        user: root.username
        active: false

        onResponseRequiredChanged: {
            if (pamCtx.responseRequired && root._pendingPassword !== "") {
                const p = root._pendingPassword
                root._pendingPassword = ""
                pamCtx.respond(p)
            }
        }

        onCompleted: result => {
            root.checking = false
            root._pendingPassword = ""
            if (result === PamResult.Success) {
                root.passwordInput = ""
                root.authFailed = false
                root.failedAttempts = 0
                root.statusMessage = ""
                pamCtx.active = false
                root.unlocking = true
                root.unlockFinishTimer.restart()
            } else {
                root.passwordInput = ""
                root.authFailed = true
                root.failedAttempts++
                root.shakeCounter++
                root.statusMessage = I18n.t("wrongPassword")
                pamCtx.active = false
                if (root.locked) root.pamRestartTimer.restart()
            }
        }

        onError: err => {
            root.checking = false
            root._pendingPassword = ""
            root.authFailed = true
            root.shakeCounter++
            root.statusMessage = PamError.toString(err) || I18n.t("wrongPassword")
            pamCtx.active = false
            if (root.locked) root.pamRestartTimer.restart()
        }
    }

    function refreshCapsLock() {
        if (!capsProc.running) capsProc.running = true
    }

    function lock() {
        if (root.locked) return
        root.unlockFinishTimer.stop()
        root.unlocking = false
        root.passwordInput = ""
        root._pendingPassword = ""
        root.checking = false
        root.authFailed = false
        root.failedAttempts = 0
        root.statusMessage = ""
        root.refreshCapsLock()
        root.locked = true
        pamCtx.active = false
        pamCtx.active = true
    }

    function submitPassword() {
        if (!root.locked || root.checking) return
        const pwd = root.passwordInput
        if (pwd.length === 0) return

        root.authFailed = false
        root.statusMessage = ""
        root.checking = true

        if (pamCtx.responseRequired) {
            pamCtx.respond(pwd)
        } else {
            root._pendingPassword = pwd
            if (!pamCtx.active) pamCtx.active = true
        }
    }

    function runPower(cmd) {
        powerProc.command = cmd
        powerProc.running = true
    }
}
