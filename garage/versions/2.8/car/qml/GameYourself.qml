// Beat yourself: one of your own drives as a road with its hills. The pale car drives it as you did, minute by minute; whoever takes less energy and is not later wins (Games.js).
// The road is drawn in pieces, each one once; then they only move.
import QtQuick 2.0
import UiKit 1.0
import "Games.js" as G
import "Format.js" as F

Item {
    id: game
    property var play: null
    property var road: null                       // Games.js, track()
    property var list: []                         // the drives that suit
    property int at: 0                            // which of them
    property var run: G.runBegin()
    property bool begun: false
    property bool over: false
    property bool isBest: false
    property real last: 0
    property var now: ({mine: 0, yours: 0, less: 0, late: 0})
    readonly property bool on: !!play && play.on && begun && !over
    readonly property real here: Math.round(width * 0.36)                                  // where your car is
    readonly property real one: road ? 14000 / road.m : 1                                  // pixels for a metre: a drive is 14,000 wide, whatever its length
    readonly property real low: road ? Math.min.apply(null, road.h) : 0
    readonly property real tall: road ? Math.max(40, Math.max.apply(null, road.h) - low) : 40
    readonly property var all: play ? play.drives : null
    readonly property string unit: road ? road.unit : "kWh"
    onAllChanged: if (all && play) { list = all.filter(function(d) { return G.suits(d, play.has) }); pick(0) }
    onOnChanged: last = 0

    function pick(i) { if (!list.length) return; at = (i + list.length) % list.length; road = G.track(list[at], play.has); again(); begun = false }
    function again() { run = G.runBegin(); over = false; begun = true; last = 0; now = G.compare(run, road); show() }
    function up(x) { return 560 - (G.along(road.h, road, x) - low) / tall * 290 }
    function lean(x) { return Math.max(-24, Math.min(24, Math.atan2(up(x + 60 / one) - up(x - 60 / one), 120) * 57.3)) }
    function step() {
        var t = Date.now(), dt = last ? Math.min(0.1, (t - last) / 1000) : 0.033
        last = t
        G.runStep(run, road, dt, power.pressed, brake.pressed)
        now = G.compare(run, road)
        show()
        if (run.over) { isBest = G.won(run, road) && play.score("yourself", G.points(run, road)); over = true }
    }
    function show() {
        if (!road) return
        ground.x = here - run.x * one
        mine.y = up(run.x) - mine.height + 5; mine.rotation = lean(run.x)
        var g = G.placeAt(road, run.secs), x = here + (g - run.x) * one
        ghost.seen = x > -200 && x < width + 200
        ghost.x = x - ghost.width / 2; ghost.y = up(g) - ghost.height + 5; ghost.rotation = lean(g)
        ghost.ahead = g - run.x
    }
    Timer { interval: 33; repeat: true; running: game.on; onTriggered: game.step() }

    Image { anchors.horizontalCenter: parent.horizontalCenter; width: 1920; height: 720; source: "file:///opt/garage/icons/play_hill_sky.jpg" }
    Item {
        id: ground
        visible: game.road !== null
        readonly property int piece: 960
        readonly property int first: Math.floor(-x / piece)
        Repeater {                                // so many pieces as the screen is wide, and one more: the one that left at the left comes back at the right
            model: 4
            Canvas {
                readonly property int number: ground.first + ((index - ground.first) % 4 + 4) % 4
                property var road: game.road
                x: number * ground.piece; width: ground.piece + 2; height: 720
                onNumberChanged: requestPaint()
                onRoadChanged: requestPaint()
                onPaint: {
                    var g = getContext("2d"), from = x, r = game.road, i
                    g.clearRect(0, 0, width, height)
                    if (!r) return
                    var line = function() { for (i = 0; i <= 962; i += 13) g.lineTo(i, game.up((from + i) / game.one)) }
                    var c = g.createLinearGradient(0, 300, 0, 720)
                    c.addColorStop(0, "#16293d"); c.addColorStop(1, "#070c13")
                    g.fillStyle = c; g.beginPath(); g.moveTo(0, 720); line(); g.lineTo(962, 720); g.closePath(); g.fill()
                    g.strokeStyle = "#9fb3c5"; g.lineWidth = 5; g.lineJoin = "round"; g.beginPath(); g.moveTo(0, game.up(from / game.one)); line(); g.stroke()
                    for (i = 0; i < 9; i++) {      // trees, always the same ones, so that one sees how fast it goes
                        var k = number * 9 + i, spot = 40 + i * 107 + (k * 7919 % 61), y = game.up((from + spot) / game.one), tall = 34 + k * 104729 % 47
                        if (k * 31 % 7 < 3) continue
                        g.fillStyle = k % 2 ? "#12293a" : "#183347"
                        for (var n = 0; n < 3; n++) { g.beginPath(); g.moveTo(spot, y - tall + n * tall * 0.24); g.lineTo(spot - tall * (0.13 + n * 0.07), y - tall + (n + 1.6) * tall * 0.28); g.lineTo(spot + tall * (0.13 + n * 0.07), y - tall + (n + 1.6) * tall * 0.28); g.closePath(); g.fill() }
                    }
                    var end = r.m * game.one - from
                    if (end > -20 && end < 980) for (i = 0; i < 12; i++) { g.fillStyle = i % 2 ? "white" : "#10151d"; g.fillRect(end, game.up(r.m) - 150 + i * 12, 12, 12); g.fillStyle = i % 2 ? "#10151d" : "white"; g.fillRect(end + 12, game.up(r.m) - 150 + i * 12, 12, 12) }
                }
            }
        }
    }
    Image {
        id: ghost
        property bool seen: true
        property real ahead: 0
        visible: game.road !== null && seen; opacity: 0.42; transformOrigin: Item.Bottom
        width: 180; height: 91; source: "file:///opt/garage/icons/play_car_ghost.png"
        Text1 { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.top; bottomMargin: 4 } visible: Math.abs(ghost.x + ghost.width / 2 - game.here) > 170; size: 24; text: "you, in the car" }
    }
    Text1 {                                       // too far away to be seen
        visible: game.road !== null && !ghost.seen
        x: ghost.ahead > 0 ? game.width - width - 44 : 44; y: 250; size: 26; color: "#c3ccd5"
        text: ghost.ahead > 0 ? "you, in the car: " + F.unit(ghost.ahead / 1000, 1, "km ahead \u203a") : "\u2039 you, in the car: " + F.unit(-ghost.ahead / 1000, 1, "km behind")
    }
    Image { id: mine; visible: game.road !== null; x: game.here - width / 2; transformOrigin: Item.Bottom; width: 180; height: 91; source: "file:///opt/garage/icons/play_car_side.png" }

    GameHead { play: game.play; name: "Beat yourself" }
    Text1 { visible: game.road !== null; x: 126; y: 82; size: 24; color: "#c3ccd5"; text: visible ? "Your drive of " + G.title(game.road.drive) + " \u00b7 " + F.unit(game.road.m / 1000, 1, "km") + (game.road.real ? "" : " \u00b7 hills from what it took") : "" }
    Text1 { anchors.centerIn: parent; visible: !!game.all && !game.list.length; size: 36; maximumLineCount: 2; horizontalAlignment: Text.AlignHCenter; text: "For this one you need a drive of your own\nof 2 km or more" }
    Column {
        visible: game.begun
        anchors.horizontalCenter: parent.horizontalCenter; y: 118
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; size: 62; text: "\u2248 " + F.unit(game.now.mine, 2, game.unit) }
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; size: 28; color: game.now.less >= 0 ? "#7fe08a" : "#ff9a3d"; text: F.fixed(Math.abs(game.now.less), 2) + (game.now.less >= 0 ? " less" : " more") + " than you, up to here" }
    }
    Item {                                        // how far
        visible: game.begun
        x: 360; width: parent.width - 720; y: 640
        Rectangle { width: parent.width; height: 12; radius: 6; color: "#33ffffff" }
        Rectangle { width: game.road ? Math.max(12, parent.width * game.run.x / game.road.m * (game.now ? 1 : 1)) : 0; height: 12; radius: 6; color: "#4fb8ff" }
        Text1 { y: 18; size: 24; color: "#c3ccd5"; text: game.now && game.road ? F.unit(game.run.x / 1000, 1, "km") : "" }
        Text1 { anchors.right: parent.right; y: 18; size: 24; color: "#c3ccd5"; text: game.road ? F.unit(game.road.m / 1000, 1, "km") : "" }
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 18; size: 24; color: game.now.late > 0 ? "#ff9a3d" : "#c3ccd5"; text: !game.begun ? "" : Math.abs(game.now.late) < 30 ? "as fast as you" : F.time(Math.abs(game.now.late)) + (game.now.late > 0 ? " later than you" : " earlier than you") }
    }
    Repeater {
        model: [["Let go", "#7fe08a", "#38"], ["Power", "#4fb8ff", "#38"]]
        Rectangle { visible: game.begun; x: index ? game.width - width - 44 : 44; y: 566; width: 270; height: 124; radius: 28; color: (index ? power.pressed : brake.pressed) ? Qt.darker(modelData[1], 1.6) : "#66101a26"; border { width: 2; color: modelData[1] } Text1 { anchors.centerIn: parent; size: 36; text: modelData[0] } }
    }
    MouseArea { id: brake; objectName: "game let go"; enabled: game.begun; x: 0; y: 480; width: 340; height: 240 }
    MouseArea { id: power; objectName: "game power"; enabled: game.begun; x: parent.width - 340; y: 480; width: 340; height: 240 }

    Item {                                        // before it begins
        anchors.fill: parent
        visible: game.road !== null && !game.begun
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 150; width: 900; height: 330; radius: 34; color: "#e60d141d" }
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 178; size: 46; text: game.road ? G.title(game.road.drive) + " \u00b7 " + F.unit(game.road.m / 1000, 1, "km") : "" }
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 246; size: 28; color: "#c3ccd5"; maximumLineCount: 2; horizontalAlignment: Text.AlignHCenter; lineHeight: 1.15; text: game.road ? "You took " + F.unit(game.road.cost, 2, game.unit) + " and " + F.time(game.road.secs) + ".\nTake less, and be there as early." : "" }
        Repeater {
            model: ["\u2039", "Start", "\u203a"]
            Item {
                visible: index === 1 || game.list.length > 1
                x: game.width / 2 + [-420, -150, 300][index]; y: 358; width: index === 1 ? 300 : 120; height: 96
                Rectangle { anchors.fill: parent; radius: 26; color: press.pressed ? "#734fb8ff" : index === 1 ? "#334fb8ff" : "#1fffffff"; border { width: index === 1 ? 2 : 0; color: "#4fb8ff" } }
                Text1 { anchors.centerIn: parent; size: index === 1 ? 38 : 60; text: modelData }
                MouseArea { id: press; objectName: ["game earlier", "game start", "game newer"][index]; anchors.fill: parent; onClicked: if (index === 1) game.again(); else game.pick(game.at + 1 - index) }
            }
        }
    }
    GameEnd {
        visible: game.over
        good: game.over && G.won(game.run, game.road)
        title: good ? "You beat yourself" : game.now.less > 0 ? "Less energy, but later" : "You were better in the car"
        text: "\u2248 " + F.fixed(game.now.mine, 2) + " against " + F.unit(game.now.yours, 2, game.unit) + "\n" + (Math.abs(game.now.late) < 30 ? "just as fast" : F.time(Math.abs(game.now.late)) + (game.now.late > 0 ? " later" : " earlier")) + (game.isBest ? "\nYour best result so far" : "")
        onAgain: game.pick(game.at)
    }
}
