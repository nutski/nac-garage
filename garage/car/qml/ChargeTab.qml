// The tab "Battery" while the car stands at a cable: how full, how fast, how long still, and the curve. kW and minutes are worked out from the rising % (Trips.js), if the car says no kW.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Trips.js" as T
import "Charge.js" as C

Item {
    id: tab
    property var live: ({})
    property var has: null
    property var past: null
    property string title: ""                     // another one than what goes on now
    readonly property real u: height / 533
    readonly property var charge: live.charge || null
    readonly property int target: has && has.engine ? 100 : C.goal(live.soc)             // a hybrid is always filled to the top; for the electric car 80 % is the place to drive on
    readonly property var plan: charge && charge.steps.length ? C.charging(charge, past, live, target) : ({})
    readonly property bool said: live.kw < 0 && !live.about                                // the car says its power itself
    readonly property var rough: plan.kw !== undefined ? plan.kw : live.about ? -live.kw : undefined
    readonly property var full: past && past.pace ? Math.round(target * past.pace.one) : undefined

    Big { x: 40 * u; y: 8 * u; size: 124 * u; small: 34 * u; name: tab.title || (!tab.charge || tab.charge.on ? "Charging" : "Charging has ended"); mark: Style.ambiance.color_power; value: F.fixed(tab.live.soc); unit: "%" }
    Column {
        x: 420 * u; y: 42 * u
        visible: !!tab.charge && tab.charge.on === 1
        Text1 { size: 56 * u; text: tab.said ? (tab.live.edge ? "\u2265 " : "") + F.unit(-tab.live.kw, 0, "kW") : F.about(tab.rough, tab.rough < 10 ? 1 : 0, "kW") }
        Text1 { size: 26 * u; color: Style.ambiance.color_info; text: tab.said ? "as the car says it" : tab.rough !== undefined && !tab.plan.rate ? "worked out from the range won" : tab.plan.rate ? "worked out from the rising %" : "known after two more %" }
    }
    Column {
        anchors { right: parent.right; rightMargin: 40 * u } y: 42 * u
        visible: !!tab.charge
        Text1 {
            anchors.right: parent.right; size: 56 * u
            text: !tab.charge ? "" : !tab.charge.on ? F.time(tab.charge.secs) : T.until(tab.plan, tab.target) || F.NONE
        }
        Text1 {
            anchors.right: parent.right; size: 26 * u; color: Style.ambiance.color_info
            text: !tab.charge ? "" : !tab.charge.on ? "at the cable" : tab.plan.minutes === undefined ? "time until " + tab.target + " %" : tab.plan.least && tab.plan.now < tab.target ? "a fast charger slows down on the way" : tab.full ? "enough for \u2248 " + tab.full + " " + F.label("km") + " at your own pace" : "at the present speed"
        }
    }
    ChargeCurve { x: 40 * u; y: 176 * u; width: parent.width - 80 * u; height: 300 * u; u: tab.u; charge: tab.charge; plan: tab.plan; target: tab.target }
    Text1 {
        x: 40 * u; y: 494 * u; size: 26 * u; color: Style.ambiance.color_info
        text: !tab.charge ? "" : (tab.charge.left ? "The car itself says: " + F.time(tab.charge.left * 60) + " left. " : "") + "Seen only while the screen of the car is on."
    }
}
