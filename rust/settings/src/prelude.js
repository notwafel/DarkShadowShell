(function(g) {
"use strict"
function enums(o, list) { for (const k in list) o[k] = list[k]; return o }
const align = { AlignLeft: 1, AlignRight: 2, AlignHCenter: 4, AlignJustify: 8, AlignTop: 32, AlignBottom: 64, AlignVCenter: 128, AlignCenter: 132, AlignBaseline: 256 }
const Q = g.Qt = enums({}, align)
enums(Q, { ArrowCursor: 0, UpArrowCursor: 1, CrossCursor: 2, WaitCursor: 3, IBeamCursor: 4, SizeVerCursor: 5, SizeHorCursor: 6, SizeBDiagCursor: 7, SizeFDiagCursor: 8, SizeAllCursor: 9, BlankCursor: 10, SplitVCursor: 11, SplitHCursor: 12, PointingHandCursor: 13, ForbiddenCursor: 14, WhatsThisCursor: 15, BusyCursor: 16, OpenHandCursor: 17, ClosedHandCursor: 18,
    IgnoreAction: 0, CopyAction: 1, MoveAction: 2, LinkAction: 4, MoveFocusReason: 0, NoButton: 0, LeftButton: 1, RightButton: 2, MiddleButton: 4, BackButton: 8, ForwardButton: 16, AllButtons: 0x7ffffff, NoModifier: 0, ShiftModifier: 0x02000000, ControlModifier: 0x04000000, AltModifier: 0x08000000, MetaModifier: 0x10000000, KeypadModifier: 0x20000000, OddEvenFill: 0, WindingFill: 1, Horizontal: 1, Vertical: 2, StrongFocus: 11, TabFocus: 1, LeftToRight: 0, RightToLeft: 1, ElideLeft: 0, ElideRight: 1, ElideMiddle: 2, ElideNone: 3, PlainText: 0, RichText: 1, AutoText: 2, LocaleDate: 1, ISODate: 1, ApplicationActive: 4,
    Key_Escape: 0x01000000, Key_Tab: 0x01000001, Key_Backtab: 0x01000002, Key_Backspace: 0x01000003, Key_Return: 0x01000004, Key_Enter: 0x01000005, Key_Insert: 0x01000006, Key_Delete: 0x01000007, Key_Pause: 0x01000008, Key_Print: 0x01000009, Key_SysReq: 0x0100000a, Key_Home: 0x01000010, Key_End: 0x01000011, Key_Left: 0x01000012, Key_Up: 0x01000013, Key_Right: 0x01000014, Key_Down: 0x01000015, Key_PageUp: 0x01000016, Key_PageDown: 0x01000017, Key_Shift: 0x01000020, Key_Control: 0x01000021, Key_Meta: 0x01000022, Key_Alt: 0x01000023, Key_CapsLock: 0x01000024, Key_NumLock: 0x01000025, Key_ScrollLock: 0x01000026, Key_Super_L: 0x01000053, Key_Super_R: 0x01000054, Key_Menu: 0x01000055, Key_AltGr: 0x01001103, Key_Space: 0x20, Key_Any: 0x20, Key_Exclam: 0x21, Key_QuoteDbl: 0x22, Key_NumberSign: 0x23, Key_Dollar: 0x24, Key_Percent: 0x25, Key_Ampersand: 0x26, Key_Apostrophe: 0x27, Key_ParenLeft: 0x28, Key_ParenRight: 0x29, Key_Asterisk: 0x2a, Key_Plus: 0x2b, Key_Comma: 0x2c, Key_Minus: 0x2d, Key_Period: 0x2e, Key_Slash: 0x2f, Key_Colon: 0x3a, Key_Semicolon: 0x3b, Key_Less: 0x3c, Key_Equal: 0x3d, Key_Greater: 0x3e, Key_Question: 0x3f, Key_At: 0x40, Key_BracketLeft: 0x5b, Key_Backslash: 0x5c, Key_BracketRight: 0x5d, Key_AsciiCircum: 0x5e, Key_Underscore: 0x5f, Key_QuoteLeft: 0x60, Key_BraceLeft: 0x7b, Key_Bar: 0x7c, Key_BraceRight: 0x7d, Key_AsciiTilde: 0x7e })
for (let i = 0; i < 26; i++) Q["Key_" + String.fromCharCode(65 + i)] = 65 + i
for (let i = 0; i < 10; i++) Q["Key_" + i] = 48 + i
for (let i = 1; i <= 24; i++) Q["Key_F" + i] = 0x0100002f + i
Q.point = (x, y) => ({ x: x || 0, y: y || 0 }); Q.size = (w, h) => ({ width: w || 0, height: h || 0 }); Q.rect = (x, y, w, h) => ({ x: x, y: y, width: w, height: h, left: x, top: y, right: x + w, bottom: y + h })
Q.vector2d = (x, y) => ({ x, y }); Q.vector3d = (x, y, z) => ({ x, y, z }); Q.vector4d = (x, y, z, w) => ({ x, y, z, w }); Q.font = o => Object.assign({ family: "", pixelSize: 13 }, o)
Q.binding = f => ({ __qmlBinding: f }); Q.callLater = __qt.later; Q.resolvedUrl = __qt.url; Q.fontFamilies = __qt.families; Q.createComponent = __qt.component; Q.createQmlObject = __qt.make; Q.quit = __qt.quit; Q.exit = __qt.quit
Q.rgba = __qt.rgba; Q.hsla = __qt.hsla; Q.hsva = __qt.hsva; Q.darker = (c, f) => __qt.shade(c, 1 / (f === undefined ? 2 : f)); Q.lighter = (c, f) => __qt.shade(c, f === undefined ? 1.5 : f); Q.tint = __qt.tint; Q.color = __qt.color; Q.alpha = __qt.alpha; Q.colorEqual = (a, b) => String(__qt.color(a)) === String(__qt.color(b)); Q.openUrlExternally = u => Quickshell.execDetached(["xdg-open", String(u)])
Q.locale = n => ({ name: n || __qt.lang(), toString() { return this.name } }); Q.platform = { os: "linux", pluginName: "wayland" }; Q.application = { state: 4, arguments: [], name: "", font: { family: "" } }; Q.uiLanguage = ""; Q.md5 = s => String(s)
const names = {}
function words(l) { const n = l && l.name ? l.name : typeof l === "string" ? l : "en_US"; return names[n] || (names[n] = __qt.words(n)) }
const two = v => (v < 10 ? "0" : "") + v
function put(d, f, l) {
    const w = words(l), h12 = /(^|[^a-z'])ap?($|[^a-z])|AP/i.test(f.replace(/'[^']*'/g, "")); let o = "", i = 0
    while (i < f.length) {
        const c = f[i]; if (c === "'") { const e = f.indexOf("'", i + 1); if (e === i + 1) { o += "'"; i += 2; continue } o += f.slice(i + 1, e < 0 ? f.length : e); i = e < 0 ? f.length : e + 1; continue }
        let n = 1; while (f[i + n] === c) n++; const H = d.getHours(), hh = h12 ? (H % 12 || 12) : H; let used = n
        switch (c) {
        case "d": used = Math.min(n, 4); o += used === 1 ? d.getDate() : used === 2 ? two(d.getDate()) : used === 3 ? w.ds[d.getDay()] : w.dl[d.getDay()]; break
        case "M": used = Math.min(n, 4); o += used === 1 ? d.getMonth() + 1 : used === 2 ? two(d.getMonth() + 1) : used === 3 ? w.ms[d.getMonth()] : (/d/.test(f.replace(/ddd+/g, "")) ? w.mf : w.ml)[d.getMonth()]; break
        case "y": if (n >= 4) { used = 4; o += d.getFullYear() } else if (n >= 2) { used = 2; o += two(d.getFullYear() % 100) } else o += "y"; break
        case "H": used = Math.min(n, 2); o += used === 2 ? two(H) : H; break
        case "h": used = Math.min(n, 2); o += used === 2 ? two(hh) : hh; break
        case "m": used = Math.min(n, 2); o += used === 2 ? two(d.getMinutes()) : d.getMinutes(); break
        case "s": used = Math.min(n, 2); o += used === 2 ? two(d.getSeconds()) : d.getSeconds(); break
        case "z": { used = Math.min(n, 3); const z = d.getMilliseconds(); o += used === 3 ? String(z).padStart(3, "0") : z; break }
        case "A": case "a": { const p = f[i + 1] === "p" || f[i + 1] === "P"; const t = H < 12 ? "AM" : "PM"; o += c === "A" ? t : t.toLowerCase(); used = p ? 2 : 1; break }
        default: o += c.repeat(n)
        }
        i += used
    }
    return o
}
const ds = "yyyy-MM-dd", ts = "HH:mm:ss"
Q.formatTime = (d, f) => d ? put(new Date(d), typeof f === "string" ? f : ts, "en_US") : ""; Q.formatDate = (d, f) => d ? put(new Date(d), typeof f === "string" ? f : ds, "en_US") : ""; Q.formatDateTime = (d, f) => d ? put(new Date(d), typeof f === "string" ? f : ds + " " + ts, "en_US") : ""
const D = Date.prototype
D.toLocaleDateString = function(l, f) { if (typeof l === "string" && f === undefined && !/^[a-z]{2,3}([-_]|$)/.test(l)) { f = l; l = "" } return put(this, typeof f === "string" ? f : "dddd, d MMMM yyyy", l) }
D.toLocaleTimeString = function(l, f) { return put(this, typeof f === "string" ? f : ts, l) }; D.toLocaleString = function(l, f) { return put(this, typeof f === "string" ? f : ds + " " + ts, l) }
Number.prototype.toLocaleString = function(l, f, p) { const w = words(l), v = this.valueOf(); let s = Math.abs(v).toFixed(p === undefined ? 2 : p).split("."); s[0] = s[0].replace(/\B(?=(\d{3})+(?!\d))/g, w.group); return (v < 0 ? "-" : "") + s.join(w.point) }
Object.defineProperty(String.prototype, "arg", { enumerable: false, configurable: true, writable: true, value: function(v) { const m = this.match(/%(\d+)/g); if (!m) return String(this); const n = Math.min(...m.map(x => +x.slice(1))); return this.split("%" + n).join(String(v)) } })
// words in the order of a dictionary: capital or not and accents count last; where an accent makes a letter of its own (Polish: l, \u0142, m) it does
const own = { pl: "\u0105\u0107\u0119\u0142\u0144\u00f3\u015b\u017a\u017c", cs: "\u010d\u0159\u0161\u017e", sv: "\u00e5\u00e4\u00f6", da: "\u00e6\u00f8\u00e5" }[__qt.lang().slice(0, 2)] || "", plain = { "\u0142": "l", "\u00f8": "o", "\u0111": "d", "\u00df": "ss", "\u00e6": "ae", "\u0153": "oe", "\u0131": "i" }, rank = {}
function rankOf(c) {
    if (rank[c] !== undefined) return rank[c]; const l = c.toLowerCase(), i = own.indexOf(l), b = plain[l] || l.normalize("NFD").replace(/[\u0300-\u036f]/g, "") || l, n = b.codePointAt(0); let v
    if (i >= 0 && own[0] !== "\u0105" && own[0] !== "\u010d") v = 2300 + i; else if (n >= 97 && n <= 122) v = 2000 + n * 10 + (i >= 0 ? 1 + i % 8 : 0); else if (n >= 48 && n <= 57) v = 1000 + n; else v = n < 128 || n === 160 ? n : 10000 + n * 10; return rank[c] = v
}
Object.defineProperty(String.prototype, "localeCompare", { enumerable: false, configurable: true, writable: true, value: function(o) {
    const a = Array.from(String(this)), b = Array.from(String(o)), n = Math.min(a.length, b.length); for (let i = 0; i < n; i++) { if (a[i] === b[i]) continue; const d = rankOf(a[i]) - rankOf(b[i]); if (d) return d < 0 ? -1 : 1 } if (a.length !== b.length) return a.length < b.length ? -1 : 1
    for (let i = 0; i < n; i++) { const p = a[i].toLowerCase(), q = b[i].toLowerCase(); if (p !== q) return p < q ? -1 : 1 } for (let i = 0; i < n; i++) if (a[i] !== b[i]) return a[i] === a[i].toLowerCase() ? -1 : 1; return 0 } })
g.console = { log: __qt.log, info: __qt.log, warn: __qt.log, error: __qt.log, debug: __qt.log, trace() {}, time() {}, timeEnd() {} }
g.gc = __qt.gc; g.print = __qt.log
g.Easing = { Linear: 0, BezierSpline: 45, SineCurve: 43, CosineCurve: 44, InCurve: 41, OutCurve: 42 }; ["Quad", "Cubic", "Quart", "Quint", "Sine", "Expo", "Circ", "Elastic", "Back", "Bounce"].forEach((n, i) => { ["In", "Out", "InOut", "OutIn"].forEach((k, j) => { g.Easing[k + n] = 1 + i * 4 + j }) })
g.Font = { Thin: 100, ExtraLight: 200, Light: 300, Normal: 400, Medium: 500, DemiBold: 600, Bold: 700, ExtraBold: 800, Black: 900, MixedCase: 0, AllUppercase: 1, AllLowercase: 2, SmallCaps: 3, Capitalize: 4, PreferDefaultHinting: 0, PreferNoHinting: 1, PreferVerticalHinting: 2, PreferFullHinting: 3 }
g.Text = enums({ NoWrap: 0, WordWrap: 1, WrapAnywhere: 3, Wrap: 4, WrapAtWordBoundaryOrAnywhere: 4, ElideLeft: 0, ElideRight: 1, ElideMiddle: 2, ElideNone: 3, PlainText: 0, RichText: 1, AutoText: 2, MarkdownText: 3, StyledText: 4, ProportionalHeight: 0, FixedHeight: 1, QtRendering: 0, NativeRendering: 1, CurveRendering: 2, Normal: 0, Outline: 1, Raised: 2, Sunken: 3, FixedSize: 0, HorizontalFit: 1, VerticalFit: 2, Fit: 3 }, align)
g.TextInput = enums({ Normal: 0, NoEcho: 1, Password: 2, PasswordEchoOnEdit: 3, NoWrap: 0, WordWrap: 1 }, align); g.TextEdit = g.Text
g.Image = enums({ Stretch: 0, PreserveAspectFit: 1, PreserveAspectCrop: 2, Tile: 3, TileVertically: 4, TileHorizontally: 5, Pad: 6, Null: 0, Ready: 1, Loading: 2, Error: 3 }, align); g.IconImage = g.Image
g.Item = { TopLeft: 0, Top: 1, TopRight: 2, Left: 3, Center: 4, Right: 5, BottomLeft: 6, Bottom: 7, BottomRight: 8 }
g.Gradient = { Vertical: 2, Horizontal: 1 }; g.Loader = { Null: 0, Ready: 1, Loading: 2, Error: 3 }; g.Component = { Null: 0, Ready: 1, Loading: 2, Error: 3, PreferSynchronous: 0, Asynchronous: 1 }; g.Animation = { Infinite: -1 }; g.FontLoader = { Null: 0, Ready: 1, Loading: 2, Error: 3 }
g.Shape = { UnknownRenderer: 0, GeometryRenderer: 1, NvprRenderer: 2, SoftwareRenderer: 3, CurveRenderer: 4 }; g.ShapePath = { SolidLine: 1, DashLine: 2, FlatCap: 0, SquareCap: 16, RoundCap: 32, MiterJoin: 0, BevelJoin: 64, RoundJoin: 128, OddEvenFill: 0, WindingFill: 1 }; g.PathArc = { Clockwise: 0, Counterclockwise: 1 }; g.ShapeGradient = { PadSpread: 0, RepeatSpread: 1, ReflectSpread: 2 }
g.Flickable = { StopAtBounds: 0, DragOverBounds: 1, OvershootBounds: 2, DragAndOvershootBounds: 3, AutoFlickDirection: 0, HorizontalFlick: 1, VerticalFlick: 2, HorizontalAndVerticalFlick: 3, AutoFlickIfNeeded: 12 }
g.Window = { Windowed: 2, Minimized: 3, Maximized: 4, FullScreen: 5, Hidden: 0 }; g.ListView = enums({ InlineHeader: 0, PullBackHeader: 1, OverlayHeader: 2, InlineFooter: 0, PullBackFooter: 1, OverlayFooter: 2, Horizontal: 1, Vertical: 2, Beginning: 0, Center: 1, End: 2, Visible: 3, Contain: 4, SnapPosition: 5, NoHighlightRange: 0, ApplyRange: 1, StrictlyEnforceRange: 2, NoSnap: 0, SnapToItem: 1, SnapOneItem: 2, TopToBottom: 0, BottomToTop: 1 }, g.Flickable); g.GridView = enums({ FlowLeftToRight: 0, FlowTopToBottom: 1 }, g.ListView)
g.Canvas = { Immediate: 0, Threaded: 1, Cooperative: 2, Image: 0, FramebufferObject: 1 }; g.Grid = enums({ LeftToRight: 0, TopToBottom: 1 }, align); g.Flow = { LeftToRight: 0, TopToBottom: 1 }
g.RotationAnimation = { Numerical: 0, Shortest: 1, Clockwise: 2, Counterclockwise: 3 }; g.RotationAnimator = g.RotationAnimation; g.PointerDevice = { UnknownDevice: 0, Mouse: 1, TouchScreen: 2, TouchPad: 4, Stylus: 16, AllDevices: 0x7fffffff, GenericPointer: 1, Finger: 2 }
g.Binding = { RestoreNone: 0, RestoreBinding: 1, RestoreValue: 2, RestoreBindingOrValue: 3 }; g.SoundEffect = { Null: 0, Loading: 1, Ready: 2, Error: 3, Infinite: -2 }; g.ShaderEffect = { Compiled: 0, Uncompiled: 1, Error: 2 }; g.TapHandler = { DragThreshold: 0, WithinBounds: 1, ReleaseWithinBounds: 2 }; g.Drag = { XAxis: 1, YAxis: 2, XAndYAxis: 3, XandYAxis: 3, None: 0, Automatic: 1, Internal: 2 }
g.FolderListModel = { Unsorted: 0, Name: 1, Time: 2, Size: 3, Type: 4, Null: 0, Ready: 1, Loading: 2 }; g.MediaPlayer = { StoppedState: 0, PlayingState: 1, PausedState: 2, NoMedia: 0, LoadingMedia: 1, LoadedMedia: 2, StalledMedia: 3, BufferingMedia: 4, BufferedMedia: 5, EndOfMedia: 6, InvalidMedia: 7, NoError: 0, ResourceError: 1, FormatError: 2, NetworkError: 3, AccessDeniedError: 4, Infinite: -1, Once: 1 }; g.VideoOutput = { Stretch: 0, PreserveAspectFit: 1, PreserveAspectCrop: 2 }; g.WlrLayer = { Background: 0, Bottom: 1, Top: 2, Overlay: 3 }; g.WlrKeyboardFocus = { None: 0, Exclusive: 1, OnDemand: 2 }; g.ExclusionMode = { Normal: 0, Ignore: 1, Auto: 2 }; g.Intersection = { Combine: 0, Subtract: 1, Intersect: 2, Xor: 3 }; g.Region = { Combine: 0, Subtract: 1 }; g.MprisPlaybackState = { Stopped: 0, Playing: 1, Paused: 2 }; g.WlrLayershell = {}; g.Keys = {}; g.Transition = {}; g.Process = {}; g.FileView = {}; g.MouseArea = {}; g.Repeater = {}
g.Rust = { say: __qt.say }
g.Quickshell = { env: __qt.env, execDetached: __qt.run, shellDir: __qt.dir, shellRoot: __qt.dir, configDir: __qt.dir, configPath: p => __qt.dir + "/" + p, shellPath: p => __qt.dir + "/" + p, processId: __qt.pid, screens: [], iconPath: (n, c) => c === true ? "" : "", hasThemeIcon: () => false, reload() {}, watchFiles: false, clipboardText: "" }
let apps = null
function entries() { if (!apps) { apps = __qt.apps(); for (const a of apps) a.execute = function() { g.Quickshell.execDetached({ command: this.runInTerminal ? ["xdg-terminal-exec"].concat(this.command) : this.command, workingDirectory: this.workingDirectory }) } } return apps }
g.DesktopEntries = { applications: { get values() { return entries() } }, byId(id) { return entries().find(a => a.id === id) || null }, heuristicLookup(n) { if (!n) return null; n = String(n).replace(/\.desktop$/, ""); const l = n.toLowerCase(), e = entries(); return e.find(a => a.id === n) || e.find(a => a.id.toLowerCase() === l) || e.find(a => a.startupClass !== "" && a.startupClass.toLowerCase() === l) || e.find(a => a.name.toLowerCase() === l) || null } }
})(globalThis)
