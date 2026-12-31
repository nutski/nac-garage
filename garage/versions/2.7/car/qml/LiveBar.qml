// The live value as a bar over the whole width: using to the right of 0, winning back to the left, with a mark for the highest and
// the lowest value of this drive. In kW, or in % of the drive power as on the car's own power gauge: there "charge" takes a third.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F

Item {
    id: bar
    property bool known: false
    property real value: 0
    property real highest: 0
    property real lowest: 0
    property bool percent: false
    property bool about: false                    // worked out from the needle: up to 100 kW, and 28 won back
    property color now                            // colour of the present value
    property color used
    property color back
    readonly property var points: percent ? [[-50, 0], [0, 1 / 3], [100, 2 / 3], [200, 1]] : about ? [[-30, 0], [0, 0.25], [100, 1]] : [[-50, 0], [0, 0.5], [50, 1]]       // [value, place]: a straight line between two of them
    readonly property var ticks: percent ? [-50, -25, 0, 50, 100, 150, 200] : about ? [-30, -15, 0, 25, 50, 75, 100] : [-50, -25, 0, 25, 50]                             // the car sends no more than that
    readonly property string unit: percent ? "%" : "kW"
    property real u: 1
    property real markHeight: 44 * u              // room above the bar for the two marks' names
    property real barHeight: 82 * u
    readonly property int zero: place(0)
    function place(x) {
        var i = 1
        while (i < points.length - 1 && x > points[i][0]) i++
        var a = points[i - 1], b = points[i]
        return Math.round(width * (a[1] + (b[1] - a[1]) * Math.max(0, Math.min(1, (x - a[0]) / (b[0] - a[0])))))
    }

    Rectangle { x: 0; y: bar.markHeight; width: bar.zero; height: bar.barHeight; color: bar.back; opacity: 0.28 }
    Rectangle { x: bar.zero; y: bar.markHeight; width: bar.width - x; height: bar.barHeight; color: bar.used; opacity: 0.28 }
    Rectangle {
        visible: bar.known && width > 0
        x: Math.min(bar.zero, bar.place(bar.value)); y: bar.markHeight
        width: Math.abs(bar.place(bar.value) - bar.zero); height: bar.barHeight
        color: bar.now
    }
    Repeater {                                    // scale
        model: bar.ticks.length
        Item {
            property real at: bar.ticks[index]
            property bool last: index === bar.ticks.length - 1
            x: bar.place(at)
            Rectangle { x: parent.last ? -width : 0; y: parent.at === 0 ? bar.markHeight - 6 * bar.u : bar.markHeight + bar.barHeight + 2 * bar.u; width: Math.max(1, 2 * bar.u); height: parent.at === 0 ? bar.barHeight + 20 * bar.u : 12 * bar.u; color: Style.ambiance.color_info }
            Text1 {
                x: index === 0 ? 12 * bar.u : parent.last ? -width - 12 * bar.u : -width / 2
                y: bar.markHeight + bar.barHeight + 14 * bar.u
                size: 28 * bar.u
                text: F.fixed(parent.at) + (parent.last ? " " + bar.unit : "")
            }
        }
    }
    Repeater {                                    // lowest and highest value of this drive
        model: 2
        Item {
            id: mark
            property real at: index ? bar.highest : bar.lowest
            visible: bar.known && at !== 0
            x: Math.max(0, Math.min(bar.width - line.width, bar.place(at) - line.width / 2))
            Rectangle { id: line; width: Math.max(2, 6 * bar.u); height: bar.markHeight + bar.barHeight; color: Style.ambiance.color_white }
            Text1 {
                x: mark.x > width + 20 * bar.u && !(index === 1 && mark.x - width < bar.zero) ? -width - 10 * bar.u : line.width + 10 * bar.u
                size: 34 * bar.u
                text: (index ? "max " : "min ") + F.fixed(mark.at)
            }
        }
    }
}
