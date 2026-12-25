// modules/common/BarPopupSurface.qml
// Bar'a yapışık (köşelerde içbükey kavisli) ya da yüzen panel yüzeyi
import QtQuick
import "root:/config"
import "root:/services"

Item {
    id: surface

    default property alias content: bodyHost.data

    property real s: SettingsState.scaleFactor
    property real cornerRadius: Math.round(16 * s)
    property real filletSize: Math.round(16 * s)
    readonly property bool attached: SettingsState.popupStyle === "attached"
    property bool showLeftFillet: true
    property bool showRightFillet: true

    readonly property color surfaceColor: attached
        ? Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, SettingsState.barOpacity / 100)
        : Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.96)
    readonly property color borderColor: Colors.border

    Rectangle {
        anchors.fill: parent
        radius: surface.cornerRadius
        color: surface.surfaceColor
        border.color: surface.borderColor
        border.width: 1
    }

    // Üst köşeleri düzleştir ve bar ile birleşme çizgisini kaldır
    Rectangle {
        visible: surface.attached
        x: surface.showLeftFillet ? 0 : 1
        y: 0
        width: parent.width - (surface.showLeftFillet ? 0 : 1) - (surface.showRightFillet ? 0 : 1)
        height: Math.max(surface.cornerRadius, surface.filletSize) + 1
        color: surface.surfaceColor
    }
    // Yan kenar çizgileri: yalnızca kavis olmayan yerde
    Rectangle {
        visible: surface.attached && (!surface.showLeftFillet || surface.cornerRadius > surface.filletSize)
        x: 0
        y: surface.showLeftFillet ? surface.filletSize : 0
        width: 1
        height: surface.showLeftFillet ? Math.max(0, surface.cornerRadius - surface.filletSize) : surface.cornerRadius
        color: surface.borderColor
    }
    Rectangle {
        visible: surface.attached && (!surface.showRightFillet || surface.cornerRadius > surface.filletSize)
        anchors.right: parent.right
        y: surface.showRightFillet ? surface.filletSize : 0
        width: 1
        height: surface.showRightFillet ? Math.max(0, surface.cornerRadius - surface.filletSize) : surface.cornerRadius
        color: surface.borderColor
    }

    // Sol içbükey kavis
    Canvas {
        id: leftFillet
        visible: surface.attached && surface.showLeftFillet
        x: -surface.filletSize
        y: 0
        width: surface.filletSize
        height: surface.filletSize
        onVisibleChanged: requestPaint()
        onWidthChanged: requestPaint()
        Connections {
            target: surface
            function onSurfaceColorChanged() { leftFillet.requestPaint() }
            function onBorderColorChanged() { leftFillet.requestPaint() }
        }
        onPaint: {
            const ctx = getContext("2d")
            const w = width, h = height
            ctx.clearRect(0, 0, w, h)
            ctx.fillStyle = surface.surfaceColor
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(w, 0)
            ctx.lineTo(w, h)
            ctx.arcTo(w, 0, 0, 0, w)
            ctx.closePath()
            ctx.fill()
            ctx.strokeStyle = surface.borderColor
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.moveTo(w - 0.5, h)
            ctx.arcTo(w - 0.5, 0.5, 0, 0.5, w - 0.5)
            ctx.stroke()
        }
    }

    // Sağ içbükey kavis
    Canvas {
        id: rightFillet
        visible: surface.attached && surface.showRightFillet
        x: surface.width
        y: 0
        width: surface.filletSize
        height: surface.filletSize
        onVisibleChanged: requestPaint()
        onWidthChanged: requestPaint()
        Connections {
            target: surface
            function onSurfaceColorChanged() { rightFillet.requestPaint() }
            function onBorderColorChanged() { rightFillet.requestPaint() }
        }
        onPaint: {
            const ctx = getContext("2d")
            const w = width, h = height
            ctx.clearRect(0, 0, w, h)
            ctx.fillStyle = surface.surfaceColor
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(w, 0)
            ctx.arcTo(0, 0, 0, h, w)
            ctx.lineTo(0, h)
            ctx.closePath()
            ctx.fill()
            ctx.strokeStyle = surface.borderColor
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.moveTo(0.5, h)
            ctx.arcTo(0.5, 0.5, w, 0.5, w - 0.5)
            ctx.stroke()
        }
    }

    // Kart içi tıklamaları yut
    MouseArea { anchors.fill: parent; onClicked: {} }

    Item { id: bodyHost; anchors.fill: parent }
}
