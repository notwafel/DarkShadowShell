import QtQuick

// Put this in a widget that shows the numbers of Stats.qml: rice-stats runs while at least one of them is out.
//   StatsHold { on: me.running }
Instantiator {
    property bool on: false
    property bool gpu: false
    model: on ? [gpu] : []
    delegate: QtObject {
        required property bool modelData
        Component.onCompleted: Stats.hold(modelData)
        Component.onDestruction: Stats.release(modelData)
    }
}
