// Where the battery's energy goes in the electric car: the motor, heating and climate, everything else. In kW now, in kWh and % of this
// drive. The car itself only says the battery's power and the % of its gauge for heating and climate; every value with a "\u2248" is
// worked out from these two (Format.js, reader/climate.h), and the head of the table says "about". Until the reader knows what the % mean in kW, only the % are shown.
// The e-2008 does not say its power: there also "Together" is worked out, and its own count of the kWh keeps it right (reader/energy.h). It has numbers from the first minute on; how
// rough they still are is said in words.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F

Item {
    id: tab
    property var reader: null
    readonly property real u: height / 533
    readonly property bool on: !!reader && reader.on
    readonly property var live: on ? reader.live : ({})
    readonly property var d: live.drive && live.drive.moved ? live.drive : ({})
    readonly property var c: live.climate || ({})
    readonly property bool learned: c.full !== undefined
    readonly property bool byCounter: c.pieces !== undefined                 // the e-2008 (reader/energy.h)
    readonly property bool noKw: on && live.kw === undefined && live.needle !== undefined      // both come in one message: this car leaves the kW at 0, as the 508 does
    readonly property var now: F.splitNow(live)
    readonly property var sum: F.splitDrive(d, c)
    readonly property var colours: [Style.ambiance.color_power, Style.ambiance.color_orange, Style.ambiance.color_info]
    readonly property var gauge: reader && reader.drive.gauge ? reader.drive.gauge : []      // % in each minute of this drive
    readonly property real most: Math.max.apply(null, gauge.concat([0]))
    function row(name, key, digits) {
        return [name, F.fixed(now[key], digits), F.fixed(sum[key], Math.abs(sum[key]) < 1 ? 2 : 1), F.unit(F.part(sum, key), 0, "%")]
    }

    Table {
        x: 40 * u; width: parent.width - 80 * u; height: 272 * u
        size: 40 * u
        places: [0, 0.52, 0.76, 1]
        marks: tab.learned ? tab.colours : []
        head: ["", tab.learned ? "Now, about kW" : "Now", tab.learned ? "Drive, about kWh" : "This drive", "Share"]
        rows: [
            tab.row("Motor", "motor", tab.live.about ? 1 : 0),
            tab.learned ? tab.row("Heating and climate", "heat", 1) :
                ["Heating and climate", F.unit(tab.live.gauge, 0, "%"), tab.d.ready ? "average " + F.unit(tab.d.gauge * 3600 / tab.d.ready, 0, "%") : F.NONE, F.NONE],
            tab.row("Everything else", "other", 1),
            ["Together", tab.now.all === undefined ? F.NONE : F.fixed(tab.now.all, tab.live.about ? 1 : 0) + (tab.learned ? "" : " kW"), tab.sum.all === undefined ? F.NONE : F.fixed(tab.sum.all, 1) + (tab.learned ? "" : " kWh"),
             tab.sum.all > 0.05 ? "100 %" : F.NONE]
        ]
    }
    Item {                                        // this drive as one bar
        id: bar
        x: 40 * u; y: 286 * u; width: parent.width - 80 * u; height: 28 * u
        readonly property var parts: [F.part(tab.sum, "motor"), F.part(tab.sum, "heat"), F.part(tab.sum, "other")]
        readonly property bool known: parts[0] !== undefined
        Repeater {
            model: 3
            Rectangle {
                property real before: !bar.known || !index ? 0 : bar.parts[0] + (index > 1 ? bar.parts[1] : 0)
                visible: bar.known
                x: Math.round(bar.width * before / 100) + (index ? 2 * u : 0)
                width: Math.max(0, Math.round(bar.width * (bar.known ? before + bar.parts[index] : 0) / 100) - x); height: bar.height
                color: tab.colours[index]
            }
        }
        Text1 {
            visible: !bar.known
            anchors.verticalCenter: parent.verticalCenter
            size: 27 * u; color: Style.ambiance.color_info
            text: !tab.on ? (tab.reader ? tab.reader.silent : "") : tab.noKw ? "The car has sent no battery power in kW so far. Without it there is nothing to split" :
                  tab.live.gauge === undefined ? "The car does not send what heating and climate take" :
                  !tab.learned ? "The car gives heating and climate only in %. " + (tab.byCounter ? "Garage learns the kW from the car\u2019s own count" : "Garage can say kW once the car has stood ready") : "No drive yet"
        }
    }
    Text1 {
        x: 40 * u; y: 322 * u; size: (tab.learned ? 25 : 27) * u; color: Style.ambiance.color_info
        text: !tab.learned ? (tab.noKw || tab.live.gauge === undefined ? "" : tab.byCounter ? "while you drive with the heating at different levels. Pieces of two minutes so far: " + tab.c.pieces : "to drive at a few different heater levels, a quarter of a minute each. Levels so far: " + (tab.c.steps || 0)) :
              tab.c.off > 60 ? "A first guess, heating at 100 % = " + F.unit(tab.c.full, 1, "kW") + ". It gets better while you drive." : "Heating at 100 % takes about " + F.unit(tab.c.full, 1, "kW") + ", everything else " + F.unit(tab.c.base, 1, "kW")
    }
    Text1 { anchors { right: parent.right; rightMargin: 40 * u } y: 320 * u; size: 31 * u; visible: tab.learned && !!tab.d.moved; text: "This drive " + F.perText(tab.d, "kWh/100 km") }
    Text1 { x: 40 * u; y: 360 * u; size: 28 * u; text: "Heating and climate, minute by minute" }
    Text1 {
        anchors { right: parent.right; rightMargin: 40 * u } y: 360 * u; size: 28 * u; color: Style.ambiance.color_info
        text: !tab.gauge.length ? "" : tab.learned ? "highest minute " + F.about(tab.c.full * tab.most / 100, 1, "kW") : "in % of the car\u2019s gauge, highest minute " + F.unit(tab.most, 0, "%")
    }
    DriveChart {
        x: 40 * u; y: 400 * u; width: parent.width - 80 * u; height: 133 * u
        u: tab.u
        hybrid: false; oneSided: true
        unit: tab.learned ? "kW" : "%"
        least: tab.learned ? 2 : 100
        upColor: Style.ambiance.color_orange
        property real factor: tab.learned ? tab.c.full / 100 : 1
        drive: tab.reader && tab.gauge.length ? {secs: tab.reader.drive.secs, column: tab.reader.drive.column,
            used: tab.gauge.map(function(x) { return x * factor * tab.reader.drive.column / 3.6 }), back: [], byengine: [], engine: []} : ({})
    }
}
