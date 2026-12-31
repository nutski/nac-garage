// A whole drive as bars, time below. Three kinds:
//   average kW used and won back in each minute, with a strip where the petrol engine ran;
//   the same in % of the drive power, for a car that does not send kW (then "drive" has up and down instead of used and back);
//   bars: the car's own values, one every 5 minutes (or as set on its page): kWh/100 km used and won back, and petrol in a row of its own below.
// oneSided: only bars upwards, for a value that is never won back.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F

Item {
    id: chart
    property var drive: ({})                      // {secs, column, used, back, byengine, engine}: Wh a column, engine in % of the time; up, down: % on average
    property var bars: null                       // see fives() in Format.js
    property bool hybrid: true
    property bool oneSided: false
    property bool gauge: false                    // this car gives % and no kW (known before the first minute is there)
    property string unit: five ? "kWh" : percent ? "%" : "kW"
    property string under: five ? "per 100 km" : ""      // a second line below it
    readonly property real wide: width - (under !== "" ? 140 : 90) * u      // of the bars; the names of the scale stand beside them, never over a bar
    property real least: percent ? 20 : 10        // the axis goes at least up to this
    property color upColor: Style.ambiance.color_power
    property real u: 1
    readonly property bool five: !!bars
    readonly property bool percent: !five && !(drive.used && drive.used.length) && (gauge || !!drive.up)
    readonly property real column: five ? 60 * F.every(bars) : drive.column || 60
    readonly property int minutes: {              // length of the axis: the next round one
        var need = five ? F.minutes(bars) : (drive.secs || 0) / 60, all = [12, 18, 30, 60, 90, 120, 180, 240, 300, 360, 480, 600, 720, 900, 1200]
        for (var i = five ? 2 : 0; i < all.length; i++) if (need <= all[i]) return all[i]
        return Math.ceil(need / 600) * 600
    }
    readonly property int merge: Math.max(1, Math.ceil(minutes * 60 / column / 120))     // never more than 120 bars
    readonly property var own: five ? F.fives(bars, merge) : ({up: [], down: [], low: []})                 // the car cuts its bars at a highest value: over, overDown
    readonly property real factor: percent ? 1 / merge : 3.6 / (column * merge)         // % on average -> %; Wh in one bar -> kW
    function values(list) { return F.together(list, merge).map(function(x) { return x * chart.factor }) }
    readonly property var up: five ? own.up : values(percent ? drive.up : drive.used)
    readonly property var down: five ? own.down : values(percent ? drive.down : drive.back)
    readonly property var down2: five || percent ? [] : values(drive.byengine)
    readonly property var on: five ? own.low : F.together(drive.engine, merge).map(function(x) { return x / 100 / chart.merge })
    readonly property real high: Math.max(least, F.roundUp(Math.max.apply(null, up.concat([0]))))
    readonly property real deep: oneSided ? 0 : Math.max(high / 2, Math.max.apply(null, down.map(function(x, i) { return x + (chart.down2[i] || 0) }).concat([0])))

    Rectangle { width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
    Chart {
        id: area
        width: chart.wide
        height: parent.height - 38 * u
        up: chart.up; down: chart.down; down2: chart.down2; low: chart.hybrid ? chart.on : []
        strip: !chart.five
        lowHeight: !chart.hybrid ? 0 : chart.five ? 0.24 * height : 8 * u
        lowGap: chart.five && chart.hybrid ? 12 * u : 6 * u
        places: chart.minutes * 60 / (chart.column * chart.merge)
        high: chart.high; deep: chart.deep
        upColor: chart.upColor; downColor: Style.ambiance.color_charge; lowColor: Style.ambiance.color_orange
    }
    Column {
        x: chart.wide + 12 * u; y: 2 * u
        Text1 { size: 22 * u; color: Style.ambiance.color_info; text: (chart.own.over ? "\u2265 " : "") + chart.high + " " + chart.unit }
        Text1 { size: 22 * u; color: Style.ambiance.color_info; text: chart.under }
    }
    Text1 {                                       // won back: the car's bars end at 20
        visible: !!chart.own.overDown
        x: chart.wide + 12 * u; y: Math.min(area.zero + 20 * area.one - height + 6 * u, area.height - (chart.hybrid ? 2 : 1) * height + 4 * u); size: 22 * u; color: Style.ambiance.color_info; text: "\u2265 20 " + chart.unit
    }
    Rectangle { visible: chart.five && chart.hybrid; y: area.height; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_info }
    Text1 { visible: chart.five && chart.hybrid; x: chart.wide + 12 * u; y: area.height - height + 4 * u; size: 22 * u; color: Style.ambiance.color_info; text: "25 l/100 km" }
    Repeater {
        model: 7
        Text1 {
            property real at: chart.wide * index / 6
            x: index === 0 ? 0 : Math.min(at - width / 2, chart.width - width)
            y: chart.height - height
            size: 26 * u
            color: Style.ambiance.color_info
            property int m: chart.minutes * index / 6
            text: chart.minutes < 180 ? m + (index === 6 ? " min" : "") : Math.floor(m / 60) + ":" + F.two(m % 60) + (index === 6 ? " h" : "")
        }
    }
}
