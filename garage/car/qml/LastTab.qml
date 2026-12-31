// The last drives, newest first. A tap shows one of them in detail.
import QtQuick 2.0
import QtQuick 2.0 as Quick
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car

Item {
    id: tab
    property var reader: null
    property var has: Car.NOTHING
    property var prices: []
    readonly property real u: height / 533
    property var drives: []
    property bool read: false
    property bool looked: false
    property var now: new Date()
    readonly property var heads: !has.battery ? [["Drive", 0], [F.label("km"), 0.42], [has.fuel + ", l", 0.62], [F.label("l/100 km"), 0.8], [F.label("km/h"), 1]] :
                                 has.both ? [["Drive", 0], [F.label("km"), 0.375], ["Won back, kWh", 0.585], ["Battery, kWh", 0.755], ["Petrol, l", 0.875], ["Electric", 1]] :
                                          [["Drive", 0], [F.label("km"), 0.42], ["Won back, kWh", 0.64], ["Used, kWh", 0.83], [(F.uk ? "mi/kWh" : "Per 100 km"), 1]]
    function cells(d) {
        var first = [F.when(d, now), F.fixed(F.distance(d.km), 1), F.least(d, 1) + F.fixed(d.back, 1)], net = F.least(d, 0) + F.fixed(F.net(d), 1)
        if (!has.battery) return first.slice(0, 2).concat([F.fixed(d.litres, 1), d.km > 1 ? F.fixed(F.economy(100 * d.litres / d.km, true), 1) : F.NONE, d.moving > 60 ? F.fixed(F.distance(d.km * 3600 / d.moving), 0) : F.NONE])
        return first.concat(has.both ? [net, F.fixed(d.litres, 1), F.unit(F.electric(d), 0, "%")]
                                   : [net, F.perText(d)])
    }

    onReaderChanged: if (reader && !read) {
        read = true
        reader.read("/opt/garage/data/months.csv", function(text) { if (tab) more(F.lastMonths(text, new Date())) })
    }
    function more(keys) {                         // back in time, month by month, until there are enough
        if (!keys.length || drives.length >= 40) { looked = true; return }
        reader.read("/opt/garage/data/drives-" + keys[0] + ".csv", function(text) {
            if (!tab) return                      // closed while this month was being read
            drives = drives.concat(F.drives(text, true))
            more(keys.slice(1))
        })
    }

    Item {
        id: head
        x: 40 * u; width: parent.width - 80 * u; height: 82 * u
        Repeater {
            model: tab.heads.length
            Text1 {
                x: index ? head.width * tab.heads[index][1] - width : 0
                anchors.verticalCenter: parent.verticalCenter
                size: 30 * u
                color: Style.ambiance.color_1
                text: tab.heads[index][0]
            }
        }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_1 }
    }
    Quick.ListView {                              // Qt's plain list: the car's own one also talks to the speech service
        id: list
        anchors { top: head.bottom; left: head.left; right: head.right; bottom: parent.bottom }
        clip: true
        boundsBehavior: Quick.Flickable.StopAtBounds
        snapMode: Quick.ListView.SnapToItem
        model: tab.drives.length
        delegate: Item {
            id: line
            property var cell: tab.cells(tab.drives[index])
            width: list.width; height: list.height / 5
            Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: touch.pressed }
            Repeater {
                model: line.cell.length
                Text1 {
                    x: index ? line.width * tab.heads[index][1] - width : 0
                    anchors.verticalCenter: parent.verticalCenter
                    size: 38 * u
                    text: line.cell[index]
                }
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
            MouseArea { id: touch; anchors.fill: parent; onClicked: detail.drive = tab.drives[index] }
        }
    }

    Text1 { anchors.centerIn: list; size: 36 * u; color: Style.ambiance.color_info; visible: tab.looked && !tab.drives.length; text: "No drives kept yet" }
    Rectangle {                                   // where the list stands
        visible: list.contentHeight > list.height
        x: parent.width - 20 * u; y: list.y; width: 6 * u; height: list.height
        color: Style.ambiance.color_4
        Rectangle { width: parent.width; height: list.visibleArea.heightRatio * parent.height; y: list.visibleArea.yPosition * parent.height; color: Style.ambiance.color_1 }
    }

    Rectangle {                                   // one drive in detail, over the list
        id: detail
        property var drive: null
        anchors.fill: parent
        visible: drive !== null
        color: Style.ambiance.global_content_background_color
        MouseArea { anchors.fill: parent; onClicked: detail.drive = null }
        Text1 { x: 40 * u; y: 6 * u; size: 34 * u; color: Style.ambiance.color_1; text: detail.drive ? F.when(detail.drive, tab.now) : "" }
        Text1 { anchors { right: parent.right; rightMargin: 40 * u } y: 10 * u; size: 28 * u; color: Style.ambiance.color_info; text: "tap to go back" }
        Loader {
            x: 18 * u; y: 50 * u; width: parent.width - 36 * u; height: parent.height * 0.66
            active: detail.drive !== null
            sourceComponent: DriveTab { reader: tab.reader; has: tab.has; past: detail.drive; prices: tab.prices }
        }
        DriveChart {
            x: 40 * u; y: 408 * u; width: parent.width - 80 * u; height: 122 * u
            u: tab.u
            hybrid: tab.has.both
            oneSided: !tab.has.battery            // petrol: litres an hour in each minute; ml to l/h is the same sum as Wh to kW
            readonly property var needle: detail.drive && tab.has.reach && !detail.drive.cused.length ? F.byNeedle(detail.drive) : null           // the e-2008 before Garage 2.1
            unit: !tab.has.battery ? "l/h" : five ? "kWh" : percent ? "%" : needle ? "\u2248 kW" : "kW"
            under: five ? "per 100 km" : percent ? "drive power" : ""
            upColor: tab.has.battery ? Style.ambiance.color_power : Style.ambiance.color_orange
            bars: detail.drive && tab.has.battery && detail.drive.max === undefined && detail.drive.bars.length > 1 ? detail.drive.bars : null
            drive: !detail.drive ? ({}) : {secs: detail.drive.secs, column: detail.drive.column, used: needle ? needle.used : tab.has.battery ? detail.drive.cused : detail.drive.cml,
                                           back: needle ? needle.back : detail.drive.cback, byengine: detail.drive.cbyengine, up: detail.drive.cup, down: detail.drive.cdown, engine: []}
        }
    }
}
