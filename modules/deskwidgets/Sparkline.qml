// modules/deskwidgets/Sparkline.qml
import QtQuick
import "root:/config"
import "root:/services"

Item {
    id: root

    property var values: []
    property color lineColor: Colors.accent
    property real fillOpacity: 0.18

    implicitHeight: Math.round(22 * SettingsState.scaleFactor)

    onValuesChanged: canvas.requestPaint()
    onLineColorChanged: canvas.requestPaint()
    onFillOpacityChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            ctx.clearRect(0, 0, w, h)

            const vals = root.values
            if (!vals || vals.length < 2 || w <= 0 || h <= 0) return

            const n = vals.length
            const pad = 2
            const usableH = Math.max(1, h - pad * 2)

            ctx.beginPath()
            for (let i = 0; i < n; i++) {
                const x = (i / (n - 1)) * w
                const raw = Number(vals[i])
                const v = isFinite(raw) ? Math.max(0, Math.min(1, raw)) : 0
                const y = h - pad - v * usableH
                if (i === 0) ctx.moveTo(x, y)
                else ctx.lineTo(x, y)
            }

            // Dolgu alanı
            ctx.save()
            ctx.lineTo(w, h)
            ctx.lineTo(0, h)
            ctx.closePath()
            const grad = ctx.createLinearGradient(0, 0, 0, h)
            grad.addColorStop(0.0, Qt.rgba(root.lineColor.r, root.lineColor.g, root.lineColor.b, root.fillOpacity))
            grad.addColorStop(1.0, Qt.rgba(root.lineColor.r, root.lineColor.g, root.lineColor.b, 0.0))
            ctx.fillStyle = grad
            ctx.fill()
            ctx.restore()

            // Üst çizgi
            ctx.beginPath()
            for (let i = 0; i < n; i++) {
                const x = (i / (n - 1)) * w
                const raw = Number(vals[i])
                const v = isFinite(raw) ? Math.max(0, Math.min(1, raw)) : 0
                const y = h - pad - v * usableH
                if (i === 0) ctx.moveTo(x, y)
                else ctx.lineTo(x, y)
            }
            ctx.strokeStyle = root.lineColor
            ctx.lineWidth = Math.max(1.5, 1.5 * SettingsState.scaleFactor)
            ctx.lineJoin = "round"
            ctx.lineCap = "round"
            ctx.stroke()
        }
    }
}
