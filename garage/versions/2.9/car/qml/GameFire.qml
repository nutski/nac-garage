// Campfire: nothing to win. The battery, the time, and a fire. A touch makes it throw sparks.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: game
    property var play: null
    readonly property bool on: !!play && play.on
    property real t: 0
    property var sparks: []
    function step() {
        t += 0.05
        for (var i = 0; i < flames.count; i++) {
            var f = flames.itemAt(i), k = i * 1.7
            if (!f) continue
            f.tall = 0.88 + 0.10 * Math.sin(t * (3.1 + i * 0.6) + k) + 0.06 * Math.sin(t * 7.3 + k * 2)
            f.lean = 3.2 * Math.sin(t * (1.9 + i * 0.4) + k) + 1.4 * Math.sin(t * 5.1 + k)
        }
        glow.opacity = 0.20 + 0.05 * Math.sin(t * 4.3) + 0.03 * Math.sin(t * 9.1)
        for (i = 0; i < all.count; i++) {
            var s = all.itemAt(i)
            if (!s) continue
            s.life -= 0.05
            if (s.life <= 0) { if (Math.random() < 0.05) fly(s, 1); continue }
            s.x += s.vx * 0.05 + 0.8 * Math.sin(t * 3 + i); s.y += s.vy * 0.05
            s.opacity = Math.min(1, s.life / 1.5)
        }
    }
    function fly(s, k) { s.x = width / 2 + (Math.random() - 0.5) * 130; s.y = 520 - Math.random() * 90; s.vx = (Math.random() - 0.5) * 60 * k; s.vy = -(60 + Math.random() * 90) * k; s.life = 2 + Math.random() * 2.5 }
    Timer { interval: 50; repeat: true; running: game.on; onTriggered: game.step() }

    Image { anchors.horizontalCenter: parent.horizontalCenter; width: 1920; height: 720; source: "file:///opt/garage/icons/play_fire_sky.jpg" }
    Rectangle { id: glow; anchors.horizontalCenter: parent.horizontalCenter; y: 400; width: 360; height: 360; radius: 180; color: "#ff8a35"; opacity: 0.2; visible: false }
    Repeater {
        id: flames
        model: [[1, -34, 0.74], [1, 40, 0.62], [2, 0, 0.98], [3, -10, 0.98], [4, 6, 0.95]]       // picture, how far beside the middle, size
        Image {
            property real tall: 1
            property real lean: 0
            readonly property real size: modelData[2]
            source: "file:///opt/garage/icons/play_flame" + modelData[0] + ".png"
            x: game.width / 2 + modelData[1] - width / 2; y: 652 - height
            opacity: index < 2 ? 0.8 : 1
            transform: [Scale { origin.x: width / 2; origin.y: height; xScale: size * (2 - tall); yScale: size * tall }, Rotation { origin.x: width / 2; origin.y: height; angle: lean }]
        }
    }
    Repeater { id: all; model: 26; Rectangle { property real vx: 0; property real vy: 0; property real life: 0; width: 5; height: 5; radius: 2.5; color: index % 3 ? "#ffbe5a" : "#fff0b8"; opacity: 0 } }
    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 636; width: 236; height: 26; radius: 13; rotation: -5; color: "#3a2214" }
    MouseArea { anchors.fill: parent; objectName: "fire"; onPressed: { for (var i = 1; i < all.count; i += 2) if (all.itemAt(i)) game.fly(all.itemAt(i), 1.6) } }
    Text1 { x: 126; y: 36; size: 84; text: game.play ? game.play.level : "" }
    Text1 { x: 128; y: 138; size: 30; color: "#9aa7b4"; text: game.play ? game.play.cable : "" }
    Text1 { x: parent.width - 60 - width; y: 36; size: 84; text: game.play ? game.play.clock : "" }
    GameHead { play: game.play; plain: true }
}
