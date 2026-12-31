// The drive as a landscape. Above the line what drives the car (blue: the battery, orange: the petrol engine runs), below it what comes back (green). The start is at the left, now at
// the right; the last minutes get the most room. Drawn anew every two seconds and only while it is seen; nothing moves in between.
import QtQuick 2.0
import UiKit 1.0
import "Land.js" as Land

Canvas {
    id: hills
    property var course: null                     // live, near, drive, tick, kw: Course.qml, or the stage of a design
    property real u: 1
    property real high: 268 * u                   // height of the scale's top above the line
    property real below: 110 * u
    property bool frost: false                    // snow on the high parts
    readonly property real zero: high + 10 * u    // where the line is
    readonly property int n: Math.max(2, Math.floor(width / 3) + 1)                      // one value for three pixels
    readonly property var live: course ? course.live : ({})
    readonly property bool kw: !!course && course.kw
    readonly property int unit: course ? course.unit : 0           // 0 %, 1 kW, 2 l/h (a car without a drive battery: all of it is the engine's)
    readonly property real power: (unit === 2 ? live.lh : kw ? live.kw : live.needle) || 0
    property var land: null                       // what is drawn: {up, down, engine, heat}
    property real full: [50, 10, 5][unit]              // the scale's top; grows with the drive and never shrinks during it
    property real length: 0                       // of the drive in seconds, as drawn
    property int since: 0
    property int drawn: -1                        // the unit of what is drawn
    readonly property color used: unit === 2 ? petrol : Style.ambiance.color_power
    readonly property color back: Style.ambiance.color_charge
    readonly property color petrol: Style.ambiance.color_orange
    height: zero + below

    function measure() {
        if (!course || !live || !live.drive) return
        var now = live.drive.secs, l = Land.shape(course.near, course.drive, now, n)
        l.up = Land.smooth(l.up, 5); l.down = Land.smooth(l.down, 5)
        var highest = Math.max.apply(null, l.up.concat(l.down, [Math.abs(power)]))
        if (now < length || unit !== drawn) full = 0                // another drive has begun
        full = Math.max(full, Land.top(unit, highest))
        length = now; drawn = unit
        land = l
        requestPaint()
        since = 0
    }
    onNChanged: measure()
    onCourseChanged: measure()
    Connections {
        target: hills.course
        ignoreUnknownSignals: true
        onTickChanged: if (++hills.since >= 2 || !hills.land) hills.measure()
        onDriveChanged: hills.measure()
        onNearChanged: hills.measure()
    }
    onPaint: {
        var g = getContext("2d"), l = land, u = hills.u, zero = hills.zero, w = width
        g.clearRect(0, 0, width, height)
        if (!l) return
        var n = l.up.length, dx = w / (n - 1), one = high / full, i
        var ridge = function(list, k, closed) {
            g.beginPath()
            if (closed) { g.moveTo(0, zero); g.lineTo(0, zero - k * list[0]) } else g.moveTo(0, zero - k * list[0])
            for (var i = 1; i < n; i++) g.lineTo(i * dx, zero - k * list[i])
            if (closed) { g.lineTo(w, zero); g.closePath() }
        }
        var body = function(clear) {              // blue, and orange where the petrol engine ran
            var c = g.createLinearGradient(0, 0, w, 0), a = function(x) { return Qt.rgba(x.r, x.g, x.b, clear) }, r = Land.runs(l.engine), soft = 0.004
            c.addColorStop(0, a(r.length && r[0][0] === 0 ? petrol : used))
            for (var i = 0; i < Math.min(r.length, 40); i++) {
                var from = r[i][0] / n, to = r[i][1] / n
                if (from > 0) { c.addColorStop(Math.max(0, from - soft), a(used)); c.addColorStop(from, a(petrol)) }
                if (to < 1) { c.addColorStop(to, a(petrol)); c.addColorStop(Math.min(1, to + soft), a(used)) }
            }
            return c
        }
        var shade = g.createLinearGradient(0, zero - high, 0, zero)
        shade.addColorStop(0, "rgba(3,7,15,0)"); shade.addColorStop(1, "rgba(3,7,15,0.80)")
        ridge(l.up, one, true); g.fillStyle = body(0.62); g.fill(); g.fillStyle = shade; g.fill()
        g.lineWidth = Math.max(1, 1.2 * u); g.strokeStyle = body(0.30)
        for (i = 1; i < 4; i++) { ridge(l.up, one * (1 - i / 4), false); g.stroke() }
        var won = g.createLinearGradient(0, zero, 0, height), b = back
        won.addColorStop(0, Qt.rgba(b.r, b.g, b.b, 0.75)); won.addColorStop(1, Qt.rgba(b.r, b.g, b.b, 0.12))
        ridge(l.down, -one, true); g.fillStyle = won; g.fill()
        g.lineJoin = "round"
        ridge(l.down, -one, false); g.strokeStyle = Qt.rgba(b.r, b.g, b.b, 0.9); g.lineWidth = 2 * u; g.stroke()
        if (frost) {                              // snow on what is higher than most of it
            var from = zero - high * 0.42, snow = g.createLinearGradient(0, zero - high, 0, from)
            snow.addColorStop(0, "rgba(240,248,255,0.95)"); snow.addColorStop(0.75, "rgba(240,248,255,0.7)"); snow.addColorStop(1, "rgba(240,248,255,0)")
            g.save(); g.beginPath(); g.rect(0, 0, w, from); g.clip(); ridge(l.up, one, true); g.fillStyle = snow; g.fill(); g.restore()
        }
        ridge(l.up, one, false)
        g.strokeStyle = body(0.18); g.lineWidth = 9 * u; g.stroke()                       // a little light around the ridge
        g.strokeStyle = body(1); g.lineWidth = 2.8 * u; g.stroke()
    }
}
