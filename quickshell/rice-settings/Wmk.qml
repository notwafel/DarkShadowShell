pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The window manager this window runs in (V9.7.1). told: niri, MangoWM, sway or DriftWM, which get a config of their own from these settings
// (rice-niri, rice-mango, rice-sway, rice-drift); Hyprland is asked and told live.
Singleton {
    id: w
    readonly property bool niri: !!Quickshell.env("NIRI_SOCKET")
    readonly property bool mango: !niri && !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") && !!Quickshell.env("MANGO_INSTANCE_SIGNATURE")
    readonly property bool drift: !niri && !mango && String(Quickshell.env("XDG_CURRENT_DESKTOP") || "").toLowerCase().indexOf("driftwm") >= 0
    readonly property bool sway: !niri && !mango && !drift && !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") && !!Quickshell.env("SWAYSOCK")
    readonly property bool told: niri || mango || sway || drift
    readonly property bool other: sway || drift
    readonly property bool plain: sway && !fx
    property bool fx: false                    // (SwayFX: rounded corners, shadows and blur)
    Process { running: w.sway; command: ["bash", "-c", "sway --version"]; stdout: StdioCollector { onStreamFinished: w.fx = text.toLowerCase().indexOf("swayfx") >= 0 } }
    readonly property bool hypr: !told
    readonly property string name: niri ? "niri" : mango ? "MangoWM" : drift ? "DriftWM" : sway ? (fx ? "SwayFX" : "sway") : "Hyprland"
}
