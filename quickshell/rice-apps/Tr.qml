import Quickshell
import Quickshell.Io
import QtQuick

// The language of DarkShadow's apps (Files, Photos, Player, Calculator): the one chosen in Settings > System >
// Languages. The words are the same table the desktop shell uses (rice-desktop/lang/<code>.json), so a word is
// translated once for the whole shell. Tr.t("English text"); Tr.isLang("pl") for the few forms that differ.
Singleton {
    id: tr
    property string lang: "en"
    property var table: ({})
    function t(s) { const v = table[s]; return v !== undefined ? v : s }
    function isLang(c) { return lang === c || lang.indexOf(c + "-") === 0 }
    readonly property string home: Quickshell.env("HOME")
    // the settings file (the desktop shell writes the chosen language into it)
    FileView {
        path: tr.home + "/.config/rice/settings-app.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let j = {}
            try { j = JSON.parse(text()) } catch (e) { j = {} }
            tr.lang = (typeof j.lang === "string" && /^[a-zA-Z-]{2,6}$/.test(j.lang)) ? j.lang : "en"
        }
    }
    FileView {
        path: tr.lang === "en" ? "" : tr.home + "/.config/quickshell/rice-desktop/lang/" + tr.lang + ".json"
        printErrors: false
        onLoaded: { try { tr.table = JSON.parse(text()) } catch (e) { tr.table = {} } }
        onLoadFailed: tr.table = {}
    }
    onLangChanged: if (lang === "en") table = {}
}
