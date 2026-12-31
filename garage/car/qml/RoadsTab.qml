// How far the electric car goes: as it says itself, as you drive at present, and on each kind of road, with the climate on and off. Now, with a full battery, and from winter to summer.
// Everything but the car's own number is worked out (Reach.js), from the first minute on; your own drives make it better.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Trips.js" as T
import "Reach.js" as R

Item {
    id: tab
    property var owner: null                      // the page: v(), has, live, car
    property var past: null                       // Past.qml
    readonly property int view: views.view               // 0 the battery as it is, 1 a full one, 2 winter and summer, 3 what speed costs
    readonly property real u: height / 533
    readonly property var now: past ? past.look : undefined
    readonly property var there: !now || view > 1 ? undefined : view ? R.look(owner.live, owner.car, past.habit, 100) : now
    readonly property var roads: there ? there.roads : []
    readonly property var seasons: now && view === 2 ? R.year(owner.live, owner.car, past.habit, [-10, 0, 10, 20, 30]) : []
    readonly property var speeds: now && view === 3 ? R.speeds(now) : []
    readonly property var kept: past && past.cruise ? past.cruise.at : undefined            // the speed that is being kept
    readonly property var slower: view === 3 ? R.slower(now, kept || 120) : undefined
    readonly property var last: past && past.charges.length ? past.charges[0] : null
    readonly property color soft: Style.ambiance.color_info
    readonly property color blue: Style.ambiance.color_power

    Big { x: 40 * u; y: 12 * u; size: 118 * u; small: 34 * u; name: "Range, as the car says it"; value: tab.owner ? F.fixed(F.distance(tab.owner.v(346))) : F.NONE; unit: F.label("km") }
    Text1 { x: 40 * u; y: 186 * u; size: 34 * u; color: tab.soft; text: "As you drive now" }
    Text1 { x: 40 * u; y: 222 * u; size: 56 * u; text: tab.now ? "\u2248 " + F.unit(tab.now.own, 0, "km") : F.NONE }
    Text1 { x: 300 * u; y: 226 * u; size: 26 * u; color: tab.soft; text: tab.now ? "with " + F.about(tab.now.per, 1, "kWh/100 km") : "" }
    Text1 { x: 300 * u; y: 256 * u; size: 26 * u; color: tab.soft; text: tab.now ? "this and earlier drives" : "" }
    Rectangle { x: 40 * u; y: 304 * u; width: parent.width / 2 - 90 * u; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
    Text1 { x: 40 * u; y: 318 * u; size: 34 * u; color: tab.soft; text: "Least and most, by road and heating" }
    Text1 { x: 40 * u; y: 354 * u; size: 56 * u; text: tab.now ? "\u2248 " + F.fixed(F.distance(tab.now.from)) + " to " + F.unit(tab.now.to, 0, "km") : F.NONE }
    Text1 {                                       // only when there is something to say
        x: 40 * u; y: 446 * u; size: 28 * u; color: tab.soft
        text: tab.past && tab.past.since && tab.past.since.plus > 0 ? T.sinceText(tab.past.since) : tab.last ? "Last charge: " + tab.last.soc0 + " \u2192 " + tab.last.soc1 + " % in " + F.time(tab.last.secs) : ""
    }
    Rectangle { x: Math.round(parent.width / 2) - 24 * u; width: Math.max(1, ScreenInfo.dpiPx(1)); height: parent.height; color: Style.ambiance.color_3 }

    Item {
        id: right
        x: parent.width * 0.5; width: parent.width - x - 40 * u; height: parent.height
        Views { id: views; x: -12 * u; y: 6 * u; u: tab.u; names: ["Now", "Full battery", "By season", "By speed"] }
        Text1 { anchors.centerIn: parent; visible: !tab.now; size: 30 * u; color: tab.soft; text: "The car has not said how full it is" }
        // ---- a line for each kind of road
        Item {
            id: lines
            visible: tab.roads.length > 0
            y: 84 * u; width: parent.width; height: 400 * u
            readonly property real most: Math.max.apply(null, tab.roads.map(function(r) { return r.off }).concat([1]))
            readonly property real start: 190 * u
            readonly property real room: width - start - 190 * u
            Text1 { anchors { right: parent.right; rightMargin: 100 * u } size: 24 * u; color: tab.soft; text: "climate on" }
            Text1 { id: off; anchors.right: parent.right; size: 24 * u; color: tab.soft; text: "off" }
            Text1 { y: off.baselineOffset - baselineOffset; size: 24 * u; color: tab.soft; text: "≈ " + F.label("km") }          // this sign comes from another font, with another line
            Repeater {
                model: tab.roads.length
                Item {
                    readonly property var r: tab.roads[index] || ({name: "", on: 0, off: 0})
                    y: (40 + index * 72) * u; width: lines.width; height: 72 * u
                    Rectangle { width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
                    Text1 { anchors.verticalCenter: parent.verticalCenter; size: 31 * u; text: parent.r.name }
                    Rectangle { x: lines.start; anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, lines.room * parent.r.off / lines.most); height: 26 * u; radius: 3 * u; color: tab.blue; opacity: 0.35 }
                    Rectangle { x: lines.start; anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, lines.room * parent.r.on / lines.most); height: 26 * u; radius: 3 * u; color: tab.blue }
                    Text1 { anchors { right: parent.right; rightMargin: 100 * u; verticalCenter: parent.verticalCenter } size: 42 * u; text: F.fixed(F.distance(parent.r.on)) }
                    Text1 { anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: 34 * u; color: tab.soft; text: F.fixed(F.distance(parent.r.off)) }
                }
            }
        }
        Text1 {
            visible: !!tab.there
            y: 494 * u; size: 25 * u; color: tab.soft
            text: tab.there ? (tab.there.temp === undefined ? "" : "at " + F.unit(tab.there.temp, 0, "\u00b0C") + ", ") + "climate " + F.about(tab.there.heat, 1, "kW") + ", " + F.about(tab.there.kwh, 0, "kWh") + " in the battery" : ""
        }
        // ---- what speed costs
        Item {
            id: fast
            visible: tab.speeds.length > 0
            width: parent.width; height: parent.height
            readonly property real most: tab.speeds.length ? tab.speeds[0].km : 1
            readonly property real ground: 392 * u
            Text1 { y: 80 * u; size: 31 * u; text: R.slowerText(tab.slower) }
            Text1 { y: 122 * u; size: 25 * u; color: tab.soft; text: tab.slower ? "and " + tab.slower.longer + " min longer for " + F.unit(100, 0, "km") : "" }
            Repeater {
                model: tab.speeds.length
                Item {
                    readonly property var s: tab.speeds[index] || ({km: 0})
                    x: (index + 0.5) * fast.width / tab.speeds.length - width / 2
                    width: 58 * u; height: fast.ground
                    Rectangle { id: bar; anchors.bottom: parent.bottom; width: parent.width; height: Math.max(2, 180 * u * parent.s.km / Math.max(1, fast.most)); radius: 3 * u; color: tab.blue; opacity: tab.kept === undefined || tab.kept > 130 || tab.kept === parent.s.speed ? 1 : 0.4 }
                    Text1 { anchors { horizontalCenter: parent.horizontalCenter; bottom: bar.top; bottomMargin: 6 * u } size: 36 * u; text: F.fixed(F.distance(parent.s.km)) }
                    Text1 { anchors { horizontalCenter: parent.horizontalCenter; baseline: parent.bottom; baselineOffset: 36 * u } size: 30 * u; text: F.fixed(F.distance(parent.s.speed)) }
                    Text1 { anchors { horizontalCenter: parent.horizontalCenter; baseline: parent.bottom; baselineOffset: 68 * u } size: 24 * u; color: tab.soft; text: F.fixed(parent.s.minutes) }
                }
            }
            Rectangle { y: fast.ground; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_4 }
            Text1 { y: 494 * u; size: 25 * u; color: tab.soft; text: F.uk ? "≈ mi at steady mph, below: minutes for 62 mi" : "\u2248 km at a steady km/h, below: minutes for 100 km" }
        }
        // ---- winter and summer
        Item {
            id: year
            visible: tab.seasons.length > 0
            width: parent.width; height: parent.height
            readonly property real most: Math.max.apply(null, tab.seasons.map(function(s) { return s.km }).concat([1]))
            readonly property real ground: 420 * u
            Repeater {
                model: tab.seasons.length
                Item {
                    readonly property var s: tab.seasons[index] || ({km: 0})
                    x: (index + 0.5) * year.width / tab.seasons.length - width / 2
                    width: 74 * u; height: year.ground
                    Rectangle { id: column; anchors.bottom: parent.bottom; width: parent.width; height: Math.max(2, 250 * u * parent.s.km / year.most); radius: 3 * u; color: tab.blue }
                    Text1 { anchors { horizontalCenter: parent.horizontalCenter; bottom: column.top; bottomMargin: 6 * u } size: 38 * u; text: F.fixed(F.distance(parent.s.km)) }
                    Text1 { anchors { horizontalCenter: parent.horizontalCenter; baseline: parent.bottom; baselineOffset: 38 * u } size: 30 * u; color: tab.soft; text: F.unit(parent.s.temp, 0, "\u00b0C") }
                }
            }
            Rectangle { y: year.ground; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_4 }
            Text1 { y: 494 * u; size: 25 * u; color: tab.soft; text: "≈ " + F.label("km") + " with a full battery, as you drive now, climate on" }
        }
    }
}
