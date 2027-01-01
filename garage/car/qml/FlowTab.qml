// The first tab of the page "Live": the drive as a landscape, in the look of Horizon, but within the car's normal screen. What stands at its right belongs to the part of the picture beside
// it: the battery, the power at this moment, what came back, and in the electric car what heating and climate take, over the same time as the landscape but with a scale of its own.
// What is worked out has a "≈", what the car does not say is "--".
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Trips.js" as T
import "Land.js" as Land
import "Car.js" as Car

Item {
    id: tab
    property var course: null                     // Course.qml
    property var has: Car.NOTHING
    property var past: null                       // Past.qml
    property var prices: []
    property var car: ({})
    property string silent
    readonly property real u: height / 533
    readonly property var live: course ? course.live : ({})
    readonly property bool known: !!course && course.known
    readonly property var now: known ? F.powerNow(live, has.scale) : ({value: 0, text: F.NONE, unit: "", doing: silent, more: ""})
    readonly property var d: live.drive || ({})
    readonly property bool fuel: has.fuelOnly                                              // no drive battery: the tank, and litres an hour
    readonly property var range: F.value(car, fuel ? 755 : 346)
    readonly property string levelText: fuel ? F.fixed(F.value(car, 487)) : F.levelText(live)
    readonly property bool heats: has.climate                                              // the car says what heating and climate take: the electric one
    readonly property var full: live.climate ? live.climate.full : undefined               // kW at 100 % of its gauge, as far as that is known
    readonly property bool fresh: !!past && !!past.since && !(live.speed > 0)              // not driven yet
    readonly property real edge: 40 * u
    readonly property real here: Math.round(790 * u)                                       // where "now" is
    readonly property real line: Math.round((heats ? 262 : 318) * u)
    readonly property real high: (heats ? 186 : 236) * u
    readonly property real beside: here + 44 * u
    readonly property color soft: "#9db4c9"
    readonly property color back: Style.ambiance.color_charge
    readonly property color orange: Style.ambiance.color_orange
    readonly property color mark: !known ? "transparent" : now.value < 0 ? back : fuel || live.engine === 1 ? orange : Style.ambiance.color_power

    Rectangle { anchors.fill: parent; color: "black" }
    Item {                                        // the sky of Horizon, its ground where the line is
        anchors.fill: parent
        clip: true
        Image {
            x: (parent.width - width) / 2; y: tab.line - height * 440 / 720
            height: Math.max(parent.width * 720 / 1920, tab.line * 720 / 440); width: height * 1920 / 720
            sourceSize: Qt.size(1440, 540)
            asynchronous: true
            source: "../designs/horizon/" + (tab.live.mode === 1 ? "sport" : "electric") + ".jpg"
        }
    }
    // ---- the landscape
    Rectangle { x: tab.edge; y: tab.line - tab.high; width: tab.here - x; height: 1; color: "#d8f2ff"; opacity: 0.16 }
    Text1 { id: top; x: tab.edge; y: tab.line - tab.high - height - 4 * u; size: 24 * u; color: tab.soft; text: hills.full + " " + (tab.course ? tab.course.unitText : "%") }
    Text1 {
        anchors { right: parent.right; rightMargin: parent.width - tab.here + 18 * u } y: top.y
        size: 24 * u; color: tab.soft
        readonly property bool kw: !!tab.course && tab.course.kw
        readonly property var highest: kw ? tab.live.max : tab.live.nmax
        readonly property var lowest: kw ? tab.live.min : tab.live.nmin
        text: tab.fuel ? "" : tab.fresh ? T.sinceText(tab.past.since) : !tab.known || highest === undefined ? "" : "highest " + F.unit(highest, 0, kw ? "kW" : "%") + (lowest < 0 ? ", lowest " + F.unit(lowest, 0, kw ? "kW" : "%") : "")
    }
    Hills {
        id: hills
        course: tab.course; u: tab.u; high: tab.high; below: (tab.heats ? 74 : 86) * tab.u
        frost: tab.live.temp !== undefined && tab.live.temp <= 3
        y: tab.line - zero; width: tab.here
    }
    Road { objectName: "road"; course: tab.course; u: tab.u; length: hills.length; x: 0; y: tab.line - tab.high + 8 * u; width: tab.here; height: tab.high * 0.75 }
    Rectangle { y: tab.line - height / 2; width: tab.here; height: Math.max(1, Math.round(1.5 * u)); color: "#d8f2ff"; opacity: 0.5 }
    Repeater {                                    // which moment of the drive stands where
        model: hills.length > 0 ? Land.times(hills.length) : []
        Text1 {
            readonly property real at: Land.place(modelData[0], hills.length) * tab.here
            x: index === 0 ? tab.edge : at - width / 2; y: hills.y + hills.height + 2 * u
            size: 22 * u; color: tab.soft; text: modelData[1]
        }
    }
    Rectangle {
        id: bar
        x: tab.here - width / 2; y: 20 * u; width: Math.max(1, Math.round(2 * u)); height: (tab.heats ? 432 : 380) * u
        opacity: 0.5
        gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.5; color: "white" } GradientStop { position: 1; color: "transparent" } }
    }
    Rectangle {
        visible: tab.known
        width: 22 * u; height: width; radius: width / 2
        x: tab.here - width / 2; y: tab.line - Math.max(-hills.full, Math.min(hills.full, tab.now.value)) * tab.high / hills.full - height / 2
        color: "white"; border { width: 5 * u; color: tab.mark }
    }
    // ---- heating and climate, over the same time
    Strip {
        id: strip
        visible: tab.heats
        hills: tab.heats ? hills : null; u: tab.u
        factor: tab.full === undefined ? 1 : tab.full / 100
        steps: tab.full === undefined ? [25, 50, 100] : [1, 2, 3, 5, 8]
        y: 396 * u; width: tab.here; height: 56 * u
    }
    Text1 { visible: tab.heats; x: tab.edge; y: strip.y - height - 1 * u; size: 22 * u; color: tab.soft; text: strip.full + (tab.full === undefined ? " %" : " kW") }

    // ---- at the right: the battery first
    Big { id: level; x: tab.beside; y: 124 * u - size; size: (value.length > 4 ? 94 : 118) * u; small: 46 * u; value: tab.levelText; unit: value === F.NONE ? "" : "%" }
    Big { anchors.baseline: level.baseline; x: level.x + level.implicitWidth + 2 * u; size: 66 * u; small: 32 * u; value: F.fixed(F.distance(tab.range)); unit: value === F.NONE ? "" : F.label("km") }
    Text1 {
        readonly property var own: tab.past && tab.range !== undefined ? tab.past.reach : undefined
        readonly property string slower: tab.past ? tab.past.cost : ""                   // on a fast road: what 10 km/h less would give
        x: tab.beside; y: 128 * u; size: 24 * u; color: slower ? Style.ambiance.color_white : tab.soft
        text: tab.fuel ? "in the tank" : slower ? slower : own ? "\u2248 " + F.fixed(F.distance(own[0])) + " to " + F.unit(own[1], 0, "km") + (tab.has.reach ? ", by road and heating" : " at your own pace") : ""
    }
    Named { x: tab.beside; size: 26 * u; colour: tab.soft; y: (tab.heats ? 164 : 196) * u; mark: tab.mark; text: tab.now.doing + (tab.now.more ? " \u00b7 " + tab.now.more : tab.known && tab.live.per100 !== undefined ? " \u00b7 " + (tab.live.about ? "\u2248 " : "") + F.unit(tab.live.per100, 0, "kWh/100 km") : "") }
    Big { x: tab.beside; y: (tab.heats ? 196 : 230) * u; size: (tab.heats ? 66 : 80) * u; small: 32 * u; value: tab.now.text; unit: tab.now.unit }
    Named { x: tab.beside; size: 26 * u; colour: tab.soft; y: (tab.heats ? 284 : 336) * u; mark: tab.fuel ? tab.orange : tab.back; text: tab.fuel ? "Average of this drive" : "Won back in this drive" }
    Text1 {
        x: tab.beside; y: (tab.heats ? 352 : 408) * u - baselineOffset; size: 38 * u
        text: tab.fuel ? F.unit(F.litres100(tab.d), 1, "l/100 km") : [tab.d.back === undefined ? "" : F.least(tab.d, 1) + F.unit(tab.d.back, 1, "kWh"), tab.d.won === undefined ? "" : F.unit(tab.d.won, 1, "km")].filter(function(x) { return x }).join(" \u00b7 ") || F.NONE
    }
    Named { x: tab.beside; size: 26 * u; colour: tab.soft; visible: tab.heats; y: 378 * u; mark: tab.orange; text: "Heating and climate" }
    Text1 {
        visible: tab.heats
        x: tab.beside; y: 446 * u - baselineOffset; size: 38 * u
        text: tab.full === undefined || tab.live.gauge === undefined ? F.unit(tab.live.gauge, 0, "%") : "\u2248 " + F.unit(tab.full * tab.live.gauge / 100, 1, "kW") + " \u00b7 " + F.unit(tab.live.gauge, 0, "%")
    }

    // ---- this drive in numbers, only what this car says
    readonly property string cost: d.moved ? F.costText(F.cost([{start: Date.now() / 1000, used: d.used, back: d.back, byengine: d.byengine, litres: d.litres !== undefined ? d.litres : d.enginesecs > 0 ? undefined : 0, soc0: d.soc0, starts: d.starts}], prices)) : ""
    readonly property var facts: [
        ["This drive", F.unit(d.km, 1, "km")],
        fuel ? [has.fuel, F.unit(d.litres, d.litres < 1 ? 2 : 1, "l")] : has.engine ? ["Electric", F.unit(F.electric(d), 0, "%")] : [F.label("kWh per 100 km"), d.moved ? F.perText(d) : F.NONE],
        fuel ? ["Coolant", F.unit(F.value(car, 403), 0, "\u00b0C")] : has.both && d.moved && F.allElectric(d) ? [F.label("kWh per 100 km"), F.perText(d)] : has.engine ? ["Petrol", F.unit(d.litres, d.litres < 1 ? 2 : 1, "l")] : ["Heating so far", full === undefined || d.gauge === undefined ? F.NONE : F.about(full * d.gauge / 100, full * d.gauge < 100 ? 2 : 1, "kWh")],
        fuel ? ["Engine starts", d.starts === undefined ? F.NONE : String(d.starts)] : has.both ? ["Without petrol", past && past.free ? T.freeText(past.free) : F.NONE] : live.cell !== undefined ? ["Battery", F.about(live.cell, 0, "\u00b0C")] : null,
        live.height !== undefined && F.hillsShown() ? ["Height", F.unit(live.height, 0, "m")] : null,
        ["Outside", F.unit(live.temp, 0, "\u00b0C")],
        cost ? ["Cost, about", cost] : null
    ].filter(function(x) { return x })
    Row {
        x: tab.edge; y: 466 * u
        Repeater {
            model: tab.facts.length
            Item {
                readonly property var fact: tab.facts[index] || ["", ""]
                width: (tab.width - 2 * tab.edge) / tab.facts.length; height: 66 * u
                Text1 { size: 22 * u; color: tab.soft; text: parent.fact[0] }
                Text1 { y: 56 * u - baselineOffset; size: 32 * u; text: parent.fact[1] }
            }
        }
    }
}
