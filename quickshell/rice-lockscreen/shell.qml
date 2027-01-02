// V9.2.1: every window keeps a sheet for small pictures as big as the screen (32 MB on a 4K one), nearly empty: 2 MB do
//@ pragma Env QSG_ATLAS_WIDTH=1024
//@ pragma Env QSG_ATLAS_HEIGHT=512
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import "Skins.js" as Skins

// The lock screen of DarkShadow's Shell (Settings > Lock & login), started by `rice-lock now`.
// It locks the session with the Wayland session-lock protocol (so nothing can be seen or clicked behind it) and
// checks your password with PAM (the same rules hyprlock uses). rice-lock watches it: if it does not lock within a
// few seconds, or quits without unlocking, hyprlock takes over, so you can never be locked out.
// RICE_LOCK_PREVIEW=1 shows it in a normal full-screen window (Settings > Preview): Esc closes it.
// The shared parts (Look, Fonts, Blob, WavyLine ...) are copied here from rice-desktop by rice-lock.
ShellRoot {
    id: lockShell
    // the views reach this through LockCtx (an id or a property passed into the lock window was not always seen)
    Component.onCompleted: { LockCtx.root = lockShell; colors(); looks(Quickshell.env("RICE_LOCK_LOOK") || "") }
    readonly property bool preview: Quickshell.env("RICE_LOCK_PREVIEW") === "1"
    readonly property string home: Quickshell.env("HOME")

    // ---------- settings (rice-lock state) ----------
    // V10.01: rice-lock hands them over as it starts this, so the first picture knows what it is; asked for when it did not
    property var cfg: { try { return JSON.parse(Quickshell.env("RICE_LOCK_STATE") || "") } catch (e) { return {} } }
    property bool ready: cfg.style !== undefined
    function colors() { if (/^#[0-9a-fA-F]{6}$/.test(cfg.accent || "")) { Look.accent = cfg.accent; Look.seed = cfg.accent } }
    function v(k, d) { return cfg[k] !== undefined ? cfg[k] : d }
    Process {
        running: !Quickshell.env("RICE_LOCK_STATE")
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-lock\" state 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: {
            try { lockShell.cfg = JSON.parse(text) } catch (e) { lockShell.cfg = {} }
            lockShell.colors()
            lockShell.ready = true
        } }
    }
    // your shape and wavy progress (Settings > Appearance)
    function looks(text) {
            let j = {}
            try { j = text.trim() !== "" ? JSON.parse(text) : {} } catch (e) { j = {} }
            Look.wavy = j.wavy !== false
            Look.skinWall = j.skinWall === true; Look.skin = Skins.known(j.skin)
            if (typeof j.accentShape === "string" && j.accentShape !== "") Look.shape = j.accentShape
            Look.waveThick = j.progressThick !== undefined ? Math.max(2, Math.min(8, Number(j.progressThick))) : 4
    }
    Process {
        running: !Quickshell.env("RICE_LOCK_LOOK")
        command: ["bash", "-c", "cat \"$HOME/.config/rice/settings-app.json\" 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: lockShell.looks(text) }
    }

    // ---------- the password (shared by every screen) ----------
    property string pass: ""
    property string pending: ""
    property string phase: "idle"            // idle | checking | wrong | done
    property string msg: ""
    property int tries: 0
    // rice-lock test: a real lock that unlocks itself after 30 seconds (to try the keyboard without risk)
    readonly property bool testMode: Quickshell.env("RICE_LOCK_TEST") === "1"
    property int testLeft: 30
    Timer {
        running: lockShell.testMode && lock.secure && lockShell.phase !== "done"
        interval: 1000; repeat: true
        onTriggered: { lockShell.testLeft--; if (lockShell.testLeft <= 0) { console.log("[lock] test over: unlocking"); lockShell.phase = "done"; lockShell.unlock() } }
    }
    // the keyboard never came: quit WITHOUT unlocking (the session stays locked) and rice-lock starts hyprlock
    function fallback() {
        console.warn("[lock] switching to hyprlock (the keyboard did not reach the lock screen)")
        fbP.running = true
    }
    Process {
        id: fbP
        command: ["bash", "-c", "mkdir -p \"$HOME/.cache/rice\"; touch \"$HOME/.cache/rice/lock-fallback\""]
        onExited: Qt.exit(3)
    }
    property int secureTick: 0
    function submit() {
        if (phase === "checking" || phase === "done" || pass === "" || waitT.running) return
        pending = pass
        phase = "checking"; msg = ""
        if (pam.active && pam.responseRequired) { pam.respond(pending); pending = ""; return }
        if (pam.active) return                 // it asks for the password in a moment (onResponseRequiredChanged)
        console.log("[lock] checking the password with PAM:", pam.config)
        if (!pam.start()) {
            console.warn("[lock] PAM did not start (" + pam.config + ")")
            fail(Tr.t("Could not check the password (PAM did not start)"))
        }
    }
    function fail(text) {
        tries++
        // 1, 2, 4 ... 30 s between tries: a keyboard cannot guess passwords quickly through PAM
        wait = Math.min(30, Math.pow(2, Math.min(tries - 1, 5)))
        waitT.restart()
        phase = "wrong"
        msg = text
        pass = ""; pending = ""
        wrongT.restart()
    }
    PamContext {
        id: pam
        // hyprlock's PAM file when it is there (it is set up for exactly this), else the login rules
        config: lockShell.cfg.pam || "login"
        onResponseRequiredChanged: if (responseRequired && lockShell.pending !== "") { respond(lockShell.pending); lockShell.pending = "" }
        onPamMessage: {
            console.log("[lock] PAM says:", message, messageIsError ? "(error)" : "")
            if (messageIsError) lockShell.msg = message
        }
        onError: function(e) { console.warn("[lock] PAM error", e); lockShell.msg = Tr.t("Could not check the password") }
        onCompleted: function(result) {
            console.log("[lock] PAM finished:", result === PamResult.Success ? "right password" : "result " + result)
            if (lockShell.phase !== "checking") return      // the attempt was given up (checkT): its result is old
            if (result === PamResult.Success) { lockShell.phase = "done"; lockShell.pending = ""; if (fpam.active) fpam.abort(); if (facePam.active) facePam.abort(); lockShell.unlock(); return }
            lockShell.fail(lockShell.msg !== "" ? lockShell.msg : (result === PamResult.MaxTries ? Tr.t("Too many tries, wait a moment") : Tr.t("That is not the password")))
        }
    }
    // ---------- V5.03: the finger (Settings > Lock & login > Fingerprint; rice-lock wrote the PAM file) ----------
    // A second, separate PAM check that waits for a finger the whole time the screen is locked, next to the
    // password: whichever is right first unlocks. A finger that is not recognized tries again (a few times).
    readonly property bool fpOn: !preview && cfg.fingerprint === true && cfg.fp_ok === true && (cfg.fp_dir || "") !== ""
    property string fp: "off"               // off | waiting | wrong
    property int fpTries: 0
    property real fpSince: 0
    PamContext {
        id: fpam
        configDirectory: lockShell.cfg.fp_dir || "/etc/pam.d"
        config: "fprint"
        onCompleted: function(result) {
            console.log("[lock] fingerprint:", result === PamResult.Success ? "recognized" : "result " + result)
            if (lockShell.phase === "done") return
            if (result === PamResult.Success) {
                lockShell.fp = "off"; lockShell.phase = "done"; lockShell.pass = ""; if (facePam.active) facePam.abort(); lockShell.unlock(); return
            }
            // nobody touched it for its whole wait (pam_fprintd gives up after 30 s): just wait again, quietly
            if (Date.now() - lockShell.fpSince > 25000) { lockShell.fp = "waiting"; fpRetry.restart(); return }
            lockShell.fpTries++
            lockShell.fp = "wrong"
            if (lockShell.fpTries < 6) fpRetry.restart()
            else { lockShell.fp = "off"; lockShell.msg = Tr.t("Use your password (the finger was not recognized)") }
        }
        onError: function(e) { console.warn("[lock] fingerprint PAM error", e); lockShell.fp = "off" }
    }
    Timer { id: fpRetry; interval: 900; onTriggered: lockShell.fpStart() }
    function fpStart() {
        if (!fpOn || phase === "done" || fpam.active) return
        fpSince = Date.now()
        if (fpam.start()) fp = "waiting"
        else { console.warn("[lock] the fingerprint check did not start"); fp = "off" }
    }
    onFpOnChanged: if (fpOn) Qt.callLater(fpStart)
    // ---------- V9.1.8: your face (Howdy). A third check of its own. It only looks after a key or a click, and not in the first
    // seconds: else the screen would open again at once while you still sit in front of it ----------
    readonly property bool faceOn: !preview && cfg.face === true && cfg.face_ok === true && (cfg.fp_dir || "") !== ""
    property string fc: "off"               // off | looking | wrong
    property int fcTries: 0
    property real lockedAt: Date.now()
    PamContext {
        id: facePam
        configDirectory: lockShell.cfg.fp_dir || "/etc/pam.d"
        config: "face"
        onCompleted: function(result) {
            console.log("[lock] face:", result === PamResult.Success ? "recognized" : "result " + result)
            if (lockShell.phase === "done") return
            if (result === PamResult.Success) { lockShell.fc = "off"; lockShell.phase = "done"; lockShell.pass = ""; if (fpam.active) fpam.abort(); lockShell.unlock(); return }
            lockShell.fcTries++; lockShell.fc = "wrong"; fcCalm.restart()
        }
        // (a module that asks for something: this check has no answer, the password field is there for that)
        onResponseRequiredChanged: if (responseRequired) abort()
        onError: function(e) { console.warn("[lock] face PAM error", e); lockShell.fc = "off" }
    }
    Timer { id: fcCalm; interval: 2500; onTriggered: if (lockShell.fc === "wrong") lockShell.fc = "off" }
    Timer { interval: 12000; running: lockShell.fc === "looking"; onTriggered: { if (facePam.active) facePam.abort(); lockShell.fc = "off" } }
    function faceLook() {
        if (!faceOn || fc !== "off" || phase === "done" || facePam.active || fcTries >= 5 || Date.now() - lockedAt < 3000) return
        if (facePam.start()) fc = "looking"
    }
    // after a wake from sleep the reader may need a new ask: a click or a key brings it back
    function fpAgain() { faceLook(); if (fpOn && fp === "off" && fpTries < 6 && phase !== "done") fpStart() }

    property int wait: 0                     // seconds left before the next try
    Timer { id: waitT; interval: 1000; repeat: true
            onTriggered: { lockShell.wait--; if (lockShell.wait <= 0) stop() } }
    // a PAM stack that never asks and never finishes (a hung module, a second factor this screen cannot answer)
    // would leave the field read-only forever: give up after 20 s and take the keyboard back
    Timer { id: checkT; interval: 20000; running: lockShell.phase === "checking"
            onTriggered: {
                console.warn("[lock] PAM did not answer; the attempt was dropped")
                if (pam.active) pam.abort()
                lockShell.phase = "idle"; lockShell.pending = ""; lockShell.pass = ""
                lockShell.msg = Tr.t("Could not check the password (PAM did not answer)")
            } }
    Timer { id: wrongT; interval: 2600; onTriggered: if (lockShell.phase === "wrong") { lockShell.phase = "idle"; lockShell.msg = lockShell.wait > 0 ? Tr.t("Wait") + " " + lockShell.wait + " s" : "" } }

    // ---------- locking and unlocking ----------
    property real out: 0                     // 0 shown .. 1 gone (the way out after the right password)
    NumberAnimation { id: outA; target: lockShell; property: "out"; to: 1; duration: 400; easing.type: Easing.InOutCubic
        onFinished: { lock.locked = false; quitT.restart() } }
    // (the word takes a moment to get there: it goes ahead, so the desktop opens as the lock leaves and not half a second later)
    Timer { id: goT; interval: 250; onTriggered: if (!lockShell.preview) lockShell.say("go") }
    Timer { id: quitT; interval: 150; onTriggered: { Quickshell.execDetached(["rm", "-f", lockShell.home + "/.cache/rice/lock-active"]); Qt.quit() } }
    function unlock() { outA.restart(); goT.restart() }
    // V9.1.2: the desktop gets ready behind the lock screen, and opens when it goes (rice-desktop/Arrive.qml)
    function say(w) { Quickshell.execDetached(["bash", "-c", "printf '%s %s\\n' \"$(date +%s.%N)\" \"$1\" > \"$HOME/.cache/rice/arrive\"", "_", w]) }
    // tells rice-lock that the screen is really locked (the compositor confirmed it)
    function tellLocked() { Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/.cache/rice\"; echo $PPID > \"$HOME/.cache/rice/lock-active\""]) }

    WlSessionLock {
        id: lock
        locked: !lockShell.preview
        onSecureChanged: { console.log("[lock] the compositor locked the session:", secure); if (secure) { lockShell.lockedAt = Date.now(); lockShell.tellLocked(); lockShell.say("lock"); lockShell.secureTick++ } }
        WlSessionLockSurface {
            color: "black"
            LockView { anchors.fill: parent; focus: true; scr: screen }
        }
    }

    // ---------- preview: the same thing in a window you can close ----------
    Variants {
        model: lockShell.preview ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "rice-lock-preview"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "black"
            LockView { anchors.fill: parent; focus: true; scr: modelData; isPreview: true }
        }
    }
}
