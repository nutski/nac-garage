// Three claws of light that fill from below. They are painted once; what is seen of them is only cut.
import QtQuick 2.0

Item {
    id: claws
    property real part: 0
    property color light: "#65e6fc"
    property bool mirrored: false
    width: 560; height: 470
    function paint(g, on) {
        g.clearRect(0, 0, width, height)
        g.save()
        if (mirrored) { g.translate(width, 0); g.scale(-1, 1) }
        for (var i = 0; i < 3; i++) {
            var x = 20 + i * 158, s = 1 - i * 0.09, y = height * (1 - s)
            var path = function() { g.beginPath(); g.moveTo(x + 214, y); g.quadraticCurveTo(x + 84, height * 0.42, x, height - 4); g.lineTo(x + 62, height - 34); g.quadraticCurveTo(x + 138, height * 0.52, x + 214, y); g.closePath() }
            path()
            if (on) {
                var c = g.createLinearGradient(x, 0, x + 226, 0), l = light
                c.addColorStop(0, Qt.rgba(l.r, l.g, l.b, 0.85)); c.addColorStop(0.5, Qt.rgba(l.r + (1 - l.r) * 0.35, l.g + (1 - l.g) * 0.35, l.b + (1 - l.b) * 0.35, 1)); c.addColorStop(1, Qt.rgba(l.r, l.g, l.b, 0.75))
                g.lineJoin = "round"
                ;[26, 14].forEach(function(w) { g.lineWidth = w; g.strokeStyle = Qt.rgba(l.r, l.g, l.b, 0.12); g.stroke() })
                g.fillStyle = c; g.fill()
            } else { g.fillStyle = "rgba(120,150,180,0.10)"; g.fill(); g.lineWidth = 1.5; g.strokeStyle = "rgba(120,150,180,0.35)"; g.stroke() }
        }
        g.restore()
    }
    onLightChanged: lit.requestPaint()
    Canvas { anchors.fill: parent; onPaint: claws.paint(getContext("2d"), false) }
    Item {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: claws.height * Math.max(0, Math.min(1, claws.part)); clip: true
        Canvas { id: lit; width: claws.width; height: claws.height; y: parent.height - height; onPaint: claws.paint(getContext("2d"), true) }
    }
}
