// The battery over the months: how many kWh a full one gives while driving (Trips.js, months). A dot for each month, with a line for how unsure it is. The scale does not begin at 0:
// what a battery loses in a year is little, and would not be seen.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Trips.js" as T

Item {
    id: aging
    property var past: null                       // Past.qml
    property real u: 1
    readonly property var months: past && past.battery && past.ready ? T.months(past.drives) : []
    readonly property var last: months.length ? months[months.length - 1] : undefined
    readonly property var before: last ? T.yearBefore(months) : undefined
    readonly property int digits: last && last.kwh < 20 ? 1 : 0                              // the small battery of a hybrid
    readonly property var axis: T.scaleOf(months)                                           // {from, to, step} in kWh
    readonly property color soft: Style.ambiance.color_info
    readonly property color blue: Style.ambiance.color_power
    function place(kwh) { return plot.height * (1 - (kwh - axis.from) / (axis.to - axis.from)) }

    Text1 { visible: !aging.last; anchors.centerIn: parent; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; size: 30 * u; color: aging.soft
            text: !aging.past || !aging.past.ready ? "" : "One dot for each month, as soon as\n" + T.ENOUGH + " % of the battery have been driven in it" }
    Item {
        visible: !!aging.last
        anchors.fill: parent
        Text1 { id: full; size: 27 * u; color: aging.soft; text: "A full battery gives" }
        Text1 { y: 30 * u; size: 56 * u; text: aging.last ? F.about(aging.last.kwh, 1, "kWh") : "" }
        Text1 { anchors.right: parent.right; size: 27 * u; color: aging.soft; text: aging.last ? T.monthName(aging.last.key, true) + (aging.before ? "" : ", \u00b1 " + F.fixed(aging.last.off, 1)) : "" }
        Text1 { anchors.right: parent.right; y: 44 * u; size: 30 * u; text: aging.before ? "a year before " + F.about(aging.before.kwh, 1, "") : "" }
        Item {
            id: plot
            readonly property real begins: 58 * u
            readonly property real each: (width - begins) / Math.max(6, aging.months.length)
            y: 128 * u; width: parent.width; height: 184 * u
            Repeater {
                model: Math.round((aging.axis.to - aging.axis.from) / aging.axis.step) + 1
                Item {
                    readonly property real kwh: aging.axis.from + index * aging.axis.step
                    y: aging.place(kwh); width: plot.width
                    Rectangle { x: plot.begins; width: parent.width - x; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3; opacity: 0.6 }
                    Text1 { anchors.verticalCenter: parent.top; size: 24 * u; color: aging.soft; text: F.fixed(parent.kwh, aging.axis.step < 1 ? 1 : 0) }
                }
            }
            Repeater {
                model: aging.months.length
                Item {
                    readonly property var m: aging.months[index] || ({kwh: 0, off: 0, key: "2026-01"})
                    readonly property bool named: aging.months.length < 8 || (aging.months.length - 1 - index) % 2 === 0
                    x: plot.begins + (index + 0.5) * plot.each; height: plot.height
                    Rectangle { x: -width / 2; y: aging.place(parent.m.kwh + parent.m.off); width: Math.max(2, 4 * u); height: aging.place(parent.m.kwh - parent.m.off) - y; radius: width / 2; color: aging.blue; opacity: 0.4 }
                    Rectangle { x: -width / 2; y: aging.place(parent.m.kwh) - height / 2; width: 18 * u; height: width; radius: width / 2; color: aging.blue }
                    Text1 { visible: parent.named; anchors { horizontalCenter: parent.left; baseline: parent.bottom; baselineOffset: 40 * u } size: 26 * u; text: T.monthName(parent.m.key) }
                    Text1 { visible: parent.named; anchors { horizontalCenter: parent.left; baseline: parent.bottom; baselineOffset: 68 * u } size: 24 * u; color: aging.soft; text: parent.m.temp === undefined ? "" : F.unit(parent.m.temp, 0, "\u00b0C") }
                }
            }
        }
        Text1 { anchors.bottom: parent.bottom; size: 24 * u; color: aging.soft; text: "kWh, from your drives. In the cold a battery gives less." }
    }
}
