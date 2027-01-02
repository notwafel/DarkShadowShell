import QtQuick
import "Looks.js" as Looks

// V10: a widget in one of the looks that came in V10 (Looks.js). The file with that kind of looks is read when the first one of it is
// asked for, not before.
Item {
    id: wl
    property string wid: ""
    property string look: ""
    property var pal: null
    property real bg: 1
    property bool running: true
    property var conf: ({})
    property var win: null
    readonly property string pack: Looks.packOf(wid, look)
    readonly property real wantW: ld.item ? ld.item.wantW : 300
    readonly property real wantH: ld.item ? ld.item.wantH : 200
    Loader {
        id: ld
        anchors.fill: parent
        source: wl.pack !== "" ? Qt.resolvedUrl("Looks" + wl.pack + ".qml") : ""
        onLoaded: {
            item.wid = Qt.binding(function() { return wl.wid }); item.look = Qt.binding(function() { return Looks.lookOf(wl.wid, wl.look) })
            item.pal = Qt.binding(function() { return wl.pal }); item.bg = Qt.binding(function() { return wl.bg })
            item.running = Qt.binding(function() { return wl.running }); item.conf = Qt.binding(function() { return wl.conf }); item.win = Qt.binding(function() { return wl.win })
        }
    }
}
