// modules/controlcenter/ControlCenterIpc.qml
import Quickshell
import Quickshell.Io
import "root:/services"

IpcHandler {
    target: "controlcenter"

    function toggle(): void {
        ControlCenterState.toggle()
    }

    function open(): void {
        ControlCenterState.open()
    }

    function close(): void {
        ControlCenterState.close()
    }
}
