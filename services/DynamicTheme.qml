// services/DynamicTheme.qml
pragma Singleton
import QtQuick
import Quickshell.Io
import "root:/config"

QtObject {
    id: root

    function hexToRgb(hex) {
        const h = hex.replace("#", "")
        return {
            r: parseInt(h.substring(0, 2), 16),
            g: parseInt(h.substring(2, 4), 16),
            b: parseInt(h.substring(4, 6), 16)
        }
    }

    function rgbToHsl(rgb) {
        const r = rgb.r / 255, g = rgb.g / 255, b = rgb.b / 255
        const max = Math.max(r, g, b), min = Math.min(r, g, b)
        let h = 0, s = 0
        const l = (max + min) / 2
        const d = max - min
        if (d !== 0) {
            s = d / (1 - Math.abs(2 * l - 1))
            if (max === r) h = 60 * (((g - b) / d) % 6)
            else if (max === g) h = 60 * ((b - r) / d + 2)
            else h = 60 * ((r - g) / d + 4)
        }
        if (h < 0) h += 360
        return { h: h, s: s * 100, l: l * 100 }
    }

    function hslToHex(h, s, l) {
        s /= 100; l /= 100
        const c = (1 - Math.abs(2 * l - 1)) * s
        const x = c * (1 - Math.abs((h / 60) % 2 - 1))
        const m = l - c / 2
        let r = 0, g = 0, b = 0
        if (h < 60) { r = c; g = x; b = 0 }
        else if (h < 120) { r = x; g = c; b = 0 }
        else if (h < 180) { r = 0; g = c; b = x }
        else if (h < 240) { r = 0; g = x; b = c }
        else if (h < 300) { r = x; g = 0; b = c }
        else { r = c; g = 0; b = x }
        return "#" + toHex((r + m) * 255) + toHex((g + m) * 255) + toHex((b + m) * 255)
    }

    function luminance(rgb) {
        return 0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b
    }

    function saturation(rgb) {
        const r = rgb.r / 255, g = rgb.g / 255, b = rgb.b / 255
        return Math.max(r, g, b) - Math.min(r, g, b)
    }

    function toHex(v) {
        const clamped = Math.max(0, Math.min(255, Math.round(v)))
        return clamped.toString(16).padStart(2, "0")
    }

    function mix(hex1, hex2, t) {
        const c1 = hexToRgb(hex1), c2 = hexToRgb(hex2)
        const r = c1.r + (c2.r - c1.r) * t
        const g = c1.g + (c2.g - c1.g) * t
        const b = c1.b + (c2.b - c1.b) * t
        return "#" + toHex(r) + toHex(g) + toHex(b)
    }

    // Verilen 4 renkten shell + terminal temasının tamamını uygular
    function applyColors(background, backgroundAlt, foreground, accent) {
        const accentLum = root.luminance(root.hexToRgb(accent))

        Colors.applyPalette({
            background: background,
            backgroundAlt: backgroundAlt,
            foreground: foreground,
            foregroundMuted: root.mix(foreground, background, 0.4),
            accent: accent,
            accentText: accentLum > 140 ? "#111111" : "#ffffff",
            hover: root.mix(background, accent, 0.15),
            active: root.mix(background, accent, 0.28),
            border: root.mix(background, "#ffffff", 0.12)
        })

        const accentHsl = root.rgbToHsl(root.hexToRgb(accent))
        const sat = Math.max(55, Math.min(78, accentHsl.s))
        const regLight = 70
        const brightLight = 80

        const accent2 = root.hslToHex((accentHsl.h + 35) % 360, Math.max(45, Math.min(85, accentHsl.s)), Math.max(50, Math.min(70, accentHsl.l)))
        root.pendingHyprBorders = {
            active1: accent,
            active2: accent2,
            inactive: root.mix(background, "#ffffff", 0.12)
        }

        root.pendingHyprlock = {
            bg: background,
            card: backgroundAlt,
            surface: root.mix(background, accent, 0.15),
            fg: foreground,
            fgMuted: root.mix(foreground, background, 0.4),
            accent: accent,
            border: root.mix(background, "#ffffff", 0.12),
            danger: Colors.danger.toString()
        }

        root.writeFootTheme({
            background: background,
            foreground: root.mix(foreground, "#ffffff", 0.15),
            accent: accent,
            selectionBg: root.mix(background, accent, 0.35),
            color0: root.mix(background, "#ffffff", 0.12),
            color1: root.hslToHex(350, sat, regLight),
            color2: root.hslToHex(138, sat, regLight),
            color3: root.hslToHex(40, sat, regLight),
            color4: root.hslToHex(212, sat, regLight),
            color5: root.hslToHex(278, sat, regLight),
            color6: root.hslToHex(176, sat, regLight),
            color7: root.mix(foreground, "#ffffff", 0.15),
            color8: root.mix(background, "#ffffff", 0.32),
            color9: root.hslToHex(350, sat, brightLight),
            color10: root.hslToHex(138, sat, brightLight),
            color11: root.hslToHex(40, sat, brightLight),
            color12: root.hslToHex(212, sat, brightLight),
            color13: root.hslToHex(278, sat, brightLight),
            color14: root.hslToHex(176, sat, brightLight),
            color15: root.mix(foreground, "#ffffff", 0.7)
        })
    }

    property Process extractProc: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                if (!SettingsState.useDynamicTheme) return

                const colorList = this.text.trim().split("\n").filter(l => l.startsWith("#"))
                if (colorList.length < 3) return

                const withLum = colorList.map(hex => ({
                    hex: hex,
                    lum: root.luminance(root.hexToRgb(hex)),
                    sat: root.saturation(root.hexToRgb(hex))
                }))
                withLum.sort((a, b) => a.lum - b.lum)

                const darkest = withLum[0].hex
                const lightest = withLum[withLum.length - 1].hex
                const mostSaturated = withLum.reduce((max, c) => c.sat > max.sat ? c : max, withLum[0])

                root.applyColors(
                    root.mix(darkest, "#000000", 0.2),
                    root.mix(darkest, "#000000", 0.35),
                    root.mix(lightest, "#ffffff", 0.35),
                    mostSaturated.hex
                )
            }
        }
    }

    function generateFromWallpaper(path) {
        extractProc.command = ["sh", "-c", 'exec ~/.config/hypr/scripts/extract-colors.sh "$1"', "_", path]
        extractProc.running = true
    }

    // ---- foot terminal & hyprlock ----
    property var pendingFoot: null
    property var pendingHyprlock: null
    property var pendingHyprBorders: null
    property Process footWriteProc: Process { command: [] }
    property Process hyprBorderProc: Process { command: [] }
    property Process footReloadProc: Process { command: ["pkill", "-SIGUSR1", "foot"] }

    property Timer footDebounce: Timer {
        interval: 300
        onTriggered: root.flushFootTheme()
    }

    property Timer footReloadDelay: Timer {
        interval: 200
        onTriggered: footReloadProc.running = true
    }

    function writeFootTheme(c) {
        root.pendingFoot = c
        footDebounce.restart()
    }

    function flushFootTheme() {
        const c = root.pendingFoot
        if (!c) return
        const strip = (hex) => hex.replace("#", "")

        const iniContent =
            "[colors-dark]\n" +
            "background=" + strip(c.background) + "\n" +
            "foreground=" + strip(c.foreground) + "\n" +
            (c.accent ? "cursor=" + strip(c.background) + " " + strip(c.accent) + "\n" : "") +
            (c.selectionBg ? "selection-foreground=" + strip(c.color15) + "\nselection-background=" + strip(c.selectionBg) + "\n" : "") +
            (c.accent ? "urls=" + strip(c.accent) + "\n" : "") +
            "regular0=" + strip(c.color0) + "\n" +
            "regular1=" + strip(c.color1) + "\n" +
            "regular2=" + strip(c.color2) + "\n" +
            "regular3=" + strip(c.color3) + "\n" +
            "regular4=" + strip(c.color4) + "\n" +
            "regular5=" + strip(c.color5) + "\n" +
            "regular6=" + strip(c.color6) + "\n" +
            "regular7=" + strip(c.color7) + "\n" +
            "bright0=" + strip(c.color8) + "\n" +
            "bright1=" + strip(c.color9) + "\n" +
            "bright2=" + strip(c.color10) + "\n" +
            "bright3=" + strip(c.color11) + "\n" +
            "bright4=" + strip(c.color12) + "\n" +
            "bright5=" + strip(c.color13) + "\n" +
            "bright6=" + strip(c.color14) + "\n" +
            "bright7=" + strip(c.color15) + "\n"

        const hl = root.pendingHyprlock
        const rgbaHex = (hex, alpha) => "rgba(" + strip(hex).substring(0, 6) + alpha + ")"
        const hyprlockContent = hl ? (
            "$hl_bg = " + rgbaHex(hl.bg, "ff") + "\n" +
            "$hl_card = " + rgbaHex(hl.card, "d1") + "\n" +
            "$hl_surface = " + rgbaHex(hl.surface, "cc") + "\n" +
            "$hl_fg = " + rgbaHex(hl.fg, "ff") + "\n" +
            "$hl_fg_muted = " + rgbaHex(hl.fgMuted, "ff") + "\n" +
            "$hl_accent = " + rgbaHex(hl.accent, "ff") + "\n" +
            "$hl_border = " + rgbaHex(hl.border, "ff") + "\n" +
            "$hl_danger = " + rgbaHex(hl.danger, "ff") + "\n"
        ) : ""

        footWriteProc.command = [
            "sh", "-c",
            'mkdir -p "$HOME/.config/foot" "$HOME/.config/hypr"\n' +
            'cat > "$HOME/.config/foot/colors-dynamic.ini" << \'EOF\'\n' + iniContent + 'EOF\n' +
            (hyprlockContent !== "" ? 'cat > "$HOME/.config/hypr/hyprlock-colors.conf" << \'EOF\'\n' + hyprlockContent + 'EOF\n' : '')
        ]
        footWriteProc.running = true
        footReloadDelay.restart()

        const hb = root.pendingHyprBorders
        if (hb) {
            hyprBorderProc.command = [
                "sh", "-c",
                'hyprctl keyword general:col.active_border "rgba($1ee) rgba($2ee) 45deg" >/dev/null 2>&1; hyprctl keyword general:col.inactive_border "rgba($3aa)" >/dev/null 2>&1; true',
                "_", strip(hb.active1), strip(hb.active2), strip(hb.inactive)
            ]
            hyprBorderProc.running = true
        }
    }
}