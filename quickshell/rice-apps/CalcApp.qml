import Quickshell
import Quickshell.Io
import QtQuick

// Calculator: GNOME Calculator's shape — the expression on top, the answer under it, a keypad and a mode
// switch (Basic, Advanced, Programming) — in the apps' design (Theme, Btn, Seg, the same glass as Files).
// The maths is here, not in the helper: a key press is one token and one number on a stack.
Item {
    id: calc
    objectName: "app"
    readonly property string title: Tr.t("Calculator")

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

    // the history lives in the app's own store (~/.config/rice/apps/calc.json, rice-apps-helper prefs calc set):
    // GNOME Calculator keeps it across launches, and a calculator that forgets what you worked out is half a calculator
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
    function remember() {
        // written after the window is up (the store is read on load): the last 30 answers
        if (!prefsLoaded) return
        Quickshell.execDetached(["rice-apps-helper", "prefs", "calc", "set", JSON.stringify({ history: history.slice(0, 30) })])
    }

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
        if (k === "C") { expr = ""; result = "0"; shown = "0"; num = null; evaluated = false; return }
        if (k === "CE") { expr = ""; shown = "0"; evaluated = false; return }
        if (k === "back") { expr = expr.substring(0, Math.max(0, expr.length - 1)); shown = expr === "" ? "0" : expr; evaluated = false; return }
        if (k === "=") {
            if (expr === "") return
            try {
                const r = evaluate(expr)
                num = r
                const text = mode === "programming" ? toBase(r) : show(r)
                history = [{ e: expr, r: text }].concat(history).slice(0, 30)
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
    readonly property var labels: ({ "%": "%", "/": "÷", "*": "×", "-": "−", "+": "+", "=": "=", "+/-": "±", "back": "⌫",
                                     "sqrt": "√", "^": "xʸ", "!": "n!", "pi": "π", "hex": "HEX", "dec": "DEC", "oct": "OCT",
                                     "bin": "BIN", "sin": "sin", "cos": "cos", "tan": "tan", "log": "log", "ln": "ln" })
    // the keys the pad sends as one token: "!" was typed as "fact" and never evaluated, √ π e as nothing at all
    readonly property var fnKeys: ({ "sqrt": "sqrt(", "sin": "sin(", "cos": "cos(", "tan": "tan(", "log": "log(", "ln": "ln(",
                                     "!": "!", "pi": "pi", "e": "e" })

    // ---------------------------------------------------------------- the window
    Rectangle {
        id: body
        anchors.fill: parent
        radius: Theme.sq ? 0 : Theme.rL
        // the same glass as Files (its own setting, Settings > Applications > Calculator): the window is clear
        color: calc.glass(Theme.surfaceLow)
        border.width: 1
        border.color: Theme.alpha("#ffffff", 0.06)

        Column {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // the mode switch, like GNOME's header
            Row {
                width: parent.width
                spacing: 10
                Seg {
                    anchors.verticalCenter: parent.verticalCenter
                    // short, like GNOME's title: the window is narrow
                    options: [{ key: "basic", text: Tr.t("Basic") }, { key: "advanced", text: Tr.t("Adv.") }, { key: "programming", text: Tr.t("Prog.") }]
                    value: calc.mode
                    onPicked: function(k) { calc.mode = k; if (k !== "programming") calc.base = 10 }
                }
                Btn { anchors.verticalCenter: parent.verticalCenter; kind: "text"; icon: "history"; text: Tr.t("History")
                    enabledBtn: calc.history.length > 0
                    onClicked: calc.showHistory = !calc.showHistory }
            }

            // the expression and the answer
            Rectangle {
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
                        text: calc.expr === "" ? " " : calc.expr }
                    T { width: parent.width; horizontalAlignment: Text.AlignRight; role: "headline"; color: calc.error ? Theme.error : Theme.ink
                        elide: Text.ElideLeft; maximumLineCount: 1; font.pixelSize: 34
                        text: calc.shown === "" ? "0" : calc.shown }
                }
            }

            // the pad: square keys (GNOME's shape), the newest row at the bottom. The window is fixed and its rows do not
            // make it taller (a Column does not clip), so the keys are sized to what is left: a key wider than its room
            // pushed the last row (and "=") under the edge. The basic pad is 4 columns (GNOME's), so its keys can be
            // bigger; the height is counted from the rows, not a guess at the header's height
            Grid {
                id: padGrid
                readonly property var pad: calc.mode === "basic" ? calc.pads.basic : calc.pads[calc.mode]
                readonly property int cols: calc.mode === "basic" ? 4 : 5
                readonly property int rows: pad.length / cols
                width: parent.width
                height: rows * keySize + (rows - 1) * spacing
                visible: !calc.showHistory
                columns: cols
                spacing: 8
                readonly property real keySize: Math.max(24, Math.min(64, (width - (columns - 1) * spacing) / columns,
                    (calc.height - 310 - (rows - 1) * spacing) / rows))
                // the keys, placed by hand: a Grid lays its children out by their index, and the pad is a list of rows
                // (a list of keys) — one item per row, so every row came out as one key with the row's text joined
                Repeater {
                    model: pad.length
                    delegate: Rectangle {
                        required property int index
                        readonly property string key: padGrid.pad[index]
                        x: (index % padGrid.cols) * (padGrid.keySize + padGrid.spacing)
                        y: Math.floor(index / padGrid.cols) * (padGrid.keySize + padGrid.spacing)
                        width: padGrid.keySize
                        height: padGrid.keySize
                        radius: Theme.sq ? 0 : (ma.pressed ? 12 : Theme.rS)
                        color: key === "=" ? Theme.primary : (["C", "CE", "back"].indexOf(key) >= 0 ? Theme.secondaryContainer
                                 : (["+", "-", "*", "/", "%", "^"].indexOf(key) >= 0 ? Theme.secondaryContainer : Theme.surfaceC))
                        Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        T { anchors.centerIn: parent; role: "headline"; text: calc.labels[key] || key
                            color: key === "=" ? Theme.inkPrimary : Theme.ink }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: calc.press(key) }
                    }
                }
            }

            // the history, GNOME's way: what you worked out, one touch puts the answer back. It takes what the pad
            // leaves (a ListView, so 30 answers do not push it out of the window), and scrolls
            ListView {
                id: hist
                visible: calc.showHistory
                width: parent.width
                // the pad is what the window's height was counted for: the history takes its room (the pad goes, it
                // used to stay and the history landed under the edge)
                height: calc.showHistory ? Math.max(0, parent.height - 110) : 0
                clip: true
                spacing: 2
                model: calc.history
                boundsBehavior: Flickable.StopAtBounds
                T { visible: calc.history.length === 0; anchors.centerIn: parent; color: Theme.inkDim
                    text: Tr.t("Nothing worked out yet") }
                delegate: Rectangle {
                        required property var modelData
                        width: parent.width; height: 34; radius: Theme.sq ? 0 : Theme.rXS
                        color: hm.containsMouse ? Theme.surfaceHigh : "transparent"
                        T { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * 0.6; elide: Text.ElideRight; color: Theme.inkVar; text: modelData.e }
                        T { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * 0.35; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; text: modelData.r }
                        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { calc.expr = modelData.r; calc.shown = modelData.r; calc.result = modelData.r
                                calc.evaluated = false; calc.showHistory = false } }
                }
            }
        }
    }
    property bool showHistory: false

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
