// Duel: two people, one puck, a finger each. As long as nobody touches the right half the car plays there itself.
import QtQuick 2.0
import UiKit 1.0
import "Games.js" as G

Item {
    id: game
    property var play: null
    property var g: G.duelBegin(1920)
    property var hands: [null, null]              // where the finger of each half is
    property real last: 0
    property real alone: 0                        // seconds since somebody touched the right half
    property int driver: 0
    property int other: 0
    property real pause: 0
    property var tail: []
    readonly property bool over: driver >= G.TABLE.end || other >= G.TABLE.end
    readonly property bool on: !!play && play.on && !over
    readonly property bool robot: alone > 6
    onOnChanged: last = 0
    onWidthChanged: if (width > 200) { g = G.duelBegin(width); draw() }

    function begin() { driver = 0; other = 0; g = G.duelBegin(width); pause = 0.6; tail = []; draw() }
    function step() {
        var now = Date.now(), dt = last ? Math.min(0.06, (now - last) / 1000) : 0.033
        last = now
        alone = hands[1] ? 0 : alone + dt
        if (hands[0]) G.pusher(g.a, hands[0].x, hands[0].y, true, g.w, dt); else { g.a.vx = 0; g.a.vy = 0 }
        if (hands[1]) G.pusher(g.b, hands[1].x, hands[1].y, false, g.w, dt); else if (robot) G.robot(g, dt); else { g.b.vx = 0; g.b.vy = 0 }
        if (pause > 0) { pause -= dt; draw(); return }
        var goal = G.duelStep(g, dt)
        if (goal) {
            if (goal < 0) driver++; else other++
            var a = g.a, b = g.b
            g = G.duelBegin(g.w, -goal); g.a = a; g.b = b                                  // whoever let it in has it now
            pause = 0.7; tail = []
        }
        draw()
    }
    function draw() {
        puck.x = g.x - puck.width / 2; puck.y = g.y - puck.height / 2
        one.x = g.a.x - one.width / 2; one.y = g.a.y - one.height / 2
        two.x = g.b.x - two.width / 2; two.y = g.b.y - two.height / 2
        tail.unshift([g.x, g.y]); if (tail.length > 9) tail.pop()
        for (var i = 0; i < 8; i++) { var t = trail.itemAt(i), p = tail[i + 1]; if (!t) continue; t.visible = !!p; if (p) { t.x = p[0] - t.width / 2; t.y = p[1] - t.height / 2 } }
    }
    Timer { interval: 33; repeat: true; running: game.on; onTriggered: game.step() }

    Rectangle { anchors.fill: parent; color: "#081019" }
    Rectangle {                                   // a little light behind each goal: this one lies on its side, a gradient only goes from the top down
        anchors.centerIn: parent; width: parent.height; height: parent.width; rotation: -90
        gradient: Gradient { GradientStop { position: 0; color: "#17394f" } GradientStop { position: 0.42; color: "#081019" } GradientStop { position: 0.58; color: "#081019" } GradientStop { position: 1; color: "#4d2f14" } }
    }
    Rectangle { x: 40; y: 100; width: parent.width - 80; height: 585; radius: 44; color: "transparent"; border { width: 4; color: "#5affffff" } }
    Rectangle { x: parent.width / 2 - 2; y: 100; width: 4; height: 585; color: "#5affffff" }
    Rectangle { x: parent.width / 2 - 110; y: 282; width: 220; height: 220; radius: 110; color: "transparent"; border { width: 4; color: "#5affffff" } }
    Rectangle { x: 34; y: 290; width: 12; height: 205; radius: 6; color: "#4fb8ff" }
    Rectangle { x: parent.width - 46; y: 290; width: 12; height: 205; radius: 6; color: "#ff9a3d" }
    Text1 { x: parent.width / 2 - 60 - width; y: 108; size: 110; color: "#4fb8ff"; text: game.driver }
    Text1 { x: parent.width / 2 + 60; y: 108; size: 110; color: "#ff9a3d"; text: game.other }
    Text1 { x: 100; y: 632; size: 24; color: "#9aa7b4"; text: "Driver" }
    Text1 { x: parent.width - 100 - width; y: 632; size: 24; color: "#9aa7b4"; text: game.robot ? "The car plays \u00b7 touch here to play yourself" : "Passenger" }
    Repeater { id: trail; model: 8; Rectangle { width: 54 - 4 * index; height: width; radius: width / 2; color: "white"; opacity: 0.2 - 0.022 * index; visible: false } }
    Repeater {                                    // a glow under the three
        model: [[one, "#4fb8ff"], [two, "#ff9a3d"], [puck, "#ffffff"]]
        Rectangle { readonly property var it: modelData[0]; width: it.width * 1.28; height: width; radius: width / 2; x: it.x + it.width / 2 - width / 2; y: it.y + it.height / 2 - height / 2; color: modelData[1]; opacity: 0.16 }
    }
    Rectangle { id: one; width: 132; height: 132; radius: 66; color: "#4fb8ff"; Rectangle { anchors.centerIn: parent; width: 72; height: 72; radius: 36; color: "#1f5f8c" } }
    Rectangle { id: two; width: 132; height: 132; radius: 66; color: "#ff9a3d"; Rectangle { anchors.centerIn: parent; width: 72; height: 72; radius: 36; color: "#8c5320" } }
    Rectangle { id: puck; width: 64; height: 64; radius: 32; color: "white"; Rectangle { anchors.centerIn: parent; width: 34; height: 34; radius: 17; color: "#8a98a6" } }
    Repeater {
        model: 2
        MultiPointTouchArea {
            objectName: index ? "duel right" : "duel left"
            x: index ? game.width / 2 : 0; y: 96; width: game.width / 2; height: 624
            maximumTouchPoints: 1
            touchPoints: [TouchPoint { id: finger }]
            function hand() { var h = game.hands.slice(); h[index] = finger.pressed ? {x: x + finger.x, y: y + finger.y} : null; game.hands = h }
            onPressed: hand()
            onUpdated: hand()
            onReleased: hand()
            onCanceled: hand()
        }
    }
    GameHead { play: game.play; name: "Duel" }
    GameEnd { visible: game.over; good: game.driver > game.other; title: game.driver + " : " + game.other; text: (game.driver > game.other ? "The driver" : game.robot ? "The car" : "The passenger") + " wins"; onAgain: game.begin() }
}
