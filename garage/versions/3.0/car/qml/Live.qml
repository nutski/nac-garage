// Live: to be left open on the way. The drive as a landscape, in the look of the design Horizon but within the car's normal screen (FlowTab.qml), the time at the cable (PowerTab.qml), and for a
// car that says the torque of its engine, what the engine gives (EngineTab.qml).
import QtQuick 2.0
import UiKit 1.0
import "Car.js" as Car
import "Format.js" as F

Page {
    id: page
    property var garage: null
    property var reader: null
    readonly property bool level: true            // the battery stands on it in big: not in the header too (Home.qml)
    property string want: tabs.currentIndex === 0 ? track.want : "c"
    property int every: tabs.currentIndex === 2 ? 500 : 1000
    readonly property var has: garage ? garage.has : Car.NOTHING
    title: "Live"
    taken: garage ? garage.taken : 0             // the engine is still cold: the capsule in the header (Cold.qml)
    note: reader && !(garage && (garage.warning || garage.won)) ? F.word(reader.car, 838).replace(F.NONE, "") : ""     // the drive mode; not under what the header says (Home.qml)
    onHasChanged: if (has.known) tabs.switchToTab(garage.firstScreen("live"))
    onReaderChanged: if (reader && reader.live.charge && on("charging")) tabs.switchToTab(1)                 // it stands at a cable
    function on(screen) { return !garage || garage.screenOn("live", screen) }        // Settings, Pages

    Course { id: track; objectName: "course"; reader: page.reader; on: !!page.garage && page.garage.shown && !!page.reader && tabs.currentIndex === 0 }
    TabView {
        id: tabs
        anchors.fill: parent
        buttonAreaVisible: false
        initialIndex: 0
        tabs: [
            Tab { name: "Consumption"; showTabButton: page.on("consumption"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: FlowTab { course: track; has: page.has; past: page.garage ? page.garage.past : null; prices: page.garage ? page.garage.prices : []; car: page.reader ? page.reader.car : ({}); silent: page.reader ? page.reader.silent : "" } },
            Tab { name: "Charging"; showTabButton: page.has.battery && page.on("charging"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: PowerTab { live: page.reader ? page.reader.live : ({}); car: page.reader ? page.reader.car : ({}); has: page.has; past: page.garage ? page.garage.past : null } },
            Tab { name: "Power"; showTabButton: !!page.reader && page.reader.live.nm !== undefined && page.on("power"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: EngineTab { objectName: "engine"; live: page.reader ? page.reader.live : ({}); car: page.reader ? page.reader.car : ({}) } }
        ]
    }
}
