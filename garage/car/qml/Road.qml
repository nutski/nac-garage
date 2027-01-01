// How high the road was, as a thin line in the sky of the landscape: over the same time as the hills of the drive's energy. Only where the car's navigation said the height; drawn anew
// when the course of the drive is read again, once a minute.
import QtQuick 2.0
import UiKit 1.0
import "Land.js" as Land
import "Format.js" as F

Canvas {
    id: road
    property var course: null                     // Course.qml
    property real u: 1
    property real length: 0                       // of the drive in seconds, as the landscape has it
    readonly property var live: course ? course.live : ({})
    readonly property var pieces: !course || !live.drive || !(length > 0) ? [] : Land.road(course.drive.high, course.drive.column || 60, Math.max(60, length), live.drive.rise)
    visible: pieces.length > 0 && F.hillsShown()          // "Hills" off: no line about them
    onPiecesChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onPaint: {
        var g = getContext("2d"), h = height - 8 * u
        g.clearRect(0, 0, width, height)
        g.lineJoin = "round"; g.lineWidth = 2.5 * u; g.strokeStyle = "rgba(255,255,255,0.75)"
        for (var i = 0; i < pieces.length; i++) {
            var p = pieces[i]
            g.beginPath(); g.moveTo(p[0][0] * width, 4 * u + h * (1 - p[0][1]))
            for (var k = 1; k < p.length; k++) g.lineTo(p[k][0] * width, 4 * u + h * (1 - p[k][1]))
            g.stroke()
        }
    }
}
