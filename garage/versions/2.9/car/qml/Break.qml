// Break: something to do while the car charges or while you wait. Five small games, only while the car stands (Games.js, barred). While this page is closed nothing of it runs.
import QtQuick 2.0
import UiKit 1.0
import "Games.js" as G
import "Charge.js" as C
import "Format.js" as F

Item {
    id: page
    property var garage: null
    property var reader: null
    property string want: "c"                     // the gear is among the car's own values
    property int every: 500                       // the first metre counts
    readonly property bool level: host.active     // a game has the battery itself: not in the header too (Home.qml)
    readonly property bool playing: host.active   // no reminder over a game (Home.qml)
    property string game: ""
    property var best: ({})
    readonly property string barred: !reader || !reader.looked ? "..." : G.barred(reader.live, reader.car, reader.recorder)
    readonly property string cable: garage && garage.has.battery && reader ? G.cable(C, reader.live, garage.past, garage.has) : ""
    signal back()
    onBarredChanged: if (barred !== "") game = ""                                          // the car begins to move: the game goes, and does not come back by itself
    readonly property var games: [["Yourself", "Beat yourself", "your own drive, with less"], ["Night", "Night run", "how far do you get?"], ["Duel", "Duel", "against the passenger"], ["Quiz", "Know your car?", "ten questions"], ["Fire", "Campfire", "just sit and look"]]
    onReaderChanged: if (reader) reader.read("/opt/garage/data/scores.txt", function(text) { if (page) page.best = G.scores(text) })

    Page {
        id: frame
        anchors.fill: parent
        visible: !host.active
        title: "Break"
        taken: page.garage ? page.garage.taken : 0
        note: page.garage && !page.garage.warning && !page.garage.won ? "only while the car stands" : ""
        onBack: page.back()
        Row {
            x: 24 * frame.u; y: 26 * frame.u; spacing: 14 * frame.u
            Repeater {
                model: page.games.length
                Item {
                    readonly property var it: page.games[index]
                    readonly property string record: G.bestText(it[0].toLowerCase(), page.best[it[0].toLowerCase()])
                    width: 235 * frame.u; height: 500 * frame.u
                    opacity: page.barred === "" || page.barred === "..." ? 1 : 0.35
                    Image { width: parent.width; height: 384 * frame.u; source: "file:///opt/garage/icons/play_" + parent.it[0].toLowerCase() + ".jpg" }
                    Rectangle { width: parent.width; height: 384 * frame.u; color: "transparent"; border { width: Math.max(1, ScreenInfo.dpiPx(touch.pressed ? 4 : 1)); color: touch.pressed ? Style.ambiance.color_1 : Style.ambiance.color_3 } }
                    Text1 { y: 394 * frame.u; width: parent.width; size: 32 * frame.u; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 12; horizontalAlignment: Text.AlignHCenter; text: parent.it[1] }
                    Text1 { y: 440 * frame.u; width: parent.width; size: 23 * frame.u; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 10; horizontalAlignment: Text.AlignHCenter; color: parent.record ? Style.ambiance.color_1 : Style.ambiance.color_info; text: parent.record ? "best " + parent.record : parent.it[2] }
                    MouseArea { id: touch; objectName: "play " + parent.it[0]; anchors.fill: parent; enabled: page.barred === ""; onClicked: page.game = parent.it[0] }
                }
            }
        }
        Text1 {
            anchors.horizontalCenter: parent.horizontalCenter; y: 548 * frame.u; size: 32 * frame.u
            color: page.barred === "" ? Style.ambiance.color_info : Style.ambiance.color_orange
            text: page.barred === "..." ? "" : page.barred !== "" ? page.barred : page.cable
        }
    }
    Loader {
        id: host
        anchors.fill: parent
        active: page.game !== "" && page.barred === ""
        source: "Play.qml"
        onLoaded: { item.garage = page.garage; item.best = page.best; item.game = page.game; item.reader = page.reader }
    }
    Connections { target: host.item; ignoreUnknownSignals: true; onClosed: page.game = ""; onBestChanged: page.best = host.item.best }
}
