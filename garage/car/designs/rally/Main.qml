// Rally: the co-driver's road book. Every five minutes of the drive are a stage with its km, its speed and its energy; the open one is on the right.
import QtQuick 2.0
import "../../qml"
import "../../qml/Format.js" as F

Item {
    id: art
    property var stage: null
    readonly property color paper: "#efe9da"
    readonly property color ink: "#1c1c20"
    readonly property color pale: "#7c766a"
    readonly property color blue: "#1f5fae"
    readonly property color red: "#d8342a"
    readonly property color yellow: "#f4b91f"
    readonly property color green: "#5f8f1f"
    Facts { id: f; stage: art.stage }
    // [{n, km, secs, up: [..], down: [..], used, back, petrol}], the last five
    readonly property var stages: split(f.minutes, f.minutes.secs)             // new once a minute, with the recorder's file
    function split(m, secs) {
        var out = [], side = m.side || 60, each = Math.max(1, Math.round(300 / side)), n = m.up.length, i, k
        for (i = 0; i < n; i += each) {
            var s = {n: out.length + 1, up: m.up.slice(i, i + each), down: m.down.slice(i, i + each), engine: m.engine.slice(i, i + each), m: 0, there: m.metres.length >= Math.min(n, i + 1), secs: 0, used: 0, back: 0}
            for (k = i; k < Math.min(n, i + each); k++) { s.m += m.metres[k] || 0; s.used += m.up[k] * side / 3600; s.back += (m.down[k] || 0) * side / 3600; s.secs += side }
            if (i + each >= n && secs > 0) s.secs = Math.max(30, Math.min(s.secs, secs - i * side))
            out.push(s)
        }
        return out.slice(-5)
    }
    readonly property real top_: { var x = f.kw ? 20 : f.fuel ? 10 : 60; stages.forEach(function(s) { x = Math.max(x, Math.max.apply(null, s.up), Math.max.apply(null, s.down.concat([0])) * 2) }); return x }

    Rectangle { anchors.fill: parent; color: "#15161a" }
    Board {
        Canvas {                                  // the stripes, once
            anchors.fill: parent
            onPaint: {
                var g = getContext("2d")
                g.clearRect(0, 0, width, height)
                ;["#f4b91f", "#d8342a", "#1f5fae", "#8fa3b8"].forEach(function(c, i) {
                    g.fillStyle = c; g.beginPath()
                    g.moveTo(1500 + i * 58, 0); g.lineTo(1546 + i * 58, 0); g.lineTo(1330 + i * 58, 130); g.lineTo(1284 + i * 58, 130); g.closePath(); g.fill()
                })
            }
        }
        Text1 { x: 60; y: 28; size: 76; color: art.paper; text: f.cable ? "SERVICE" : art.stages.length ? "STAGE " + art.stages[art.stages.length - 1].n : "START" }
        Text1 { x: 500; y: 34; size: 34; color: art.paper; text: f.clock + "    " + f.air + (f.mode ? "    " + f.mode : "") }
        Text1 { x: 500; y: 80; width: 760; elide: Text.ElideRight; size: 32; color: f.loud ? art.yellow : "#a6a9b2"; text: f.say ? f.say : f.song }

        // ---- the board of the co-driver
        Rectangle { x: 60; y: 154; width: 400; height: 440; radius: 14; color: "#23252c" }
        Text1 { x: 88; y: 172; size: 28; color: "#a6a9b2"; text: f.cable ? "Charging" : f.doing }
        Value { x: 88; base: 288; size: 92; color: f.wins ? "#a5d64a" : f.engine ? art.yellow : art.paper; text: f.power }
        Text1 { x: 88; y: 310; size: 30; color: "#a6a9b2"; text: f.powerUnit ? f.powerUnit + (f.now.more && !f.cable ? " \u00b7 " + f.now.more : "") : "" }
        Rectangle { x: 88; y: 366; width: 344; height: 2; color: "#454854" }
        Text1 { x: 88; y: 382; size: 28; color: "#a6a9b2"; text: "To the finish" }
        Text1 { x: 88; y: 414; size: 72; color: art.paper; text: f.range === undefined ? "--" : f.rangeText + " " + F.label("km") }
        Rectangle { x: 88; y: 520; width: 344; height: 42; radius: 6; color: "#15161a"; Rectangle { width: parent.width * f.part; height: parent.height; radius: 6; color: f.low ? art.red : f.charging ? art.green : art.blue } }
        Text1 { x: 100; y: 524; size: 30; color: "white"; text: f.socText + (f.socUnit ? " %" : "") }

        // ---- the pages
        Text1 { visible: !art.stages.length; x: 500; y: 330; width: 1360; horizontalAlignment: Text.AlignHCenter; size: 40; color: "#a6a9b2"; text: f.cable ? f.until : "The first stage begins with the first metres" }
        Repeater {                                // stages still to come
            model: art.stages.length ? 5 - art.stages.length : 0
            Rectangle {
                x: 490 + (art.stages.length + index) * 277; y: 154; width: 262; height: 440; radius: 10
                color: "transparent"; border { width: 2; color: "#33363f" }
                Text1 { x: 18; y: 8; size: 36; color: "#4a4e5a"; text: "SS " + (art.stages.length + index + 1) }
            }
        }
        Row {
            x: 490; y: 154; spacing: 15
            Repeater {
                model: art.stages.length
                Rectangle {
                    id: card
                    readonly property var s: art.stages[index] || ({n: 0, up: [], down: [], engine: [], m: 0, secs: 0, used: 0, back: 0, there: false})
                    readonly property bool open: index === art.stages.length - 1 && !f.cable
                    width: 262; height: 440; radius: 10; color: art.paper
                    Rectangle { width: parent.width; height: 58; radius: 10; color: card.open ? art.red : art.ink; Rectangle { y: 40; width: parent.width; height: 18; color: parent.color } }
                    Text1 { x: 18; y: 8; size: 36; color: "white"; text: "SS " + card.s.n }
                    Text1 { anchors { right: parent.right; rightMargin: 18 } y: 16; size: 26; color: "white"; text: card.open ? "now" : F.time(card.s.secs) }
                    Repeater {                    // its minutes: used above the line, won back below it
                        model: card.s.up.length
                        Item {
                            x: 20 + index * 46; y: 214
                            Rectangle { width: 38; height: Math.min(140, Math.max(2, card.s.up[index] / art.top_ * 140)); y: -height; color: card.s.engine[index] > 0.5 ? art.yellow : art.blue }
                            Rectangle { width: 38; height: Math.min(60, (card.s.down[index] || 0) / art.top_ * 140); y: 3; color: art.green }
                        }
                    }
                    Rectangle { x: 20; y: 214; width: 222; height: 3; color: art.ink }
                    readonly property var says: [["Distance", card.s.there ? F.unit(card.s.m / 1000, 1, "km") : "--"], ["Average", card.s.there && card.s.secs > 0 ? F.unit(card.s.m / card.s.secs * 3.6, 0, "km/h") : "--"],
                                f.kw ? ["Used", F.unit(card.s.used, 1, "kWh")] : f.fuel ? [f.has.fuel, F.unit(card.s.used, 2, "l")] : ["Drive power", F.unit(card.s.up.length ? card.s.up.reduce(function(a, b) { return a + b }, 0) / card.s.up.length : undefined, 0, "%")],
                                f.kw ? ["Won back", F.unit(card.s.back, 1, "kWh")] : f.fuel ? [F.label("l/100 km"), card.s.m > 300 ? F.fixed(F.economy(100000 * card.s.used / card.s.m, true), 1) : "--"] : ["Petrol on", F.unit(card.s.engine.length ? 100 * card.s.engine.reduce(function(a, b) { return a + b }, 0) / card.s.engine.length : undefined, 0, "%")]]
                    Repeater {
                        model: 4
                        Item {
                            readonly property var fact: card.says[index] || ["", ""]
                            x: 18; y: 278 + index * 39; width: 226; height: 36
                            Text1 { size: 25; color: art.pale; text: parent.fact[0] }
                            Text1 { anchors.right: parent.right; size: 28; color: art.ink; text: parent.fact[1] }
                        }
                    }
                }
            }
        }
        Row {
            x: 60; y: 622
            Repeater {
                model: f.list.length
                Item {
                    width: 1800 / f.list.length; height: 80
                    Text1 { size: 25; color: "#a6a9b2"; text: f.list[index] ? f.list[index][0] : "" }
                    Value { base: 66; size: 38; color: art.paper; text: f.list[index] ? f.list[index][1] : "" }
                }
            }
        }
    }
}
