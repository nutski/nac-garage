// Night run: three lanes into the evening. The road consists of lines across it, each at its own depth; per picture only their place and colour change, so the NAC has little to do.
import QtQuick 2.3
import UiKit 1.0
import "Games.js" as G
import "Format.js" as F

Item {
    id: game
    property var play: null
    readonly property real w: width
    readonly property int sky: 330
    readonly property int n: 38                   // lines of the road
    property var g: G.nightBegin(Math.random)
    property real last: 0
    property int metres: 0
    property real energy: 1
    property bool over: false
    property bool isBest: false
    readonly property bool on: !!play && play.on && !over
    onOnChanged: last = 0

    function begin() { g = G.nightBegin(Math.random); over = false; last = 0 }
    function centre(s) { return w / 2 + G.bendAt(g.pos) * 0.2 * w * Math.pow(1 - Math.sqrt(s), 2.2) }                        // of the road at that depth
    function wide(s) { return 6 + 0.40 * Math.min(w, 1920) * s }                                                             // half of it
    function step() {
        var now = Date.now(), dt = last ? Math.min(0.1, (now - last) / 1000) : 0.033
        last = now
        G.nightStep(g, dt, Math.random)
        draw()
        metres = Math.floor(g.pos); energy = g.energy
        if (g.over) { isBest = play.score("night", metres); over = true }
    }
    function draw() {
        for (var i = 0; i < n; i++) {
            var l = lines.itemAt(i)
            if (!l) continue
            var from = centre(l.s)
            l.x = from; l.tilt = (centre(l.under) - from) / (l.height - 1)
            var odd = Math.floor((l.deep + g.pos) / 13) % 2 === 1
            if (l.odd !== odd) l.odd = odd
        }
        for (i = 0; i < things.count; i++) {
            var t = things.itemAt(i), it = g.things[i]
            if (!t) continue
            t.visible = !!it
            if (!it) continue
            var s = G.scaleAt(Math.max(-7, it.z)), k = s * wide(1) / 760 * 1.12
            if (t.kind !== it.kind) t.kind = it.kind
            t.scale = k; t.x = centre(s) + (it.lane - 1) * 0.66 * wide(s) - t.width / 2; t.y = sky + 390 * s - t.height; t.z = 1000 - it.z
        }
        var p = G.scaleAt(0)
        me.x = centre(p) + (g.at - 1) * 0.66 * wide(p) - me.width / 2
        me.rotation = (g.lane - g.at) * 5
        me.opacity = g.hit > 0 && Math.floor(g.hit * 12) % 2 ? 0.45 : 1
        backdrop.x = -40 - G.bendAt(g.pos) * 40 - (1920 - w) / 2
    }
    Timer { interval: 33; repeat: true; running: game.on; onTriggered: game.step() }
    onPlayChanged: if (play) draw()                                                                                          // it is also "changed" while the game is taken away

    Image { id: backdrop; width: 2000; height: 330; source: "file:///opt/garage/icons/play_night_sky.jpg" }
    Rectangle { y: game.sky; width: parent.width; height: 390; gradient: Gradient { GradientStop { position: 0; color: "#1c0c38" } GradientStop { position: 1; color: "#07040f" } } }
    Repeater {
        id: lines
        model: game.n
        Item {
            id: one
            property bool odd: false
            property real tilt: 0                 // the bend, within this line: pixels to the right for one down
            readonly property real d0: 0.1 + 0.9 * index / game.n
            readonly property real d1: 0.1 + 0.9 * (index + 1) / game.n
            readonly property real s: d0 * d0
            readonly property real under: d1 * d1
            readonly property real deep: G.depthAt((s + under) / 2)
            readonly property real half: game.wide(s)
            readonly property real grows: (game.wide(under) - half) / (height - 1)                         // the road's half gets wider by that for one down
            x: game.w / 2; y: game.sky + 390 * s; height: 390 * (under - s) + 1
            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, one.tilt, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
            Repeater {                            // the edges, the road, its two lines: [from, how wide, both in halves of the road]; the fourth lies to the left of its place
                model: [[-1.09, 0.1], [0.99, 0.1], [-1, 1.3], [1, 1.3], [-0.345, 0.03], [0.315, 0.03]]
                Rectangle {
                    readonly property real slant: modelData[0] * one.grows
                    visible: index < 4 || one.odd
                    x: modelData[0] * one.half - (index === 3 ? width : 0); width: Math.max(1, modelData[1] * (one.half + one.grows * one.height / 2)); height: one.height
                    color: index < 2 ? (one.odd ? "#ff4f86" : "#ffe6f0") : index < 4 ? "#241e36" : "white"
                    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, slant, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                }
            }
        }
    }
    Item {
        id: all
        anchors.fill: parent
        Repeater {
            id: things
            model: 30
            Item {
                property string kind: "grey"
                width: 294; height: 209; transformOrigin: Item.Bottom; visible: false
                Image { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } source: "file:///opt/garage/icons/play_" + (parent.kind === "cell" ? "cell" : "car_" + parent.kind) + ".png" }
            }
        }
        Image { id: me; z: 998; width: 294 * k; height: 209 * k; y: 706 - height; source: "file:///opt/garage/icons/play_car_me.png"; readonly property real k: game.wide(1) / 760 }
    }
    Text1 { x: 124; y: 104; size: 72; text: F.fixed(game.metres) + " m" }
    Text1 { visible: !!game.play && game.play.best.night > 0; x: 126; y: 186; size: 26; color: "#d9b8d4"; text: visible ? "best " + F.unit(game.play.best.night, 0, "m") : "" }
    Item {                                        // the energy that is left
        x: parent.width - 44 - width; y: 116; width: 300; height: 30
        Rectangle { anchors.fill: parent; radius: 15; color: "#40000000" }
        Rectangle { width: Math.max(30, parent.width * game.energy); height: 30; radius: 15; color: game.energy > 0.3 ? "#7fe08a" : "#ff9a3d" }
    }
    GameHead { play: game.play; name: "Night run" }
    Repeater {                                    // the left and the right half of the screen
        model: 2
        Item {
            x: index ? game.width / 2 : 0; y: 230; width: game.width / 2; height: 490
            Rectangle { x: index ? parent.width - 44 - width : 44; y: 300; width: 180; height: 140; radius: 26; color: side.pressed ? "#4dffffff" : "#1fffffff"; Text1 { anchors.centerIn: parent; anchors.verticalCenterOffset: -8; size: 90; font.family: Style.ambiance.font_2; text: index ? "\u203a" : "\u2039" } }
            MouseArea { id: side; objectName: index ? "game right" : "game left"; anchors.fill: parent; onPressed: G.nightTurn(game.g, index ? 1 : -1) }
        }
    }
    GameEnd { visible: game.over; good: game.isBest; title: F.unit(game.metres, 0, "m"); text: game.isBest ? "Your best run so far" : "Pick up the green cells, they keep you going.\nBest: " + (game.play && game.play.best.night ? F.unit(game.play.best.night, 0, "m") : "--"); onAgain: game.begin() }
}
