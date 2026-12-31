import Quickshell
import Quickshell.Wayland
import QtQuick

// V10: tools at the edge of the screen (SUPER + SHIFT + A, or rest the pointer on the edge). First a thin row of signs; a
// click opens that tool beside it. Settings > Tools: which edge, which tools and in what order (rice-tools, tools.json).
Scope {
    readonly property var tp: ToolSvc
    // ---------- the edge ----------
    readonly property bool busy: !!ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen
    PanelWindow {
        visible: tp.conf.edge === true && !tp.shown && !tp.busy
        screen: Mon.screen
        color: "transparent"
        anchors { right: !tp.left; left: tp.left }
        implicitWidth: 2; implicitHeight: Math.round((screen ? screen.height : 1080) * 0.4)
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "rice-tools-edge"
        MouseArea { anchors.fill: parent; hoverEnabled: true; onContainsMouseChanged: if (containsMouse) restT.restart(); else restT.stop() }
        Timer { id: restT; interval: Math.max(20, tp.conf.wait || 0); onTriggered: tp.shown = true }
    }

    // read from the disk only when it is needed: the shell is not a megabyte bigger while you do not use them
    LazyLoader { active: ToolSvc.shown || ToolSvc.up; source: "ToolsSheet.qml" }

    // ---------- it clicks: a small sign that says so ----------
    LazyLoader { active: ClickSvc.on
        component: PanelWindow {
            screen: Mon.screen; color: "transparent"; exclusionMode: ExclusionMode.Ignore
            anchors { bottom: true } margins { bottom: 26 }
            implicitWidth: pr.implicitWidth + 40; implicitHeight: 46
            WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "rice-clicker"
            mask: Region { }                   // (clicks go through it, its own too)
            NPal { id: p2; theme: "shell"; alpha: 0.94 }
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : 23; color: p2.surface; border.width: 1; border.color: p2.line
                Row { id: pr; anchors.centerIn: parent; spacing: 9
                    MIcon { id: pI; anchors.verticalCenter: parent.verticalCenter; size: 20; name: "ads_click"; glyph: ""; color: p2.primary; SequentialAnimation on scale { running: true; loops: Animation.Infinite; NumberAnimation { to: 0.8; duration: 260 } NumberAnimation { to: 1; duration: 260 } } }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: (ClickSvc.n > 0 ? ClickSvc.n + (ClickSvc.of > 0 ? " / " + ClickSvc.of : "") + "  ·  " : "") + Tr.t("Super + Shift + K stops it"); color: p2.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium } } }
        }
    }
}
