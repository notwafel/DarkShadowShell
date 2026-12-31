import QtQuick

// V10: a sound with every key you press, in every app (Settings > Ease of use). The keys are read like for the keys on screen
// (rice-hud keys: your account has to be in the group "input"); only that one went down is looked at, never which one, and
// nothing is kept. Silent on the lock screen.
Loader {
    readonly property bool on: Ease.keysound !== "off" && !Look.locked
    active: on
    source: on ? "KeySoundPlay.qml" : ""
    Binding { target: item; when: status === Loader.Ready; property: "pack"; value: ({ soft: "soft", click: "tap", type: "keys", bubble: "bubble" })[Ease.keysound] || "soft" }
}
