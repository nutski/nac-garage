// The tab "Power" of the page "Live": what the engine gives at this moment. Only for a car that says the torque of its engine (reader/engine.h): the power is worked
// out from that torque and the engine's speed, so it has a "≈". Below zero the engine is braking. The landscape begins when the tab is opened.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F

Item {
    id: tab
    property var live: ({})
    property var car: ({})
    readonly property real u: height / 533
    readonly property var d: live.drive || ({})
    readonly property bool on: live.on === 1 && live.nm !== undefined
    readonly property var kw: on ? live.ekw : undefined
    readonly property var nm: on ? live.nm : undefined
    readonly property bool braking: on && kw <= -1
    readonly property color soft: "#9db4c9"
    readonly property color orange: Style.ambiance.color_orange
    readonly property color blue: Style.ambiance.color_power
    readonly property real edge: 40 * u
    readonly property real beside: 834 * u
    readonly property int count: 90                                  // seconds in the landscape
    property var past: []
    // the scale: the highest of the drive, in steps of 25 kW, and never less than 50
    readonly property real most: Math.max(50, 25 * Math.ceil((d.topkw || 0) / 25))
    readonly property real mostNm: Math.max(100, 100 * Math.ceil((d.topnm || 0) / 100))

    Timer {
        interval: 1000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: tab.past = tab.past.concat([tab.on ? tab.kw : 0]).slice(-tab.count)
    }

    Rectangle { anchors.fill: parent; color: "black" }

    // ---- the landscape
    Item {
        id: chart
        x: tab.edge; y: 52 * u; width: 750 * u; height: 384 * u
        readonly property real zero: 276 * tab.u
        readonly property real deep: 76 * tab.u                      // room under the line: braking ends there, the legend comes after it
        Text1 { y: -44 * u; size: 24 * u; color: tab.soft; text: "\u2248 " + tab.most + " kW" }
        Text1 { anchors.right: parent.right; y: -44 * u; size: 24 * u; color: tab.soft; text: "the last " + tab.count + " seconds" }
        Rectangle { width: parent.width; height: 1; color: "#d8f2ff"; opacity: 0.16 }
        Repeater {
            model: tab.count
            Rectangle {
                readonly property int at: tab.past.length - tab.count + index
                readonly property real is: at >= 0 ? Math.max(-tab.most, Math.min(tab.most, tab.past[at])) : 0
                x: index * chart.width / tab.count
                width: chart.width / tab.count - 2 * tab.u
                y: is > 0 ? chart.zero - height : chart.zero
                height: Math.min(Math.abs(is) * chart.zero / tab.most, is > 0 ? chart.zero : chart.deep)
                color: is > 0 ? tab.orange : tab.blue
            }
        }
        Rectangle { y: chart.zero; width: parent.width; height: Math.max(1, Math.round(1.5 * tab.u)); color: "#d8f2ff"; opacity: 0.5 }
        Named { y: chart.zero + chart.deep + 20 * tab.u; size: 22 * tab.u; colour: tab.soft; mark: tab.blue; text: "below the line: the engine brakes" }
    }

    // ---- at the right: now
    Big { id: power; x: tab.beside; y: 4 * u; size: 118 * u; small: 46 * u; value: tab.on ? "\u2248 " + F.fixed(Math.abs(tab.kw)) : F.NONE; unit: "kW" }
    Text1 { x: tab.beside; y: 126 * u; size: 30 * u; color: tab.braking ? tab.blue : tab.soft; text: !tab.on ? "" : tab.braking ? "engine braking" : "\u2248 " + F.unit(tab.kw * 1.36, 0, "hp") }
    Repeater {
        model: [{name: "Torque", text: F.unit(tab.nm, 0, "Nm"), part: tab.on ? Math.abs(tab.nm) / tab.mostNm : 0, colour: tab.braking ? tab.blue : tab.orange},
                {name: "Accelerator", text: F.unit(tab.on ? tab.live.pedal : undefined, 0, "%"), part: tab.on && tab.live.pedal !== undefined ? tab.live.pedal / 100 : 0, colour: Style.ambiance.color_white},
                {name: "Engine speed", text: F.unit(tab.on ? tab.live.rpm : undefined, 0, "rpm"), part: tab.on ? (tab.live.rpm || 0) / 5000 : 0, colour: Style.ambiance.color_white}]
        Item {
            x: tab.beside; y: (184 + 88 * index) * u; width: tab.width - tab.beside - tab.edge; height: 80 * u
            Text1 { size: 30 * u; color: tab.soft; text: modelData.name }
            Text1 { anchors.right: parent.right; size: 38 * u; y: -6 * u; text: modelData.text }
            Rectangle { y: 50 * u; width: parent.width; height: 12 * u; color: Style.ambiance.color_3 }
            Rectangle { y: 50 * u; width: parent.width * Math.max(0, Math.min(1, modelData.part)); height: 12 * u; color: modelData.colour }
        }
    }

    // ---- this drive in numbers
    readonly property var facts: [
        ["Highest power", d.topkw === undefined ? F.NONE : F.about(d.topkw, 0, "kW")],
        ["Highest torque", F.unit(d.topnm, 0, "Nm")],
        ["Oil", F.unit(F.value(car, 486), 0, "\u00b0C")],
        d.coastm !== undefined ? ["Rolled without fuel", F.coastText(d)] : null,
        d.idle !== undefined ? ["Stood, engine on", F.idleText(d)] : null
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
