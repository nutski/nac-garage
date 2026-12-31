// One more value under the landscape (Hills.qml): over the same time, but with a scale of its own. For what heating and climate take in the electric car.
import QtQuick 2.0
import UiKit 1.0
import "Land.js" as Land

Canvas {
    id: strip
    property var hills: null
    property string key: "heat"                   // which of the landscape's lists
    property real factor: 1                       // kW for 1 % of the gauge; 1: the % themselves
    property var steps: [1, 2, 3, 5, 8]           // the scale ends at one of them
    property real full: steps[0]                  // grows with the drive and never shrinks during it
    property real length: 0
    property color colour: Style.ambiance.color_orange
    property real u: 1
    readonly property var land: hills ? hills.land : null
    onLandChanged: measure()
    onFactorChanged: { full = 0; measure() }
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    function measure() {
        if (!land || !land[key]) return
        var highest = Math.max.apply(null, land[key]) * factor, i = 0
        while (i < steps.length - 1 && highest > steps[i]) i++
        full = hills.length < length ? steps[i] : Math.max(full, steps[i])
        length = hills.length
        requestPaint()
    }
    onPaint: {
        var g = getContext("2d"), list = land && land[key] ? Land.smooth(land[key], 2) : [], n = list.length, base = height - 1.5 * u, one = (height - 4 * u) / full * factor, c = colour
        g.clearRect(0, 0, width, height)
        if (n < 2) return
        var way = function() { g.beginPath(); g.moveTo(0, base - Math.min(full / factor, list[0]) * one); for (var i = 1; i < n; i++) g.lineTo(i * width / (n - 1), base - Math.min(full / factor, list[i]) * one) }
        var fill = g.createLinearGradient(0, 0, 0, base)
        fill.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 0.7)); fill.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0.12))
        way(); g.lineTo(width, base); g.lineTo(0, base); g.closePath(); g.fillStyle = fill; g.fill()
        g.lineJoin = "round"
        way(); g.strokeStyle = c; g.lineWidth = 2.4 * u; g.stroke()
        g.fillStyle = Qt.rgba(0.85, 0.95, 1, 0.4); g.fillRect(0, base, width, Math.max(1, 1.2 * u))
    }
}
