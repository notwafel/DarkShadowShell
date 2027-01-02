import Quickshell
import Quickshell.Io
import "Skins.js" as Skins
import QtQuick

// V10: how the shell looks, read from your settings and given to Look, Tr and Ease: the colors, light or dark, the motion, the
// glass, the shadows, Minimal mode and the language (shell.qml makes one).
Scope {
    id: fw
    readonly property string home: Quickshell.env("HOME")
    // a flag file there or not (rice-effects writes them): no program needed to look
    FileView { id: flatF; path: fw.home + "/.cache/rice/flat"; printErrors: false; watchChanges: true
        onFileChanged: reload(); onLoaded: fw.flatFile = true; onLoadFailed: fw.flatFile = false }
    // no blur and no transparency: gaming mode (the flag file), or Minimal mode with solid windows
    property bool flatFile: false
    property bool minSolid: false
    Binding { target: Look; property: "flat"; value: fw.flatFile || fw.minSolid }
    // V4.92: the theme color is taken the moment the new wallpaper's colors are written (it was read every 10 s with
    // the rest, so the colors came long after the wallpaper); it flows in (Look.qml)
    property string given: ""                  // the color of the wallpaper
    Connections { target: Look; function onSkChanged() { if (fw.given !== "") fw.setAccent(fw.given) } }
    function setAccent(ac) {
        if (!/^#[0-9a-fA-F]{6}$/.test(ac)) return
        given = ac.toLowerCase(); Look.seed = given
        // (a style with colors of its own: its key color, for everything that asks for the accent)
        const want = (Look.sk ? Look.sk.key : "") || given
        if (Look.accent.toString() !== want) Look.accent = want
        Look.accentReady = true
    }
    Trigger { path: fw.home + "/.config/rice/colors.css"; every: 2000
        onContent: function(t) { const r = /@define-color accent *(#[0-9a-fA-F]{6})/.exec(t); if (r) fw.setAccent(r[1]) } }
    // the motion style
    Trigger { path: fw.home + "/.config/rice/hypr.json"; every: 3000; onContent: function(t) { Look.moveLike(t) } }
    // V9.2.2: dark or light (rice-tone; "auto": shell.qml looks at the clock)
    property var tone: ({ mode: "dark", light: false, from: "07:00", to: "19:00" })
    Trigger { path: fw.home + "/.config/rice/tone.json"; every: 4000
        onContent: function(t) { try { const j = JSON.parse(t); fw.tone = j; Look.light = j.light === true } catch (e) { } } }
    Trigger { path: fw.home + "/.config/rice/minimal.json"; every: 3000
        onContent: function(t) {
            let j = {}
            try { j = JSON.parse(t) } catch (e) { j = {} }
            Look.sqOn = j.on === true
            Look.round = typeof j.round === "number" ? j.round : 100
            Look.frame = j.frame === "single" || j.frame === "thin" ? j.frame : "double"
            fw.minSolid = j.on === true && j.solid === true && (j.v || 1) >= 2
        } }
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: { flatF.reload() }
    }

    // wavy progress (the theme keeps it in settings-app.json)
    Trigger {
        path: fw.home + "/.config/rice/settings-app.json"
        every: 4000
        onContent: function(t) {
            let j = {}
            try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { j = {} }
            Look.wavy = j.wavy !== false
            Look.skinWall = j.skinWall === true
            Look.skin = Skins.known(j.skin)
            // the language from Settings > System > Languages
            Tr.lang = (typeof j.lang === "string" && /^[a-zA-Z-]{2,6}$/.test(j.lang)) ? j.lang : "en"
            if (typeof j.accentShape === "string" && j.accentShape !== "") Look.shape = j.accentShape
            Look.waveThick = j.progressThick !== undefined ? Math.max(2, Math.min(8, Number(j.progressThick))) : 4
        }
    }
    // V8.20: how see-through the menus and panels are (rice-glass)
    Trigger {
        path: fw.home + "/.config/rice/glass.json"
        every: 6000
        onContent: function(t) {
            let j = {}
            try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { j = {} }
            Look.glass = j.alpha !== undefined ? Math.max(0.3, Math.min(1, Number(j.alpha))) : 0.76
            Look.wantBlur = j.blur !== false
        }
    }
    // shell shadows (rice-shadows)
    Trigger {
        path: fw.home + "/.config/rice/shadows.json"
        every: 4000
        onContent: function(t) {
            let j = {}
            try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { j = {} }
            Look.shadowsAll = j.enabled !== false
            Look.shadowBar = j.bar !== false
            Look.shadowPanels = j.panels !== false
            Look.shadowWidgets = j.widgets !== false
            Look.shadowNotif = j.notifications !== false
            Look.shadowSize = j.size !== undefined ? j.size : 18
            Look.shadowStrength = (j.strength !== undefined ? j.strength : 45) / 100
        }
    }
}
