// The host of a game: the whole screen, the values of the car, and the way out. It is open only while the car stands (Games.js, barred): as soon as that ends the game is gone, and the page
// "Break" says why. The games draw on 720 lines whatever the screen; "w" says how wide that is: 1,920 with the climate bands away, 1,280 between them.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Trips.js" as T
import "Charge.js" as C
import "Games.js" as G
import "Car.js" as Car

Item {
    id: play
    objectName: "play"
    property var garage: null
    property var reader: null
    property string game: ""                      // "Night": GameNight.qml
    property string barred: ""                    // why no game may be open
    property var best: ({})                       // see scores() in Games.js
    signal closed()

    // ---- what a game may use ----
    readonly property var has: garage ? garage.has : Car.NOTHING
    readonly property var live: reader ? reader.live : ({})
    readonly property bool fresh: !!reader && reader.news > 1                      // back from another screen: what was read before may be old, and the car may be driving by now
    readonly property bool on: !!garage && garage.shown && barred === "" && broad.ready && fresh         // it may move now
    readonly property real w: width / area.k
    property var drives: null                     // of the last two months, with their columns; null: not read yet
    property string clock: ""
    readonly property string level: has.battery ? F.percent(live) : ""
    readonly property string cable: play.has.battery ? G.cable(C, live, garage ? garage.past : null, has) : ""
    function score(name, x) {                     // is it the best one? Then it is kept
        if (!(x > (best[name] || 0))) return false
        var b = {}
        for (var k in best) b[k] = best[k]
        b[name] = x; best = b
        reader.ask("score " + name + " " + Math.round(x), 10, function() { })
        return true
    }
    // --------------------------------

    onBarredChanged: if (barred !== "") closed()
    onReaderChanged: if (reader) months(F.lastMonths("", new Date()).slice(0, 2), [])
    function months(keys, all) {
        if (!keys.length) { drives = all; return }
        reader.read("/opt/garage/data/drives-" + keys[0] + ".csv", function(text) { if (play) play.months(keys.slice(1), all.concat(F.drives(text, true)).slice(0, 90)) })
    }
    Timer { interval: 5000; repeat: true; triggeredOnStart: true; running: play.on; onTriggered: play.clock = Qt.formatTime(new Date(), "hh:mm") }
    Wide { id: broad; reader: play.reader; shown: !!play.garage && play.garage.shown && !!play.reader && play.reader.guarded }

    Rectangle { anchors.fill: parent; color: "black" }
    MouseArea { anchors.fill: parent }
    Item {
        id: area
        readonly property real k: Math.max(0.1, play.height / 720)
        width: play.w; height: 720
        scale: k; transformOrigin: Item.TopLeft
        clip: true
        Loader {
            id: art
            anchors.fill: parent
            source: play.game && broad.ready ? "Game" + play.game + ".qml" : ""
            onLoaded: item.play = play
            onStatusChanged: if (status === Loader.Error) gone.start()
        }
    }
    Timer { id: gone; interval: 1; onTriggered: { play.closed(); play.garage.broken("Game" + play.game) } }                         // not from within its own handler
}
