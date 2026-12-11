// modules/lockscreen/LockIpc.qml
import Quickshell.Io
import "root:/services"

IpcHandler {
    target: "lock"

    function lock(): void { LockState.lock() }
}
