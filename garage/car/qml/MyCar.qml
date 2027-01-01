// My car: the car as a picture with its values, battery (while it charges: the curve), range, petrol engine, consumers, trips. Which of them there are depends on what
// drives the car (Car.js): hybrid all but the consumers, electric all but the engine, petrol only engine and trips.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car

Page {
    id: page
    property var garage: null
    property var reader: null
    property string want: tabs.currentIndex === 4 ? "d" : "c"      // the consumers also need the drive minute by minute
    property int every: 1000
    readonly property var car: reader ? reader.car : ({})
    readonly property var live: reader ? reader.live : ({})
    readonly property var has: garage ? garage.has : Car.NOTHING
    function v(key) { return F.value(car, key) }
    function mode() { return F.word(car, 838) }        // not 481, the "hybrid drive mode": on the 508 it says Hybrid in every mode
    title: "My car"
    function on(screen) { return !garage || garage.screenOn("mycar", screen) }        // Settings, Pages

    TabView {
        id: tabs
        anchors.fill: parent
        buttonAreaVisible: false
        initialIndex: 0
        tabs: [
            Tab { name: "Overview"; showTabButton: page.has.battery && page.on("overview"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: Overview { owner: page; past: page.garage ? page.garage.past : null } },
            Tab { name: "Battery"; showTabButton: page.has.battery && page.on("battery"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: battery },
            Tab { name: "Range"; showTabButton: page.has.battery && page.on("range"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: range },
            Tab { name: "Engine"; showTabButton: page.has.engine && page.on("engine"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: engine },
            Tab { name: "Consumers"; showTabButton: page.has.climate && page.on("consumers"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: WhereTab { reader: page.reader } },
            Tab { name: "Trips"; showTabButton: page.on("trips"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: trip }
        ]
    }

    onHasChanged: if (has.known) tabs.switchToTab(garage.firstScreen("mycar"))   // the first that is there: a petrol car has no pictures of its drive, the engine comes first

    Component {
        id: battery
        Loader { sourceComponent: page.live.charge ? cable : energy }
    }
    Component { id: roads; RoadsTab { owner: page; past: page.garage ? page.garage.past : null } }
    Component { id: range; Loader { sourceComponent: page.has.reach ? roads : usual } }
    Component { id: usual; RangeTab { owner: page; past: page.garage ? page.garage.past : null } }
    Component { id: cable; ChargeTab { live: page.live; has: page.has; past: page.garage ? page.garage.past : null } }
    Component {
        id: energy
        Item {
            id: e
            readonly property real u: height / 533
            Big {
                x: 40 * u; y: 12 * u; size: 124 * u; small: 36 * u
                name: page.has.both ? "Hybrid battery" : "Battery"; value: F.levelText(page.live); unit: "%"
            }
            Meter { x: 40 * u; y: 196 * u; width: parent.width / 2 - 100 * u; height: 24 * u; part: (F.level(page.live) || 0) / 100 }
            Big { x: 40 * u; y: 262 * u; size: 124 * u; small: 36 * u; name: "Electric range"; value: F.fixed(F.distance(page.v(346))); unit: F.label("km") }
            Rectangle { x: Math.round(parent.width / 2) - 10 * u; width: Math.max(1, ScreenInfo.dpiPx(1)); height: parent.height; color: Style.ambiance.color_3 }
            Views { id: views; x: parent.width * 0.5 + 8 * u; y: 6 * u; u: e.u; names: ["Now", "Over the months"] }
            Aging { visible: views.view === 1; x: parent.width * 0.5 + 20 * u; y: 82 * u; width: parent.width - x - 40 * u; height: parent.height - y - 14 * u; u: e.u; past: visible && page.garage ? page.garage.past : null }
            Rows {
                visible: views.view === 0
                x: parent.width * 0.5 + 20 * u; y: 70 * u; width: parent.width - x - 40 * u; height: parent.height - y
                size: 36 * u
                onTapped: page.garage.open(what)
                property var last: F.upTo(page.car, 898, 0, "kWh/100 km")
                property string every: String(page.live.barmin || 5)          // minutes, as set on the car's own page
                rows: page.has.both ? [
                    ["Drive mode", page.mode()],
                    ["eSave", page.car[630] === 1 ? "On" + (page.car[710] < 3 ? ", " + F.word(page.car, 710) : "") : F.word(page.car, 630) === F.NONE ? F.NONE : "Off"],
                    ["Driven electric", page.live.drive && F.electric(page.live.drive) !== undefined ? F.unit(F.electric(page.live.drive), 0, "%") + " \u00b7 " + F.unit(page.live.drive.ekm, 1, "km") : F.NONE],
                    ["Last " + every + " minutes", last],
                    ["The car's energy screen", "", "energy"]
                ] : [
                    ["This drive", page.live.drive && page.live.drive.moved ? F.perText(page.live.drive, "kWh/100 km") : F.NONE],
                    ["Last " + every + " minutes", last],
                    ["Won back, " + every + " min", F.upTo(page.car, 911, 0, "kWh/100 km")],
                    ["Drive mode", page.mode()],
                    ["The car's energy screen", "", "energy"]
                ]
            }
        }
    }
    Component {
        id: engine
        Item {
            readonly property real u: height / 533
            Big { x: 40 * u; y: 14 * u; size: 118 * u; small: 36 * u; name: "Engine speed"; value: F.fixed(page.v(370) === undefined ? page.v(366) : page.v(370)); unit: "rpm" }
            Meter { x: 40 * u; y: 228 * u; width: parent.width / 2 - 100 * u; height: 20 * u; part: (page.v(370) || page.v(366) || 0) / 7000 }
            Temperature { x: 40 * u; y: 276 * u; width: parent.width / 2 - 100 * u; u: parent.u; name: "Coolant"; value: page.v(403); from: 40; to: 130 }
            Temperature { x: 40 * u; y: 404 * u; width: parent.width / 2 - 100 * u; u: parent.u; name: "Oil temperature"; value: page.v(486); from: 40; to: 150 }
            Rectangle { x: Math.round(parent.width / 2) - 10 * u; width: Math.max(1, ScreenInfo.dpiPx(1)); height: parent.height; color: Style.ambiance.color_3 }
            Rows {
                x: parent.width * 0.5 + 20 * u; width: parent.width - x - 40 * u; height: parent.height
                size: 38 * u
                readonly property var d: page.live.drive && page.live.drive.moved ? page.live.drive : ({})
                rows: [
                    ["Fuel", F.unit(page.v(487), 0, "%")],
                    [page.has.fuel + " range", F.unit(page.v(755), 0, "km")],
                    [page.has.fuel + ", this drive", F.unit(d.litres, d.litres < 1 ? 2 : 1, "l")],
                    ["Starts, this drive", d.starts === undefined ? F.NONE : d.starts + " \u00b7 " + (d.cold || 0) + " cold"],
                    page.has.stopStart ? ["Stop & Start time", page.v(812) === undefined ? F.NONE : F.time(page.v(812) * 3600 + (page.v(813) || 0) * 60)] :
                                         ["On in this drive", F.time(d.enginesecs)]
                ]
            }
        }
    }
    Component {
        id: trip
        Item {
            readonly property real u: height / 533
            Table {
                x: 40 * u; width: parent.width - 80 * u; height: parent.height * (page.has.climate ? 0.7 : 0.76)
                size: 38 * u
                places: [0, 0.66, 1]
                head: ["", "Trip 1", "Trip 2"]
                rows: [
                    ["Distance", F.unit(page.v(810), 0, "km"), F.unit(page.v(807), 0, "km")],
                    page.has.engine ? [page.has.fuel, F.unit(page.v(811), 1, "l/100 km"), F.unit(page.v(808), 1, "l/100 km")] : null,
                    page.has.battery ? ["Electric, as the car sends it", F.unit(page.v("trip1_kwh"), 1, "kWh/100 km"), F.unit(page.v("trip2_kwh"), 1, "kWh/100 km")] : null,
                    ["Average speed", F.unit(page.v(809), 0, "km/h"), F.unit(page.v(806), 0, "km/h")]
                ].filter(function(r) { return r })
            }
            Rows {
                visible: !page.has.climate
                x: 40 * u; y: parent.height * 0.8; width: parent.width - 80 * u; height: parent.height - y
                places: 1; size: 38 * u
                rows: [["The car's trip computer", "", "trip"]]
                onTapped: page.garage.open(what)
            }
        }
    }
}
