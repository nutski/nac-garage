// How fast the battery of the electric car can be charged: kW over %, a pale line for each temperature, and in bright the way from here to 80 % (or 100). Everything of it is "about"
// (Charge.js). At a cable the white line is what really came in, worked out from the rising %.
import QtQuick 2.0
import UiKit 1.0
import "Charge.js" as C

Item {
    id: map
    property var soc                              // %
    property var temp                             // of the battery, about
    property var outside
    property var steps: []                        // of the time at the cable: [[second, %], ...]
    property var kw                               // what comes in at this moment, else what a fast charger could give
    property var most                             // the charger's limit, as far as it is one
    property real times: 1                        // the battery takes more or less than thought: so many times
    property real u: 1
    property color line: Style.ambiance.color_power
    property color soft: Style.ambiance.color_info
    readonly property var temps: [-10, 0, 10, 20, 30]
    readonly property bool known: soc !== undefined && temp !== undefined && soc < 100
    readonly property int target: known ? C.goal(soc) : 80
    readonly property real floor_: height - 38 * u
    readonly property real could: known ? C.power(soc, temp) : 0
    function px(percent) { return percent / 100 * width }
    function py(x) { return floor_ - x / 108 * floor_ }
    readonly property string drawn: [known, soc, known ? Math.round(temp * 2) : 0, outside === undefined ? "" : Math.round(outside), steps.length, most === undefined ? "" : Math.round(most * 2), Math.round(times * 20)].join()
    onDrawnChanged: paper.requestPaint()

    Canvas {
        id: paper
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var g = getContext("2d"), u = map.u, c = map.line, i, k, base = map.floor_
            g.clearRect(0, 0, width, height)
            g.lineJoin = "round"
            g.fillStyle = "rgba(216,242,255,0.16)"
            for (i = 25; i <= 100; i += 25) g.fillRect(0, map.py(i), width, 1)
            g.fillStyle = "rgba(216,242,255,0.5)"; g.fillRect(0, base, width, Math.max(1, 1.5 * u))
            for (k = 0; k < map.temps.length; k++) {
                g.beginPath()
                for (i = 0; i <= 100; i++) g.lineTo(map.px(i), map.py(C.power(i, map.temps[k])))
                g.strokeStyle = "rgba(157,180,201,0.55)"; g.lineWidth = 1.5 * u; g.stroke()
            }
            if (map.known) {
                var way = C.way(map.soc, map.target, map.temp, map.outside === undefined ? map.temp : map.outside, map.most).points
                var draw = function() {
                    g.beginPath()
                    for (i = 0; i < way.length; i++) g.lineTo(map.px(way[i][0] + (i ? 0.5 : 0)), map.py(Math.min(104, way[i][1] * map.times)))
                    g.lineTo(map.px(map.target), map.py(Math.min(104, way[way.length - 1][1] * map.times)))
                }
                var fill = g.createLinearGradient(0, map.py(100), 0, base)
                fill.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 0.7)); fill.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0.12))
                draw(); g.lineTo(map.px(map.target), base); g.lineTo(map.px(map.soc), base); g.closePath(); g.fillStyle = fill; g.fill()
                draw(); g.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.2); g.lineWidth = 9 * u; g.stroke()
                draw(); g.strokeStyle = c; g.lineWidth = 3 * u; g.stroke()
            }
            var real = C.measured(map.steps)
            if (real.length > 1) {
                g.beginPath()
                for (i = 0; i < real.length; i++) g.lineTo(map.px(real[i][0]), map.py(Math.min(104, real[i][1])))
                g.strokeStyle = "#ffffff"; g.lineWidth = 3 * u; g.stroke()
            }
        }
    }
    Repeater {                                    // how warm each line is: on its flat part at the left
        model: map.temps
        Text1 { x: map.px(12) - width / 2; y: map.py(C.power(12, modelData)) - height + 1 * u; size: 20 * u; color: map.soft; text: (modelData < 0 ? "\u2212" + -modelData : modelData) + " \u00b0C" }
    }
    Repeater {                                    // kW, at the right where the lines are low
        model: [50, 100]
        Text1 { x: map.width - width; y: map.py(modelData) - height; size: 20 * u; color: map.soft; text: modelData + " kW" }
    }
    Repeater {
        model: [0, 20, 40, 60, 80, 100]
        Text1 { x: Math.max(0, Math.min(map.width - width, map.px(modelData) - width / 2)); y: map.floor_ + 6 * u; size: 22 * u; color: map.soft; text: modelData + " %" }
    }
    Rectangle {
        visible: map.known
        width: 22 * u; height: width; radius: width / 2
        x: map.known ? map.px(map.soc) - width / 2 : 0; y: map.py(Math.min(104, map.kw !== undefined ? map.kw : map.could)) - height / 2
        color: "white"; border { width: 5 * u; color: map.line }
    }
}
