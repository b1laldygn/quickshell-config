// modules/common/PopupFx.qml
import QtQuick
import "root:/services"

Item {
    id: fx

    // Pop-up'ın durumu: true olunca açılır, false olunca kapanış animasyonu oynar
    property bool open: false
    // Pencerenin görünür olması gereken süre (kapanış animasyonu bitene kadar true kalır)
    property bool shown: false
    property real progress: 0

    // Kartın geldiği kenar: top | bottom | right | left | center
    property string edge: "top"

    readonly property string style: SettingsState.popupAnimation
    readonly property int baseDuration: SettingsState.popupAnimDuration

    // Arka plan karartması için (tam ekran overlay'ler)
    readonly property real backdropOpacity: style === "none" ? 1 : Math.max(0, Math.min(1, progress))

    // Kartın kullanacağı değerler
    readonly property real cardOpacity: {
        if (style === "none") return 1
        if (style === "fade") return Math.max(0, Math.min(1, progress))
        return Math.max(0, Math.min(1, progress * 1.35))
    }

    readonly property real _travel: style === "glide" ? 18 : (style === "slide" ? 24 : (style === "spring" ? 22 : 0))

    readonly property real cardX: {
        if (style !== "slide" && style !== "glide" && style !== "spring") return 0
        if (edge === "right") return (1 - progress) * (_travel + 4)
        if (edge === "left") return (1 - progress) * -(_travel + 4)
        return 0
    }

    readonly property real cardY: {
        switch (style) {
        case "drop": return (1 - progress) * -70
        case "fade": return (1 - progress) * -10
        case "slide":
        case "glide":
        case "spring":
            if (edge === "top") return (1 - progress) * -_travel
            if (edge === "bottom") return (1 - progress) * _travel
            if (edge === "center") return (1 - progress) * 14
            return 0
        default: return 0
        }
    }

    readonly property real cardScale: {
        switch (style) {
        case "scale": return 0.9 + 0.1 * progress
        case "pop": return 0.78 + 0.22 * progress
        case "spring": return 0.90 + 0.10 * progress
        case "glide": return 0.95 + 0.05 * progress
        case "slide":
        case "fade": return 0.96 + 0.04 * progress
        default: return 1
        }
    }

    function easingFor(opening) {
        if (!opening) return Easing.InCubic
        switch (style) {
        case "pop":
        case "spring": return Easing.OutBack
        case "drop": return Easing.OutBounce
        case "glide": return Easing.OutExpo
        default: return Easing.OutQuint
        }
    }

    function runTransition(opening) {
        anim.stop()
        if (opening) shown = true

        if (style === "none" || baseDuration <= 0) {
            progress = opening ? 1 : 0
            if (!opening) shown = false
            return
        }

        anim.to = opening ? 1 : 0
        anim.duration = opening ? Math.max(80, baseDuration) : Math.max(80, Math.round(baseDuration * 0.72))
        anim.easing.type = easingFor(opening)
        anim.easing.overshoot = (opening && style === "pop") ? 1.4 : (opening && style === "spring" ? 1.25 : 1.70158)
        anim.restart()
    }

    NumberAnimation {
        id: anim
        target: fx
        property: "progress"
        onFinished: {
            if (!fx.open) fx.shown = false
        }
    }

    onOpenChanged: runTransition(open)

    // LazyMod ilk kez yüklediğinde açılış animasyonunun yine oynamasını sağla
    Component.onCompleted: {
        if (open) {
            shown = true
            progress = 0
            Qt.callLater(() => {
                if (fx.open) fx.runTransition(true)
            })
        }
    }
}
