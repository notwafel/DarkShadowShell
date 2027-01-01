import QtQuick

Item {
    id: summary
    required property var bp
    property Item shownPage: null
    readonly property int tab: bp.tab
    property date now: new Date()
    readonly property date midnight: new Date(now.getFullYear(), now.getMonth(), now.getDate())
    readonly property date tomorrow: new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1)
    readonly property var wx: bp.wx
    readonly property var facts: {
        switch (bp.kind) {
        case "calendar": return calendar()
        case "weather": return weather()
        case "system": return system()
        case "music": return music()
        }
        return {}
    }
    readonly property real progress: Number.isFinite(facts.progress) ? Math.min(1, Math.max(0, facts.progress)) : -1

    Timer {
        repeat: true; interval: 30000; triggeredOnStart: true
        running: summary.visible && summary.bp.open && (summary.bp.kind === "calendar" || summary.bp.kind === "weather")
        onTriggered: summary.now = new Date()
    }

    function calendar() {
        const year = now.getFullYear()
        if (tab === 1) {
            const next = Holi.next(midnight, false)
            const previous = Holi.of(year - 1).concat(Holi.of(year))
                .filter(h => h[0] <= midnight).sort((a, b) => b[0] - a[0])[0]
            return { label: Tr.t("Next holiday"), title: next[1], icon: "celebration",
                info: Tr.day(next[0].getDay()) + " · " + Qt.formatDate(next[0], Qt.locale().dateFormat(Locale.ShortFormat)),
                note: Holi.inDays(Holi.days(midnight, next[0])), caption: Tr.t("Since the previous holiday"),
                progress: (now - previous[0]) / (next[0] - previous[0]) }
        }
        if (tab === 2) {
            const start = new Date(year, 0, 1), end = new Date(year + 1, 0, 1)
            return { label: Tr.t("Year"), title: String(year), icon: "calendar_view_month",
                info: Tr.t("Day %1 of %2").replace("%1", Holi.days(start, midnight) + 1).replace("%2", Holi.days(start, end)),
                note: Tr.t("%1 days left").replace("%1", Holi.days(midnight, end) - 1),
                caption: Tr.t("Year elapsed"), progress: (now - start) / (end - start) }
        }
        if (tab === 3) {
            const elapsed = (now - midnight) / 1000
            const app = Usage.on && shownPage ? shownPage.mostUsedApp : null
            return { label: Tr.t("Screen time"), title: Usage.on ? Usage.dur(Usage.total) : Tr.t("Off"), icon: "timelapse",
                info: app ? Usage.nameOf(app[0]) + " · " + Usage.dur(app[1])
                    : Usage.on ? Tr.t("Today") : Tr.t("Which apps take your time?"),
                note: app ? Tr.t("Most used") : "",
                caption: Tr.t("Share of elapsed day"), progress: Usage.on && elapsed > 0 ? Usage.total / elapsed : undefined }
        }
        return { label: Tr.day(now.getDay()), title: now.getDate() + " " + Tr.month(now.getMonth()), icon: "partly_cloudy_day",
            metric: wx ? wx.temp + "°" + wx.unit : "", condition: wx && wx.cond,
            info: wx ? Tr.wx(wx.cond) : Tr.t("Looking outside..."), note: wx ? [wx.place, wx.lo != null && wx.hi != null ? wx.lo + "° – " + wx.hi + "°" : ""].filter(Boolean).join(" · ") : "",
            caption: Tr.t("Day elapsed"), progress: (now - midnight) / (tomorrow - midnight) }
    }

    function weather() {
        if (tab === 2 && shownPage && shownPage.rise >= 0 && shownPage.down > shownPage.rise) {
            const rise = shownPage.rise, down = shownPage.down
            return { label: Tr.t("Sun and moon"), title: Usage.dur((down - rise) * 60), icon: "wb_twilight",
                info: shownPage.hm(rise) + " – " + shownPage.hm(down),
                caption: Tr.t("Daylight elapsed"), progress: (shownPage.nowM - rise) / (down - rise) }
        }
        const next = wx && wx.days && wx.days[1]
        if (tab === 1 && next)
            return { label: Tr.t("Tomorrow"), title: next.lo + "° / " + next.hi + "°", condition: next.c,
                info: Tr.wx(next.c), note: wx.place }
        return { label: wx && wx.place ? wx.place : Tr.t("Weather"), title: wx ? wx.temp + "°" + wx.unit : Tr.t("No forecast yet"),
            icon: "partly_cloudy_day", condition: wx && wx.cond, info: wx ? Tr.wx(wx.cond) : "",
            caption: Tr.t("Humidity"), progress: wx && wx.hum != null && wx.hum !== "" && Number.isFinite(Number(wx.hum)) ? Number(wx.hum) / 100 : undefined }
    }

    function system() {
        const st = Stats.st
        if (tab === 1 && Stats.haveGpu)
            return { label: "GPU", title: Math.round(st.gpu || 0) + "%", icon: "developer_board",
                info: st.gtemp ? st.gtemp + "°C" : "", caption: Tr.t("Usage"), progress: st.gpu / 100 }
        if (tab === 2) {
            const top = shownPage ? shownPage.topProcess : null
            return { label: Tr.t("Processes"), title: top ? top.n : Tr.t("CPU"),
                icon: "monitoring", info: top ? Math.round(top.mb) + " MB · RAM" : "",
                caption: "CPU", progress: (top ? top.cpu : st.cpu) / 100 }
        }
        return { label: "RAM", title: bp.gb(st.ramu) + " / " + bp.gb(st.ramt) + " GB", icon: "memory",
            caption: Tr.t("Usage"), progress: st.ram / 100 }
    }

    function music() {
        if (tab >= 2 && bp.sink && bp.sink.audio) {
            const muted = bp.sink.audio.muted
            return { label: Tr.t("Volume"), title: bp.sink.description || bp.sink.name, icon: muted ? "volume_off" : "volume_up",
                info: muted ? Tr.t("Muted") : "", caption: Tr.t("Volume"), progress: muted ? 0 : Vol.of(bp.sink) }
        }
        return { label: Player.has ? Player.p.identity || Tr.t("Music") : Tr.t("Music"),
            title: Player.title, icon: "music_note", info: Player.artist, note: Player.album,
            caption: Player.length > 0 ? Player.clock(Player.pos) + " / " + Player.clock(Player.length) : "",
            progress: Player.length > 0 ? Player.frac : undefined }
    }

    readonly property var details: {
        if (bp.kind === "calendar" && tab === 1) {
            const first = Holi.next(midnight, false)
            const second = Holi.next(first[0], false)
            const third = Holi.next(second[0], false)
            return [second, third].map(h => [h[1], Qt.formatDate(h[0], Qt.locale().dateFormat(Locale.ShortFormat))])
        }
        if (bp.kind === "system") {
            const st = Stats.st
            return [["CPU", st.cpu], ["RAM", st.ram]]
                .concat(Stats.haveGpu ? [["GPU", st.gpu]] : [])
                .filter(row => Number.isFinite(row[1]))
                .map(row => [row[0], Math.round(row[1]) + "%", Math.max(0, Math.min(1, row[1] / 100))])
        }
        if (bp.kind === "weather" && wx && tab === 1 && wx.days)
            return wx.days.slice(2, 5).map((day, index) => {
                const date = new Date(midnight.getFullYear(), midnight.getMonth(), midnight.getDate() + index + 2)
                return [Tr.day(date.getDay()), day.lo + "° / " + day.hi + "°"]
            })
        if (bp.kind === "weather" && wx && tab === 0)
            return [[Tr.t("Feels"), wx.feels != null ? wx.feels + "°" : ""],
                    [Tr.t("Wind"), wx.wind != null ? wx.wind + (wx.unit === "F" ? " mph" : " km/h") : ""]]
                .filter(row => row[1] !== "")
        return []
    }
    readonly property var forecast: bp.kind === "calendar" && tab === 0 && wx && wx.hours ? wx.hours.slice(0, 4) : []
    readonly property bool yearScale: bp.kind === "calendar" && tab === 2
    readonly property var usageHours: bp.kind === "calendar" && tab === 3 && Usage.on && Usage.hours ? Usage.hours : []

    property int previousTab: -1
    property int direction: 1
    property real arrival: 1
    onTabChanged: {
        if (previousTab >= 0 && !Look.calm) {
            direction = tab > previousTab ? 1 : -1
            enter.restart()
        }
        previousTab = tab
    }
    Component.onCompleted: previousTab = tab
    NumberAnimation {
        id: enter
        target: summary; property: "arrival"; from: 0; to: 1
        duration: Look.ms(360); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph
    }

    Item {
        anchors.fill: parent
        clip: true
        Column {
            id: content
            width: parent.width - 16
            x: 8
            y: Math.max(8, (parent.height - height) / 2)
            spacing: 10
            opacity: summary.arrival
            transform: Translate { x: 18 * summary.direction * (1 - summary.arrival) }

            Row {
                width: parent.width
                spacing: 10
                Item {
                    id: emblem
                    width: cover.visible ? 52 : 42; height: width
                    Blob { anchors.fill: parent; kind: Look.shape; color: summary.bp.cont }
                    WxIcon { anchors.centerIn: parent; size: 23; visible: !!summary.facts.condition
                        cond: summary.facts.condition || ""; color: summary.bp.inkCont }
                    MIcon { anchors.centerIn: parent; size: 21; visible: !summary.facts.condition && !cover.visible
                        name: summary.facts.icon || "partly_cloudy_day"; glyph: ""; color: summary.bp.inkCont }
                    ShapeImage {
                        id: cover
                        anchors.fill: parent
                        source: summary.bp.kind === "music" && summary.tab < 2 ? Player.art || "" : ""
                        visible: source !== ""
                        kind: Look.shape; empty: summary.bp.cont; fallbackColor: summary.bp.inkCont
                    }
                }
                Column {
                    width: parent.width - emblem.width - parent.spacing
                    spacing: 2
                    Text { width: parent.width; elide: Text.ElideRight
                        text: summary.facts.label || ""; color: summary.bp.acc; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                        text: summary.facts.title || ""; color: summary.bp.fg; font.family: Fonts.main; font.pixelSize: 20; font.weight: Font.Bold }
                }
            }

            Column {
                width: parent.width
                spacing: 3
                Text { width: parent.width; visible: text !== ""; elide: Text.ElideRight
                    text: summary.facts.metric || ""; color: summary.bp.fg; font.family: Fonts.numbers; font.pixelSize: 25; font.weight: Font.Bold }
                Text { width: parent.width; visible: text !== ""; elide: Text.ElideRight
                    text: summary.facts.info || ""; color: summary.bp.fg; font.family: Fonts.main; font.pixelSize: 13 }
                Text { width: parent.width; visible: text !== ""; elide: Text.ElideRight
                    text: summary.facts.note || ""; color: summary.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
            }

            Column {
                width: parent.width
                visible: summary.details.length > 0
                spacing: 5
                Repeater {
                    model: summary.details.length
                    delegate: Item {
                        id: detail
                        required property int index
                        readonly property var entry: summary.details[index] || []
                        width: parent.width
                        height: 18
                        Text { width: parent.width - value.width - 8; elide: Text.ElideRight
                            text: detail.entry[0] || ""; color: summary.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
                        Text { id: value; anchors.right: parent.right
                            text: detail.entry[1] || ""; color: summary.bp.fg; font.family: Fonts.numbers; font.pixelSize: 11 }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            visible: detail.entry.length > 2
                            height: 2; width: parent.width; color: summary.bp.chip
                            Rectangle { height: parent.height; width: parent.width * (detail.entry[2] || 0); color: summary.bp.acc }
                        }
                    }
                }
            }

            Row {
                width: parent.width
                visible: summary.forecast.length > 0
                spacing: 4
                Repeater {
                    model: summary.forecast.length
                    delegate: Column {
                        required property int index
                        readonly property var hour: summary.forecast[index] || {}
                        width: (content.width - 4 * (summary.forecast.length - 1)) / Math.max(1, summary.forecast.length)
                        spacing: 2
                        Text { anchors.horizontalCenter: parent.horizontalCenter
                            text: String(parent.hour.h ?? "").padStart(2, "0"); color: summary.bp.dim; font.family: Fonts.numbers; font.pixelSize: 10 }
                        WxIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 15
                            cond: parent.hour.c || ""; color: summary.bp.acc }
                        Text { anchors.horizontalCenter: parent.horizontalCenter
                            text: parent.hour.t != null ? parent.hour.t + "°" : ""; color: summary.bp.fg; font.family: Fonts.numbers; font.pixelSize: 12 }
                    }
                }
            }

            Column {
                width: parent.width
                visible: summary.usageHours.length > 0
                spacing: 3
                Row {
                    width: parent.width; spacing: 2
                    Repeater {
                        model: summary.usageHours.length
                        delegate: Item {
                            required property int index
                            width: (content.width - 2 * (summary.usageHours.length - 1)) / Math.max(1, summary.usageHours.length)
                            height: 24
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width
                                height: Math.max(2, 24 * Math.min(1, (summary.usageHours[parent.index] || 0) / 3600))
                                color: summary.usageHours[parent.index] ? summary.bp.acc : summary.bp.chip; radius: Look.sq ? 0 : 1 }
                        }
                    }
                }
                Item {
                    width: parent.width; height: 12
                    Text { text: "00:00"; color: summary.bp.dim; font.family: Fonts.numbers; font.pixelSize: 9 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter
                        text: "12:00"; color: summary.bp.dim; font.family: Fonts.numbers; font.pixelSize: 9 }
                    Text { anchors.right: parent.right
                        text: "24:00"; color: summary.bp.dim; font.family: Fonts.numbers; font.pixelSize: 9 }
                }
            }

            Column {
                visible: summary.progress >= 0 && summary.bp.kind !== "system"
                width: parent.width
                spacing: 3
                Row {
                    width: parent.width; spacing: 6
                    Text { width: parent.width - percentage.width - parent.spacing; elide: Text.ElideRight
                        text: summary.facts.caption || ""; color: summary.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
                    Text { id: percentage
                        text: summary.bp.kind === "music" && summary.tab < 2 ? "" : Math.round(summary.progress * 100) + "%"
                        color: summary.bp.fg; font.family: Fonts.numbers; font.pixelSize: 11 }
                }
                Row {
                    visible: summary.yearScale
                    width: parent.width; spacing: 3
                    Repeater {
                        model: 12
                        delegate: Rectangle {
                            required property int index
                            width: (content.width - 33) / 12; height: 5; radius: Look.sq ? 0 : 2
                            color: summary.bp.chip
                            readonly property real filled: {
                                const year = summary.now.getFullYear()
                                const from = new Date(year, index, 1)
                                const to = new Date(year, index + 1, 1)
                                return Math.max(0, Math.min(1, (summary.now - from) / (to - from)))
                            }
                            Rectangle {
                                height: parent.height; radius: Math.min(parent.radius, width / 2); color: summary.bp.acc
                                width: parent.width * parent.filled
                            }
                        }
                    }
                }
                WavyLine {
                    visible: !summary.yearScale
                    width: parent.width; height: 19; value: Math.max(0, summary.progress); moving: false
                    color: summary.bp.acc; track: summary.bp.pal ? summary.bp.pal.track : Look.veil(0.14)
                }
            }
        }
    }
}
