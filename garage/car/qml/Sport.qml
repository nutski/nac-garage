// Sport: speed, the force lengthwise, and the times from standing. The reader works them out while this page is open (reader/sport.h);
// the page only shows them. To the side: "--", the car's value for it was not found yet.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F

Page {
    id: page
    property var garage: null
    property var reader: null
    property string want: "s"
    readonly property bool cold: true             // this page says itself that the engine is cold: not in the header too (Home.qml)
    property int every: s.state === "run" || s.speed > 0 ? 100 : 250
    readonly property var s: reader ? reader.sport : ({})
    readonly property bool on: !!reader && reader.on && s.speed !== undefined
    readonly property var run: s.run || ({})
    readonly property var best: s.best || ({})
    readonly property real g: on ? s.g || 0 : 0
    title: "Sport"

    Item {
        id: tab
        anchors.fill: parent

        // ---- left: the force
        readonly property real cx: 290 * u
        readonly property real cy: 249 * u
        readonly property real r: 196 * u
        Text1 { x: 25 * u; y: 15 * u; size: 27 * u; color: Style.ambiance.color_info; text: "FORCE" }
        Text1 { id: force; x: 25 * u; y: 47 * u; size: 46 * u; text: page.on ? F.fixed(Math.abs(page.g), 2) : F.NONE }
        Text1 { anchors { left: force.right; leftMargin: 10 * u; baseline: force.baseline } size: 26 * u; color: Style.ambiance.color_info; text: "g" }
        Repeater {
            model: 2
            Rectangle {
                property real half: tab.r / (index + 1)
                x: tab.cx - half; y: tab.cy - half; width: 2 * half; height: width; radius: half
                color: "transparent"
                border { width: Math.max(1, 2 * u); color: Style.ambiance.color_4 }
            }
        }
        Rectangle { x: tab.cx - tab.r; y: tab.cy; width: 2 * tab.r; height: Math.max(1, 1.5 * u); color: Style.ambiance.color_4 }
        Rectangle { x: tab.cx; y: tab.cy - tab.r + 40 * u; width: Math.max(1, 1.5 * u); height: 2 * tab.r - 80 * u; color: Style.ambiance.color_4 }      // not through the words
        Rectangle {                               // as far as it went since the page was opened: up while braking, down while speeding up
            readonly property real up: page.on ? Math.min(1, page.s.gmin || 0) * tab.r : 0
            readonly property real down: page.on ? Math.min(1, page.s.gmax || 0) * tab.r : 0
            x: tab.cx - 20 * u; width: 40 * u; radius: 20 * u
            y: tab.cy - up; height: up + down
            visible: height > 4 * u
            color: Style.ambiance.color_1
            opacity: 0.3
        }
        Rectangle {
            width: 40 * u; height: width; radius: width / 2
            visible: page.on
            x: tab.cx - width / 2
            y: tab.cy + Math.max(-1, Math.min(1, page.g)) * tab.r - height / 2
            color: Style.ambiance.color_white
            border { width: Math.max(2, 6 * u); color: Style.ambiance.color_1 }
        }
        Text1 { x: tab.cx - width / 2; y: tab.cy - tab.r + 10 * u; size: 22 * u; color: Style.ambiance.color_info; text: "BRAKE" }
        Text1 { x: tab.cx - width / 2; y: tab.cy + tab.r - 36 * u; size: 22 * u; color: Style.ambiance.color_info; text: "ACCEL" }
        Text1 { x: tab.cx + 0.74 * tab.r; y: tab.cy - 0.92 * tab.r; size: 21 * u; color: Style.ambiance.color_info; text: "1.0 g" }
        Text1 { x: tab.cx + 0.4 * tab.r; y: tab.cy - 0.52 * tab.r; size: 21 * u; color: Style.ambiance.color_info; text: "0.5" }
        Repeater {
            model: ["ACCEL", "BRAKE", "LEFT", "RIGHT"]
            Item {
                x: (15 + index * 141) * u; y: 462 * u; width: 141 * u
                readonly property real now: index === 0 ? Math.max(0, page.g) : index === 1 ? Math.max(0, -page.g) : 0
                readonly property var most: index === 0 ? page.s.gmax : index === 1 ? page.s.gmin : undefined
                Text1 { anchors.horizontalCenter: parent.horizontalCenter; size: 42 * u; text: page.on && index < 2 ? F.fixed(parent.now, 2) : F.NONE }
                Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 50 * u; size: 22 * u; color: Style.ambiance.color_info; text: modelData }
                Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 78 * u; size: 22 * u; color: Style.ambiance.color_1; text: page.on && index < 2 ? "max " + F.fixed(parent.most, 2) : "" }
            }
        }
        Text1 { x: 15 * u; width: 282 * u; horizontalAlignment: Text.AlignHCenter; y: 580 * u; size: 20 * u; color: Style.ambiance.color_info; text: "calculated from the speed" }
        Text1 { x: 297 * u; width: 282 * u; horizontalAlignment: Text.AlignHCenter; y: 580 * u; size: 20 * u; color: Style.ambiance.color_info; text: "no value from the car yet" }
        IconButton { x: 472 * u; y: 0; width: 100 * u; height: 100 * u; iconSource: "0079_N73Information_Little"; onClicked: { sheet.shown = true; sheet.said = "" } }
        Rectangle { x: 585 * u; y: 19 * u; width: Math.max(1, 1.5 * u); height: 590 * u; color: Style.ambiance.color_3 }

        // ---- right: speed and times
        Item {
            id: right_
            x: 620 * u; width: parent.width - x - 10 * u; height: parent.height
            readonly property real end: width - 5 * u
            property real sweep: 0                // once, when the page opens, the bar runs up and back
            SequentialAnimation {
                running: true
                PauseAnimation { duration: 150 }
                NumberAnimation { target: right_; property: "sweep"; to: 1; duration: 320; easing.type: Easing.OutQuad }
                NumberAnimation { target: right_; property: "sweep"; to: 0; duration: 260; easing.type: Easing.InQuad }
            }
            Text1 { y: 15 * u; size: 27 * u; color: Style.ambiance.color_info; text: "SPEED" }
            Text1 {
                id: speed
                x: 252 * u - width; y: 36 * u
                size: 150 * u; lineHeight: 0.9
                text: page.on ? F.fixed(F.distance(page.s.speed)) : F.NONE
            }
            Text1 { x: 266 * u; anchors.baseline: speed.baseline; size: 38 * u; color: Style.ambiance.color_info; text: F.label("km/h") }
            Cold { y: 160 * u; size: 22 * u; live: page.s; visible: !!page.s.cold || !!page.s.turbo }      // reader/cold.h: also while the engine is off, full pedal starts it
            Text1 {
                id: word
                x: parent.end - width; y: 17 * u; size: 28 * u
                readonly property bool live: page.on && (page.s.state === "run" || page.s.state === "ready")
                color: live ? Style.ambiance.color_1 : Style.ambiance.color_info
                text: !page.on ? (page.reader ? page.reader.silent.toUpperCase() : "") : page.s.state === "run" ? "RUNNING" : page.s.state === "ready" ? "READY" : page.s.broken ? "BROKEN OFF" : page.s.state === "done" ? "DONE" : "STOP FOR A START"
            }
            Rectangle { x: word.x - 28 * u; y: 27 * u; width: 14 * u; height: width; radius: width / 2; color: Style.ambiance.color_1; visible: word.live }
            Text1 { id: secs; x: parent.end - 40 * u - width; y: 57 * u; size: 70 * u; text: page.on && page.s.secs !== undefined ? page.s.secs.toFixed(page.s.state === "run" ? 1 : 2) : F.NONE }
            Text1 { x: parent.end - 30 * u; anchors.baseline: secs.baseline; size: 30 * u; color: Style.ambiance.color_info; text: "s" }
            Text1 { x: parent.end - width; y: 141 * u; size: 30 * u; color: Style.ambiance.color_info; text: page.on && page.s.secs !== undefined ? F.unit(page.s.m, 0, "m") : "" }

            Rectangle { y: 203 * u; width: parent.end; height: 12 * u; color: Qt.darker(Style.ambiance.color_1, 2.7) }       // as in Meter.qml
            Rectangle { y: 203 * u; width: parent.end * Math.max(right_.sweep, page.on ? Math.min(1, F.distance(page.s.speed) / (F.uk ? 100 : 160)) : 0); height: 12 * u; color: Style.ambiance.color_1 }
            Repeater {
                model: F.uk ? [30, 50, 60, 70] : [50, 80, 100, 120]
                Item {
                    x: right_.end * modelData / (F.uk ? 100 : 160)
                    Rectangle { x: -width / 2; y: 197 * u; width: Math.max(2, 3 * u); height: 24 * u; color: Style.ambiance.color_white }
                    Text1 { x: -width / 2; y: 225 * u; size: 23 * u; color: Style.ambiance.color_info; text: modelData }
                }
            }
            Rectangle { y: 267 * u; width: parent.end; height: Math.max(1, 1.5 * u); color: Style.ambiance.color_4 }
            Text1 { y: 279 * u; size: 25 * u; color: Style.ambiance.color_info; text: "TIMES" }
            Text1 { x: 380 * u - width; y: 279 * u; size: 25 * u; color: Style.ambiance.color_info; text: page.s.state === "run" ? "THIS RUN" : "LAST RUN" }
            Text1 { x: parent.end - width; y: 279 * u; size: 25 * u; color: Style.ambiance.color_info; text: "BEST" }
            Repeater {
                model: (F.uk ? [["mph30", "0–30", 0], ["mph60", "0–60", 0], ["mph5070", "50–70", 0], ["q", "\u00bc mile", 402], ["h", "\u00bd mile", 805]] : [["t50", "0\u201350", 0], ["t100", "0\u2013100", 0], ["t80120", "80\u2013120", 0], ["q", "\u00bc mile", 402], ["h", "\u00bd mile", 805]])
                Item {
                    id: line
                    y: (313 + 49 * index) * u; width: right_.end; height: 49 * u
                    readonly property var now: page.run[modelData[0]]
                    readonly property var top_: page.best[modelData[0]]
                    readonly property bool open: page.on && page.s.state === "run" && !now && index !== 2
                    Rectangle { width: parent.width; height: 1; color: Style.ambiance.color_3 }
                    Text1 { y: 7 * u; size: 32 * u; text: modelData[1] }
                    Row {
                        x: 380 * u - width; y: 7 * u; spacing: 8 * u
                        Text1 { id: a; size: 32 * u; text: line.now ? line.now[0].toFixed(2) : line.open && modelData[2] ? F.fixed(page.s.m) : line.open ? "\u2026" : F.NONE }
                        Text1 { anchors.baseline: a.baseline; visible: text !== ""; size: 22 * u; color: Style.ambiance.color_info; text: line.now ? "s" : line.open && modelData[2] && page.s.m !== undefined ? "/ " + modelData[2] + " m" : "" }
                    }
                    Row {
                        x: right_.end - width; y: 7 * u; spacing: 8 * u
                        Text1 { id: b; size: 32 * u; text: line.top_ ? line.top_[0].toFixed(2) : F.NONE }
                        Text1 { anchors.baseline: b.baseline; visible: text !== ""; size: 22 * u; color: Style.ambiance.color_info; text: !line.top_ ? "" : modelData[2] ? "s \u00b7 " + F.unit(line.top_[1], 0, "km/h") : "s" }
                    }
                }
            }
            Text1 { x: parent.end - width; y: 580 * u; size: 21 * u; color: Style.ambiance.color_info; text: "Ready as soon as the car stands. No touch needed while driving." }
        }
        Sheet {
            id: sheet
            property bool shown: false
            property string said
            visible: shown
            title: "Times and best values"
            text: {
                var lines = (F.uk ? [["mph30", "0–30"], ["mph60", "0–60"], ["mph5070", "50–70"], ["q", "\u00bc mile"], ["h", "\u00bd mile"]] : [["t50", "0\u201350"], ["t100", "0\u2013100"], ["t80120", "80\u2013120"], ["q", "\u00bc mile"], ["h", "\u00bd mile"]]).filter(function(x) { return page.best[x[0]] })
                    .map(function(x) { var b = page.best[x[0]]; return x[1] + ": " + b[0].toFixed(2) + " s (" + b[b.length - 1] + ")" })
                return "A run starts by itself when the car moves off after a second at a standstill. Speed and distance come from the car, 20 times a second; the moments between are calculated.\n" + (lines.length ? "Best: " + lines.join(" \u00b7 ") : "There are no best values yet.")
            }
            buttons: lines_ ? ["Close", "Delete the best values"] : ["Close"]
            readonly property bool lines_: Object.keys(page.best).length > 0
            onChosen: {
                if (number === 0) { shown = false; warning = ""; return }
                busy = true; warning = ""
                page.reader.ask("best clear", 10, function(ok, text) { sheet.busy = false; if (ok) sheet.shown = false; else sheet.warning = text })
            }
        }
    }
}
