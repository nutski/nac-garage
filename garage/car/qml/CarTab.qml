// The tab "Car Config" of the page Settings: what the car itself is coded with, beside what Garage is set to. helper.sh reads it out of
// the NAC's settings store (bin/garage-coding) into /tmp/garage/coding. Nothing is changed by this tab.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: tab
    property var page_: null                      // Settings.qml
    readonly property real u: height / 533
    readonly property var garage: page_ ? page_.garage : null
    readonly property var conf: garage ? garage.conf : ({})
    property var car: ({})                        // brand, carline, energy, massage, rear, seats: the numbers as they are stored
    property string said
    readonly property string nac: { try { return String(Carline.positioningData.__carlineData).split("(")[0] } catch (e) { return "" } }
    readonly property bool known: car.carline !== undefined
    onPage_Changed: read()
    Component.onCompleted: read()

    function load() {
        page_.reader.read("/tmp/garage/coding", function(text) {
            if (!tab || text === "") return
            var c = {}
            text.split("\n").forEach(function(line) { var m = line.match(/^(\w+)=(\d+)$/); if (m) c[m[1]] = +m[2] })
            tab.car = c
        })
    }
    function read() {
        if (!page_ || !page_.reader) return
        load()
        said = ""
        page_.reader.ask("coding", 30, function(ok, text) {
            if (!tab) return
            tab.said = ok ? "" : text
            if (ok) tab.load()
        })
    }
    Timer { interval: 2000; repeat: true; running: !tab.known; onTriggered: if (tab.page_ && tab.page_.reader) tab.load() }

    // The same table as NAC Companion and tools/which_car.py. Peugeot only: another brand shows its numbers.
    readonly property var models: ({6: "3008", 7: "5008", 20: "508", 21: "508 SW", 22: "208", 23: "2008", 24: "e-2008", 25: "e-208", 26: "3008", 27: "5008",
        28: "508 SW", 29: "508", 30: "3008", 31: "5008", 32: "3008", 33: "5008", 34: "508 PSE", 35: "508 PSE SW"})
    readonly property var brands: ["Peugeot", "Citro\u00ebn", "DS", "Toyota", "Opel", "Vauxhall", "Holden", "Fiat"]
    readonly property string drive: ({0: "petrol", 1: "petrol", 2: "petrol", 3: "diesel", 4: "hybrid", 5: "petrol", 7: "electric"})[car.energy] || ""
    readonly property string model: car.brand === 0 && models[car.carline] ? models[car.carline] : ""
    readonly property string named: model.indexOf("508 PSE") === 0 ? "508-pse" : model.indexOf("508") === 0 ? (drive === "diesel" ? "508-diesel" : "508") : model.toLowerCase()
    readonly property int folder: car.carline === undefined ? 0 : car.carline >= 11 && car.carline <= 14 ? 15 : car.carline + 1

    function yes(x) { return x === undefined ? "not stored" : x ? "yes" : "no" }
    readonly property var rows: {
        if (!known) return []
        var pse = conf.car === "508-pse"
        var massage = conf.massage || "auto", coded = conf.massage_coded || ""
        var rear = conf.rear || "auto"
        var seat = ["driver", "passenger", "both"][car.seats]
        return [
            {name: "Car", car: (brands[car.brand] || "brand " + car.brand) + " " + (model || "carline " + car.carline), set: String(conf.car || "--"),
             same: !model || conf.car === named || String(conf.car).indexOf(named + "-") === 0},
            {name: "Drive", car: drive || "code " + car.energy, set: conf.powertrain || "--", same: !drive || conf.powertrain === drive},
            {name: "Picture", car: "carline_" + folder, set: conf.carline ? "carline_" + conf.carline : "by the name", same: !conf.carline || +conf.carline === folder},
            {name: "Massage seats", car: yes(car.massage), set: massage === "auto" && coded ? "auto (" + coded + ")" : massage,
             same: car.massage === undefined || (massage === "auto" ? !coded || (coded === "on") === !!car.massage : (massage === "on") === !!car.massage)},
            {name: "Which seats", car: seat || "not stored", set: conf.massage_seats || "both", same: !seat || !car.massage || (conf.massage_seats || "both") === seat},
            {name: "Rear motor", car: yes(car.rear), set: pse ? "yes, by its name" : rear,
             same: car.rear === undefined || (pse ? !!car.rear : rear === "auto" || (rear === "on") === !!car.rear)}
        ]
    }

    Column {
        x: 25 * u; y: 10 * u; width: parent.width - 50 * u
        Item {
            width: parent.width; height: 50 * u
            Text1 { x: 300 * u; size: 24 * u; color: Style.ambiance.color_info; text: "The car says" }
            Text1 { x: 700 * u; size: 24 * u; color: Style.ambiance.color_info; text: "Garage is set to" }
        }
        Repeater {
            model: tab.rows.length
            Item {
                readonly property var row: tab.rows[index] || ({})
                width: parent.width; height: 66 * u
                Text1 { anchors.verticalCenter: parent.verticalCenter; size: 30 * u; text: row.name || "" }
                Text1 { x: 300 * u; anchors.verticalCenter: parent.verticalCenter; width: 380 * u; elide: Text.ElideRight; size: 30 * u; text: row.car || "" }
                Text1 { x: 700 * u; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x; elide: Text.ElideRight; size: 30 * u; text: row.set || ""
                        color: row.same ? Style.ambiance.color_info : Style.ambiance.color_orange }
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
            }
        }
    }
    Text1 {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 25 * u; rightMargin: 25 * u; bottomMargin: 10 * u }
        size: 24 * u
        elide: Text.ElideRight
        color: tab.said !== "" ? Style.ambiance.color_orange : Style.ambiance.color_info
        text: (tab.nac ? "The NAC calls this car " + tab.nac + ". " : "")
            + (tab.said !== "" ? tab.said : !tab.known ? "Asking the car how it is coded\u2026"
                : "Codes: brand " + tab.car.brand + ", carline " + tab.car.carline + ", drive " + tab.car.energy + ". In orange: differs." + (tab.conf.detect === "off" ? " Detection is off." : ""))
    }
}
