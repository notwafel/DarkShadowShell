import Quickshell
import QtQuick

// The front of the shell (Front.qml) as the rest of it sees it while Rust draws it: how the bar and the dock stand now. What the
// rest wants from them (Edit mode moves the dock's sliders) goes over to the other program (RustSide.qml).
Scope {
    id: ff
    property var said: ({ bar: {}, dock: {} })                 // the last word of the other program
    signal ask(var what)
    property bool live: false
    Binding { target: Look; property: "pins"; value: Array.isArray(ff.dock.dc.apps) ? ff.dock.dc.apps : []; when: ff.live }
    Binding { target: Look; property: "iconLook"; value: ff.dock.look; when: ff.live }
    Binding { target: Look; property: "iconShape"; value: ff.dock.shape; when: ff.live }
    readonly property var bar: QtObject {
        readonly property var s: ff.said.bar
        readonly property var screen: Mon.screen
        readonly property var bc: s.bc || ({})
        readonly property bool on: s.on === true
        readonly property bool ghostOnly: s.ghostOnly === true
        readonly property bool vertical: s.vertical === true
        readonly property bool hideOn: s.hideOn === true
        readonly property bool atBottom: s.atBottom === true
        readonly property bool flow: s.flow === true
        readonly property real flowR: s.flowR || 0
        readonly property real barH: s.barH || 0
        readonly property real gap: s.gap || 0
        readonly property real exclusiveZone: s.zone || 0
    }
    readonly property var dock: QtObject {
        id: dk
        readonly property var s: ff.said.dock
        // what you just changed here counts until the other side says it back
        property var own: null
        onSChanged: own = null
        readonly property var dc: own || s.dc || ({})
        readonly property bool on: s.on === true
        readonly property bool smartHide: s.smartHide === true
        readonly property bool reserve: s.reserve === true
        readonly property bool vert: s.vert === true
        readonly property string edge: s.edge || "bottom"
        readonly property string style: s.style || "floating"
        readonly property string look: s.look || "original"
        readonly property string shape: s.shape || ""
        readonly property color filledColor: s.filledColor || "transparent"
        readonly property real symbolScale: s.symbolScale || 1
        readonly property real thick: s.thick || 0
        readonly property real off: s.off || 0
        readonly property real icon: s.icon || 34
        readonly property real gap: s.gap !== undefined ? s.gap : 6
        readonly property real bottomClearance: s.bottomClearance || 0
        readonly property var items: s.items || []
        readonly property var order: s.order || []
        function put(k, v) { const n = JSON.parse(JSON.stringify(dc)); n[k] = v; own = n }
        function setKey(k, v) { if (k !== "behavior" && k !== "mods") put(k, v); ff.ask({ do: "dockKey", k: k, v: v }) }
        function preview(k, v) { put(k, v); ff.ask({ do: "dockPreview", k: k, v: v }) }
        function setApps(l) { put("apps", l); ff.ask({ do: "dockApps", v: l }) }
    }
    function hideAway() { ask({ do: "away" }) }
    function comeBack() { ask({ do: "back" }) }
}
