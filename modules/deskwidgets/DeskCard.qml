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
    property int cardWidth: Math.round(260 * SettingsState.scaleFactor)
    default property alias content: body.data

    visible: shown

    readonly property real stackOffset: DesktopLayout.offsetFor(widgetId)

    anchors {
        top: corner.includes("top")
        bottom: corner.includes("bottom")
        left: corner.includes("left")
        right: corner.includes("right")
    }
    margins {
        top: Math.round(60 * SettingsState.scaleFactor) + (corner.includes("top") ? stackOffset : 0)
        bottom: Math.round(40 * SettingsState.scaleFactor) + (corner.includes("bottom") ? stackOffset : 0)
        left: Math.round(30 * SettingsState.scaleFactor)
        right: Math.round(30 * SettingsState.scaleFactor)
    }

    implicitWidth: cardWidth
    implicitHeight: body.implicitHeight + Math.round(32 * SettingsState.scaleFactor)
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
        anchors.fill: parent
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        radius: Math.round(16 * SettingsState.scaleFactor)
        color: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, 0.82)
        border.color: Colors.border
        border.width: 1

        ColumnLayout {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(16 * SettingsState.scaleFactor)
            spacing: Math.round(4 * SettingsState.scaleFactor)
        }
    }
}
