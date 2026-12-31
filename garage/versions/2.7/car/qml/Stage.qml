// The stage for a design (/opt/garage/designs/NAME): a picture over the whole screen, 1920 wide, without the car's two climate bands. A design only draws. It gets its
// values from here and can do nothing else; what the screen does is decided on this page:
//   tap          the back arrow and the climate bands, for eight seconds
//   reverse      black beside the camera's picture, as the car has it
//   another screen of the car, Android Auto, the camera          the bands are given back at once (Wide.qml, Bands.qml), and the page its own width
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car

Item {
    id: stage
    objectName: "stage"
    property var garage: null
    property var reader: null
    signal back()
    property string want: course.want             // all values of the car (range, gear) all the time, and once a minute also the recorder's files of this drive
    property int every: 1000

    // ---- what a design may use ----
    readonly property string design: garage ? garage.design : ""
    readonly property var has: garage ? garage.has : Car.NOTHING
    readonly property var live: reader ? reader.live : ({})
    readonly property var car: reader ? reader.car : ({})
    property alias drive: course.drive            // this drive, a column a minute (drive.json)
    property alias near: course.near              // the last minutes, second by second
    property alias tick: course.tick              // counts the seconds that brought something new
    property var before: []                       // the last drives, newest first, with their columns
    readonly property var past: garage ? garage.past : null     // what is worked out from the kept drives (Past.qml): pace, reach, seasons, free, since, charges
    readonly property var prices: garage ? garage.prices : []
    readonly property bool plug: !!garage && garage.plug        // switched off with little in the battery and no cable in: a design says so itself
    readonly property string won: garage ? garage.won : ""      // what one long way of slowing down has just brought
    property var song: null                       // {song, artist, album, secs} while the phone plays music through Android Auto (reader/song.c), else null
    readonly property bool kw: course.kw
    readonly property int unit: course.unit       // of near, drive and the landscape: 0 %, 1 kW, 2 litres an hour (a car without a drive battery)
    readonly property bool known: course.known
    readonly property string silent: reader ? reader.silent : ""
    readonly property bool wide: !beside || own !== null        // the whole screen, or only its middle
    property string clock: ""
    // --------------------------------

    readonly property bool shown: !!garage && garage.shown && !!reader && reader.guarded
    readonly property bool reverse: F.value(car, 439) === 1
    property bool menu: false
    property string heard: ""                     // the words of the last look for a song

    // ---- the whole width (Wide.qml)
    readonly property alias beside: broad.beside
    readonly property alias own: broad.own
    readonly property alias side: broad.side
    readonly property alias stuck: broad.stuck
    readonly property alias ready: broad.ready
    Wide { id: broad; reader: stage.reader; shown: stage.shown; over: stage.menu && !stage.reverse }

    Component.onCompleted: time()
    function time() { clock = Qt.formatTime(new Date(), "hh:mm") }
    Course { id: course; reader: stage.reader; on: stage.shown }
    onReaderChanged: if (reader) months(F.lastMonths("", new Date()).slice(0, 2))
    function months(keys) {                       // pale in the background, so two months have to do
        if (!keys.length || before.length >= 2) return
        reader.read("/opt/garage/data/drives-" + keys[0] + ".csv", function(text) {
            if (!stage) return
            stage.before = stage.before.concat(F.drives(text, true).filter(function(d) { return d.km > 1 && d.secs > 300 })).slice(0, 2)
            stage.months(keys.slice(1))
        })
    }
    Timer { interval: 10000; repeat: true; running: stage.shown; onTriggered: stage.time() }
    Timer {
        interval: 3000; repeat: true; triggeredOnStart: true; running: stage.shown
        onTriggered: stage.reader.read("/tmp/garage/song", function(text) {
            if (!stage || text === stage.heard) return
            stage.heard = text
            var x = null
            try { x = JSON.parse(text) } catch (e) { }
            stage.song = x && x.on === 1 && (x.song || x.artist) ? x : null
        })
    }
    onShownChanged: if (shown) time(); else menu = false

    Rectangle { anchors.fill: parent; color: "black" }
    Loader {
        id: art
        anchors.fill: parent
        source: stage.design && stage.ready ? Qt.resolvedUrl("../designs/" + stage.design + "/Main.qml") : ""
        onLoaded: item.stage = stage
        onStatusChanged: if (status === Loader.Error) gone.start()
    }
    Repeater {                                    // reverse: the camera stands in the middle, and nothing else beside it
        model: 2
        Rectangle { visible: stage.reverse && stage.side > 0; x: index ? stage.width - width : 0; width: stage.side; height: stage.height; color: "black" }
    }
    MouseArea { anchors.fill: parent; onClicked: { stage.menu = !stage.menu; hint.visible = false } }
    Timer { id: gone; interval: 1; onTriggered: stage.garage.broken(stage.design) }       // not from within its own handler
    Timer { interval: 8000; running: stage.menu; onTriggered: stage.menu = false }

    Item {                                        // after a tap: as on every other page, between the bands
        visible: stage.menu
        x: stage.side; width: parent.width - 2 * stage.side; height: Style.ambiance.fcb_header_height
        Rectangle { anchors.fill: parent; color: "black"; opacity: 0.82 }
        BackButton {
            id: arrow
            width: ScreenInfo.dpiPx(80); height: parent.height
            onClicked: stage.back()
            VerticalSeparator { anchors.right: parent.right; visible: !arrow.pressed }
        }
        Text1 {
            anchors { left: arrow.right; leftMargin: Style.ambiance.global_margin_4; verticalCenter: parent.verticalCenter }
            size: Style.ambiance.global_header_font_size
            text: "Garage"
        }
        Text1 {
            anchors { right: parent.right; rightMargin: Style.ambiance.global_margin_4; verticalCenter: parent.verticalCenter }
            size: ScreenInfo.dpiPx(18)
            color: Style.ambiance.color_info
            text: stage.wide ? "Tap for the whole picture again" : stage.stuck ? "The whole width does not work here" : "The whole width needs the mod \u201cTrue Fullscreen\u201d"
        }
    }
    Text1 {
        id: hint
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: ScreenInfo.dpiPx(6) }
        size: ScreenInfo.dpiPx(16)
        color: Style.ambiance.color_info
        text: "Tap for the way back and the climate"
        Timer { interval: 6000; running: hint.visible && stage.shown; onTriggered: hint.visible = false }
    }
}
