// The tab "Config" of the page Settings: lines of garage.conf that can be set or overridden from the screen. helper.sh writes them,
// and only the words on its list. The tiles follow at once; the drive recorder reads garage.conf when the NAC starts.
import QtQuick 2.0
import QtQuick 2.0 as Quick
import UiKit 1.0
import "Car.js" as Car

Item {
    id: tab
    property var page_: null                      // Settings.qml
    readonly property real u: height / 533
    readonly property var garage: page_ ? page_.garage : null
    readonly property var conf: garage ? garage.conf : ({})
    property var waiting: ({})                    // key -> value: chosen here, not yet written
    property var said: null                       // {key, ok, text}: the last answer
    property bool restart: false                  // something was changed that counts after a restart of the NAC
    property bool canStart: false                 // the car's massage screen has Garage's lines: only then can a tile switch massage on
    onPage_Changed: look()
    Component.onCompleted: look()
    function look() {
        if (!page_ || !page_.reader) return
        page_.reader.read("/tmp/garage/restart", function(text) { if (tab && text !== "") tab.restart = true })
        page_.reader.read("/opt/garage/pages/pages.txt", function(text) { if (tab) tab.canStart = text.indexOf("MassagePanel.qml") >= 0 })
    }
    // A car the screen has no button for, like a 3008: its own name is shown and nothing else, so that a tap cannot rename it.
    readonly property bool other: !!conf.car && ["508", "508-pse", "508-diesel", "e2008"].indexOf(conf.car) < 0
    readonly property var lines: [
        {key: "detect", name: "Detect the car", note: "set car, drive, picture, massage and motor by what the car says", names: ["OFF", "ON"], values: ["off", "on"], unset: "on"},
        other ? {key: "car", name: "Car", note: "set from the phone or the installer", names: [String(conf.car).toUpperCase()], values: [conf.car]}
              : {key: "car", name: "Car", note: "the drive recorder follows after a restart", names: ["508", "PSE", "DIESEL", "E-2008"], values: ["508", "508-pse", "508-diesel", "e2008"]},
        {key: "massage", name: "Massage tiles", note: "AUTO: as the car's coding says", names: ["AUTO", "ON", "OFF"], values: ["auto", "on", "off"]},
        {key: "massage_seats", name: "Massage seats", note: "which of the two tiles", names: ["DRIVER", "PASS.", "BOTH"], values: ["driver", "passenger", "both"], unset: "both"},
    ].concat(canStart ? [{key: "massage_start", name: "Massage tile", note: "START: the massage is switched on too", names: ["OPEN", "START"], values: ["off", "on"], unset: "off"}] : []).concat([
        {key: "rear", name: "Rear motor", note: "for other hybrids; the 508 PSE always has it", names: ["AUTO", "ON", "OFF"], values: ["auto", "on", "off"]},
        {key: "carline", name: "Car picture", note: "", pictures: true},
        {key: "cold_oil", name: "Cold engine below", note: "oil temperature in \u00b0C", from: 0, to: 90, step: 5, zero: "OFF", unset: "60"},
        {key: "sport", name: "Page Sport", note: "", names: ["OFF", "ON"], values: ["off", "on"], unset: "off"},
        {key: "papers", name: "Page Papers", note: "reminders", names: ["OFF", "ON"], values: ["off", "on"], unset: "off"},
        {key: "break", name: "Page Break", note: "games, only while the car stands", names: ["OFF", "ON"], values: ["off", "on"], unset: "off"},
        {key: "designs", name: "Designs", note: "over the whole screen", names: ["OFF", "ON"], values: ["off", "on"], unset: "off"},
        {key: "switches", name: "Switching mods", note: "on the page Mods", names: ["OFF", "ON"], values: ["off", "on"], unset: "off"},
        {key: "adjust", name: "Adjusting mods", note: "on the page Mods", names: ["OFF", "ON"], values: ["off", "on"], unset: "off"}
    ])

    // the numbers that have a picture of a drive (Car.js)
    readonly property var pictures: ["0", "25", "26", "29", "30", "33", "34", "35", "36"]
    readonly property var titles: ["AUTO: by the car's name", "e-2008", "e-208", "508 SW Hybrid", "508 Fastback Hybrid", "3008 Hybrid", "5008 Hybrid", "508 PSE Fastback", "508 PSE SW"]
    function title(number) {
        var i = pictures.indexOf(number)
        return i < 0 ? number + ": no picture known" : i ? number + " \u00b7 " + titles[i] : titles[0]
    }
    function pictured(number) {                   // the picture the tiles would take: {number, files}, the files of that number or the car's own list
        var c = {}
        for (var k in conf) c[k] = conf[k]
        c.carline = number === "0" ? "" : number
        var has = Car.of(c), n = number === "0" ? has.carline : Number(number)
        var file = n ? "file:///media/datastore/ui/HMIResources/Universes/Pixel_hd/projects/carline_" + n + "/images/asset_PHEV/carline_Bkg.png" : ""
        return {file: file, list: number === "0" && n && !has.byNumber ? "image://carline/asset_PHEV/carline_Bkg" : ""}
    }

    function now(line) {
        var v = waiting[line.key] !== undefined ? waiting[line.key] : conf[line.key]
        return v !== undefined && v !== "" ? v : line.unset || (line.values ? line.values[0] : "0")
    }
    function choose(key, value) {
        if (key === "car" && other) return
        var w = {}
        for (var k in waiting) w[k] = waiting[k]
        w[key] = value; waiting = w; said = null
        wait.restart()
    }
    function wish(key, value) { return "config " + key + " " + (key === "carline" && value === "0" ? "auto" : value) }
    function send() {
        var key = Object.keys(waiting)[0]
        if (key === undefined) return
        if (page_.reader.asking !== "") { wait.restart(); return }
        var value = waiting[key]
        page_.reader.ask(wish(key, value), 10, function(ok, text) {
            if (!tab) return
            if (ok) tab.keep(key, value)
            if (ok && (key === "car" || key === "carline")) tab.keep("detect", "off")
            if (ok && (key === "car" || key === "designs")) tab.restart = true
            var w = {}
            for (var k in tab.waiting) if (k !== key || tab.waiting[k] !== value) w[k] = tab.waiting[k]
            tab.waiting = w; tab.said = {key: key, ok: ok, text: text}
            if (Object.keys(w).length) wait.restart()
        })
    }
    function keep(key, value) {                   // what the helper wrote, here too, so that the tiles follow
        var c = {}
        for (var k in garage.conf) c[k] = garage.conf[k]
        c[key] = key === "carline" && value === "0" ? "" : value
        if (key === "car") { c.powertrain = value === "e2008" ? "electric" : value === "508-diesel" ? "diesel" : "hybrid"; c.like = "" }
        garage.conf = c
    }
    Timer { id: wait; interval: 900; onTriggered: tab.send() }
    Component.onDestruction: {                    // left before the last change was sent
        var key = Object.keys(waiting)[0]
        if (wait.running && key !== undefined && page_ && page_.reader) page_.reader.write("/tmp/garage/request", Date.now() + " " + wish(key, waiting[key]) + " end\n")
    }

    Text1 {
        id: notice
        visible: tab.restart
        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 25 * u; rightMargin: 25 * u; topMargin: 8 * u }
        height: visible ? 44 * u : 0
        size: 30 * u
        elide: Text.ElideRight
        color: Style.ambiance.color_orange
        text: "Restart the NAC (hold the volume knob) to show your changes."
    }

    Quick.ListView {
        id: list
        anchors { top: notice.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 25 * u; rightMargin: scroller.needed ? 200 * u : 25 * u }
        clip: true
        boundsBehavior: Quick.Flickable.StopAtBounds
        model: tab.lines.length
        cacheBuffer: 4000                         // every line is made, so that the scroller knows the whole length: one is higher
        property real row: height / (tab.restart ? 4 : 5)
        delegate: Item {
            id: entry
            readonly property var line: tab.lines[index]
            readonly property var answer: tab.said && tab.said.key === line.key ? tab.said : null
            readonly property bool picture: !!line.pictures
            readonly property var source: picture ? tab.pictured(tab.now(line)) : null
            width: list.width; height: list.row + (picture ? 250 * u : 0)
            Text1 { id: first; y: 16 * u; size: 34 * u; text: entry.line.name }
            Text1 {
                anchors { top: first.bottom; topMargin: 2 * u; left: parent.left }
                width: parent.width - (entry.line.names ? choice.width : stepper.width) - 20 * u
                elide: Text.ElideRight
                size: 24 * u
                color: entry.answer && !entry.answer.ok ? Style.ambiance.color_orange : Style.ambiance.color_info
                text: entry.answer ? entry.answer.text : entry.picture ? tab.title(tab.now(entry.line)) : entry.line.note
            }
            Choice {
                id: choice
                visible: !!entry.line.names
                anchors.right: parent.right; y: (list.row - height) / 2
                u: tab.u; wide: 130 * u
                names: entry.line.names || []
                chosen: entry.line.values ? entry.line.values.indexOf(tab.now(entry.line)) : -1
                onPicked: tab.choose(entry.line.key, entry.line.values[number])
            }
            Stepper {
                id: stepper
                visible: !entry.line.names
                anchors.right: parent.right; y: (list.row - height) / 2
                width: 620 * u; u: tab.u
                from: entry.line.from || 0; to: entry.picture ? tab.pictures.length - 1 : entry.line.to || 1; step: entry.line.step || 1; zero: entry.line.zero || ""
                value: entry.line.names ? 0 : entry.picture ? Math.max(0, tab.pictures.indexOf(tab.now(entry.line))) : Number(tab.now(entry.line)) || 0
                shown: !entry.picture ? "" : tab.now(entry.line) === "0" ? "AUTO" : tab.now(entry.line)
                onMoved: tab.choose(entry.line.key, entry.picture ? tab.pictures[value] : String(value))
            }
            Image {
                id: preview
                visible: entry.picture
                property bool second: false       // the car's list did not answer: the files
                property string from_: !entry.source ? "" : entry.source.list && !second ? entry.source.list : entry.source.file
                y: list.row; height: 240 * u; width: parent.width
                fillMode: Image.PreserveAspectFit
                source: from_
                onStatusChanged: if (status === Image.Error && entry.source.list && !second) second = true
            }
            Text1 {
                anchors.centerIn: preview
                visible: entry.picture && (preview.from_ === "" || preview.status === Image.Error)
                size: 26 * u
                color: Style.ambiance.color_info
                text: "No picture of this car on the NAC."
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
        }
    }
    Scroller { id: scroller; list: list; line: list.row; anchors { top: notice.bottom; bottom: parent.bottom; right: parent.right; rightMargin: 25 * u; topMargin: 6 * u; bottomMargin: 6 * u } width: 160 * u }
}
