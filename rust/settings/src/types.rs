//! What Qt's and Quickshell's own types have: their properties with the usual values, their signals and their functions.
use crate::{eng::{self, ob, Ctx}, js::{self, at, name, Atom, Id, Jv, JSValue, V}, layout as lay, qml::Def};
use std::{collections::{HashMap, HashSet}, rc::Rc};

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Ty { Var, Real, Int, Bool, Str, Col, Obj, Comp, List, Line }

macro_rules! types { ($($n:ident $b:ident $v:literal: $p:literal;)*) => {
    #[derive(Clone, Copy, PartialEq, Eq, Hash, Debug)] pub enum T { $($n),* }
    const ALL: &[(T, &str, T, bool, &str)] = &[$((T::$n, stringify!($n), T::$b, $v == 1, $p)),*];
} }
// name, what it is based on, whether it is on the screen: its properties (type, usual value, @: worked out by the engine, !: the engine wants to know when it changes)
types! {
    Object Object 0: "objectName:s";
    Item Object 1: "x:r@x y:r@y z:r width:r@w height:r@h implicitWidth:r@iw implicitHeight:r@ih visible:b@vis @shown:b=1 enabled:b@en @able:b=1 opacity:r=1 scale:r=1 rotation:r transformOrigin:i=4 clip:b focus:b! activeFocus:b activeFocusOnTab:b smooth:b=1 antialiasing:b transform:l parent:o@parent @parent:v! children:v@children visibleChildren:v@vkids data:v@children resources:v@own baselineOffset:r@base @kids:r anchors.fill:o anchors.centerIn:o anchors.left:a anchors.right:a anchors.top:a anchors.bottom:a anchors.horizontalCenter:a anchors.verticalCenter:a anchors.baseline:a anchors.margins:r anchors.leftMargin:r? anchors.rightMargin:r? anchors.topMargin:r? anchors.bottomMargin:r? anchors.horizontalCenterOffset:r anchors.verticalCenterOffset:r anchors.baselineOffset:r anchors.alignWhenCentered:b=1 layer.enabled:b layer.effect:c layer.smooth:b layer.textureSize:v layer.samples:i layer.mipmap:b childrenRect.width:r@crw childrenRect.height:r@crh childrenRect.x:r childrenRect.y:r Drag.active:b Drag.source:o Drag.keys:v Drag.hotSpot:v Drag.hotSpot.x:r Drag.hotSpot.y:r Drag.dragType:i=2 Drag.supportedActions:i=7 Drag.proposedAction:i=2 Drag.mimeData:v Drag.imageSource:s Drag.target:o containmentMask:o state:s";
    Window Item 1: "backingWindowVisible:b title:s color:col=#ffffff minimumSize:v maximumSize:v screen:v exclusionMode:i mask:o BackgroundEffect.blurRegion:o WlrLayershell.layer:i WlrLayershell.namespace:s WlrLayershell.keyboardFocus:i exclusiveZone:i anchors.left:b anchors.right:b anchors.top:b anchors.bottom:b margins.left:i margins.right:i margins.top:i margins.bottom:i @active:b=1 fullscreen:b maximized:b minimized:b contentItem:o@self backingWindowVisible:b";
    FloatingWindow Window 1: "";
    PanelWindow Window 1: "";
    WlSessionLockSurface Window 1: "";
    WlSessionLock Object 0: "locked:b! secure:b surface:c";
    Rectangle Item 1: "color:col=#ffffff radius:r topLeftRadius:r? topRightRadius:r? bottomLeftRadius:r? bottomRightRadius:r? border.width:r border.color:col=#000000 gradient:v border.pixelAligned:b=1";
    ClippingRectangle Rectangle 1: "contentInsideBorder:b=1 contentUnderBorder:b";
    Text Item 1: "text:s color:col=#000000 textFormat:i=2 wrapMode:i elide:i=3 horizontalAlignment:i=1 verticalAlignment:i=32 maximumLineCount:i=2147483647 lineHeight:r=1 lineHeightMode:i font:v linkColor:col=#0000ff style:i styleColor:col=#000000 renderType:i font.family:s font.pixelSize:i=13 font.pointSize:r font.weight:i=400 font.bold:b@bold font.italic:b font.letterSpacing:r font.wordSpacing:r font.capitalization:i font.underline:b font.strikeout:b font.features:v font.variableAxes:v font.hintingPreference:i font.kerning:b=1 topPadding:r leftPadding:r rightPadding:r bottomPadding:r padding:r contentWidth:r@cw contentHeight:r@ch paintedWidth:r@cw paintedHeight:r@ch lineCount:i@lines truncated:b@cut @laid:r@laid fontSizeMode:i minimumPixelSize:i=12";
    TextEdit Text 1: "cursorRectangle:v readOnly:b selectByMouse:b=1 selectionColor:col=#000080 selectedTextColor:col=#ffffff cursorPosition:i cursorVisible:b selectedText:s persistentSelection:b selectByKeyboard:b";
    TextInput Item 1: "text:s! color:col=#000000 selectionColor:col=#000080 selectedTextColor:col=#ffffff selectByMouse:b=1 readOnly:b echoMode:i length:i@len maximumLength:i=32767 cursorPosition:i cursorVisible:b=1 cursorDelegate:c validator:o inputMethodHints:i horizontalAlignment:i=1 verticalAlignment:i=32 selectedText:s wrapMode:i font.family:s font.pixelSize:i=13 font.weight:i=400 font.bold:b font.letterSpacing:r font.features:v topPadding:r leftPadding:r rightPadding:r bottomPadding:r contentWidth:r@icw contentHeight:r@ich displayText:s acceptableInput:b=1@acc passwordCharacter:s";
    Image Item 1: "source:s! status:i@istat progress:r=1 fillMode:i asynchronous:b cache:b=1 smooth:b=1 mipmap:b mirror:b sourceSize:v sourceSize.width:i sourceSize.height:i horizontalAlignment:i=4 verticalAlignment:i=128 retainWhileLoading:b paintedWidth:r@pw paintedHeight:r@ph @img:r@img autoTransform:b currentFrame:i";
    IconImage Image 1: "implicitSize:r backer:o";
    MouseArea Item 1: "hoverEnabled:b cursorShape:i acceptedButtons:i=1 containsMouse:b pressed:b containsPress:b mouseX:r mouseY:r preventStealing:b propagateComposedEvents:b drag.target:o drag.axis:i=3 drag.threshold:r=10 drag.active:b drag.minimumX:r=-1e9 drag.maximumX:r=1e9 drag.minimumY:r=-1e9 drag.maximumY:r=1e9 drag.filterChildren:b pressAndHoldInterval:i=800 pressedButtons:i scrollGestureEnabled:b=1";
    Row Item 1: "spacing:r padding:r leftPadding:r? rightPadding:r? topPadding:r? bottomPadding:r? layoutDirection:i add:o move:o populate:o @layout:r@layout";
    Column Row 1: "";
    Flow Row 1: "flow:i";
    Grid Row 1: "columns:i=-1 rows:i=-1 rowSpacing:r? columnSpacing:r? horizontalItemAlignment:i=1 verticalItemAlignment:i=32 flow:i";
    Repeater Item 1: "model:v! delegate:c! count:i";
    Loader Item 1: "active:b=1! sourceComponent:c! source:s! item:o status:i asynchronous:b progress:r=1";
    FocusScope Item 1: "";
    Flickable Item 1: "contentX:r contentY:r contentWidth:r=-1! contentHeight:r=-1! contentItem:o@content boundsBehavior:i=3 flickableDirection:i interactive:b=1 moving:b flicking:b dragging:b atXBeginning:b@axb atXEnd:b@axe atYBeginning:b@ayb atYEnd:b@aye maximumFlickVelocity:r=2500 flickDeceleration:r=1500 topMargin:r leftMargin:r rightMargin:r bottomMargin:r pressDelay:i originX:r originY:r boundsMovement:i=3 synchronousDrag:b movingVertically:b movingHorizontally:b visibleArea.yPosition:r visibleArea.heightRatio:r=1 rebound:o";
    ListView Flickable 1: "model:v! delegate:c! count:i currentIndex:i! currentItem:o orientation:i=2 layoutDirection:i spacing:r! cacheBuffer:i highlight:c! highlightItem:o highlightFollowsCurrentItem:b=1 highlightMoveDuration:i=-1 highlightRangeMode:i preferredHighlightBegin:r preferredHighlightEnd:r snapMode:i keyNavigationWraps:b add:o remove:o move:o displaced:o populate:o header:c footer:c headerItem:o footerItem:o headerPositioning:i footerPositioning:i @view:r@view section.property:s reuseItems:b verticalLayoutDirection:i";
    GridView ListView 1: "cellWidth:r=100! cellHeight:r=100! flow:i";
    VideoOutput Item 1: "fillMode:i=1 orientation:i endOfStreamPolicy:i contentRect:v@vrect sourceRect:v@vrect videoSink:o";
    Canvas Item 1: "renderStrategy:i renderTarget:i available:b=1 canvasSize:v contextType:s @ink:r";
    Shape Item 1: "preferredRendererType:i rendererType:i asynchronous:b vendorExtensionsEnabled:b fillMode:i containsMode:i";
    ShaderEffect Item 1: "fragmentShader:s vertexShader:s blending:b=1 status:i mesh:v supportsAtlasTextures:b";
    ShaderEffectSource Item 1: "sourceItem:o sourceRect:v live:b=1 hideSource:b recursive:b textureSize:v wrapMode:i format:i mipmap:b samples:i";
    MultiEffect Item 1: "source:o autoPaddingEnabled:b=1 paddingRect:v blurEnabled:b blur:r blurMax:i=32 blurMultiplier:r maskEnabled:b maskSource:o maskThresholdMin:r maskThresholdMax:r=1 maskSpreadAtMin:r maskSpreadAtMax:r maskInverted:b saturation:r brightness:r contrast:r colorization:r colorizationColor:col=#ff0000 shadowEnabled:b shadowOpacity:r=1 shadowBlur:r=1 shadowHorizontalOffset:r shadowVerticalOffset:r shadowColor:col=#000000 shadowScale:r=1";
    ScreencopyView Item 1: "captureSource:o live:b paintCursor:b hasContent:b sourceSize:v constraintSize:v";
    DropArea Item 1: "containsDrag:b keys:v drag.source:o drag.x:r drag.y:r";
    HoverHandler Object 0: "enabled:b=1 hovered:b cursorShape:i=-1 target:o parent:o@parent margin:r point.position:v acceptedDevices:i=127 blocking:b grabPermissions:i acceptedButtons:i acceptedModifiers:i=268435456";
    TapHandler HoverHandler 0: "pressed:b tapCount:i gesturePolicy:i acceptedButtons:i=1 longPressThreshold:r";
    PointHandler HoverHandler 0: "active:b acceptedButtons:i=1";
    PinchHandler HoverHandler 0: "active:b activeScale:r=1 scale:r=1 activeRotation:r rotation:r minimumScale:r=0.1 maximumScale:r=10 centroid.position:v=0";
    DragHandler HoverHandler 0: "active:b";
    WheelHandler HoverHandler 0: "acceptedDevices:i=1 active:b orientation:i=2 rotation:r";
    Component Object 0: "status:i=1 progress:r=1 url:s";
    Connections Object 0: "target:o! enabled:b=1 ignoreUnknownSignals:b";
    Binding Object 0: "target:o! property:s value:v! when:b=1! restoreMode:i delayed:b";
    Timer Object 0: "interval:i=1000! running:b! repeat:b! triggeredOnStart:b";
    Behavior Object 0: "enabled:b=1 animation:o targetValue:v targetProperty.name:s";
    Animation Object 0: "running:b! paused:b! loops:i=1 alwaysRunToEnd:b";
    PropertyAnimation Animation 0: "target:o targets:l property:s properties:s from:v to:v duration:i=250 easing.type:i easing.overshoot:r=1.70158 easing.amplitude:r=1 easing.period:r=0.3 easing.bezierCurve:v exclude:v";
    NumberAnimation PropertyAnimation 0: "";
    ColorAnimation PropertyAnimation 0: "";
    RotationAnimation PropertyAnimation 0: "direction:i";
    RotationAnimator RotationAnimation 0: "";
    OpacityAnimator NumberAnimation 0: "";
    ScaleAnimator NumberAnimation 0: "";
    XAnimator NumberAnimation 0: "";
    YAnimator NumberAnimation 0: "";
    SpringAnimation NumberAnimation 0: "spring:r damping:r epsilon:r=0.01 mass:r=1 modulus:r velocity:r";
    SmoothedAnimation NumberAnimation 0: "velocity:r=200 reversingMode:i maximumEasingTime:i=-1";
    PauseAnimation Animation 0: "duration:i=250";
    SequentialAnimation Animation 0: "animations:l";
    ParallelAnimation Animation 0: "animations:l";
    ScriptAction Animation 0: "scriptName:s";
    PropertyAction Animation 0: "target:o targets:l property:s properties:s value:v";
    Transition Object 0: "animations:l from:s to:s enabled:b=1 running:b reversible:b";
    FrameAnimation Object 0: "running:b! paused:b currentFrame:i frameTime:r smoothFrameTime:r elapsedTime:r";
    Gradient Object 0: "orientation:i stops:l";
    GradientStop Object 0: "position:r color:col=#000000";
    LinearGradient Gradient 0: "x1:r y1:r x2:r y2:r spread:i";
    RadialGradient Gradient 0: "centerX:r centerY:r centerRadius:r focalX:r focalY:r focalRadius:r spread:i";
    ConicalGradient Gradient 0: "centerX:r centerY:r angle:r spread:i";
    ShapePath Object 0: "strokeColor:col=#ffffff strokeWidth:r=1 fillColor:col=#ffffff fillGradient:o fillRule:i startX:r startY:r capStyle:i=16 joinStyle:i=64 miterLimit:i=2 strokeStyle:i dashOffset:r dashPattern:v pathElements:l scale:v";
    PathElement Object 0: "x:r? y:r? relativeX:r? relativeY:r?";
    PathLine PathElement 0: "";
    PathMove PathElement 0: "";
    PathQuad PathElement 0: "controlX:r controlY:r relativeControlX:r relativeControlY:r";
    PathCubic PathElement 0: "control1X:r control1Y:r control2X:r control2Y:r";
    PathArc PathElement 0: "radiusX:r radiusY:r useLargeArc:b direction:i xAxisRotation:r";
    PathAngleArc PathElement 0: "centerX:r centerY:r radiusX:r radiusY:r startAngle:r sweepAngle:r moveToStart:b=1";
    PathPolyline PathElement 0: "path:v start:v";
    PathSvg PathElement 0: "path:s";
    Translate Object 0: "x:r y:r";
    Scale Object 0: "xScale:r=1 yScale:r=1 origin.x:r origin.y:r";
    Rotation Object 0: "angle:r origin.x:r origin.y:r axis.x:r axis.y:r axis.z:r=1 axis:v";
    TextMetrics Object 0: "font:v text:s elide:i elideWidth:r font.family:s font.pixelSize:i=13 font.weight:i=400 font.bold:b font.letterSpacing:r font.variableAxes:v font.features:v width:r@tmw height:r@tmh advanceWidth:r@tmw boundingRect.width:r@tmw boundingRect.height:r@tmh tightBoundingRect.x:r@tbx tightBoundingRect.y:r@tby tightBoundingRect.width:r@tbw tightBoundingRect.height:r@tbh";
    FontMetrics Object 0: "font:v font.family:s font.pixelSize:i=13 font.weight:i=400 font.bold:b ascent:r@fma descent:r@fmd height:r@fmh lineSpacing:r@fmh averageCharacterWidth:r";
    FontLoader Object 0: "source:s status:i=1 name:s font:v";
    ListModel Object 0: "count:i dynamicRoles:b";
    ListElement Object 0: "";
    FolderListModel Object 0: "folder:s! rootFolder:s parentFolder:s nameFilters:v! sortField:i=1! sortReversed:b! sortCaseSensitive:b=1 caseSensitive:b=1! showFiles:b=1! showDirs:b=1! showDirsFirst:b! showDotAndDotDot:b! showHidden:b! showOnlyReadable:b! count:i status:i";
    Region Object 0: "item:o intersection:i x:i y:i width:i height:i regions:l shape:i topLeftRadius:i topRightRadius:i bottomLeftRadius:i bottomRightRadius:i";
    LazyLoader Object 0: "active:b! activeAsync:b! loading:b component:c! source:s! item:o";
    ShellRoot Object 0: "";
    Singleton Object 0: "";
    Scope Object 0: "";
    Process Object 0: "command:v running:b! stdout:o stderr:o stdinEnabled:b environment:v workingDirectory:s processId:v clearEnvironment:b";
    StdioCollector Object 0: "text:s waitForEnd:b=1 data:v";
    SplitParser Object 0: "splitMarker:s=\n";
    FileView Object 0: "path:s! watchChanges:b! printErrors:b=1 blockLoading:b blockWrites:b atomicWrites:b=1 preload:b=1 loaded:b blockAllReads:b adapter:o";
    SoundEffect Object 0: "source:s volume:r=1 muted:b playing:b status:i loops:i=1 loopsRemaining:i";
    MediaPlayer Object 0: "source:s! audioOutput:o videoOutput:o position:r! duration:r playbackState:i playing:b mediaStatus:i playbackRate:r=1! loops:i=1 hasVideo:b hasAudio:b seekable:b error:i errorString:s bufferProgress:r=1 autoPlay:b metaData:v";
    AudioOutput Object 0: "volume:r=1! muted:b! device:v";
    MprisPlayer Object 0: "trackTitle:s trackArtist:s trackAlbum:s trackArtUrl:s isPlaying:b playbackState:i position:r! length:r identity:s desktopEntry:s dbusName:s canPlay:b canPause:b canGoNext:b canGoPrevious:b canTogglePlaying:b canSeek:b volume:r! uniqueId:i metadata:v lengthSupported:b positionSupported:b trackArtists:s trackAlbumArtist:s canRaise:b canControl:b volumeSupported:b shuffle:b! shuffleSupported:b loopState:i! loopSupported:b";
    Battery Object 0: "ready:b percentage:r state:i isLaptopBattery:b timeToEmpty:r timeToFull:r changeRate:r energy:r energyCapacity:r isPresent:b healthPercentage:r healthSupported:b model:s nativePath:s type:i iconName:s powerSupply:b";
    PwAudio Object 0: "volume:r! muted:b! volumes:v channels:v";
    PwObjectTracker Object 0: "objects:v";
    QsMenuOpener Object 0: "menu:v! children:v";
    NotificationServer Object 0: "keepOnReload:b=1 actionsSupported:b bodySupported:b bodyMarkupSupported:b bodyHyperlinksSupported:b bodyImagesSupported:b imageSupported:b persistenceSupported:b actionIconsSupported:b inlineReplySupported:b extraHints:v trackedNotifications:v";
    SystemClock Object 0: "enabled:b=1! precision:i=3! date:v hours:i minutes:i seconds:i";
    PamContext Object 0: "config:s configDirectory:s user:s active:b message:s messageIsError:b responseRequired:b responseVisible:b";
    PolkitAgent Object 0: "path:s isRegistered:b isActive:b flow:o";
    HyprlandFocusGrab Object 0: "active:b windows:v";
    RegularExpressionValidator Object 0: "regularExpression:v";
    IntValidator Object 0: "bottom:i=-2147483648 top:i=2147483647";
    IdleMonitor Object 0: "enabled:b=1! timeout:r! respectInhibitors:b=1! isIdle:b";
    Variants Object 0: "model:v! delegate:c! instances:v";
    Instantiator Object 0: "model:v! delegate:c! active:b=1! asynchronous:b count:i object:o";
    ScriptModel Object 0: "values:v! objectProp:s";
    Data Object 0: "";
}
macro_rules! atoms { ($($n:ident = $s:literal),* $(,)?) => { pub struct Atoms { $(pub $n: Atom),* } static mut ATOMS: Atoms = Atoms { $($n: 0),* }; fn atoms() { unsafe { ATOMS = Atoms { $($n: at($s)),* } } } } }
#[allow(non_snake_case)] mod names { }
#[allow(non_snake_case)] pub use at_::*;
#[allow(non_snake_case, static_mut_refs)] mod at_ { use super::*;
atoms! { x = "x", y = "y", z = "z", width = "width", height = "height", implicitWidth = "implicitWidth", implicitHeight = "implicitHeight", visible = "visible", shown = "@shown", enabled = "enabled", able = "@able", opacity = "opacity", scale = "scale", rotation = "rotation", origin = "transformOrigin", clip = "clip", focus = "focus", activeFocus = "activeFocus", transform = "transform", parent = "parent", base = "baselineOffset", kids = "@kids",
    fill = "anchors.fill", centerIn = "anchors.centerIn", aleft = "anchors.left", aright = "anchors.right", atop = "anchors.top", abottom = "anchors.bottom", ahc = "anchors.horizontalCenter", avc = "anchors.verticalCenter", abase = "anchors.baseline", margins = "anchors.margins", mleft = "anchors.leftMargin", mright = "anchors.rightMargin", mtop = "anchors.topMargin", mbottom = "anchors.bottomMargin", ohc = "anchors.horizontalCenterOffset", ovc = "anchors.verticalCenterOffset", obase = "anchors.baselineOffset",
    layer = "layer.enabled", effect = "layer.effect", color = "color", radius = "radius", rtl = "topLeftRadius", rtr = "topRightRadius", rbl = "bottomLeftRadius", rbr = "bottomRightRadius", bw = "border.width", bc = "border.color", gradient = "gradient",
    text = "text", family = "font.family", px = "font.pixelSize", weight = "font.weight", bold = "font.bold", spacing = "spacing", letter = "font.letterSpacing", features = "font.features", axes = "font.variableAxes", caps = "font.capitalization", italic = "font.italic", font = "font", wrap = "wrapMode", elide = "elide", halign = "horizontalAlignment", valign = "verticalAlignment", maxlines = "maximumLineCount", lineh = "lineHeight", format = "textFormat", laid = "@laid", pt = "topPadding", pl = "leftPadding", pr = "rightPadding", pb = "bottomPadding", padding = "padding", 
    source = "source", status = "status", fillMode = "fillMode", ssize = "sourceSize", sw = "sourceSize.width", sh = "sourceSize.height", img = "@img", 
    hover = "hoverEnabled", cursor = "cursorShape", buttons = "acceptedButtons", contains = "containsMouse", pressed = "pressed", cpress = "containsPress", mouseX = "mouseX", mouseY = "mouseY", hovered = "hovered", steal = "preventStealing", dtarget = "drag.target", dthres = "drag.threshold", dactive = "drag.active",
    layout = "@layout", columns = "columns", rspace = "rowSpacing", cspace = "columnSpacing", vitem = "verticalItemAlignment", hitem = "horizontalItemAlignment", model = "model", delegate = "delegate", count = "count", active = "active", scomp = "sourceComponent", item = "item",
    cx = "contentX", cy = "contentY", cw = "contentWidth", ch = "contentHeight", inter = "interactive", cur = "currentIndex", curItem = "currentItem", orient = "orientation", highlight = "highlight", cellw = "cellWidth", cellh = "cellHeight", flicking = "flicking", moving = "moving", dragging = "dragging",
    target = "target", targets = "targets", property = "property", properties = "properties", value = "value", when = "when", interval = "interval", running = "running", paused = "paused", repeat = "repeat", tstart = "triggeredOnStart", loops = "loops", from = "from", to = "to", duration = "duration", etype = "easing.type", eover = "easing.overshoot", eamp = "easing.amplitude", eper = "easing.period", ebez = "easing.bezierCurve", spring = "spring", damping = "damping", epsilon = "epsilon", toend = "alwaysRunToEnd",
    ftime = "frameTime", sftime = "smoothFrameTime", etime = "elapsedTime", cframe = "currentFrame", stops = "stops", position = "position", x1 = "x1", y1 = "y1", x2 = "x2", y2 = "y2", ccx = "centerX", ccy = "centerY", crad = "centerRadius", angle = "angle", ox = "origin.x", oy = "origin.y", sx = "xScale", sy = "yScale",
    stroke = "strokeColor", strokew = "strokeWidth", fcolor = "fillColor", fgrad = "fillGradient", frule = "fillRule", startx = "startX", starty = "startY", cap = "capStyle", join = "joinStyle", c1x = "control1X", c1y = "control1Y", c2x = "control2X", c2y = "control2Y", qx = "controlX", qy = "controlY", radx = "radiusX", rady = "radiusY", large = "useLargeArc", dir = "direction", sangle = "startAngle", swangle = "sweepAngle", mts = "moveToStart", path = "path",
    command = "command", stdout = "stdout", stderr = "stderr", stdin = "stdinEnabled", env = "environment", cwd = "workingDirectory", pid = "processId", marker = "splitMarker", watchf = "watchChanges", loadedp = "loaded",
    msrc = "maskSource", mon = "maskEnabled", mmin = "maskThresholdMin", mspread = "maskSpreadAtMin", minv = "maskInverted", blur = "blur", blurOn = "blurEnabled", blurMax = "blurMax", blurMul = "blurMultiplier", sat = "saturation", bright = "brightness", contrast = "contrast", frag = "fragmentShader", sitem = "sourceItem", srect = "sourceRect", autopad = "autoPaddingEnabled", 
    maxlen = "maximumLength", echo = "echoMode", cpos = "cursorPosition", index = "index", modelData = "modelData", title = "title", tlist = "ListView", tgrid = "GridView", twin = "Window", tscreen = "Screen", inpar = "@parent", ox0 = "originX", oy0 = "originY", fmt = "topMargin", fmb = "bottomMargin", fml = "leftMargin", fmr = "rightMargin", minsize = "minimumSize", maxsize = "maximumSize", async_ = "asynchronous", keep = "retainWhileLoading", mask = "mask", wlayer = "WlrLayershell.layer", wspace = "WlrLayershell.namespace", mv = "move" }
