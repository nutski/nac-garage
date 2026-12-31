// How far it goes: as the car says it, at your own pace, and with a full battery in the cold and in the warmth. Everything but the car's own number is worked out (Trips.js).
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Trips.js" as T

Item {
    id: tab
    property var owner: null                      // the page: v(), has, live
    property var past: null
    readonly property real u: height / 533
    readonly property var reach: past ? past.reach : undefined
    readonly property var seasons: past ? past.seasons : []
    readonly property var free: past ? past.free : undefined
    readonly property bool hybrid: !!owner && owner.has.both
    readonly property var last: past && past.charges.length ? past.charges[0] : null

    Big { x: 40 * u; y: 12 * u; size: 124 * u; small: 34 * u; name: tab.hybrid ? "Electric range, as the car says it" : "Range, as the car says it"; value: tab.owner ? F.fixed(F.distance(tab.owner.v(346))) : F.NONE; unit: F.label("km") }
    Text1 { x: 40 * u; y: 192 * u; size: 34 * u; color: Style.ambiance.color_info; text: "At your own pace" }
    Text1 { x: 40 * u; y: 230 * u; size: 56 * u; text: tab.reach ? "\u2248 " + F.fixed(F.distance(tab.reach[0])) + " to " + F.unit(tab.reach[1], 0, "km") : F.NONE }
    Text1 {
        x: 40 * u; y: 300 * u; size: 24 * u; color: Style.ambiance.color_info
        text: !tab.past || !tab.past.ready ? "" : tab.past.pace ? "from your last " + F.unit(tab.past.pace.km, 0, "km") + (tab.hybrid ? " without the engine" : "") : "after " + F.unit(20, 0, "km") + (tab.hybrid ? " without the engine" : "")
    }
    Rectangle { x: 40 * u; y: 352 * u; width: parent.width / 2 - 90 * u; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
    Item {                                        // hybrid: the days without petrol. Electric: what came in since the last drive, or the last time at a cable
        x: 40 * u; y: 368 * u; width: parent.width / 2 - 90 * u; height: 160 * u
        Text1 { size: 34 * u; color: Style.ambiance.color_info; text: tab.hybrid ? "Without petrol" : tab.past && tab.past.since ? (tab.past.since.night ? "Since last night" : "Since the last drive") : "Last charge" }
        Text1 {
            y: 44 * u; size: 56 * u
            text: tab.hybrid ? (tab.free ? T.freeText(tab.free) : F.NONE) :
                  tab.past && tab.past.since ? (tab.past.since.plus > 0 ? "+" : "") + F.unit(tab.past.since.plus, 0, "%") : tab.last ? tab.last.soc0 + " \u2192 " + tab.last.soc1 + " %" : F.NONE
        }
        Text1 {
            y: 108 * u; size: 24 * u; color: Style.ambiance.color_info
            text: tab.hybrid ? (tab.free ? F.unit(tab.free.km, 0, "km") + " since the engine ran" + (tab.free.best > tab.free.days ? " \u00b7 longest: " + T.days(tab.free.best) : "") : "from your kept drives") :
                  tab.past && tab.past.since ? tab.past.since.was + " % when you parked" : tab.last ? "in " + F.time(tab.last.secs) : "none seen so far"
        }
    }
    Rectangle { x: Math.round(parent.width / 2) - 10 * u; width: Math.max(1, ScreenInfo.dpiPx(1)); height: parent.height; color: Style.ambiance.color_3 }

    Item {
        id: year
        x: parent.width * 0.5 + 20 * u; width: parent.width - x - 40 * u; height: parent.height
        readonly property real most: Math.max.apply(null, tab.seasons.map(function(s) { return s.km }).concat([1]))
        readonly property real ground: 400 * u
        Text1 { y: 12 * u; size: 34 * u; color: Style.ambiance.color_info; text: "With a full battery, " + F.label("km") }
        Text1 { anchors.centerIn: parent; visible: !tab.seasons.length && !!tab.past && tab.past.ready; size: 30 * u; color: Style.ambiance.color_info; text: "After " + F.unit(20, 0, "km") + (tab.hybrid ? " without the engine" : "") }
        Rectangle { visible: tab.seasons.length > 0; y: year.ground; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_4 }
        Repeater {
            model: tab.seasons.length
            Item {
                readonly property var s: tab.seasons[index]
                x: (index + 0.5) * year.width / tab.seasons.length - width / 2
                width: 74 * u; height: year.ground
                Rectangle {
                    id: column
                    anchors.bottom: parent.bottom
                    width: parent.width; height: Math.max(2, 250 * u * parent.s.km / year.most)
                    color: parent.s.own ? Style.ambiance.color_power : "transparent"
                    border { width: parent.s.own ? 0 : Math.max(1, 2 * u); color: Style.ambiance.color_power }
                }
                Text1 { anchors { horizontalCenter: parent.horizontalCenter; bottom: column.top; bottomMargin: 6 * u } size: 38 * u; text: "\u2248 " + F.fixed(F.distance(parent.s.km)) }
                Text1 { anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: 8 * u } size: 30 * u; color: Style.ambiance.color_info; text: F.unit(parent.s.temp, 0, "\u00b0C") }
            }
        }
        Row {
            visible: tab.seasons.length > 0
            y: 476 * u; spacing: 12 * u
            Rectangle { width: 22 * u; height: width; color: Style.ambiance.color_power; anchors.verticalCenter: parent.verticalCenter }
            Text1 { size: 26 * u; color: Style.ambiance.color_info; text: "your own drives" }
            Item { width: 14 * u; height: 1 }
            Rectangle { width: 22 * u; height: width; color: "transparent"; border { width: Math.max(1, 2 * u); color: Style.ambiance.color_power } anchors.verticalCenter: parent.verticalCenter }
            Text1 { size: 26 * u; color: Style.ambiance.color_info; text: "usual for electric cars" }
        }
    }
}
