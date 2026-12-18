// services/WallpaperService.qml
pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property string currentWallpaperPath: ""

    property Process applyProc: Process { command: [] }
    property Process saveProc: Process { command: [] }

    property Process restoreProc: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                const path = this.text.trim()
                if (path.length > 0) {
                    root.applyWallpaper(path)
                }
            }
        }
    }

    function applyWallpaper(path) {
        root.currentWallpaperPath = path
        applyProc.command = [
            "sh", "-c",
            'if command -v swww >/dev/null 2>&1; then exec swww img "$1" --transition-type "$2" --transition-duration "$3"; elif command -v awww >/dev/null 2>&1; then exec awww img "$1" --transition-type "$2" --transition-duration "$3"; fi',
            "_",
            path,
            SettingsState.wallpaperTransition,
            String(SettingsState.wallpaperTransitionDuration)
        ]
        applyProc.running = true

        DynamicTheme.generateFromWallpaper(path)
    }

    function setWallpaper(path) {
        applyWallpaper(path)

        saveProc.command = [
            "sh", "-c",
            'mkdir -p "$HOME/.cache/quickshell" && printf "%s" "$1" > "$HOME/.cache/quickshell/last_wallpaper" && ln -sf "$1" "$HOME/.cache/quickshell/last_wallpaper_resolved"',
            "_", path
        ]
        saveProc.running = true
    }

    function restoreLastWallpaper() {
        restoreProc.command = [
            "sh", "-c",
            'cat "$HOME/.cache/quickshell/last_wallpaper" 2>/dev/null'
        ]
        restoreProc.running = true
    }
}