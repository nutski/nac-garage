// The mods of nac_unchained: which are there, which run, a switch for those that may be switched, and their settings.
import QtQuick 2.0
import UiKit 1.0
import "Mods.js" as M

Page {
    id: page
    property var garage: null
    property var reader: null
    property string want: "l"
    property int every: 2000
    property var status: ({})
    readonly property bool adjust: garage !== null && garage.part("adjust")
    title: "Mods"
    taken: garage ? garage.taken : 0
    note: garage && garage.mods.length && !garage.warning && !garage.won ? "nac_unchained \u00b7 " + M.running(garage.mods) + " on" : ""

    Timer {                                       // what Garage's reader itself takes from the NAC
        interval: 10000; repeat: true; running: page.reader !== null && page.reader.running; triggeredOnStart: true
        onTriggered: page.reader.json("/tmp/garage/reader.json", function(x) { if (x && page) page.status = x })
    }
    Loader { anchors.fill: parent; active: page.garage !== null; sourceComponent: page.adjust ? both : list }
    Component { id: list; ModsList { page_: page } }
    Component {
        id: both
        TabView {
            buttonAreaVisible: false
            initialIndex: 0
            tabs: [
                Tab { name: "Switches"; unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: ModsList { page_: page } },
                Tab { name: "Adjust"; unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: AdjustTab { page_: page } }
            ]
        }
    }
}
