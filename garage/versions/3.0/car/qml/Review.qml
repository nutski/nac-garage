// A month in review: its days as dots, the farther the bigger, and its numbers beside those of the month before (Trips.js, review). Opened from the page "History".
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car
import "Trips.js" as T

Item {
    id: tab
    property var reader: null
    property var has: Car.NOTHING
    property var prices: []
    property int year: 2026
    property int month: 0
    property string oldest: ""                    // the first month there is: "2026-11"
    property var today: new Date()
    property var drives: null                     // of this month and of the one before, once they are read
    property var before: null
    property string shown: ""
    readonly property real u: height / 533
    readonly property bool ready: drives !== null && before !== null
    readonly property var told: ready ? T.review(drives, before, year, month, today, has) : null
    readonly property var most: told ? Math.max.apply(null, told.days.map(function(d) { return d.km }).concat([1])) : 1
    readonly property string last: F.MONTHS[(month + 11) % 12]
    readonly property color soft: Style.ambiance.color_info
    readonly property bool newest: year * 12 + month >= today.getFullYear() * 12 + today.getMonth()
    signal closed()

    onReaderChanged: load()
    function key(back) { var m = year * 12 + month - back; return F.monthKey(Math.floor(m / 12), m % 12) }
    function load() {
        if (!reader) return
        var name = key(0)
        shown = name; drives = null; before = null
        ;[0, 1].forEach(function(back) {
            reader.read("/opt/garage/data/drives-" + key(back) + ".csv", function(text) {
                if (!tab || tab.shown !== name) return                                     // closed, or already another month
                if (back) tab.before = F.drives(text); else tab.drives = F.drives(text)
            })
        })
    }
    function go(step) { var m = year * 12 + month + step; year = Math.floor(m / 12); month = m % 12; load() }
    function cost(list) { return list && prices.length ? F.costText(F.cost(list, prices)) : "" }
    readonly property var old: !told || !told.other ? [] : !told.open ? before : before.filter(function(d) { return F.clock(d).getUTCDate() <= told.open })

    Rectangle { anchors.fill: parent; color: Style.ambiance.global_content_background_color }
    MouseArea { anchors.fill: parent; objectName: "review back"; onClicked: tab.closed() }
    Text1 { id: name; x: 40 * u; y: 8 * u; size: 46 * u; text: F.MONTHS[tab.month] + " " + tab.year }
    Text1 {
        anchors { left: name.right; leftMargin: 24 * u; baseline: name.baseline }
        size: 28 * u; color: tab.soft
        text: !tab.told || !tab.drives.length ? "" : tab.drives.length + (tab.drives.length === 1 ? " drive" : " drives") + " on " + T.days(tab.told.on) + (tab.has.both ? ", " + tab.told.days.filter(function(x) { return x.km > 0 && !x.petrol }).length + " without petrol" : "")
    }
    Text1 { anchors { right: arrows.left; rightMargin: 20 * u; baseline: name.baseline } size: 26 * u; color: tab.soft; text: "tap to go back" }
    Row {
        id: arrows
        anchors { right: parent.right; rightMargin: 24 * u } y: 4 * u
        Repeater {
            model: ["\u2039", "\u203a"]
            Item {
                readonly property bool possible: index ? !tab.newest : tab.oldest !== "" && tab.key(0) > tab.oldest
                width: 90 * u; height: 60 * u
                Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: tap.pressed }
                Text1 { anchors.centerIn: parent; size: 54 * u; font.family: Style.ambiance.font_2; color: parent.possible ? Style.ambiance.color_white : Style.ambiance.color_4; text: modelData }
                MouseArea { id: tap; objectName: "review " + (index ? "on" : "before"); anchors { fill: parent; topMargin: -4 * tab.u; bottomMargin: -16 * tab.u } onClicked: if (parent.possible) tab.go(index ? 1 : -1) }
            }
        }
    }

    Text1 { anchors.centerIn: parent; visible: tab.ready && !tab.drives.length; size: 34 * u; color: tab.soft; text: "No drives in this month" }
    Item {                                        // the days, a week in each line
        id: days
        visible: tab.ready && tab.drives.length > 0
        x: 40 * u; y: 88 * u; width: 476 * u; height: 432 * u
        readonly property real cell: width / 7
        readonly property real line: 66 * u
        Repeater {
            model: ["M", "T", "W", "T", "F", "S", "S"]
            Text1 { x: (index + 0.5) * days.cell - width / 2; size: 24 * u; color: tab.soft; text: modelData }
        }
        Repeater {
            model: tab.told ? tab.told.days.length : 0
            Item {
                readonly property var day: tab.told ? tab.told.days[index] || ({km: 0}) : ({km: 0})
                readonly property int place: tab.told ? tab.told.first + index : 0
                x: place % 7 * days.cell; y: 34 * u + Math.floor(place / 7) * days.line; width: days.cell; height: days.line
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.day.km > 0 ? Math.round((16 + 44 * Math.sqrt(parent.day.km / tab.most)) * u) : 6 * u; height: width; radius: width / 2
                    color: !(parent.day.km > 0) ? Style.ambiance.color_4 : parent.day.petrol || tab.has.fuelOnly ? Style.ambiance.color_orange : Style.ambiance.color_power
                    opacity: parent.day.km > 0 ? 0.9 : 1
                }
            }
        }
    }
    Rectangle { visible: days.visible; x: 552 * u; y: 88 * u; width: Math.max(1, ScreenInfo.dpiPx(1)); height: 432 * u; color: Style.ambiance.color_3 }
    Item {
        visible: days.visible
        x: 590 * u; y: 76 * u; width: parent.width - x - 40 * u; height: 446 * u
        Table {
            id: table
            width: parent.width; height: 50 * u * (rows.length + 1)
            size: 34 * u
            places: tab.told && tab.told.other ? [0, 0.66, 1] : [0, 1]
            head: ["", F.MONTHS[tab.month].slice(0, 3)].concat(tab.told && tab.told.other ? [(tab.told.open ? "1 to " + tab.told.open + " " : "") + tab.last.slice(0, 3)] : [])
            rows: tab.told ? T.reviewRows(tab.told, tab.has, tab.prices, [tab.cost(tab.drives), tab.cost(tab.old)]) : []
        }
        Column {
            y: table.height + 14 * u; width: parent.width
            Repeater {
                model: !tab.told ? [] : [["Longest drive", tab.told.longest], ["Best drive", tab.told.best]].filter(function(x) { return x[1] })
                Item {
                    width: parent.width; height: 46 * u
                    readonly property var d: modelData[1]
                    Text1 { size: 30 * u; color: tab.soft; text: modelData[0] }
                    Text1 {
                        anchors.right: parent.right; size: 30 * u
                        text: (index ? (tab.has.fuelOnly ? F.unit(F.litres100(parent.d), 1, "l/100 km") : F.perText(parent.d, "kWh/100 km")) + " \u00b7 " : "") + F.unit(parent.d.km, index ? 0 : 1, "km") + " \u00b7 " + F.when(parent.d, new Date(0)).split(",")[0]
                    }
                }
            }
        }
    }
}
