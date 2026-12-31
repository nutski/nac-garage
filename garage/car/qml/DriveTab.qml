// The drive so far in numbers. Also used for one of the last drives (then "past" holds its line of the reader's file).
// Every car only gets what belongs to it: a hybrid both kinds of energy, an electric car no engine, a petrol car no battery (Car.js).
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car
import "Trips.js" as T

Item {
    id: tab
    property var reader: null
    property var has: Car.NOTHING
    property var past: null
    property var prices: []                       // see Format.js
    property var free: null                       // days without petrol (Trips.js), of the drive that is under way
    readonly property var stretch: past ? null : live.stretch || null
    readonly property real u: height / 533
    readonly property var live: reader ? reader.live : ({})
    readonly property var d: past || live.drive || ({})
    readonly property var ends: past || live                                               // highest and lowest value of the drive: max, min in kW or nmax, nmin in %
    readonly property bool hybrid: has.both
    readonly property bool known: past ? true : !!d.moved
    readonly property bool counted: known && d.used !== undefined                            // the car said its power, or its bars
    readonly property bool byBars: counted && d.from === "bars"                            // its bars come every 5 minutes: the end of a drive may be missing
    readonly property int every: live.barmin || 5                                        // minutes, as set on the car's own page
    readonly property bool waits: known && !counted && !past && d.won !== undefined && d.secs < 60 * every + 100
    readonly property var litres: d.litres !== undefined ? d.litres : d.starts || d.enginesecs > 60 || !has.battery ? undefined : 0      // the engine ran, but the car did not say what it drank
    readonly property real petrolKwh: (litres || 0) * has.litre                            // about 8.9 kWh in a litre of petrol, 10 in one of diesel
    readonly property real net: F.net(d) || 0
    readonly property string consumption: known ? F.perText(d) : F.NONE
    readonly property real electricKm: (hybrid ? d.ekm : d.km) || 0
    readonly property bool byEngine: known && d.byengine >= 0.05
    readonly property string cost: F.costText(F.cost(known ? [{start: past ? past.start : Date.now() / 1000, zone: past ? past.zone : undefined, used: d.used, back: d.back, byengine: d.byengine, litres: d.litres, soc0: d.soc0, starts: d.starts}] : [], prices))
    readonly property string none: live.record === 0 ? "Drives are not recorded (Settings)" : "No drive yet"
    readonly property var hill: known ? F.hill(d, has.mass) : undefined                                 // metres up and down, if the height is known
    readonly property string flat: F.flatText(hill, d)
    readonly property var shares: F.splitDrive(d, live.climate)     // only an electric car has these values
    readonly property string climate: shares.heat !== undefined ? F.about(shares.heat, shares.heat < 1 ? 2 : 1, "kWh") + (F.part(shares, "heat") === undefined ? "" : " \u00b7 " + F.unit(F.part(shares, "heat"), 0, "%")) :
                                      d.gauge !== undefined && (d.ready || d.secs) > 0 ? "average " + F.unit(d.gauge * 3600 / (d.ready || d.secs), 0, "%") : F.NONE
    function litre(x) { return F.fixed(x, x < 1 ? 2 : 1) }
    readonly property real kmBack: d.back > 0 && d.used - d.back > 0.05 && electricKm > 0.5 ? d.back * electricKm * F.covered(d) / d.km / (d.used - d.back) : 0

    Item {                                        // a petrol car: what it drank
        visible: tab.has.engine && !tab.has.battery
        x: 40 * u; width: parent.width * 0.5 - 70 * u; height: parent.height
        Big {
            y: 12 * u; size: 124 * u; small: 34 * u
            name: tab.has.fuel + " used"; mark: Style.ambiance.color_orange
            value: tab.known && tab.litres !== undefined ? tab.litre(tab.litres) : F.NONE; unit: "l"
        }
        Text1 { y: 186 * u; size: 32 * u; text: !tab.known ? tab.none : tab.litres === undefined ? "" : "about " + F.fixed(tab.petrolKwh, 0) + " kWh of energy" }
        Rectangle { y: 282 * u; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
        Repeater {
            model: tab.past ? 1 : 2
            Item {
                y: (306 + 100 * index) * u; width: parent.width; height: 90 * u
                Text1 { id: what; size: 38 * u; text: index ? "Now" : "Average" }
                Big {
                    anchors { right: parent.right; bottom: what.bottom; bottomMargin: -10 * u }
                    width: implicitWidth; size: 66 * u; small: 36 * u
                    value: !tab.known ? F.NONE : !index ? F.fixed(F.economy(tab.d.km > 1 ? 100 * tab.d.litres / tab.d.km : undefined, true), 1) : F.fixed(tab.live.l100 !== undefined ? F.economy(tab.live.l100, true) : tab.live.lh, 1)
                    unit: index && tab.live.l100 === undefined ? "l/h" : F.label("l/100 km")
                }
            }
        }
    }
    Item {
        id: left
        visible: tab.has.battery && !tab.has.climate
        x: 40 * u; width: parent.width * 0.5 - 70 * u; height: parent.height
        Big {
            y: 12 * u
            size: 124 * u
            small: 34 * u
            name: "Recovered while slowing down"
            mark: Style.ambiance.color_charge
            value: tab.known ? F.least(tab.d, 1) + F.fixed(tab.d.back, 1) : F.NONE
            unit: "kWh"
        }
        Text1 {
            id: part
            y: 186 * u
            size: 32 * u
            text: !tab.known ? tab.none : tab.waits ? "The car gives kWh every " + tab.every + " minutes" : tab.d.used > 0.05 ? F.fixed(100 * (tab.d.back || 0) / tab.d.used) + " % of what left the battery" : ""
        }
        Text1 {
            anchors.top: part.bottom
            size: 32 * u
            // the car's own count of the range won, if it sends one; else worked out
            text: !tab.known ? "" : tab.d.won !== undefined ? F.unit(tab.d.won, 1, "km") + " of range" + (tab.d.wonengine >= 0.05 ? " \u00b7 " + F.unit(tab.d.wonengine, 1, "km") + " by the engine" : "") : (tab.kmBack >= 0.5 ? "about " + F.unit(tab.kmBack, 0, "km") + (tab.byEngine ? " \u00b7 " : " won back") : "") +
                  (tab.byEngine ? "engine charged " + F.fixed(tab.d.byengine, 1) + " kWh" : "")
        }
        Text1 {
            anchors { right: parent.right; top: parent.top; topMargin: 74 * u }
            visible: tab.known && tab.stretch !== null
            horizontalAlignment: Text.AlignRight
            maximumLineCount: 2
            size: 26 * u; color: Style.ambiance.color_info
            text: visible ? "most in one go\n" + T.wonText({kwh: tab.stretch.mostkwh, km: tab.stretch.mostkm}) : ""
        }
        Rectangle { y: 282 * u; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
        Text1 { id: all; y: 306 * u; size: 38 * u; text: "All energy used" }
        Big {
            anchors { right: parent.right; bottom: all.bottom; bottomMargin: -10 * u }
            width: implicitWidth
            size: 66 * u; small: 36 * u
            value: tab.counted && tab.litres !== undefined ? F.least(tab.d, 0) + F.fixed(tab.net + tab.petrolKwh, 1) : F.NONE
            unit: "kWh"
        }
        Item {
            id: split
            y: 375 * u; width: parent.width; height: 28 * u
            property real part: tab.net > 0 ? tab.net / (tab.net + tab.petrolKwh) : 0
            Rectangle { width: Math.round(split.width * split.part); height: parent.height; color: Style.ambiance.color_power; visible: tab.known }
            Rectangle { x: Math.round(split.width * split.part) + 2 * u; width: Math.max(0, split.width - x); height: parent.height; color: Style.ambiance.color_orange; visible: tab.known && tab.petrolKwh > 0 }
        }
        Column {
            y: 420 * u
            visible: tab.known
            Row {
                spacing: 14 * u
                Rectangle { width: 22 * u; height: width; color: Style.ambiance.color_power; anchors.verticalCenter: parent.verticalCenter }
                Text1 { size: 32 * u; text: "Battery: " + F.least(tab.d, 0) + F.unit(tab.counted ? tab.net : undefined, 1, "kWh") + (tab.counted && F.allElectric(tab.d) ? " \u00b7 " + F.perText(tab.d, "kWh/100 km") : "") }
            }
            Row {
                spacing: 14 * u
                Rectangle { width: 22 * u; height: width; color: Style.ambiance.color_orange; anchors.verticalCenter: parent.verticalCenter }
                Text1 { size: 32 * u; text: "Petrol: " + (tab.litres === undefined ? F.NONE : tab.litre(tab.litres) + " l = " + F.fixed(tab.petrolKwh, 1) + " kWh") }
            }
        }
    }
    Item {                                        // the electric car: what 100 km take, where it went, and what came back
        id: electric
        visible: tab.has.climate
        x: 40 * u; width: parent.width * 0.5 - 70 * u; height: parent.height
        readonly property var parts: [F.part(tab.shares, "motor"), F.part(tab.shares, "heat"), F.part(tab.shares, "other")]
        readonly property bool parted: tab.known && parts[0] !== undefined
        readonly property var colours: [Style.ambiance.color_power, Style.ambiance.color_orange, Style.ambiance.color_info]
        Big { y: 12 * u; size: 118 * u; small: 34 * u; name: "Consumption"; mark: Style.ambiance.color_power; value: tab.consumption; unit: F.label("kWh/100 km") }
        Text1 { y: 180 * u; size: 27 * u; color: Style.ambiance.color_info; text: !tab.known ? tab.none : tab.waits ? "The car gives kWh every " + tab.every + " minutes" : tab.flat ? tab.flat : tab.d.avg !== undefined ? "the same as on the car\u2019s energy page" : "" }
        Rectangle { y: 222 * u; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
        Text1 { id: used; y: 242 * u; size: 38 * u; text: "Energy used" }
        Big { anchors { right: parent.right; bottom: used.bottom; bottomMargin: -8 * u } width: implicitWidth; size: 62 * u; small: 34 * u; value: tab.counted ? F.least(tab.d, 0) + F.fixed(tab.net, 1) : F.NONE; unit: "kWh" }
        Repeater {
            model: 3
            Rectangle {
                readonly property real before: !electric.parted || !index ? 0 : electric.parts[0] + (index > 1 ? electric.parts[1] : 0)
                visible: tab.counted && (electric.parted || !index)
                x: Math.round(electric.width * before / 100) + (index ? 2 * u : 0); y: 306 * u
                width: Math.max(0, Math.round(electric.width * (electric.parted ? before + electric.parts[index] : 100) / 100) - x); height: 28 * u
                color: electric.colours[index]
            }
        }
        Row {
            visible: electric.parted
            y: 346 * u; spacing: 26 * u
            Repeater {
                model: ["Motor", "Climate", "Rest"]
                Named { mark: electric.colours[index]; size: 27 * u; colour: Style.ambiance.color_white; text: electric.parted ? modelData + " " + F.unit(electric.parts[index], 0, "%") : "" }
            }
        }
        Rectangle { y: 396 * u; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
        Named { id: back; y: 414 * u; mark: Style.ambiance.color_charge; size: 36 * u; colour: Style.ambiance.color_white; text: "Won back" }
        Big { anchors { right: parent.right; bottom: back.bottom; bottomMargin: -8 * u } width: implicitWidth; size: 62 * u; small: 34 * u; value: tab.counted ? F.least(tab.d, 1) + F.fixed(tab.d.back, 1) : F.NONE; unit: "kWh" }
        Text1 {
            y: 470 * u; width: parent.width; size: 27 * u; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 12; color: Style.ambiance.color_info
            text: !tab.known ? "" : [tab.d.won === undefined ? "" : F.unit(tab.d.won, 1, "km"), tab.d.used > 0.05 ? F.fixed(100 * (tab.d.back || 0) / tab.d.used) + " % of what went out" : "", tab.stretch ? "best in one go " + F.unit(tab.stretch.mostkm, 1, "km") : ""].filter(function(x) { return x }).join(" \u00b7 ")
        }
    }
    Text1 {
        x: 40 * u; y: 503 * u; size: 23 * u; color: Style.ambiance.color_info
        visible: tab.byBars || (tab.hybrid && tab.known && tab.d.avg !== undefined)
        text: !tab.byBars ? "kWh/100 km: " + (tab.flat ? tab.flat : "the same as on the car\u2019s energy page") : "kWh: the car\u2019s own count, for " + F.fixed(F.distance(tab.d.barkm), 1) + " of " + F.unit(tab.d.km, 1, "km")
    }
    Rectangle { x: Math.round(parent.width / 2) - 10 * u; width: Math.max(1, ScreenInfo.dpiPx(1)); height: parent.height; color: Style.ambiance.color_3 }
    Rows {
        x: parent.width * 0.5 + 20 * u; width: parent.width - x - 40 * u; height: parent.height
        size: 38 * u
        places: Math.max(5 + (tab.cost ? 1 : 0) + (tab.hill ? 1 : 0), rows.length)
        rows: !tab.known ? [] : (tab.hybrid ? [
            ["Drive", F.unit(tab.d.km, 1, "km") + " \u00b7 " + F.time(tab.d.secs)],
            ["Electric", F.unit(F.electric(tab.d), 0, "%") + " \u00b7 " + F.unit(tab.d.ekm, 1, "km")],
            ["Petrol", (tab.litres === undefined ? F.NONE : tab.litre(tab.litres) + " l") + (tab.d.km > 1 && tab.litres !== undefined ? " \u00b7 " + F.unit(100 * tab.litres / tab.d.km, 1, "l/100 km") : "")],
            ["Battery", F.fixed(tab.d.soc0) + " \u2192 " + F.unit(tab.d.soc1, 0, "%")],
            ["Engine", tab.d.starts ? tab.d.starts + (tab.d.starts === 1 ? " start" : " starts") + " \u00b7 " + (tab.d.cold || 0) + " cold" : tab.free && tab.free.days ? "off for " + T.freeText(tab.free) : "stayed off"]
        ] : tab.has.battery ? [
            ["Drive", F.unit(tab.d.km, 1, "km") + " \u00b7 " + F.time(tab.d.secs)],
            ["Average speed", tab.d.moving > 60 ? F.unit(tab.d.km * 3600 / tab.d.moving, 0, "km/h") : F.NONE],
            ["Battery", F.fixed(tab.d.soc0) + " \u2192 " + F.unit(tab.d.soc1, 0, "%")],
            tab.has.climate ? ["Climate", tab.climate] : null,     // what the cold costs an electric car, as the cold starts of a petrol engine
            ["Power, max \u00b7 min", F.ends(tab.ends, tab.d, tab.has.reach > 0)]
        ] : [
            ["Drive", F.unit(tab.d.km, 1, "km") + " \u00b7 " + F.time(tab.d.secs)],
            ["Average speed", tab.d.moving > 60 ? F.unit(tab.d.km * 3600 / tab.d.moving, 0, "km/h") : F.NONE],
            ["Engine", (tab.d.starts || 0) + (tab.d.starts === 1 ? " start" : " starts") + " \u00b7 " + (tab.d.cold || 0) + " cold"],
            ["Engine on", F.time(tab.d.enginesecs)],
            tab.has.fuelOnly && tab.d.coastm !== undefined ? ["Rolled without fuel", F.coastText(tab.d)] : null,
            tab.has.fuelOnly && tab.d.idle !== undefined ? ["Stood, engine on", F.idleText(tab.d)] : null
        ]).filter(function(line) { return line }).concat(tab.hill ? [["Hills", F.hillText(tab.hill)]] : []).concat(tab.cost ? [["Cost, about", tab.cost]] : [])
    }
}
