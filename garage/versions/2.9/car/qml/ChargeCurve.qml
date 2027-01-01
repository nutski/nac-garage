// The battery's % while it charges: what was, now, and dotted how it goes on (worked out). For the page "My car" and for the designs.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: curve
    property var charge: null                     // live.charge of the recorder: {on, secs, steps: [[second, %], ...]}
    property var plan: ({})                       // Trips.js, charging(): {minutes, ...}
    property int target: 80
    property real u: 1
    property real size: 24 * u                    // of the words
    property color line: Style.ambiance.color_power
    property color soft: Style.ambiance.color_info
    readonly property var steps: charge && charge.steps ? charge.steps : []
    readonly property real last: steps.length ? steps[steps.length - 1][0] : 0
    readonly property real secs: charge ? charge.on === 1 ? Math.max(last, 10 * Math.floor(charge.secs / 10)) : charge.secs : 0            // it goes on every ten seconds, not every second
    readonly property int rest: charge && charge.on === 1 && plan.minutes > 0 ? Math.ceil(plan.minutes) : 0        // whole minutes
    readonly property bool ahead: rest > 0
    readonly property real whole: Math.max(600, secs + rest * 60) * 1.06                                            // seconds over the whole width
    readonly property real low: steps.length ? Math.max(0, Math.floor((steps[0][1] - 6) / 10) * 10) : 0
    readonly property real floor_: height - size * 1.7
    function px(s) { return s / whole * width }
    function py(percent) { return floor_ - (percent - low) / (104 - low) * floor_ }
    readonly property real nowX: px(secs)
    readonly property real nowY: steps.length ? py(steps[steps.length - 1][1]) : floor_
    readonly property string drawn: [steps.length, last, secs, rest, target].join()          // the list itself is a new one every second
    onDrawnChanged: paper.requestPaint()

    Canvas {
        id: paper
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onPaint: {
            var g = getContext("2d"), s = curve.steps, n = s.length, i, c = curve.line, base = curve.floor_
            g.clearRect(0, 0, width, height)
            if (!n) return
            var way = function() {                // the % rise in steps, the battery does not: straight from one step to the next
                g.beginPath(); g.moveTo(curve.px(s[0][0]), curve.py(s[0][1]))
                for (i = 1; i < n; i++) g.lineTo(curve.px(s[i][0]), curve.py(s[i][1]))
                g.lineTo(curve.nowX, curve.nowY)
            }
            var fill = g.createLinearGradient(0, curve.py(100), 0, base)
            fill.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 0.85)); fill.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0.12))
            way(); g.lineTo(curve.nowX, base); g.lineTo(curve.px(s[0][0]), base); g.closePath(); g.fillStyle = fill; g.fill()
            g.lineJoin = "round"
            way(); g.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.3); g.lineWidth = 9 * curve.u; g.stroke()
            way(); g.strokeStyle = "#ffffff"; g.lineWidth = 3 * curve.u; g.stroke()
            g.fillStyle = Qt.rgba(1, 1, 1, 0.45)
            var y = curve.py(curve.target)
            if (y > 0) g.fillRect(0, y, width, Math.max(1, curve.u))
            g.fillRect(0, base, width, Math.max(1, curve.u))
            if (!curve.ahead) return
            var end = curve.px(curve.secs + curve.rest * 60), dots = Math.max(1, Math.floor((end - curve.nowX) / (15 * curve.u)))
            g.fillStyle = "#ffffff"
            for (i = 1; i <= dots; i++) { g.beginPath(); g.arc(curve.nowX + (end - curve.nowX) * i / dots, curve.nowY + (y - curve.nowY) * i / dots, 2.4 * curve.u, 0, 7); g.fill() }
        }
    }
    Rectangle { visible: curve.steps.length > 0; width: 20 * curve.u; height: width; radius: width / 2; x: curve.nowX - width / 2; y: curve.nowY - height / 2; color: "white" }
    Text1 { x: parent.width - width; y: curve.py(curve.target) - height - 2 * curve.u; size: curve.size; color: curve.soft; text: curve.target + " %"; visible: y > -height / 2 }
    Text1 { x: 0; y: parent.height - height; size: curve.size; color: curve.soft; text: curve.steps.length ? "plugged in \u00b7 " + curve.steps[0][1] + " %" : ""; visible: curve.nowX - now.width / 2 > width + 10 * curve.u }
    Text1 { id: now; x: Math.max(0, Math.min(parent.width - width, curve.nowX - width / 2)); y: parent.height - height; size: curve.size; color: curve.soft; text: !curve.charge ? "" : curve.charge.on ? "now" : "ended" }
    Text1 {
        x: Math.min(parent.width - width, curve.px(curve.secs + curve.rest * 60) - width / 2); y: parent.height - height
        visible: curve.ahead && x > now.x + now.width + 10 * curve.u
        size: curve.size; color: curve.soft
        text: curve.target + " %"
    }
}
