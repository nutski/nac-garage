// Drives: now (what the battery gives or gets, so not in a petrol car), this drive, since the last charge or refuelling, the charges, the last ones, and months and years.
import QtQuick 2.0
import UiKit 1.0
import "Car.js" as Car

Page {
    id: page
    property var garage: null
    property var reader: null
    property string want: tabs.currentIndex < 2 ? "d" : "l"
    property int every: tabs.currentIndex === 0 ? 250 : 1000
    readonly property var has: garage ? garage.has : Car.NOTHING
    onHasChanged: if (has.known) tabs.switchToTab(garage.firstScreen("drives"))
    function on(screen) { return !garage || garage.screenOn("drives", screen) }        // Settings, Pages
    title: "Drives"

    TabView {
        id: tabs
        anchors.fill: parent
        buttonAreaVisible: false
        initialIndex: 0
        tabs: [
            Tab { name: "Now"; showTabButton: page.has.battery && page.on("now"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: NowTab { reader: page.reader; has: page.has } },
            Tab { name: "This drive"; showTabButton: page.on("drive"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: DriveTab { reader: page.reader; has: page.has; prices: page.garage ? page.garage.prices : []; free: page.garage ? page.garage.past.free : null } },
            Tab { name: "Since"; showTabButton: page.has.known && page.on("since"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: SinceTab { reader: page.reader; has: page.has; prices: page.garage ? page.garage.prices : []; hills: !!page.garage && page.garage.part("height") } },
            Tab { name: "Charges"; showTabButton: page.has.battery && page.on("charges"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: ChargesTab { reader: page.reader; has: page.has } },
            Tab { name: "Last drives"; showTabButton: page.on("last"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: LastTab { reader: page.reader; has: page.has; prices: page.garage ? page.garage.prices : [] } },
            Tab { name: "Regular"; showTabButton: page.has.known && page.on("regular"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: Regular { has: page.has; past: page.garage ? page.garage.past : null } },
            Tab { name: "History"; showTabButton: page.on("history"); unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: HistoryTab { reader: page.reader; has: page.has; prices: page.garage ? page.garage.prices : [] } }
        ]
    }
}