#[inline] pub fn A() -> &'static Atoms { unsafe { &ATOMS } }
pub fn make_atoms() { atoms() } }

pub struct Info { pub ty: Ty, pub def: V, pub nat: Option<fn(Id) -> V>, pub watch: bool }
/// names are small numbers already: a quick way to look them up
#[derive(Default, Clone, Copy)] pub struct Quick(u64);
impl std::hash::Hasher for Quick { fn finish(&self) -> u64 { self.0 } fn write(&mut self, b: &[u8]) { for x in b { self.write_u64(*x as u64) } } fn write_u8(&mut self, v: u8) { self.write_u64(v as u64) } fn write_u32(&mut self, v: u32) { self.write_u64(v as u64) } fn write_isize(&mut self, v: isize) { self.write_u64(v as u64) } fn write_usize(&mut self, v: usize) { self.write_u64(v as u64) } fn write_u64(&mut self, v: u64) { self.0 = (self.0.rotate_left(5) ^ v).wrapping_mul(0x517cc1b727220a95) } }
pub type Fast = std::hash::BuildHasherDefault<Quick>;
struct Tab { info: HashMap<(T, Atom), Info, Fast>, names: HashMap<&'static str, T>, base: HashMap<T, T>, visual: HashSet<T>, groups: HashSet<(T, Atom), Fast>, prefixes: HashMap<(Atom, Atom), Atom, Fast>, methods: HashMap<Atom, Vec<T>, Fast>, signals: HashMap<Atom, (Vec<T>, Vec<String>)>, globals: HashSet<Atom, Fast>, args: HashMap<Atom, Vec<String>> }
static mut TAB: *mut Tab = std::ptr::null_mut();
fn tab() -> &'static mut Tab { unsafe { &mut *TAB } }
pub fn start() {
    make_atoms(); let mut t = Tab { info: Default::default(), names: HashMap::new(), base: HashMap::new(), visual: HashSet::new(), groups: Default::default(), prefixes: Default::default(), methods: Default::default(), signals: HashMap::new(), globals: Default::default(), args: HashMap::new() };
    for (ty, n, b, v, _) in ALL { t.names.insert(match *n { "Object" => "QtObject", n => n }, *ty); t.base.insert(*ty, *b); if *v { t.visual.insert(*ty); } }
    for (ty, _, _, _, _) in ALL { let mut chain = vec![*ty]; while t.base[chain.last().unwrap()] != *chain.last().unwrap() { chain.push(t.base[chain.last().unwrap()]) }
        for c in chain.iter().rev() { let props = ALL.iter().find(|x| x.0 == *c).unwrap().4; for p in props.split(' ').filter(|p| !p.is_empty()) { let (n, r) = p.split_once(':').unwrap(); if *ty == T::Column && n == "layoutDirection" { continue } let watch = r.ends_with('!'); let r = r.trim_end_matches('!'); let unset = r.ends_with('?'); let r = r.trim_end_matches('?'); let (r, nat) = r.split_once('@').map(|(a, b)| (a, Some(b))).unwrap_or((r, None)); let (k, d) = r.split_once('=').map(|(a, b)| (a, Some(b))).unwrap_or((r, None));
            let ty2 = match k { "r" => Ty::Real, "i" => Ty::Int, "b" => Ty::Bool, "s" => Ty::Str, "col" => Ty::Col, "o" => Ty::Obj, "c" => Ty::Comp, "l" => Ty::List, "a" => Ty::Line, _ => Ty::Var };
            let def = if unset { V::U } else { match (ty2, d) { (Ty::Bool, d) => V::B(d == Some("1")), (Ty::Real | Ty::Int, d) => V::F(d.map(|d| d.parse().unwrap()).unwrap_or(0.0)), (Ty::Str, d) => V::S(d.unwrap_or("").into()), (Ty::Col, d) => V::C(crate::qt::color(d.unwrap_or("#000000")).unwrap()), (Ty::Obj | Ty::Comp, _) => V::N, _ => V::U } };
            let def = if n == "point.position" { V::J(js::eval("({ x: 0, y: 0 })", "").unwrap()) } else { def }; let a = at(n); if let Some((g, _)) = n.rsplit_once('.') { let mut g = g; loop { t.groups.insert((*ty, at(g))); match g.rsplit_once('.') { Some((h, _)) => g = h, None => break } } }
            t.info.insert((*ty, a), Info { ty: ty2, def, nat: nat.map(lay::native), watch }); } } }
    let is = |ty: T, b: T| -> bool { let mut x = ty; loop { if x == b { return true } let n = t.base[&x]; if n == x { return false } x = n } };
    for (list, ms) in [(T::Item, "mapToItem mapFromItem mapToGlobal forceActiveFocus childAt contains nextItemInFocusChain grabToImage mapFromGlobal"), (T::PamContext, "start abort respond"), (T::Window, "requestActivate raise"), (T::Timer, "start stop restart"), (T::FrameAnimation, "start stop restart reset"), (T::Animation, "start stop restart pause resume complete"), (T::Canvas, "getContext requestPaint loadImage isImageLoaded unloadImage isImageError markDirty save toDataURL"), (T::Repeater, "itemAt"), (T::Instantiator, "objectAt"), (T::ListView, "itemAtIndex itemAt indexAt positionViewAtIndex positionViewAtEnd positionViewAtBeginning forceLayout incrementCurrentIndex decrementCurrentIndex"), (T::Flickable, "flick cancelFlick returnToBounds"), (T::Loader, "setSource"), (T::FileView, "reload text setText waitForJob data"), (T::Process, "write signal startDetached exec"), (T::Component, "createObject errorString incubateObject"), (T::FolderListModel, "get isFolder indexOf"), (T::ListModel, "append insert remove get set setProperty move clear"), (T::SoundEffect, "play stop"), (T::TextInput, "selectAll clear deselect copy paste cut insert remove select undo redo positionAt"), (T::MediaPlayer, "play pause stop setPosition setSource"), (T::TextEdit, "selectAll deselect copy select getText"), (T::MprisPlayer, "togglePlaying play pause next previous stop raise seek"), (T::Object, "destroy"), (T::Row, "forceLayout"), (T::DropArea, ""), (T::StdioCollector, ""), (T::FontMetrics, "advanceWidth boundingRect elidedText")] {
        for m in ms.split(' ').filter(|m| !m.is_empty()) { for (ty, ..) in ALL { if is(*ty, list) { t.methods.entry(at(m)).or_default().push(*ty) } } } }
    for (b, s) in [(T::Window, "afterAnimating"), (T::Region, "changed"), (T::MouseArea, "clicked(mouse) pressed(mouse) released(mouse) doubleClicked(mouse) pressAndHold(mouse) entered exited canceled positionChanged(mouse) wheel(wheel)"), (T::PamContext, "completed(result) error(error) pamMessage"), (T::Timer, "triggered"), (T::FrameAnimation, "triggered"), (T::Animation, "started stopped finished"), (T::Process, "started exited(exitCode,exitStatus)"), (T::StdioCollector, "streamFinished"), (T::SplitParser, "read(data)"), (T::FileView, "loaded loadFailed(error) fileChanged saved saveFailed(error)"), (T::Repeater, "itemAdded(index,item) itemRemoved(index,item)"), (T::Loader, "loaded"), (T::TextInput, "accepted editingFinished textEdited"), (T::Canvas, "paint(region) imageLoaded painted"), (T::DropArea, "entered(drag) exited dropped(drop) positionChanged(drag)"), (T::Item, "Drag.dragStarted Drag.dragFinished(dropAction)"), (T::FolderListModel, "dataChanged"), (T::MediaPlayer, "errorOccurred(error,errorString)"), (T::TapHandler, "tapped(eventPoint,button) doubleTapped(eventPoint,button) singleTapped(eventPoint,button) longPressed canceled"), (T::WheelHandler, "wheel(event)"), (T::Flickable, "movementStarted movementEnded flickStarted flickEnded"), (T::Text, "linkActivated(link) linkHovered(link)"), (T::NotificationServer, "notification(notification)"), (T::PolkitAgent, "authenticationRequestStarted"), (T::HyprlandFocusGrab, "cleared"), (T::Instantiator, "objectAdded(index,object) objectRemoved(index,object)")] {
        for s in s.split(' ') { let (n, a) = s.split_once('(').unwrap_or((s, "")); let a: Vec<String> = a.trim_end_matches(')').split(',').filter(|x| !x.is_empty()).map(|x| x.to_string()).collect(); let e = t.signals.entry(at(n)).or_insert((vec![], vec![])); for (ty, ..) in ALL { if is(*ty, b) { e.0.push(*ty) } } if !a.is_empty() { t.args.insert(at(n), a); } } }
    for k in ["pressed", "released", "escapePressed", "enterPressed", "returnPressed", "leftPressed", "rightPressed", "upPressed", "downPressed", "spacePressed", "tabPressed", "backPressed", "deletePressed", "digit1Pressed", "shortcutOverride"] { t.args.insert(at(&format!("Keys.{k}")), vec!["event".into()]); }
    unsafe { TAB = Box::into_raw(Box::new(t)) }
    for g in "undefined NaN Infinity Object Function Error Array parseInt parseFloat isNaN isFinite encodeURIComponent decodeURIComponent encodeURI decodeURI escape unescape eval globalThis console gc arguments".split(' ') { global(at(g)) }
}
pub fn is_attached(a: Atom) -> bool { a == A().tlist || a == A().tgrid || a == A().twin || a == A().tscreen }
pub fn global(a: Atom) { tab().globals.insert(a); }
#[inline] pub fn is_global(a: Atom) -> bool { let t = tab(); t.globals.contains(&a) || { let n = name(a); let c = n.as_bytes().first().copied().unwrap_or(b'A'); if c.is_ascii_uppercase() || !(c.is_ascii_lowercase() || c == b'_' || c == b'$') { t.globals.insert(a); true } else { false } } }
#[inline] pub fn info(t: T, a: Atom) -> Option<&'static Info> { tab().info.get(&(t, a)) }
pub fn by_name(n: &str) -> Option<T> { match n { "Animator" => None, _ => tab().names.get(n).copied() } }
pub fn is(t: T, b: T) -> bool { let mut x = t; loop { if x == b { return true } let n = tab().base[&x]; if n == x { return false } x = n } }
#[inline] pub fn visual(t: T) -> bool { t as u8 >= T::Item as u8 && t as u8 <= T::DropArea as u8 }
pub fn method(t: T, a: Atom) -> bool { tab().methods.get(&a).is_some_and(|v| v.contains(&t)) }
pub fn is_signal(t: T, a: Atom) -> bool { tab().signals.get(&a).is_some_and(|v| v.0.contains(&t)) }
pub fn args(s: Atom) -> Vec<String> { tab().args.get(&s).cloned().unwrap_or_default() }
pub fn is_group(t: T, a: Atom) -> bool { tab().groups.contains(&(t, a)) }
pub fn join(g: Atom, a: Atom) -> Atom { if let Some(x) = tab().prefixes.get(&(g, a)) { return *x } let x = at(&format!("{}.{}", name(g), name(a))); tab().prefixes.insert((g, a), x); x }
pub fn ignored(n: &str) -> bool { n.starts_with("Accessible.") || n.starts_with("Layout.") || n == "ToolTip.text" }
pub fn ty_of(s: &str) -> Ty { match s { "real" | "double" => Ty::Real, "int" => Ty::Int, "bool" => Ty::Bool, "string" | "url" => Ty::Str, "color" => Ty::Col, "Component" => Ty::Comp, "var" | "variant" | "point" | "size" | "rect" | "font" | "date" | "alias" => Ty::Var, _ => Ty::Obj } }
pub fn zero(t: Ty, _: &str) -> V { match t { Ty::Real | Ty::Int => V::F(0.0), Ty::Bool => V::B(false), Ty::Str => V::S("".into()), Ty::Col => V::C([0.0, 0.0, 0.0, 1.0]), Ty::Obj | Ty::Comp => V::N, Ty::List => V::J(Jv(js::array(vec![]))), _ => V::U } }
pub fn conv(t: Ty, v: V) -> Option<V> { Some(match (t, v) {
    (Ty::Var, v) => v, (Ty::Real, V::F(f)) => V::F(f), (Ty::Real, V::B(b)) => V::F(b as i32 as f64), (Ty::Real, V::S(s)) => V::F(s.trim().parse().ok()?), (Ty::Real, V::N) => V::F(0.0), (Ty::Real, _) => return None,
    (Ty::Int, v) => { if matches!(v, V::U | V::J(_) | V::O(_)) { return None } let f = v.f(); if !f.is_finite() { return Some(V::F(0.0)) } V::F(f.trunc()) }
    (Ty::Bool, V::U) => return None, (Ty::Bool, v) => V::B(v.b()), (Ty::Str, V::U) => return None, (Ty::Str, V::J(j)) if !js::is_array(j.0) && js::is_fn(j.0) => return None, (Ty::Str, v) => V::S(v.s()),
    (Ty::Col, V::C(c)) => V::C(c), (Ty::Col, V::S(s)) => V::C(crate::qt::color(&s)?), (Ty::Col, V::J(j)) => V::C(crate::qt::color(&js::to_text(j.0))?), (Ty::Col, _) => return None,
    (Ty::Obj | Ty::Comp, V::O(i)) => V::O(i), (Ty::Obj | Ty::Comp, V::U | V::N) => V::N, (Ty::Obj, V::J(j)) => V::J(j), (Ty::Obj | Ty::Comp, _) => return None,
    (Ty::List, V::O(i)) => V::J(Jv(js::array(vec![eng::wrap(i)]))), (Ty::List, V::J(j)) => V::J(j), (Ty::List, _) => return None, (Ty::Line, V::A(i, e)) => V::A(i, e), (Ty::Line, _) => V::U,
}) }
/// what an object of the engine has beside its properties
#[derive(Default)]
pub enum Nat { #[default] None, Comp(Rc<Def>, Rc<Ctx>), Pos(lay::Pos), Rep(crate::view::Rep), Anim(Box<crate::anim::An>), Conn(Id), Laid(Rc<crate::text::Laid>), Image(Rc<crate::img::Shown>), Ink(Box<crate::ink::Ink>), Edit(Box<crate::input::Edit>), Proc(Box<crate::io::Proc>), File(Box<crate::io::Fv>), Model(Vec<Id>), Dir(Box<crate::dir::Dir>), Play(Box<crate::media::Player>), /// Variants: what each one was made from
    Many(Vec<(V, Id)>), Bound(Id, u16, V) }
pub fn nat(t: T) -> Nat { if is(t, T::Row) { Nat::Pos(Default::default()) } else if is(t, T::Animation) || t == T::Behavior { Nat::Anim(Default::default()) } else if t == T::Repeater || is(t, T::ListView) { Nat::Rep(Default::default()) } else if t == T::Canvas { Nat::Ink(Default::default()) } else if t == T::TextInput { Nat::Edit(Default::default()) } else if t == T::Process { Nat::Proc(Default::default()) } else if t == T::FileView { Nat::File(Default::default()) } else if t == T::ListModel || t == T::ScriptModel { Nat::Model(vec![]) } else if t == T::Variants || t == T::Instantiator { Nat::Many(vec![]) } else if t == T::FolderListModel { Nat::Dir(Default::default()) } else if t == T::MediaPlayer { Nat::Play(Default::default()) } else { Nat::None } }
pub fn default_comp(t: T) -> Option<Atom> { match t { T::Repeater | T::Variants | T::Instantiator => Some(A().delegate), T::LazyLoader => Some(at("component")), T::WlSessionLock => Some(at("surface")), _ => None } }
/// where a child of this object is put
pub fn content(i: Id) -> Id { if is(ob(i).ty, T::Flickable) { crate::view::content(i) } else { i } }
pub fn changed(i: Id, a: Atom) {
    let t = ob(i).ty; if a == A().inpar { let p = eng::get(i, a); return eng::reparent(i, p.o()) } if a == A().focus { return crate::input::focus_set(i) }
    if (a == A().ch || a == A().cw) && is(t, T::Flickable) { if ob(i).done { crate::io::later_do(0.0, Box::new(move || crate::view::settle(i))) } return }
    match t { _ if crate::serv::owns(t) => if ob(i).done { crate::serv::hook(i, &name(a)) }, T::Variants | T::Instantiator => crate::view::variants(i), T::ScriptModel => crate::view::script(i), T::FolderListModel => crate::dir::changed(i), T::MediaPlayer | T::AudioOutput => crate::media::changed(i, a), T::Repeater | T::ListView | T::GridView => crate::view::rep_changed(i, a), T::Loader | T::LazyLoader => crate::view::loader(i), T::Timer | T::Process | T::FileView => crate::io::changed(i, a), T::Connections => crate::io::connect(i), T::Binding => crate::io::binding(i), T::TextInput => crate::input::text_set(i), T::Image | T::IconImage => {} T::FrameAnimation => crate::anim::frames(i), _ if is(t, T::Animation) => crate::anim::changed(i, a), _ => {} }
}
pub fn ready(i: Id) { let t = ob(i).ty; if is(t, T::Flickable) { for (m, c) in [(A().fmt, A().cy), (A().fml, A().cx)] { if ob(i).find(m).is_some() && ob(i).find(c).is_none() && eng::num(i, m) != 0.0 { eng::put(i, c, V::F(-eng::num(i, m))); } } } match t { _ if crate::serv::owns(t) => crate::serv::hook(i, "ready"), T::ScreencopyView => crate::wl::shot::born(i), T::HyprlandFocusGrab => crate::wl::grab::born(i), T::WlSessionLock => crate::wl::locks::born(i), T::Variants | T::Instantiator => crate::view::variants(i), T::ScriptModel => crate::view::script(i), T::FolderListModel => crate::dir::changed(i), T::MediaPlayer => crate::media::ready(i), T::Repeater | T::ListView | T::GridView => crate::view::rep_changed(i, 0), T::Loader | T::LazyLoader => crate::view::loader(i), T::Timer | T::Process | T::FileView => crate::io::changed(i, 0), T::Binding => crate::io::binding(i), T::FrameAnimation => crate::anim::frames(i), T::Canvas => crate::ink::ready(i), _ if is(t, T::Animation) => crate::anim::changed(i, A().running), _ => {} } if visual(t) && ob(i).find(A().focus).is_some() && eng::yes(i, A().focus) { crate::input::focus_set(i) } }
pub fn gone(i: Id) { if crate::serv::owns(ob(i).ty) { crate::serv::hook(i, "gone") } crate::anim::gone(i); crate::io::gone(i); crate::input::gone(i); crate::view::gone(i); crate::media::gone(i) }
pub fn call(i: Id, m: Atom, a: &[JSValue]) -> JSValue {
    let n = name(m); let t = ob(i).ty; if &*n == "destroy" { let ms = js::arg(a, 0).num(); crate::io::soon(ms, crate::io::Do::Kill(i)); return js::UNDEF }
    if visual(t) { if let Some(v) = crate::input::item_call(i, &n, a) { return v } }
    match t { T::PamContext => crate::serv::does(i, &n, js::arg(a, 0)), T::FolderListModel => crate::dir::call(i, &n, a), T::MediaPlayer => crate::media::call(i, &n, a), T::Timer | T::Process | T::FileView | T::SoundEffect | T::MprisPlayer => crate::io::call(i, &n, a), T::Canvas => crate::ink::call(i, &n, a), T::Instantiator => if let Nat::Many(l) = &ob(i).n { l.get(js::arg(a, 0).num().max(0.0) as usize).filter(|o| eng::alive(o.1)).map(|o| eng::wrap(o.1)).unwrap_or(rquickjs_sys::JS_NULL) } else { rquickjs_sys::JS_NULL }, T::Repeater | T::ListView | T::GridView | T::Loader | T::ListModel | T::Component | T::Flickable => crate::view::call(i, &n, a), T::TextInput => crate::input::edit_call(i, &n, a), T::TextEdit => crate::input::text_call(i, &n, a), T::FontMetrics => js::to(&V::F(crate::layout::metric(i, &js::arg(a, 0).s()))), T::FrameAnimation => { let r = &*n != "stop"; if &*n == "restart" { eng::put(i, A().running, V::B(false)); } eng::put(i, A().running, V::B(r)); js::UNDEF } _ if is(t, T::Animation) => { crate::anim::call(i, &n); js::UNDEF } _ => js::UNDEF }
}
