// Designs: pictures over the whole screen, made of the car's values (Stage.qml shows them). A tap on one opens it; OFF/ON says whether it opens together with Garage.
// They lie in /opt/garage/designs, a folder each, and come from the laptop: garage.cmd CAR design add NAME. Those that arrived whole stand in /tmp/garage/designs (garage.sh).
import QtQuick 2.0
import QtQuick 2.0 as Quick
import UiKit 1.0

Page {
    id: page
    property var garage: null
    property var reader: null
    property string want: "l"
    property int every: 2000
    property var all: []                          // {id, name, line, cars}
    property int waiting: 1                       // answers still to come: the list, then a line about each design
    readonly property bool looked: waiting === 0
    property bool busy: false
    property bool good: true
    property string said
    title: "Designs"
    taken: garage ? garage.taken : 0
    note: garage && !garage.warning && !garage.won ? "over the whole screen" : ""

    onReaderChanged: if (reader) reader.read("/tmp/garage/designs", function(text) {
        if (!page) return
        var names = text.split("\n").filter(function(x) { return /^[a-z0-9-]+$/.test(x) })
        page.waiting = names.length
        names.forEach(function(id) {
            page.reader.json("/opt/garage/designs/" + id + "/about.json", function(x) {
                if (!page) return
                page.waiting--
                if (x && x.name) page.all = page.all.concat([{id: id, name: String(x.name), line: String(x.line || ""), cars: x.cars || []}])
                       .sort(function(a, b) { return a.name < b.name ? -1 : 1 })
            })
        })
    })
    function together(id) {                       // "none": Garage opens with its start page again
        if (busy) return
        busy = true; said = ""
        reader.ask("design " + id, 10, function(ok, text) {
            page.busy = false; page.good = ok; page.said = text
            if (ok) page.garage.first = id === "none" ? "" : id
        })
    }

    Quick.ListView {
        id: list
        anchors { fill: parent; leftMargin: 25 * u; rightMargin: scroller.needed ? 200 * u : 25 * u; bottomMargin: 61 * u }
        clip: true
        boundsBehavior: Quick.Flickable.StopAtBounds
        model: page.all.length
        property real line: 190 * u
        delegate: Item {
            id: row
            readonly property var design: page.all[index]
            readonly property bool fits: page.garage !== null && design.cars.indexOf(page.garage.has.kind) >= 0
            width: list.width; height: list.line
            Rectangle { anchors { fill: parent; topMargin: 6 * u; bottomMargin: 6 * u } color: Style.ambiance.global_button_background_color_down; visible: touch.pressed; opacity: 0.5 }
            Rectangle {
                id: frame
                x: 6 * u; y: 14 * u
                width: 432 * u; height: 162 * u
                color: "black"
                Image { anchors.fill: parent; asynchronous: true; opacity: row.fits ? 1 : 0.4; source: Qt.resolvedUrl("../designs/" + row.design.id + "/preview.jpg") }
                Rectangle { anchors.fill: parent; color: "transparent"; border { width: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 } }
            }
            Text1 {
                id: first
                anchors { left: frame.right; leftMargin: 28 * u; right: opens.left; rightMargin: 20 * u; top: frame.top; topMargin: 14 * u }
                elide: Text.ElideRight
                size: 40 * u
                color: row.fits ? Style.ambiance.color_white : Style.ambiance.color_info
                text: row.design.name
            }
            Text1 {
                anchors { left: first.left; right: first.right; top: first.bottom; topMargin: 4 * u }
                size: 24 * u
                maximumLineCount: 3
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                color: Style.ambiance.color_info
                text: row.fits ? row.design.line : "Not made for this car"
            }
            MouseArea { id: touch; objectName: "show " + row.design.id; anchors { fill: parent; rightMargin: opens.width + 20 * u } enabled: row.fits; onClicked: page.garage.show(row.design.id) }
            Column {
                id: opens
                visible: row.fits
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 4 * u
                Text1 { anchors.horizontalCenter: parent.horizontalCenter; size: 24 * u; color: Style.ambiance.color_info; text: "Opens with Garage" }
                Choice {
                    u: page.u; names: ["OFF", "ON"]
                    chosen: page.garage && page.garage.first === row.design.id ? 1 : 0
                    onPicked: page.together(number === 1 ? row.design.id : "none")
                }
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
        }
    }
    Scroller { id: scroller; list: list; line: list.line; anchors { top: parent.top; bottom: list.bottom; right: parent.right; rightMargin: 25 * u; topMargin: 6 * u } width: 160 * u }
    Text1 {
        anchors { left: parent.left; right: parent.right; leftMargin: 31 * u; rightMargin: 31 * u; bottom: parent.bottom; bottomMargin: 15 * u }
        size: 24 * u
        elide: Text.ElideRight
        color: page.said && !page.good ? Style.ambiance.color_orange : Style.ambiance.color_info
        text: page.busy ? "One moment" : page.said ? page.said : !page.looked ? "" : !page.all.length ? "No design is on this NAC yet. They come from the laptop." : "Tap a picture to open it. New designs come from the laptop."
    }
}
