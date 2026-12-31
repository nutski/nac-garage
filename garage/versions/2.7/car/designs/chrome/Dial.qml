// A round instrument: a face that is painted once, words on it, and a needle that turns when its value changes.
import QtQuick 2.0
import "../../qml"

Item {
    id: dial
    property real at: 0                           // 0..1: where the needle stands
    property bool on: true                        // there is a value
    property real from: -130                      // degrees from straight up
    property real to: 130
    property var words: []                        // [[0..1, text], ...]
    property int parts: 10                        // long marks
    property int small: 5                         // short marks for each long one
    property var zones: []                        // [[from 0..1, to, colour], ...]
    property color ink: "white"
    property color hand: "#ff4a1c"
    property color hub: "#1a1a1a"
    property real wordSize: 30
    property real wordAt: 0.70                    // of the radius
    property real rimAt: 0.94
    property real zoneWide: 0.05
    property bool slim: false                     // a thin needle with a tail
    readonly property real r: Math.min(width, height) / 2
    function turn(x) { return from + Math.max(0, Math.min(1, x)) * (to - from) }

    Canvas {
        id: face
        anchors.fill: parent
        onWidthChanged: requestPaint()
        Connections { target: dial; onZonesChanged: face.requestPaint(); onInkChanged: face.requestPaint(); onPartsChanged: face.requestPaint() }
        onPaint: {
            var g = getContext("2d"), r = dial.r, cx = width / 2, cy = height / 2, n = dial.parts * dial.small, i
            var rad = function(x) { return (dial.turn(x) - 90) * Math.PI / 180 }
            g.clearRect(0, 0, width, height)
            for (i = 0; i < dial.zones.length; i++) {
                var z = dial.zones[i]
                g.beginPath(); g.lineWidth = r * dial.zoneWide; g.strokeStyle = z[2]
                g.arc(cx, cy, r * (dial.rimAt - dial.zoneWide / 2), rad(z[0]), rad(z[1]), false); g.stroke()
            }
            g.strokeStyle = String(dial.ink)
            for (i = 0; i <= n; i++) {
                var a = rad(i / n), big = i % dial.small === 0, inner = r * (dial.rimAt - (big ? 0.11 : 0.06))
                g.beginPath(); g.lineWidth = big ? Math.max(2, r * 0.018) : Math.max(1, r * 0.008)
                g.moveTo(cx + Math.cos(a) * r * dial.rimAt, cy + Math.sin(a) * r * dial.rimAt)
                g.lineTo(cx + Math.cos(a) * inner, cy + Math.sin(a) * inner); g.stroke()
            }
        }
    }
    Repeater {
        model: dial.words.length
        Text1 {
            readonly property var word: dial.words[index] || [0, ""]
            readonly property real a: (dial.turn(word[0]) - 90) * Math.PI / 180
            x: dial.width / 2 + Math.cos(a) * dial.r * dial.wordAt - width / 2; y: dial.height / 2 + Math.sin(a) * dial.r * dial.wordAt - height / 2
            size: dial.wordSize; color: dial.ink; text: word[1]
        }
    }
    Item {
        anchors.centerIn: parent
        width: 1; height: 1
        rotation: dial.turn(dial.on ? dial.at : 0)
        opacity: dial.on ? 1 : 0.35
        Rectangle { antialiasing: true; width: dial.r * (dial.slim ? 0.022 : 0.045); height: dial.r * (dial.slim ? 1.06 : 0.84); radius: width / 2; x: -width / 2; y: -dial.r * 0.84; color: dial.hand }
    }
    Rectangle { anchors.centerIn: parent; width: dial.r * (dial.slim ? 0.13 : 0.2); height: width; radius: width / 2; color: dial.hub; antialiasing: true }
}
