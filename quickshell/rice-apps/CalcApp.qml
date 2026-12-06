import Quickshell
import Quickshell.Io
import QtQuick

// Calculator: GNOME Calculator's shape — the expression on top, the answer under it, a keypad and a mode
// switch (Basic, Advanced, Programming) — in the apps' design (Theme, Btn, Seg, the same glass as Files).
// The maths is here, not in the helper: a key press is one token and one number on a stack.
Item {
    id: calc
    objectName: "app"
    // never translated: the window rules and rice-calc-size find the window by this title (the glass, the floating,
    // the size). Settings does the same with "Rice Settings"
    readonly property string title: "Calculator"
    readonly property string shownTitle: Tr.t("Calculator")

    // the smallest size (the window rule floats it; rice-calc-size asks the compositor for the rest, as for Settings)
    readonly property int baseW: 360
    readonly property int baseH: 560
    // a timer at the start, not a call in start(): the window is not on the compositor yet when the app loads
    Timer { interval: 220; running: true; onTriggered: { sizer.running = false; sizer.running = true } }
    Process {
        id: sizer
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-calc-size\" \"$1\" \"$2\" >/dev/null 2>&1 || true", "_",
                  String(calc.baseW), String(calc.baseH)]
    }

    // V7.28's Settings > Applications > Calculator, in ~/.config/rice/apps/calc.json (rice-apps-helper prefs calc)
    property real alpha: 0.72
    property real bright: 1
    property bool prefsLoaded: false
    function shade(c, k) { return k === 1 ? c : (k > 1 ? Theme.mix(c, "#ffffff", Math.min(1, k - 1)) : Theme.mix(c, "#000000", Math.min(1, 1 - k))) }
    function glass(c) { const s = shade(c, bright); return alpha < 1 ? Theme.alpha(s, alpha) : s }

    property string mode: "basic"        // basic, advanced, programming
    property string expr: ""
    property string result: "0"
    property string shown: "0"           // after "=" the result is the new expression until you type a number
    property var num: null               // the last answer as a number (the base switches read this)
    property bool evaluated: false
    property bool error: false
    property real mem: 0
    property bool memOn: false
    property int base: 10                // programming: 10, 16, 8, 2
    property var history: []             // [{e: "2+3", r: "5"}], the last 30

    // the store (~/.config/rice/apps/calc.json), read and written the way Files does it: rice-apps-helper prefs, a
    // moment after the last change. GNOME Calculator keeps its history across launches
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/apps/calc.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { if (!calc.prefsLoaded) return
            try { const j = JSON.parse(text()); if (j && Array.isArray(j.history)) calc.history = j.history.slice(0, 30) } catch (e) { } }
    }
    function start(args) {
        Sys.run(["prefs", "calc", "get"], function(j) {
            j = j || {}
            if (j.alpha !== undefined) alpha = Number(j.alpha)
            if (j.bright !== undefined) bright = Number(j.bright)
            if (Array.isArray(j.history)) history = j.history.slice(0, 30)
            prefsLoaded = true
        })
    }
    function remember() { if (prefsLoaded) saveT.restart() }
    Timer { id: saveT; interval: 700
        onTriggered: Sys.savePrefs("calc", { history: calc.history.slice(0, 30), alpha: calc.alpha, bright: calc.bright }) }

    // ---------------------------------------------------------------- the maths
    // tokens: numbers, + - * / ^ % ( ) and the words of the advanced pad. Shunting-yard to RPN, then one stack.
    function tokenize(s) {
        const t = []
        let i = 0
        while (i < s.length) {
            const c = s[i]
            if (c === " ") { i++; continue }
            if (/[0-9.]/.test(c)) {
                let j = i
                while (j < s.length && /[0-9.]/.test(s[j])) j++
                t.push(s.substring(i, j)); i = j; continue
            }
            if (/[a-z]/i.test(c)) {
                let j = i
                while (j < s.length && /[a-z0-9]/i.test(s[j])) j++
                t.push(s.substring(i, j)); i = j; continue
            }
            t.push(c); i++
        }
        return t
    }
    readonly property var prec: ({ "+": 1, "-": 1, "*": 2, "/": 2, "%": 2, "^": 3, "neg": 4 })
    // "in" is a property binding to the QML compiler ("a in b" reads as a name with a condition); this is the same
    // test: does the object have this key of its own
    function hasOwn(o, k) { return Object.prototype.hasOwnProperty.call(o, k) }
    readonly property var funcs: ({ "sqrt": Math.sqrt, "sin": function(x) { return Math.sin(x) }, "cos": function(x) { return Math.cos(x) },
                                    "tan": function(x) { return Math.tan(x) }, "log": function(x) { return Math.log10(x) },
                                    "ln": Math.log, "fact": function(x) { let r = 1; for (let k = 2; k <= Math.floor(x); k++) r *= k; return r } })
    function evaluate(s) {
        const t = tokenize(s)
        const out = [], ops = []
        let prev = ""
        for (let i = 0; i < t.length; i++) {
            const x = t[i]
            if (/^[0-9.]+$/.test(x)) { out.push(parseFloat(x)); prev = "num"; continue }
            if (hasOwn(funcs, x)) { ops.push(x); prev = "fn"; continue }
            // the pad writes these with a capital, so "2e3" cannot be read as 2 × e × 3
            if (x === "pi") { out.push(Math.PI); prev = "num"; continue }
            if (x === "e") { out.push(Math.E); prev = "num"; continue }
            if (x === "(") { ops.push(x); prev = "("; continue }
            if (x === ")") {
                while (ops.length && ops[ops.length - 1] !== "(") out.push(ops.pop())
                if (!ops.length) throw new Error("bracket")
                ops.pop()
                if (ops.length && hasOwn(funcs, ops[ops.length - 1])) out.push(ops.pop())
                prev = "num"; continue
            }
            if (x === "!") {
                // a postfix operator: it binds tighter than + and -, looser than ^
                while (ops.length && ops[ops.length - 1] !== "(" && hasOwn(prec, ops[ops.length - 1]) && prec[ops[ops.length - 1]] >= 2)
                    out.push(ops.pop())
                out.push("fact"); prev = "num"; continue
            }
            if (hasOwn(prec, x)) {
                // a minus right after an operator, a bracket or nothing is a sign, not a subtraction
                if (x === "-" && (prev === "" || prev === "op" || prev === "(" || prev === "fn")) { ops.push("neg"); prev = "op"; continue }
                while (ops.length && hasOwn(prec, ops[ops.length - 1]) && prec[ops[ops.length - 1]] >= prec[x] && !(x === "^" && ops[ops.length - 1] === "^"))
                    out.push(ops.pop())
                ops.push(x); prev = "op"; continue
            }
            throw new Error("token")
        }
        while (ops.length) { const o = ops.pop(); if (o === "(") throw new Error("bracket"); out.push(o) }
        const st = []
        for (const x of out) {
            if (typeof x === "number") { st.push(x); continue }
            if (hasOwn(funcs, x)) { if (!st.length) throw new Error("token"); const a = st.pop(); const r = funcs[x](a); if (!isFinite(r) || isNaN(r)) throw new Error("math"); st.push(r); continue }
            if (x === "neg") { if (!st.length) throw new Error("token"); st.push(-st.pop()); continue }
            if (st.length < 2) throw new Error("token")
            const b = st.pop(), a = st.pop()
            let r
            if (x === "+") r = a + b
            else if (x === "-") r = a - b
            else if (x === "*") r = a * b
            else if (x === "/") { if (b === 0) throw new Error("zero"); r = a / b }
            else if (x === "%") { if (b === 0) throw new Error("zero"); r = a % b }
            else if (x === "^") r = Math.pow(a, b)
            else throw new Error("token")
            if (!isFinite(r) || isNaN(r)) throw new Error("math")
            st.push(r)
        }
        if (st.length !== 1) throw new Error("token")
        return st[0]
    }
    function show(n) {
        // 1/3 is 0.3333333333333333; 12 digits is what a calculator shows
        if (Math.abs(n) >= 1e15 || (n !== 0 && Math.abs(n) < 1e-9)) return n.toExponential(9).replace(/e\+?/, "e")
        const s = String(Math.round(n * 1e12) / 1e12)
        return s
    }
    function toBase(n) {
        // the sign stays: -10 in hex is -A, not A
        const sg = n < 0 ? "-" : ""
        const v = Math.trunc(Math.abs(n))
        if (base === 16) return sg + v.toString(16).toUpperCase()
        if (base === 8) return sg + v.toString(8)
        if (base === 2) return sg + v.toString(2)
        return sg + String(v)
    }

    // ---------------------------------------------------------------- the keys
    function press(k) {
        error = false
        // C clears what you typed, as GNOME's does: the history is what "=" put there, and Clear history empties it
        // (a press of C that wiped it made the menu look broken)
        if (k === "C") { expr = ""; result = "0"; shown = "0"; num = null; evaluated = false; return }
        if (k === "CE") { expr = ""; shown = "0"; evaluated = false; return }
        if (k === "back") { expr = expr.substring(0, Math.max(0, expr.length - 1)); shown = expr === "" ? "0" : expr; evaluated = false; return }
        if (k === "=") {
            // after "=" the expression is the answer (evaluated): pressing it again changes nothing, as in GNOME's,
            // and used to add "5 = 5" to the history every time
            if (expr === "" || evaluated) return
            // one sum in the history, however it is typed: "1+2=" and then "1+2" again are the same line
            const line = expr.replace(/\s+/g, "")
            try {
                const r = evaluate(expr)
                num = r
                const text = mode === "programming" ? toBase(r) : show(r)
                // what the list shows is what you read (2 × 3), what the maths takes back is what it typed
                history = [{ e: pretty(line), r: text, x: line }].concat(history.filter(function(h) { return h.e !== pretty(line) })).slice(0, 30)
                remember()
                result = text
                shown = text
                evaluated = true
            } catch (e) {
                error = true
                result = Tr.t(e.message === "zero" ? "Cannot divide by zero" : "Error")
                shown = result
            }
            return
        }
        if (k === "+/-") {
            if (evaluated) { expr = result; evaluated = false }
            if (/^-?\d*\.?\d*$/.test(expr) && expr !== "") expr = expr[0] === "-" ? expr.substring(1) : "-" + expr
            else expr = "-(" + expr + ")"
            shown = expr; return
        }
        if (Object.prototype.hasOwnProperty.call(fnKeys, k)) { expr += fnKeys[k]; shown = expr; evaluated = false; return }
        if (k === "hex" || k === "dec" || k === "oct" || k === "bin") {
            base = ({ hex: 16, dec: 10, oct: 8, bin: 2 })[k]
            // the answer is re-shown in the new base, from the number it was, not from its old text
            if (!error && num !== null) { result = toBase(num); shown = result }
            return
        }
        // a digit or an operator after "=" starts from the answer
        if (evaluated) {
            // a digit after "=" starts a new number; an operator works on the answer
            expr = /^[0-9.]$/.test(k) ? "" : result
            evaluated = false
        }
        if (/^[0-9a-fA-F]$/.test(k) && mode === "programming") {
            // only the digits the base has
            const ok = base === 16 ? true : (base === 10 ? /[0-9]/.test(k) : (base === 8 ? /[0-7]/.test(k) : /[01]/.test(k)))
            if (!ok) return
        }
        expr += k
        shown = expr
    }

    function key(k) {
        // the pad and the keyboard end up in the same place
        if (k === "Enter") { press("="); return }
        if (k === "Escape") { press("C"); return }
        if (k === "Backspace") { press("back"); return }
        press(k)
    }

    // ---------------------------------------------------------------- the pads
    // GNOME Calculator's pads, row for row: Basic 4×5, Advanced 5×6 (the functions on their own row above), and
    // Programming 5×6 with the digits in hex on the bottom rows
    readonly property var pads: ({
        basic: [["C", "CE", "%", "/"], ["7", "8", "9", "*"], ["4", "5", "6", "-"], ["1", "2", "3", "+"], ["+/-", "0", ".", "="]],
        advanced: [["sqrt", "pi", "e", "!", "log"], ["C", "CE", "%", "/", "^"],
                   ["7", "8", "9", "*", "ln"], ["4", "5", "6", "-", "sin"],
                   ["1", "2", "3", "+", "cos"], ["+/-", "0", ".", "=", "tan"]],
        programming: [["C", "CE", "(", ")", "/"], ["7", "8", "9", "back", "*"], ["4", "5", "6", "+/-", "-"],
                      ["1", "2", "3", "hex", "+"], ["0", "A", "B", "C", "="], ["D", "E", "F", "bin", "dec"]]
    })
    // the keys laid out flat, row by row: a Grid takes one item per cell, so a list of rows showed a row as one key
    function padKeys(m) {
        const rows = pads[m] || pads.basic
        let out = []
        for (let r = 0; r < rows.length; r++) out = out.concat(rows[r])
        return out
    }
    readonly property int cols: mode === "basic" ? 4 : 5

    readonly property var labels: ({ "%": "%", "/": "÷", "*": "×", "-": "−", "+": "+", "=": "=", "+/-": "±", "back": "⌫",
                                     "sqrt": "√", "^": "xʸ", "!": "n!", "pi": "π", "hex": "HEX", "dec": "DEC", "oct": "OCT",
                                     "bin": "BIN", "sin": "sin", "cos": "cos", "tan": "tan", "log": "log", "ln": "ln" })
    // the keys the pad sends as one token: "!" was typed as "fact" and never evaluated, √ π e as nothing at all
    readonly property var fnKeys: ({ "sqrt": "sqrt(", "sin": "sin(", "cos": "cos(", "tan": "tan(", "log": "log(", "ln": "ln(",
                                     "!": "!", "pi": "pi", "e": "e" })
    // what you read: a sum is "2 × 3", not "2*3", and √ ( π come out as they look on the pad. The maths keeps * / sqrt
    function pretty(s) {
        return String(s).replace(/\*/g, "×").replace(/\//g, "÷").replace(/sqrt\(/g, "√(")
            .replace(/\bpi\b/g, "π").replace(/(?<![A-Za-z])e(?![A-Za-z])/g, "e")
    }

    // ---------------------------------------------------------------- the window
    Rectangle {
        id: body
        anchors.fill: parent
        radius: Theme.sq ? 0 : Theme.rL
        // the same glass as Files (its own setting, Settings > Applications > Calculator): the window is clear
        color: calc.glass(Theme.surfaceLow)
        border.width: 1
        border.color: Theme.alpha("#ffffff", 0.06)

        Item {
            id: inside
            anchors.fill: parent
            anchors.margins: 18
            // the top block keeps its height; the keypad takes what is left, so the keys grow with the window
            readonly property int topH: header.height + 12 + screen.height + 12

            // the mode switch, like GNOME's header
            Row {
                id: header
                width: parent.width
                height: 36
                spacing: 10
                Seg {
                    anchors.verticalCenter: parent.verticalCenter
                    // short, like GNOME's title: the window is narrow
                    options: [{ key: "basic", text: Tr.t("Basic") }, { key: "advanced", text: Tr.t("Adv.") }, { key: "programming", text: Tr.t("Prog.") }]
                    value: calc.mode
                    onPicked: function(k) { calc.mode = k; if (k !== "programming") calc.base = 10 }
                }
                // the history: a list in the window, under the pad (GNOME Calculator's History mode). It was a menu,
                // and a menu needs a click outside itself to close: in a small window that covered the keys, so it
                // read as "the history cannot be seen"
                IconBtn { id: histBtn; anchors.verticalCenter: parent.verticalCenter; icon: "history"
                    tip: Tr.t("History"); toggled: calc.showHistory
                    onClicked: { calc.showHistory = !calc.showHistory; if (!calc.showHistory) calc.forceActiveFocus() } }
            }

            // the expression and the answer
            Rectangle {
                id: screen
                y: header.height + 12
                width: parent.width
                height: 116
                radius: Theme.sq ? 0 : Theme.rM
                color: Theme.alpha(Theme.surface, 0.6)
                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 4
                    T { width: parent.width; horizontalAlignment: Text.AlignRight; role: "body"; color: Theme.inkVar
                        elide: Text.ElideLeft; maximumLineCount: 1
                        text: calc.expr === "" ? " " : calc.pretty(calc.expr) }
                    T { width: parent.width; horizontalAlignment: Text.AlignRight; role: "headline"; color: calc.error ? Theme.error : Theme.ink
                        elide: Text.ElideLeft; maximumLineCount: 1; font.pixelSize: 34
                        text: calc.shown === "" ? "0" : calc.shown }
                }
            }

            // the pad: square keys (GNOME's shape), the biggest that fit the window, in the middle of what is left
            // under the screen. The keys are made once (padKeys), not by a Repeater over a computed property: a model
            // that is a function call is re-made whenever the window resizes, and the keys went with it
            Grid {
                id: pad
                readonly property var keys: calc.padKeys(calc.mode)
                readonly property int rows: keys.length / calc.cols
                readonly property real availW: inside.width - (calc.cols - 1) * spacing
                readonly property real availH: inside.height - inside.topH - (rows - 1) * spacing
                readonly property real keySize: Math.max(20, Math.min(availW / calc.cols, availH / rows))
                width: calc.cols * keySize + (calc.cols - 1) * spacing
                height: rows * keySize + (rows - 1) * spacing
                x: Math.round((inside.width - width) / 2)
                y: inside.topH + Math.round(Math.max(0, inside.height - inside.topH - height) / 2)
                columns: calc.cols
                spacing: 8
                Repeater {
                    model: pad.keys
                    delegate: Rectangle {
                        required property string modelData
                        width: pad.keySize
                        height: pad.keySize
                        radius: Theme.sq ? 0 : (ma.pressed ? 12 : Theme.rS)
                        color: modelData === "=" ? Theme.primary : (["C", "CE", "back"].indexOf(modelData) >= 0 ? Theme.secondaryContainer
                                 : (["+", "-", "*", "/", "%", "^"].indexOf(modelData) >= 0 ? Theme.secondaryContainer : Theme.surfaceC))
                        Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        T { anchors.centerIn: parent; role: "headline"; text: calc.labels[modelData] || modelData
                            color: modelData === "=" ? Theme.inkPrimary : Theme.ink }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: calc.press(modelData) }
                    }
                }
            }

            // the history: what "=" worked out, newest first; a click puts the answer back. Drawn over the pad rather
            // than pushing it away (the pad jumping was why it had become a menu), in the same glass as the app
            Rectangle {
                id: hist
                anchors.fill: parent
                visible: opacity > 0.01
                opacity: calc.showHistory ? 1 : 0
                radius: Theme.sq ? 0 : Theme.rM
                // frosted like Files' right-click menu (the overlay's Frosted): the still is taken the moment it
                // opens, before this card is drawn over it, so the pad and the keys are what blurs
                color: calc.menuBlur && calc.shot ? Theme.alpha(Theme.surfaceHigh, 0.35) : calc.glass(Theme.surfaceLow)
                border.width: 1
                border.color: Theme.alpha("#ffffff", 0.06)
                Behavior on opacity { NumberAnimation { duration: Theme.d(calc.showHistory ? 160 : 120) } }
                // behind the list, not over it (a child is drawn after its parent's background, before the rest)
                Loader {
                    anchors.fill: parent
                    z: -1
                    active: calc.menuBlur && calc.shot !== null
                    sourceComponent: Component {
                        Frosted {
                            from: calc.shot
                            area: Qt.rect(hist.x, hist.y, hist.width, hist.height)
                            amount: calc.menuBlurAmount
                            tint: 0.6 - 0.2 * calc.menuBlurAmount
                            rad: Theme.sq ? 0 : Theme.rM
                        }
                    }
                    onLoaded: item.refresh()
                }
                Row {
                    id: histHead
                    x: 14; y: 10
                    height: 32
                    spacing: 8
                    T { anchors.verticalCenter: parent.verticalCenter; role: "title"; text: Tr.t("History") }
                    Item { width: 1; height: 1 }
                }
                IconBtn { anchors.right: parent.right; anchors.rightMargin: 10; anchors.top: parent.top; anchors.topMargin: 8
                    z: 2; icon: "delete"; tip: Tr.t("Clear history"); enabledBtn: calc.history.length > 0
                    onClicked: calc.clearHistory() }
                ListView {
                    id: histList
                    anchors.left: parent.left; anchors.right: parent.right
                    anchors.top: histHead.bottom; anchors.bottom: parent.bottom
                    anchors.margins: 10
                    clip: true
                    spacing: 2
                    model: calc.history
                    delegate: Rectangle {
                        id: hrow
                        required property var modelData
                        width: histList.width
                        height: 40
                        radius: Theme.sq ? 0 : Theme.rS
                        color: Theme.ink
                        opacity: hm.pressed ? 0.14 : (hm.containsMouse ? 0.08 : 0)
                        T { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * 0.5; elide: Text.ElideLeft; maximumLineCount: 1; role: "small"
                            color: Theme.inkVar; text: hrow.modelData.e }
                        T { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * 0.45; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft
                            maximumLineCount: 1; role: "body"; color: Theme.ink; text: "= " + hrow.modelData.r }
                        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { calc.pickHistory(hrow.modelData.x || hrow.modelData.e); calc.showHistory = false; calc.forceActiveFocus() } }
                    }
                }
                // an empty history says so, instead of a blank card
                T { anchors.centerIn: parent; visible: calc.history.length === 0; color: Theme.inkVar
                    text: Tr.t("Nothing worked out yet") }
            }
        }
    }

    property bool showHistory: false
    // the still of this window the overlay frosts with (shell.qml hands it to Overlay.shot; it is this scene)
    property var shot: null
    function pickHistory(r) { expr = r; shown = r; result = r; evaluated = false }
    function clearHistory() { history = []; remember() }
    // the menus frost like Files' (the overlay in shell.qml takes the still of this scene): its own glass and the
    // same setting name, so Settings > Calculator can turn it off the way Files' does
    property bool menuBlur: true
    property real menuBlurAmount: 0.85

    // the keyboard: what a calculator takes
    Keys.onPressed: function(k) {
        const c = k.text
        if (k.key === Qt.Key_Return || k.key === Qt.Key_Enter) { calc.key("Enter"); k.accepted = true; return }
        // ESC: a GNOME calculator clears what you typed; empty, it closes the window like the shell's other ones
        if (k.key === Qt.Key_Escape) {
            if (calc.expr !== "") { calc.key("Escape") } else { Qt.quit() }
            k.accepted = true; return
        }
        if (k.key === Qt.Key_Backspace) { calc.key("Backspace"); k.accepted = true; return }
        // a key that makes a character is a key of the keypad (the character itself, so a keyboard layout gives its own)
        if (/^[0-9.+\-*/%()^]$/.test(c) || (calc.mode === "programming" && /^[a-fA-F]$/.test(c))) { calc.key(c); k.accepted = true }
    }
}
