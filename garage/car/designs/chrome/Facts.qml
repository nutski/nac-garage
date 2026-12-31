// What a design shows, ready as text and as shares from 0 to 1. The same file lies in every design that uses it (source: garage/design/shared, tools/make_designs.py), so that all of them
// say the same as Garage's own pages. It draws nothing. What the car does not say is "--", what is worked out has a "≈".
import QtQuick 2.0
import "../../qml/Format.js" as F
import "../../qml/Trips.js" as T
import "../../qml/Charge.js" as C
import "../../qml/Land.js" as Land

Item {
    id: facts
    visible: false
    property var stage: null
    readonly property var live: stage ? stage.live : ({})
    readonly property var has: stage ? stage.has : ({})
    readonly property var past: stage ? stage.past : null
    readonly property var d: live.drive || ({})
    readonly property bool known: !!stage && stage.known
    readonly property bool electric: !!has.battery && !has.engine
    readonly property bool engine: known && live.engine === 1
    readonly property bool moved: !!d.moved
    readonly property bool fuel: !!has.fuelOnly                                          // a petrol or diesel car: no drive battery at all (Garage 2.3; an older one does not know the word)
    function said_(key) { return stage ? F.value(stage.car, key) : undefined }

    // ---- the battery; of a petrol or diesel car the tank
    readonly property string store: fuel ? "Tank" : "Battery"
    readonly property var soc: fuel ? said_(487) : F.level(live)                         // undefined: not said yet
    readonly property string socText: fuel ? F.fixed(soc) : F.levelText(live)
    readonly property string socUnit: soc === undefined ? "" : "%"
    readonly property real part: soc === undefined ? 0 : Math.max(0, Math.min(1, soc / 100))
    readonly property bool low: fuel ? said_(447) === 1 || soc <= 12 : F.low(live)
    readonly property var range: said_(fuel ? 755 : 346)
    readonly property string rangeText: F.fixed(F.distance(range))
    readonly property var tank: has.engine && !fuel ? said_(755) : undefined
    readonly property var reach: past && past.reach && past.reach[1] > 0 ? past.reach : undefined                     // your own pace: from .. to
    readonly property var roads: past && past.look && past.look.roads ? past.look.roads : []                           // e-2008: {name, on, off}

    // ---- at a cable
    readonly property var charge: live.charge || null
    readonly property bool cable: charge !== null
    readonly property bool charging: cable && charge.on === 1
    readonly property int target: has.engine ? 100 : C.goal(live.soc)
    readonly property var plan: cable && charge.steps && charge.steps.length ? C.charging(charge, past, live, target) : ({})
    readonly property bool said: live.kw < 0 && !live.about
    readonly property var chargeKw: said ? -live.kw : plan.kw !== undefined ? plan.kw : live.about && live.kw < 0 ? -live.kw : undefined
    readonly property string until: !cable ? "" : !charging ? "Ended after " + F.time(charge.secs) : T.until(plan, target) || "Charging"
    readonly property int came: cable && charge.steps && charge.steps.length ? charge.steps[charge.steps.length - 1][1] - charge.steps[0][1] : 0

    // ---- the power. push and pull: share of the scale, 0 to 1. The scale: 100 kW and 50 kW back, or 200 % and 100 % of the drive power (508), or 30 litres an hour
    readonly property bool kw: !!stage && stage.kw
    readonly property var now: known ? F.powerNow(live, has.scale) : ({value: 0, text: F.NONE, unit: "", doing: "", more: ""})
    readonly property real most: kw ? 100 : fuel ? 30 : 200
    readonly property real least: kw ? 50 : 100
    readonly property string scaleUnit: kw ? "kW" : fuel ? "l/h" : "%"
    readonly property real push: cable ? 0 : Math.max(0, Math.min(1, now.value / most))
    readonly property real pull: cable ? (charging && chargeKw !== undefined ? Math.max(0.04, Math.min(1, chargeKw / (electric ? 100 : 7.4))) : 0) : Math.max(0, Math.min(1, -now.value / least))
    readonly property bool wins: pull > 0
    readonly property string power: cable ? (!charging ? F.NONE : said ? F.fixed(chargeKw) : F.about(chargeKw, chargeKw < 10 ? 1 : 0, "").trim()) : now.text
    readonly property string powerUnit: power === F.NONE ? "" : cable ? "kW" : now.unit
    readonly property string doing: cable ? (charging ? "Charging" : "Charging has ended") : !known ? (stage ? stage.silent : "") : now.doing
    readonly property int speed: live.speed > 0 ? Math.round(F.distance(live.speed)) : 0
    readonly property bool moves: live.speed > 0

    // ---- the first dial of an instrument panel: the power, or the engine's speed in thousands
    readonly property var rpm: !fuel ? undefined : said_(370) !== undefined ? said_(370) : said_(366)
    readonly property string rpmText: F.fixed(rpm === undefined ? undefined : 10 * Math.round(rpm / 10))
    readonly property int revs: has.kind === "diesel" ? 5 : 7                              // where that dial ends
    readonly property real rev: rpm > 0 ? Math.min(1, rpm / 1000 / revs) : 0
    readonly property bool dialOn: fuel ? rpm !== undefined : known || cable
    readonly property real dialAt: fuel ? rev : (1 + 2 * push - pull) / 3
    readonly property int dialParts: fuel ? revs : 6
    readonly property var dialWords: fuel ? [0, 1, 2, 3, 4, 5, 6, 7].slice(0, revs + 1).map(function(n) { return [n / revs, String(n)] }) :
                                     kw ? [[0, "\u221250"], [1 / 3, "0"], [2 / 3, "50"], [1, "100"]] : [[0, "\u2212100"], [1 / 3, "0"], [2 / 3, "100"], [1, "200"]]
    readonly property var cool: fuel ? said_(403) : undefined                             // °C of the engine's coolant
    readonly property bool cold: engine && cool < 60

    // ---- this drive
    readonly property string km: F.fixed(F.distance(d.km), 1)
    readonly property string perUnit: fuel ? F.label("l/100 km") : F.label("kWh/100 km")
    readonly property var per100: !moved ? undefined : fuel ? F.litres100(d) : F.per100(d)
    readonly property string per: !moved ? F.NONE : fuel ? F.fixed(F.economy(per100, true), 1) : F.perText(d)
    readonly property string litres: F.unit(d.litres, d.litres < 1 ? 2 : 1, "l")
    readonly property var usual: fuel && past && past.drives ? usually(past.drives) : undefined                       // l/100 km of the kept drives
    function usually(all) {
        var km = 0, l = 0
        all.forEach(function(x) { if (x.litres !== undefined) { km += x.km; l += x.litres } })
        return km > 30 ? 100 * l / km : undefined
    }
    readonly property string won: d.back !== undefined ? F.least(d, 1) + F.unit(d.back, 1, "kWh") : F.unit(d.won, 1, "km")
    readonly property var heatKw: F.splitNow(live).heat
    readonly property string heat: heatKw !== undefined ? F.about(heatKw, 1, "kW") : F.unit(live.gauge, 0, "%")
    readonly property var share: has.engine ? F.electric(d) : undefined                  // % of the way without petrol
    readonly property string cost: moved && stage ? F.costText(F.cost([{start: Date.now() / 1000, used: d.used, back: d.back, byengine: d.byengine, litres: d.litres !== undefined ? d.litres : d.enginesecs > 0 ? undefined : 0, soc0: d.soc0, starts: d.starts}], stage.prices)) : ""

    // ---- around it
    readonly property string clock: stage ? stage.clock : ""
    readonly property int hour: clock ? Number(clock.split(":")[0]) : 12
    readonly property string outside: F.unit(live.temp, 0, "\u00b0C")
    readonly property string air: live.temp === undefined ? "" : outside + (frost ? " \u00b7 ice is possible" : "")
    readonly property bool frost: live.temp !== undefined && live.temp <= 3
    readonly property string mode: stage ? F.word(stage.car, 838).replace(F.NONE, "") : ""
    readonly property string song: !stage || !stage.song ? "" : (stage.song.song || stage.song.artist) + (stage.song.song && stage.song.artist ? " \u00b7 " + stage.song.artist : "")
    readonly property bool plug: !!stage && stage.plug
    readonly property bool fresh: !cable && !moves && (fuel ? !moved : !!past && past.since !== undefined)
    // one thing to say: loud, for a moment, or calm
    readonly property string loud: plug ? "Plug me in \u00b7 " + F.unit(live.soc, 0, "%") : stage && stage.won && !cable ? "Won back in one go: " + stage.won : ""
    readonly property string calm: fuel ? ofEngine : !known ? (stage ? stage.silent : "") : cable ? until : fresh ? Land.greeting(clock) + " \u00b7 " + T.sinceText(past.since) :
                                   past && past.cost ? past.cost : reach ? "\u2248 " + F.fixed(F.distance(reach[0])) + " to " + F.unit(reach[1], 0, "km") + (has.reach ? ", by road and heating" : " at your own pace") : ""
    readonly property string ofEngine: !known ? (stage ? stage.silent : "") : low ? "Little left in the tank" : fresh ? Land.greeting(clock) + (cold ? " \u00b7 the engine is cold" : "") :
                                       cold ? "The engine is still cold \u00b7 " + F.unit(cool, 0, "\u00b0C") : usual ? "Usually " + F.unit(usual, 1, "l/100 km") : ""
    readonly property string say: loud ? loud : calm

    // ---- the minutes of this drive: a new list once a minute. {side, up, down: kW, % or litres an hour, engine: 0..1, metres}
    readonly property var minutes: stage ? collect(stage.drive) : ({side: 60, up: [], down: [], engine: [], metres: [], secs: 0})
    function collect(drive) { var c = Land.columnsOf(drive || {}); c.metres = drive && drive.m ? drive.m : []; c.secs = drive && drive.secs || 0; return c }

    // ---- six things about this drive, only what this car says: [[name, value], ...]
    readonly property var list: (cable ? [
        ["Came in", "+" + F.unit(came, 0, "%")],
        ["At the cable", F.time(charge.secs)],
        ["Enough for", past && past.pace ? F.about(came * past.pace.one, 0, "km") : F.NONE],
        ["Outside", outside],
        live.cell !== undefined ? ["Battery", F.about(live.cell, 0, "\u00b0C")] : null,
        charge.left ? ["The car says", F.time(charge.left * 60) + " left"] : null
    ] : fuel ? [
        ["This drive", F.unit(d.km, 1, "km")],
        [F.label("l/100 km"), per],
        [has.fuel, litres],
        ["Engine starts", d.starts === undefined ? F.NONE : String(d.starts)],
        ["Coolant", F.unit(cool, 0, "\u00b0C")],
        cost ? ["Cost, about", cost] : null
    ] : [
        ["This drive", F.unit(d.km, 1, "km")],
        has.engine ? ["Electric", F.unit(share, 0, "%")] : [F.label("kWh/100 km"), per],
        ["Won back", won],
        has.engine ? ["Petrol", litres] : ["Climate", heat],
        live.cell !== undefined ? ["Battery", F.about(live.cell, 0, "\u00b0C")] : has.both ? ["No petrol for", past && past.free ? T.freeText(past.free) : F.NONE] : null,
        cost ? ["Cost, about", cost] : null
    ]).filter(function(x) { return x })
}
