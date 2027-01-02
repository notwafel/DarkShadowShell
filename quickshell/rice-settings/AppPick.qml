import QtQuick

// V10: an app out of a list, with a search (Settings > Apps and startup). list: [{ id, name, icon }]
Column {
    id: ap
    property var list: []
    property string hint: ""
    property string q: ""
    property int most: 8
    signal picked(string id)
    spacing: 6
    Field { width: Math.min(420, parent.width); placeholder: ap.hint; onTextChanged: ap.q = text.trim().toLowerCase() }
    Flow {
        width: parent.width; spacing: 6; visible: ap.q !== ""
        Repeater {
            model: ap.q === "" ? [] : ap.list.filter(function(a) { return a.name.toLowerCase().indexOf(ap.q) >= 0 || a.id.toLowerCase().indexOf(ap.q) >= 0 }).slice(0, ap.most)
            delegate: Rectangle {
                id: it
                required property var modelData
                width: r.implicitWidth + 26; height: 40; radius: M3.sq ? 0 : M3.rk * (m.pressed ? 12 : 20); color: m.containsMouse ? M3.surfaceHighest : M3.surfaceHigh
                Behavior on radius { NumberAnimation { duration: 160 } }
                Row { id: r; anchors.centerIn: parent; spacing: 8
                    Image { anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; sourceSize.width: 44; sourceSize.height: 44; source: Icons.get(it.modelData.icon || "application-x-executable", true) }
                    T { anchors.verticalCenter: parent.verticalCenter; text: it.modelData.name; font.pixelSize: 13 } }
                MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ap.picked(it.modelData.id) }
            }
        }
    }
}
