// Bars above and below a zero line, with a second row underneath (petrol, or a strip for "engine on").
import QtQuick 2.0
import UiKit 1.0

Item {
    id: chart
    property var up: []                           // used
    property var down: []                         // won back, drawn downwards
    property var down2: []                        // charged by the engine, below that
    property var low: []                          // second row, 0..1
    property bool strip: false                    // the second row is a line: as long as its share of the bar's time
    property int places: 60                       // room for this many bars
    property real high: 20                        // value at the upper edge
    property real deep: 10                     // value at the lower edge
    property real lowHeight: 20
    property real lowGap: 8
    property color upColor
    property color downColor
    property color lowColor
    readonly property real zero: (height - lowHeight - lowGap) * high / (high + deep)
    readonly property real one: zero / high       // pixels for 1
    readonly property real step: width / places
    readonly property real thick: Math.max(1, Math.min(step - 1, step * 0.86))

    Repeater {
        model: chart.up.length
        Item {
            x: Math.round(index * chart.step)
            property real a: Math.min(chart.high, chart.up[index] || 0) * chart.one
            property real b: Math.min(chart.deep, chart.down[index] || 0) * chart.one
            property real c: Math.min(chart.deep * chart.one - b, (chart.down2[index] || 0) * chart.one)
            property real d: chart.low[index] || 0
            Rectangle { y: chart.zero - height; width: chart.thick; height: parent.a; color: chart.upColor }
            Rectangle { y: chart.zero; width: chart.thick; height: parent.b; color: chart.downColor }
            Rectangle { y: chart.zero + parent.b; width: chart.thick; height: parent.c; color: chart.lowColor; visible: height > 0 }
            Rectangle {
                visible: parent.d > 0
                height: chart.strip ? chart.lowHeight : Math.max(1, parent.d * chart.lowHeight)
                y: chart.height - height
                width: chart.strip ? Math.ceil(chart.step * Math.min(1, parent.d)) : chart.thick
                color: chart.lowColor
            }
        }
    }
    Rectangle { y: Math.round(chart.zero) - height / 2; width: chart.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_info }
}
