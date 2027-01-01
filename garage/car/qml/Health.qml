// 12 V battery, alerts and service. It only informs; the car's own warnings stay the reference.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car

Page {
    id: page
    property var garage: null
    property var reader: null
    property string want: "c"
    property int every: 1000
    property var status: ({})
    readonly property var car: reader ? reader.car : ({})
    function v(key) { return F.value(car, key) }
    readonly property var has: garage ? garage.has : Car.NOTHING
    readonly property bool tyres: [660, 661, 662, 663, 664].some(function(k) { return car[k] !== undefined })      // the 508 has never sent anything about them
    title: "12 V & alerts"
    function on(screen) { return !garage || garage.screenOn("health", screen) }        // Settings, Pages
    onGarageChanged: if (garage) tabs.switchToTab(garage.firstScreen("health"))

    Timer {
        interval: 10000; repeat: true; running: page.reader !== null && page.reader.running; triggeredOnStart: true
        onTriggered: page.reader.json("/tmp/garage/reader.json", function(x) { if (x && page) page.status = x })
    }
    TabView {
        id: tabs
        anchors.fill: parent
        buttonAreaVisible: false
        initialIndex: 0
        tabs: [
            Tab { name: "12 V battery"; showTabButton: page.on("battery"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: battery },
            Tab { name: "Alerts"; showTabButton: page.on("alerts"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: alerts },
            Tab { name: "Service"; showTabButton: page.on("service"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: service }
        ]
    }
    Component {
        id: battery
        Item {
            id: b
            readonly property real u: height / 533
            readonly property var volt: page.v(399)
            readonly property var bands: [[10.5, 12.2, "low"], [12.2, 13.0, "resting"], [13.0, 15.5, "charging"]]
            Big { x: 40 * u; y: 14 * u; size: 140 * u; small: 36 * u; name: "12 V battery"; value: F.fixed(b.volt, 1); unit: "V" }
            Text1 {
                x: 40 * u; y: 214 * u; size: 34 * u
                text: b.volt === undefined ? "No value from the car yet" : b.volt >= 13 ? "The car is charging it" : b.volt >= 12.2 ? "Not being charged" : "Low"
            }
            Item {
                id: ruler                          // "scale" is a property of every item
                x: 40 * u; y: 300 * u; width: parent.width / 2 - 100 * u; height: 60 * u
                function at(v) { return Math.max(0, Math.min(1, (v - 10.5) / 5)) * width }
                Repeater {
                    model: 3
                    Item {
                        property var band: b.bands[index]
                        x: ruler.at(band[0]) + (index ? 1 : 0); width: ruler.at(band[1]) - x - 1
                        Rectangle { width: parent.width; height: 24 * u; color: [Style.ambiance.color_orange, Style.ambiance.color_1, Style.ambiance.color_charge][index] }
                        Text1 { x: (parent.width - width) / 2; y: 38 * u; size: 26 * u; color: Style.ambiance.color_info; text: parent.band[2] }
                    }
                }
                Rectangle { visible: b.volt !== undefined; x: ruler.at(b.volt) - width / 2; y: -12 * u; width: Math.max(2, 6 * u); height: 48 * u; color: Style.ambiance.color_white }
            }
            Rectangle { x: Math.round(parent.width / 2) - 10 * u; width: Math.max(1, ScreenInfo.dpiPx(1)); height: parent.height; color: Style.ambiance.color_3 }
            Rows {
                x: parent.width * 0.5 + 20 * u; width: parent.width - x - 40 * u; height: parent.height
                size: 38 * u
                rows: [
                    [page.status.record === 0 ? "Lowest since this was opened" : "Lowest since the start", F.unit(page.status.vlow, 1, "V")],
                    [page.status.record === 0 ? "Highest since this was opened" : "Highest since the start", F.unit(page.status.vhigh, 1, "V")],
                    ["Battery fault", F.word(page.car, 461), "", page.car[461] === 1],
                    ["NAC temperature", F.unit(page.status.nac_c, 0, "\u00b0C")],
                    ["NAC load, 1 minute", F.fixed(page.status.load, 1)]
                ]
            }
        }
    }
    Component {
        id: alerts
        Item {
            readonly property real u: height / 533
            Rows {
                x: 40 * u; width: parent.width - 80 * u; height: parent.height
                size: 38 * u
                rows: (page.tyres ? [
                    ["Front tyres, left and right", F.word(page.car, 660) + " \u00b7 " + F.word(page.car, 661), "", [1, 2, 4].indexOf(page.car[660]) >= 0 || [1, 2, 4].indexOf(page.car[661]) >= 0],
                    ["Rear tyres, left and right", F.word(page.car, 662) + " \u00b7 " + F.word(page.car, 663), "", [1, 2, 4].indexOf(page.car[662]) >= 0 || [1, 2, 4].indexOf(page.car[663]) >= 0],
                    ["Tyre monitoring", page.car[664] === undefined ? F.NONE : page.car[664] === 7 ? "active" : "not ready"]
                ] : [["Tyres", "no message from the car"]]).concat([
                    [page.has.kind === "electric" ? "Low range warning" : page.has.fuelOnly ? "Low fuel warning" : "Low range or fuel warning", F.word(page.car, 447), "", page.car[447] === 1],
                    ["12 V battery fault", F.word(page.car, 461), "", page.car[461] === 1]
                ])
            }
        }
    }
    Component {
        id: service
        Item {
            readonly property real u: height / 533
            Rows {
                x: 40 * u; width: parent.width - 80 * u; height: parent.height
                size: 38 * u
                rows: [
                    [page.car[631] === 1 ? "Service overdue by" : "Next service in", F.unit(page.v(633), 0, "km"), "", page.car[631] === 1],
                    ["or", F.unit(page.v(632), 0, "days"), "", page.car[631] === 1],
                    ["Odometer", F.unit(page.v(404), 0, "km")]
                ]
            }
        }
    }
}
