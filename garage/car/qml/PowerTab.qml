// The second tab of the page "Live": the battery and the cable. For the electric car, whose battery is known (Charge.js): what a fast charger could give at this moment, by how full and how warm it
// is, how long that takes, and at a cable what really comes in. For the other one: the time at the cable, or, while there is none in, the last time it was charged (data/charges.csv).
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Trips.js" as T
import "Charge.js" as C

Item {
    id: tab
    property var live: ({})
    property var car: ({})
    property var has: null
    property var past: null
    readonly property real u: height / 533
    readonly property var last: past && past.charges.length ? past.charges[0] : null
    readonly property bool map: !!has && has.map

    Loader { anchors.fill: parent; active: tab.map; sourceComponent: mapped }
    Loader { anchors.fill: parent; active: !!tab.has && !tab.map; sourceComponent: plain }

    Component {
        id: plain
        Item {
            ChargeTab {
                anchors.fill: parent
                visible: !!tab.live.charge || tab.last !== null
                title: tab.live.charge || !tab.last ? "" : "Last charge: " + F.when(tab.last, new Date())
                live: tab.live.charge ? tab.live : tab.last ? {soc: tab.last.soc1, charge: {on: 0, secs: tab.last.secs, steps: tab.last.steps}} : ({})
                has: tab.has
                past: tab.past
            }
            Text1 {
                visible: !tab.live.charge && tab.last === null
                anchors.centerIn: parent
                size: 30 * tab.u; color: Style.ambiance.color_info
                text: tab.has.battery ? "Nothing charged yet. The curve is here as soon as a cable is in." : "This car has no cable"
            }
        }
    }
    Component {
        id: mapped
        Item {
            id: page
            readonly property real u: tab.u
            readonly property color soft: "#9db4c9"
            readonly property real edge: 40 * u
            readonly property real beside: 834 * u
            readonly property var live: tab.live
            readonly property var level: F.level(live)
            readonly property var range: F.value(tab.car, 346)
            readonly property var charge: live.charge || null
            readonly property bool on: !!charge && charge.on === 1
            readonly property int target: level === undefined ? 80 : C.goal(level)
            property var plan                      // worked out anew only when something of it has changed, not every second
            readonly property string asked: [level, live.cell, live.temp].join()
            onAskedChanged: plan = C.plan(level, live.cell, live.temp)
            Component.onCompleted: plan = C.plan(level, live.cell, live.temp)
            readonly property var holds: tab.past ? T.holdsNow(tab.past.drives) : undefined
            readonly property var now: on && charge.steps.length ? C.charging(charge, tab.past, live, target) : ({})
            readonly property bool said: on && live.kw < 0 && !live.about
            readonly property var comes: !on ? undefined : said ? -live.kw : now.kw !== undefined ? now.kw : live.about && live.kw < 0 ? -live.kw : undefined
            readonly property int came: charge && charge.steps.length ? charge.steps[charge.steps.length - 1][1] - charge.steps[0][1] : 0

            Rectangle { anchors.fill: parent; color: "black" }
            Item {                                // the sky of Horizon, its ground where the chart has its own
                anchors.fill: parent; clip: true
                Image {
                    readonly property real ground: chart.y + chart.floor_
                    x: (parent.width - width) / 2; height: ground * 720 / 440; width: height * 1920 / 720
                    sourceSize: Qt.size(1440, 540); asynchronous: true
                    source: "../designs/horizon/electric.jpg"
                }
                Rectangle { anchors.fill: parent; color: "black"; opacity: 0.25 }
            }
            Text1 { x: page.edge; y: 10 * u; size: 24 * u; color: page.soft; text: "What a fast charger can give, by how full and how warm the battery is" }
            PowerMap {
                id: chart
                x: page.edge; y: 44 * u; width: 750 * u; height: 404 * u; u: tab.u
                soc: page.level; temp: page.live.cell; outside: page.live.temp; soft: page.soft
                steps: page.charge ? page.charge.steps : []; kw: page.comes; most: page.now.most; times: page.now.times || 1
            }

            Big { id: big; x: page.beside; y: 124 * u - size; size: (value.length > 4 ? 94 : 118) * u; small: 46 * u; value: F.levelText(page.live); unit: value === F.NONE ? "" : "%" }
            Big { anchors.baseline: big.baseline; x: big.x + big.implicitWidth + 2 * u; size: 66 * u; small: 32 * u; value: F.fixed(F.distance(page.range)); unit: value === F.NONE ? "" : F.label("km") }
            Text1 {
                x: page.beside; y: 128 * u; size: 24 * u; color: page.soft
                text: page.level === undefined || !tab.past || !tab.past.one ? "" : F.about(tab.past.look ? tab.past.look.kwh : page.level * tab.past.one, 0, "kWh in it")
            }
            Named { x: page.beside; y: 164 * u; size: 26 * u; colour: page.soft; mark: Style.ambiance.color_power; text: page.on ? "Charging" + (page.said || page.comes === undefined ? "" : page.now.kw === undefined ? ", from the range won" : ", from the rising %") : page.charge ? "Charging has ended" : "A fast charger could give now" }
            Big {
                x: page.beside; y: 196 * u; size: 66 * u; small: 32 * u
                readonly property var x_: page.on ? page.comes : page.plan ? page.plan.now : undefined
                value: page.said ? F.fixed(x_) : F.about(x_, x_ < 9.95 ? 1 : 0, "").trim(); unit: value === F.NONE ? "" : "kW"
            }
            Text1 { x: page.beside; y: 270 * u; size: 26 * u; color: page.soft; text: page.on ? "At this cable" : "Until " + page.target + " %" }
            Column {                              // how long still
                x: page.beside; y: 304 * u; width: page.width - x - page.edge; spacing: 1 * u
                Repeater {
                    model: page.on ? [["Until " + page.target + " %", page.level >= 100 ? "Full" : page.now.minutes === undefined ? F.NONE : "\u2248 " + F.time(Math.max(1, page.now.minutes) * 60)], ["Came in", "+" + page.came + " %"], ["At the cable", F.time(page.charge.secs)]] :
                           page.plan ? [["At a fast charger", "\u2248 " + F.time(page.plan.fast * 60)], ["At home, 7.4 kW", "\u2248 " + F.time(page.plan.home * 60)], ["At a socket", "\u2248 " + F.time(page.plan.socket * 60)]] :
                           [["At a fast charger", F.NONE], ["At home, 7.4 kW", F.NONE], ["At a socket", F.NONE]]
                    Item {
                        width: parent.width; height: 36 * u
                        Text1 { id: what; size: 30 * u; text: modelData[0] }
                        Text1 { anchors { right: parent.right; baseline: what.baseline } size: 30 * u; text: modelData[1] }
                    }
                }
            }
            readonly property var facts: [
                ["Battery", F.about(live.cell, 0, "\u00b0C")],
                ["Outside", F.unit(live.temp, 0, "\u00b0C")],
                plan && plan.warm - plan.now > 3 ? ["With a warm battery", F.about(plan.warm, 0, "kW")] : null,
                holds !== undefined && !charge ? ["A full battery holds", F.about(holds, 0, "kWh")] : null,
                charge && charge.left ? ["The car itself says", F.time(charge.left * 60) + " left"] : null,
                on && tab.past && tab.past.pace ? [target + " % will take you", F.about(target * tab.past.pace.one, 0, "km")] : null,
                tab.last && !charge ? ["Last charge, " + F.when(tab.last, new Date()), tab.last.soc0 + " to " + tab.last.soc1 + " % in " + F.time(tab.last.secs), 1.6] : null      // the third: how much wider than the others
            ].filter(function(x) { return x })
            Row {
                x: page.edge; y: 466 * u
                Repeater {
                    model: page.facts.length
                    Item {
                        readonly property var fact: page.facts[index] || ["", ""]
                        width: (page.width - 2 * page.edge) * (fact[2] || 1) / page.facts.reduce(function(sum, x) { return sum + (x[2] || 1) }, 0); height: 66 * u
                        Text1 { size: 22 * u; color: page.soft; text: parent.fact[0] }
                        Text1 { y: 56 * u - baselineOffset; size: 32 * u; text: parent.fact[1] }
                    }
                }
            }
        }
    }
}
