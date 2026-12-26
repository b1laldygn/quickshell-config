// modules/deskwidgets/DeskCard.qml
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "root:/config"
import "root:/services"

PanelWindow {
    id: win

    property string widgetId: ""
    property bool shown: true
    property string corner: "top-right"
    property bool clickable: false
    property bool accentTopBar: true
    readonly property real s: SettingsState.scaleFactor
    property int cardWidth: Math.round(260 * s)
    default property alias content: body.data

    signal clicked()

    visible: shown

    readonly property real stackOffset: DesktopLayout.offsetFor(widgetId)
    readonly property string style: SettingsState.desktopWidgetStyle || "card"
    readonly property real baseAlpha: Math.max(0.2, Math.min(1.0, SettingsState.desktopWidgetOpacity / 100.0))
    readonly property bool hovered: cardArea.containsMouse

    anchors {
        top: corner.includes("top")
        bottom: corner.includes("bottom")
        left: corner.includes("left")
        right: corner.includes("right")
    }
    margins {
        top: Math.round(60 * s) + (corner.includes("top") ? stackOffset : 0)
        bottom: Math.round(40 * s) + (corner.includes("bottom") ? stackOffset : 0)
        left: Math.round(30 * s)
        right: Math.round(30 * s)
    }

    implicitWidth: cardWidth
    implicitHeight: body.implicitHeight + Math.round(32 * s)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Kartlar yığılırken yumuşak süzülme
    Behavior on margins.top { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
    Behavior on margins.bottom { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }

    function publish() {
        DesktopLayout.report(widgetId, shown ? implicitHeight : 0)
    }
    onImplicitHeightChanged: publish()
    onShownChanged: publish()
    Component.onCompleted: publish()

    Rectangle {
        id: cardBg
        anchors.fill: parent
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

        radius: Math.round(16 * win.s)
        clip: true

        color: {
            if (win.style === "minimal") {
                return win.hovered
                    ? Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.25)
                    : "transparent"
            }
            if (win.style === "glass") {
                return Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, Math.max(0.18, win.baseAlpha * 0.55))
            }
            return Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, win.baseAlpha)
        }

        border.width: win.style === "minimal" ? 0 : 1
        border.color: {
            if (win.style === "minimal") return "transparent"
            if (win.hovered) return Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.75)
            if (win.style === "glass") return Qt.rgba(1, 1, 1, 0.16)
            return Colors.border
        }

        // Cam stili için üst parlama katmanı
        Rectangle {
            visible: win.style === "glass"
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.round(28 * win.s)
            z: 0
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.08) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Üst ince vurgu çizgisi
        Rectangle {
            visible: win.accentTopBar && win.style !== "minimal"
            z: 2
            anchors.top: parent.top
            anchors.topMargin: Math.round(6 * win.s)
            anchors.horizontalCenter: parent.horizontalCenter
            height: Math.max(2, Math.round(2 * win.s))
            width: win.hovered ? Math.round(48 * win.s) : Math.round(28 * win.s)
            radius: height / 2
            color: Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, win.hovered ? 0.9 : 0.45)

            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }

        // Kart genel tıklama / hover alanı (body alt katmanında)
        MouseArea {
            id: cardArea
            anchors.fill: parent
            z: 0
            enabled: win.clickable
            hoverEnabled: win.clickable
            cursorShape: win.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: win.clicked()
        }

        ColumnLayout {
            id: body
            z: 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(16 * win.s)
            spacing: Math.round(4 * win.s)
        }
    }
}
