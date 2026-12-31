// Orbit: the battery is a planet, as full of light as it is charged. Its rings are the ways it takes you: in town, on country roads and on the highway (e-2008), or your own pace and what the car says (508).
import QtQuick 2.0
import "../../qml/Format.js" as F
import "../../qml"

Item {
    id: art
    property var stage: null
    readonly property color cyan: "#65e6fc"
    readonly property color soft: "#93a7c4"
    readonly property color green: "#b2e04a"
    readonly property color orange: "#ff9a3d"
    readonly property color mark: f.wins ? green : f.engine ? orange : cyan
    readonly property color glow: f.low ? "#ff9a3d" : f.charging ? "#b2e04a" : "#65e6fc"
    readonly property int px: 640
    readonly property int py: 372
    Facts { id: f; stage: art.stage }
    // [[name, km, colour], ...], the shortest first
    readonly property var rings: {
        var l = [], r = f.roads
        if (r.length >= 5) l = [["Highway 120", r[4].on, "#5a8dff"], ["City", r[0].on, "#65e6fc"], ["B roads", r[1].on, "#c49bff"]]
        else if (f.reach) l = [["Own pace, least", f.reach[0], "#5a8dff"], ["Own pace, most", f.reach[1], "#c49bff"]]
        if (f.range !== undefined) l.push(["The car says", f.range, "white"])
        return l.filter(function(x) { return x[1] > 0 }).sort(function(a, b) { return a[1] - b[1] })
    }
    readonly property string drawn: rings.map(function(r, i) { return rx(i) + String(r[2]) }).join()          // painted anew only when a ring has moved
    onDrawnChanged: { behind.requestPaint(); front.requestPaint() }
    readonly property real longest: rings.length ? rings[rings.length - 1][1] : 1
    function rx(i) { return 8 * Math.round(Math.max(250 + 62 * i, 640 * rings[i][1] / longest) / 8) }          // true to scale, as long as the names have room
    function half(g, ahead) {
        g.clearRect(0, 0, 1920, 720)
        rings.forEach(function(r, i) {
            var a = rx(i), b = a * 0.30, n = 90, k, t
            ;[[9, 0.14], [2.6, 1]].forEach(function(s) {
                g.beginPath(); g.lineWidth = s[0]; g.strokeStyle = r[2]; g.globalAlpha = s[1] * (ahead ? 1 : 0.4)
                for (k = 0; k <= n; k++) { t = Math.PI * k / n * (ahead ? 1 : -1); var x = a * Math.cos(t), y = b * Math.sin(t); g[k ? "lineTo" : "moveTo"](px + x * 0.985 + y * 0.17, py - x * 0.17 + y) }
                g.stroke()
            })
        })
        g.globalAlpha = 1
    }

    Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: "space.jpg" }
    Board {
        id: board
        Canvas { id: behind; anchors.fill: parent; onPaint: art.half(getContext("2d"), false) }
        Item {                                    // the planet: dark, and lit from below as far as it is charged
            x: art.px - 190; y: art.py - 190; width: 380; height: 380
            Image { anchors.fill: parent; asynchronous: true; source: "dark.png" }
            Item {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 20 + 340 * f.part; clip: true
                Image { width: 380; height: 380; y: parent.height - 380; asynchronous: true; source: f.low ? "orange.png" : f.charging ? "green.png" : "blue.png" }
            }
            Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 104; size: 128; style: Text.Outline; styleColor: "#40000814"; text: f.socText }
            Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 246; size: 34; text: f.soc === undefined ? "" : f.charging ? "%, charging" : f.fuel ? "% in the tank" : "%" }
        }
        Canvas { id: front; anchors.fill: parent; onPaint: art.half(getContext("2d"), true) }
        Repeater {                                // the rings by name, the longest first, and a dot on each of them
            model: art.rings.length
            Item {
                readonly property var r: art.rings[index] || ["", 0, "white"]
                readonly property real a: index < art.rings.length ? art.rx(index) : 0
                readonly property int base: 366 + (art.rings.length - 1 - index) * 58
                Rectangle { x: art.px + parent.a * 0.985 - 11; y: art.py - parent.a * 0.17 - 11; width: 22; height: 22; radius: 11; color: "#0a1220"; border { width: 6; color: parent.r[2] } }
                Rectangle { x: 1440; y: parent.base - 22; width: 20; height: 20; radius: 10; color: parent.r[2] }
                Value { x: 1476; base: parent.base; size: 29; color: art.soft; text: parent.r[0] }
                Value { x: 1860 - width; base: parent.base; size: 42; text: (parent.r[0] === "The car says" ? "" : "\u2248 ") + F.unit(parent.r[1], 0, "km") }
            }
        }

        Text1 { x: 60; y: 32; size: 46; text: f.clock }
        Text1 { x: 205; y: 42; size: 32; color: art.soft; text: f.air + (f.mode ? "  \u00b7  " + f.mode : "") }
        Text1 { anchors { right: parent.right; rightMargin: 60 } y: 42; width: Math.min(implicitWidth, 620); elide: Text.ElideRight; size: 32; color: art.soft; text: f.song }

        Column {
            x: 1440; y: 118; spacing: 4
            Row { spacing: 14
                Rectangle { width: 20; height: 20; radius: 10; color: art.mark; visible: f.known; anchors.verticalCenter: parent.verticalCenter }
                Text1 { size: 30; color: art.soft; text: f.doing }
            }
            Big { size: 104; small: 40; value: f.power; unit: f.powerUnit }
        }
        Text1 { x: 60; y: 596; width: 1800; elide: Text.ElideRight; size: 30; color: f.loud ? art.green : "white"; text: f.say }
        Row {
            x: 60; y: 640
            Repeater {
                model: f.list.length
                Item {
                    width: 1800 / f.list.length; height: 44
                    Value { id: name_; base: 32; size: 25; color: art.soft; text: f.list[index] ? f.list[index][0] : "" }
                    Value { x: name_.width + 12; base: 32; size: 32; text: f.list[index] ? f.list[index][1] : "" }
                }
            }
        }
    }
}
