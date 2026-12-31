// Paper: a poster of this drive. Each ray of the sun is a minute, outwards what was used, inwards what was won back. By day dark blue on cream, at night cream on dark blue.
import QtQuick 2.0
import "../../qml/Format.js" as F
import "../../qml"

Item {
    id: art
    property var stage: null
    Facts { id: f; stage: art.stage }
    readonly property bool dark: f.hour < 7 || f.hour >= 19 || f.hour >= 17 && (new Date()).getMonth() % 11 < 2          // in winter it gets dark earlier
    readonly property color paper: dark ? "#101a2b" : "#efe6d2"
    readonly property color ink: dark ? "#efe6d2" : "#1d2f4d"
    readonly property color pale: dark ? "#8b95a6" : "#8a8272"
    readonly property color red: dark ? "#ff7a5c" : "#d2452f"
    readonly property color green: dark ? "#9cc264" : "#4f8a3c"
    readonly property var m: f.minutes
    onMChanged: sun.requestPaint()
    onDarkChanged: sun.requestPaint()
    function days() { var n = new Date(); return n.getDate() + " " + ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][n.getMonth()] }

    Rectangle { anchors.fill: parent; color: art.paper }
    Board {
        Rectangle { anchors { fill: parent; margins: 26 } color: "transparent"; border { width: 2; color: art.ink } }
        Canvas {                                  // once a minute
            id: sun
            x: 660; y: 36; width: 648; height: 648
            onPaint: {
                var g = getContext("2d"), up = art.m.up, down = art.m.down, eng = art.m.engine, n = up.length, c = width / 2, r0 = 128, i
                g.clearRect(0, 0, width, height)
                var places = n <= 30 ? 30 : n <= 60 ? 60 : n, high = Math.max.apply(null, up.concat([f.kw ? 20 : f.fuel ? 8 : 60])), low = Math.max.apply(null, down.concat([f.kw ? 10 : 30]))
                g.lineCap = "round"; g.lineWidth = Math.max(2, Math.min(13, 2 * Math.PI * r0 / places * 0.62))
                for (i = 0; i < places; i++) {
                    var a = 2 * Math.PI * i / places - Math.PI / 2, x = Math.cos(a), y = Math.sin(a)
                    if (i >= n) { g.fillStyle = String(art.pale); g.globalAlpha = 0.5; g.beginPath(); g.arc(c + x * (r0 + 6), c + y * (r0 + 6), 2, 0, 2 * Math.PI, false); g.fill(); g.globalAlpha = 1; continue }
                    g.strokeStyle = String((eng[i] || 0) > 0.5 && !f.fuel ? art.red : art.ink)
                    g.beginPath(); g.moveTo(c + x * (r0 + 8), c + y * (r0 + 8)); g.lineTo(c + x * (r0 + 12 + up[i] / high * 170), c + y * (r0 + 12 + up[i] / high * 170)); g.stroke()
                    if (down[i] > 0) { g.strokeStyle = String(art.green); g.beginPath(); g.moveTo(c + x * (r0 - 6), c + y * (r0 - 6)); g.lineTo(c + x * (r0 - 8 - down[i] / low * 52), c + y * (r0 - 8 - down[i] / low * 52)); g.stroke() }
                }
            }
        }
        Text1 { x: 684; width: 600; horizontalAlignment: Text.AlignHCenter; y: 318; size: 50; color: art.ink; text: f.cable ? f.socText + " %" : f.km }
        Text1 { x: 684; width: 600; horizontalAlignment: Text.AlignHCenter; y: 374; size: 24; color: art.pale; text: f.cable ? "in the battery" : f.km === "--" ? "" : F.label("km") }

        Text1 { x: 76; y: 66; size: 88; color: art.ink; text: art.days() }
        Text1 { x: 80; y: 172; width: 560; elide: Text.ElideRight; size: 34; color: art.pale; text: f.clock + (f.air ? "  \u00b7  " + f.air : "") + (f.mode ? "  \u00b7  " + f.mode : "") }
        Rectangle { x: 80; y: 238; width: 120; height: 8; color: art.red }
        Text1 { x: 80; y: 276; size: 30; color: art.pale; text: f.doing }
        Value { x: 78; base: 396; size: 96; color: f.wins ? art.green : f.engine && !f.fuel ? art.red : art.ink; text: f.power + (f.powerUnit ? " " + f.powerUnit : "") }
        Text1 { x: 80; y: 448; width: 540; wrapMode: Text.WordWrap; maximumLineCount: 2; size: 32; color: f.loud ? art.green : art.ink; text: f.say }
        Text1 { x: 80; y: 620; width: 560; elide: Text.ElideRight; size: 28; color: art.pale; text: f.song }

        Text1 { x: 1360; y: 66; size: 88; color: art.ink; text: f.socText + (f.socUnit ? " %" : "") }
        Text1 { x: 1364; y: 172; size: 34; color: art.pale; text: f.range === undefined ? "" : f.rangeText + " " + F.label("km") + " left" }
        Rectangle { x: 1364; y: 238; width: 480; height: 8; color: art.pale; opacity: 0.35 }
        Rectangle { x: 1364; y: 238; width: 480 * f.part; height: 8; color: f.low ? art.red : art.ink }
        Column {
            x: 1364; y: 278; spacing: 6
            Repeater {
                model: f.list.length
                Item {
                    width: 480; height: 56
                    Value { base: 40; size: 28; color: art.pale; text: f.list[index] ? f.list[index][0] : "" }
                    Value { anchors.right: parent.right; base: 40; size: 38; color: art.ink; text: f.list[index] ? f.list[index][1] : "" }
                    Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: art.pale; opacity: 0.4 }
                }
            }
        }
    }
}
