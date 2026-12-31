// The ways that are driven again and again, found by their length and the time of day (Trips.js, regular): what they usually take, and the last time. No place is known to Garage: the car's
// messages do not have one.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car
import "Trips.js" as T

Item {
    id: tab
    property var past: null                       // Past.qml
    property var has: Car.NOTHING
    readonly property real u: height / 533
    readonly property var ways: past && past.ready ? T.regular(past.drives) : []
    property int chosen: 0
    readonly property var way: ways[Math.min(chosen, ways.length - 1)]
    readonly property var told: way ? T.usualOf(way, has.fuelOnly) : undefined                           // {last, usual: {per, secs, temp, n, near}, best, points}
    readonly property color soft: Style.ambiance.color_info
    readonly property color blue: has.fuelOnly ? Style.ambiance.color_orange : Style.ambiance.color_power
    readonly property string unit: has.fuelOnly ? F.label("l/100 km") : F.label("kWh/100 km")

    Text1 {
        visible: !tab.way
        anchors.centerIn: parent; horizontalAlignment: Text.AlignHCenter; maximumLineCount: 3; size: 32 * u; color: tab.soft
        text: !tab.past || !tab.past.ready ? "" : "A way shows up here once you have driven it\n" + T.TIMES + " times at about the same time of day"
    }
    Column {                                      // the ways, the most frequent first
        x: 40 * u; y: 8 * u; width: parent.width / 2 - 90 * u
        Repeater {
            model: tab.ways.length
            Item {
                readonly property var w: tab.ways[index] || ({km: 0, minute: 0, n: 0})
                readonly property string hills: w.list ? T.hillsOf(w) : ""
                readonly property bool on: tab.way === tab.ways[index]
                width: parent.width; height: 103 * u
                Rectangle { anchors { fill: parent; leftMargin: -16 * u; rightMargin: -16 * u } color: Style.ambiance.global_button_background_color_down; visible: press.pressed }
                Rectangle { x: -16 * u; width: Math.max(2, 5 * u); height: parent.height - 14 * u; y: 7 * u; color: Style.ambiance.color_1; visible: parent.on }
                Text1 { y: 12 * u; size: 38 * u; color: parent.on ? Style.ambiance.color_white : Style.ambiance.color_1; text: "About " + T.clockText(parent.w.minute) }
                Text1 { anchors.right: parent.right; y: 12 * u; size: 38 * u; text: F.unit(parent.w.km, 1, "km") }
                Text1 { y: 60 * u; size: 25 * u; color: tab.soft; text: parent.w.n + " times" + (parent.hills ? " \u00b7 " + parent.hills : "") }
                Text1 { anchors.right: parent.right; y: 60 * u; size: 25 * u; color: tab.soft; text: "last " + F.when(parent.w.list[0], tab.past.now).replace(/^[TY]/, function(x) { return x.toLowerCase() }) }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
                MouseArea { id: press; objectName: "way " + index; anchors.fill: parent; onClicked: tab.chosen = index }
            }
        }
    }
    Rectangle { x: Math.round(parent.width / 2) - 10 * u; width: Math.max(1, ScreenInfo.dpiPx(1)); height: parent.height; color: Style.ambiance.color_3 }
    Item {
        visible: !!tab.told
        x: parent.width * 0.5 + 20 * u; width: parent.width - x - 40 * u; height: parent.height
        Table {
            width: parent.width; height: 292 * u
            size: 36 * u
            places: [0, 0.68, 1]
            head: ["", "Usual", "Last"]
            rows: !tab.told ? [] : [
                [tab.unit, tab.told.usual.per, tab.told.last.per, 1, ""], ["Time", tab.told.usual.secs, tab.told.last.secs, -1, ""], ["Outside", tab.told.usual.temp, tab.told.last.temp, 0, "\u00b0C"]
            ].map(function(r) { return [r[0]].concat(r.slice(1, 3).map(function(x) { return r[0] === tab.unit ? F.fixed(F.economy(x, tab.has.fuelOnly), 1) : r[3] < 0 ? F.time(x) : F.unit(x, r[3], r[4]) })) })
        }
        Text1 {
            y: 298 * u; width: parent.width; size: 27 * u; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 12; color: Style.ambiance.color_white
            text: tab.told ? T.compared(tab.told) : ""
        }
        Item {                                    // each time a dot, the last one white, and a line where the usual is
            id: plot
            readonly property var points: tab.told ? tab.told.points.map(function(x) { return F.economy(x, tab.has.fuelOnly) || 0 }) : []
            readonly property real most: Math.max.apply(null, points.concat([1])) * 1.1
            visible: points.length >= 3
            y: 350 * u; width: parent.width; height: 126 * u
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_4 }
            Rectangle { visible: !!tab.told && tab.told.usual.per !== undefined; y: visible ? plot.height * (1 - (F.economy(tab.told.usual.per, tab.has.fuelOnly) || 0) / plot.most) : 0; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: tab.soft; opacity: 0.6 }
            Repeater {
                model: plot.points.length
                Rectangle {
                    readonly property bool newest: !!tab.told && index === tab.told.white
                    x: (index + 0.5) * plot.width / plot.points.length - width / 2; y: plot.height * (1 - (plot.points[index] || 0) / plot.most) - height / 2
                    width: (newest ? 18 : 13) * u; height: width; radius: width / 2; color: newest ? Style.ambiance.color_white : tab.blue
                }
            }
        }
        Text1 { visible: plot.visible; y: 490 * u; size: 25 * u; color: tab.soft; text: tab.unit + " of the last " + plot.points.length + " times" + (tab.has.both ? " without petrol" : "") }
    }
}
