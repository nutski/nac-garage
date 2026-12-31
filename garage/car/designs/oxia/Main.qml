// Oxia: a car made of thin lines. The cells in its floor are the battery, the arrows between them and the wheels the energy: to the wheels when it is used, back when it is won.
import QtQuick 2.0
import "../../qml/Format.js" as F
import "../../qml"

Item {
    id: art
    property var stage: null
    readonly property color line: "#4fd8ff"
    readonly property color soft: "#6f93a8"
    readonly property color green: "#a6e22e"
    readonly property color orange: "#ff8b2b"
    readonly property color flow: f.wins ? green : f.engine ? orange : line
    Facts { id: f; stage: art.stage }
    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#02060c" } GradientStop { position: 0.62; color: "#06182a" } GradientStop { position: 0.63; color: "#030b14" } GradientStop { position: 1; color: "#010307" } } }
    Board {
        Canvas {                                  // floor and car, once
            anchors.fill: parent
            onPaint: {
                var g = getContext("2d"), i, k, x, y
                g.clearRect(0, 0, width, height)
                g.lineWidth = 1; g.strokeStyle = "rgba(79,216,255,0.16)"
                for (i = -14; i <= 14; i++) { g.beginPath(); g.moveTo(960 + i * 46, 452); g.lineTo(960 + i * 190, 720); g.stroke() }
                for (i = 0; i < 8; i++) { y = 452 + 268 * Math.pow(i / 7, 1.9); g.beginPath(); g.moveTo(0, y); g.lineTo(1920, y); g.stroke() }
                // the outline, from the nose over the roof to the tail
                var top = [[452, 410], [458, 380], [520, 352], [700, 316], [800, 262], [880, 212], [1000, 198], [1120, 206], [1240, 258], [1360, 296], [1462, 300], [1470, 340], [1454, 408]]
                var spline = function(p) {
                    g.moveTo(p[0][0], p[0][1])
                    for (var i = 1; i < p.length - 1; i++) g.quadraticCurveTo(p[i][0], p[i][1], (p[i][0] + p[i + 1][0]) / 2, (p[i][1] + p[i + 1][1]) / 2)
                    g.lineTo(p[p.length - 1][0], p[p.length - 1][1])
                }
                var under = function() { g.lineTo(1416, 440); g.arc(1300, 440, 92, 0, Math.PI, true); g.lineTo(712, 440); g.arc(620, 440, 92, 0, Math.PI, true); g.lineTo(484, 440); g.closePath() }
                var body = g.createLinearGradient(0, 170, 0, 450)
                body.addColorStop(0, "rgba(79,216,255,0.16)"); body.addColorStop(1, "rgba(79,216,255,0.02)")
                g.beginPath(); spline(top); under(); g.fillStyle = body; g.fill()
                g.save(); g.beginPath(); spline(top); under(); g.clip()
                g.strokeStyle = "rgba(79,216,255,0.20)"; g.lineWidth = 1
                for (x = 480; x < 1460; x += 35) { g.beginPath(); g.moveTo(x, 450); g.lineTo(x + (x - 960) * -0.10, 170); g.stroke() }
                for (k = 0; k < 7; k++) { g.beginPath(); g.moveTo(470, 420 - k * 38); g.quadraticCurveTo(960, 396 - k * 46, 1460, 420 - k * 38); g.stroke() }
                g.restore()
                ;[[7, 0.12], [2.5, 1]].forEach(function(s) { g.lineWidth = s[0]; g.strokeStyle = "rgba(79,216,255," + s[1] + ")"; g.beginPath(); spline(top); under(); g.stroke() })
                g.lineWidth = 2; g.strokeStyle = "rgba(160,235,255,0.75)"                      // windows and door
                g.beginPath(); g.moveTo(800, 300); g.quadraticCurveTo(870, 232, 970, 222); g.lineTo(970, 298); g.closePath(); g.stroke()
                g.beginPath(); g.moveTo(990, 222); g.quadraticCurveTo(1110, 222, 1214, 278); g.lineTo(1190, 296); g.lineTo(990, 298); g.closePath(); g.stroke()
                g.beginPath(); g.moveTo(800, 300); g.lineTo(812, 380); g.moveTo(980, 222); g.lineTo(986, 380); g.stroke()
                ;[620, 1300].forEach(function(cx) {
                    g.strokeStyle = "rgba(79,216,255,0.95)"; g.lineWidth = 3; g.beginPath(); g.arc(cx, 440, 78, 0, 2 * Math.PI, false); g.stroke()
                    g.lineWidth = 1.5; g.beginPath(); g.arc(cx, 440, 56, 0, 2 * Math.PI, false); g.stroke(); g.beginPath(); g.arc(cx, 440, 13, 0, 2 * Math.PI, false); g.stroke()
                    for (i = 0; i < 10; i++) { var a = i * Math.PI / 5; g.beginPath(); g.moveTo(cx + 13 * Math.cos(a), 440 + 13 * Math.sin(a)); g.lineTo(cx + 56 * Math.cos(a + 0.18), 440 + 56 * Math.sin(a + 0.18)); g.stroke() }
                })
            }
        }
        Repeater {                                // the battery in the floor: twenty cells; or the tank before the rear wheels
            model: 20
            Rectangle {
                x: f.fuel ? 1004 + index * 9 : 742 + index * 22; y: 392; width: f.fuel ? 7 : 17; height: 40; radius: 2
                readonly property bool lit: f.part * 20 > index + 0.02
                color: lit ? (f.low ? art.orange : f.charging ? art.green : art.line) : "transparent"; opacity: lit ? 0.9 : 0.35
                border { width: 1; color: art.line }
            }
        }
        Repeater {                                // the arrows from the battery to the front wheel: as many as there is power
            model: 5
            Text1 {
                readonly property real strength: f.wins ? f.pull : f.push
                x: 870 - index * 32; y: 296; size: 84
                rotation: f.wins ? 0 : 180
                text: "\u203a"; color: art.flow; opacity: strength * 5 > index ? 1 : 0.12
            }
        }
        Rectangle { visible: !f.cable && (f.push > 0 || f.pull > 0); x: 542; y: 362; width: 156; height: 156; radius: 78; color: "transparent"; border { width: 6; color: art.flow } opacity: 0.35 + 0.65 * Math.max(f.push, f.pull) }
        Rectangle { visible: f.cable; x: 1450; y: 330; width: 420; height: 4; color: f.charging ? art.green : art.soft }           // the cable
        Rectangle { visible: f.cable; x: 1436; y: 318; width: 28; height: 28; radius: 14; color: f.charging ? art.green : art.soft }

        Text1 { x: 60; y: 32; size: 46; text: f.clock }
        Text1 { x: 205; y: 42; size: 32; color: art.soft; text: f.air + (f.mode ? "  \u00b7  " + f.mode : "") }
        Text1 { anchors { right: parent.right; rightMargin: 60 } y: 42; width: Math.min(implicitWidth, 620); elide: Text.ElideRight; size: 32; color: art.soft; text: f.song }

        Text1 { x: 60; y: 150; size: 30; color: art.flow; text: f.doing }
        Big { x: 60; y: 184; size: 130; small: 44; value: f.power; unit: f.powerUnit }
        Text1 { x: 60; y: 330; width: 400; wrapMode: Text.WordWrap; maximumLineCount: 2; size: 28; color: f.loud ? art.green : art.soft; text: f.say }
        Text1 { anchors { right: parent.right; rightMargin: 60 } y: 110; size: 30; color: art.soft; text: f.store }
        Big { anchors { right: parent.right; rightMargin: 60 } y: 144; width: implicitWidth; size: 130; small: 44; value: f.socText; unit: f.socUnit }
        Text1 { anchors { right: parent.right; rightMargin: 60 } y: 268; size: 46; color: art.line; text: f.range === undefined ? "" : f.rangeText + " " + F.label("km") }

        Rectangle { x: 60; y: 590; width: 1800; height: 1; color: art.line; opacity: 0.4 }
        Row {
            x: 60; y: 606
            Repeater {
                model: f.list.length
                Item {
                    width: 1800 / f.list.length; height: 80
                    Text1 { size: 25; color: art.soft; text: f.list[index] ? f.list[index][0] : "" }
                    Value { base: 68; size: 38; text: f.list[index] ? f.list[index][1] : "" }
                }
            }
        }
    }
}
