import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray

ShellRoot {
    id: tray
    // Referencing the model starts the session's StatusNotifierWatcher without a window.
    readonly property var trackedItems: SystemTray.items

    IpcHandler {
        target: "tray"
        function ready(): bool { return !!tray.trackedItems }
    }
}
