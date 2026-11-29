// services/NowPlayingState.qml
pragma Singleton
import QtQuick

QtObject {
    id: root

    property bool visible: false
    property real anchorX: 280
    property int selectedIndex: 0

    function toggle() {
        root.visible = !root.visible
    }

    function open() {
        root.visible = true
    }

    function close() {
        root.visible = false
    }
}
