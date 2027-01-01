// Since the last charge (electric), since the last refuelling (petrol, diesel), both for a hybrid: the kept drives from the mark on, and the one under way (Trips.js, since()).
// The mark is made by the recorder (reader/since.h). Each car gets only what it says itself.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car
import "Trips.js" as T

Item {
    id: tab
    property var reader: null
    property var has: Car.NOTHING
    property var prices: []                       // see Format.js
    property bool hills: false                    // garage.conf: height=on
    property int view: 0                          // a hybrid: 0 since the charge, 1 since the refuelling
    readonly property real u: height / 533
    readonly property var live: reader ? reader.live : ({})
    readonly property bool fuel: has.fuelOnly || has.both && view === 1
    property var marks: []
    property var kept: []                         // drives of the files, the newest first
    property bool read: false                     // the files are read
    property bool begun: false
    readonly property var now: new Date()
    readonly property var from: read ? T.since(fuel ? "fuel" : "charge", marks, kept, live) : undefined
    readonly property var sum: from ? T.sinceSum(from.list, live.climate) : null
    readonly property bool some: !!sum && sum.km > 0.05
    readonly property var net: some ? F.net(sum) : undefined
    readonly property var split: !fuel && sum && sum.split && sum.split.all > 0.05 && sum.split.motor >= 0 ? sum.split : null
    readonly property var colours: [Style.ambiance.color_power, Style.ambiance.color_orange, Style.ambiance.color_info]
    readonly property string head: {
        if (!from) return ""
        var x = F.when({start: from.when}, now)
        if (!fuel) x += " \u00b7 charged to " + from.after + " %" + (F.level(live) !== undefined ? " \u00b7 now " + F.percent(live) : "")
        else x += " \u00b7 tank " + from.after + " % then" + (live.tank !== undefined ? ", " + live.tank + " % now" : "")
        return x
    }
    readonly property var hill: hills && sum && sum.highkm >= 0.3 ? F.hillText({up: sum.climb, down: sum.fall}) : ""
    readonly property string hillName: sum && sum.highkm < 0.97 * sum.km ? "Hills, " + F.fixed(sum.highkm) + " of " + F.unit(sum.km, 0, "km") : "Hills"
    readonly property string cost: fuel && from ? F.costText(F.litreCost(from.list, prices)) : ""
    readonly property string gone: from ? T.missing(from, sum, live) : ""
    function speed() { return some && sum.moving > 60 ? F.unit(sum.km * 3600 / sum.moving, 0, "km/h") : F.NONE }
    function kwh(x) { return x === undefined ? F.NONE : "\u2248 " + F.fixed(x, 1) }
    function lines() {
        if (!some) return []
        var top = [["Distance", F.unit(sum.km, 1, "km")]], tail = []
        if (fuel) {
            top.push(["Time driving", F.time(sum.moving)], ["Average speed", speed()])
            if (has.both) top.push(["Electric", F.unit(F.electric(sum), 0, "%") + " \u00b7 " + F.unit(sum.ekm, 1, "km")])
        } else {
            if (has.both) top.push(["Electric", F.unit(F.electric(sum), 0, "%") + " \u00b7 " + F.unit(sum.ekm, 1, "km")], ["Without the engine", sum.plain ? F.unit(sum.plain.per, 1, "kWh/100 km") : F.NONE])
            else top.push(["Average", sum.covered > 1 && net !== undefined ? F.unit(100 * net / sum.covered, 1, "kWh/100 km") : F.NONE])
            top.push(["Average speed", speed()], ["Time driving", F.time(sum.moving)])
        }
        if (hill) tail.push([hillName, hill])
        if (cost) tail.push(["Cost, about", cost])
        if (fuel && has.fuelOnly && sum.coasts) tail.push(["Stood, engine on", F.idleText(sum)], ["Rolled without fuel", F.coastText(sum)])
        if (!fuel && !has.both) tail.push(["Won back", F.unit(sum.back, 1, "kWh")])
        if (gone) tail.push(["Recorded", gone, "", true])
        if (!fuel && sum.nokwh) tail.push(["Left out", sum.nokwh + (sum.nokwh === 1 ? " drive" : " drives") + " without kWh"])
        return top.concat(tail)
    }
    readonly property var rows: lines()

    onReaderChanged: load()
    Component.onCompleted: load()
    // the files, once: the month of the oldest mark and those after it; with no mark of a charge, further back until a rise is found, half a year at most
    function load() {
        if (begun || !reader) return
        begun = true
        reader.read("/opt/garage/data/marks.csv", function(text) {
            if (!tab) return
            marks = T.marks(text)
            reader.read("/opt/garage/data/months.csv", function(sums) { if (tab) more(F.lastMonths(sums, new Date()), [], 0) })
        })
    }
    function monthOf(when) { var c = F.clock({start: when}); return F.monthKey(c.getUTCFullYear(), c.getUTCMonth()) }
    function enough(key, found, n) {              // of the month key on, older ones are not needed any more
        var oldest = "", wanted = has.both ? ["charge", "fuel"] : has.fuelOnly ? ["fuel"] : ["charge"]
        for (var i = 0; i < wanted.length; i++) {
            var m = marks.filter(function(x) { return x.kind === wanted[i] })[0]
            if (m) { var k = monthOf(m.was.start || m.stop); if (!oldest || k < oldest) oldest = k }
            else if (wanted[i] === "charge" && !T.rise(found) && n < 6) return false
        }
        return !oldest || key <= oldest
    }
    function more(keys, found, n) {
        if (!keys.length) { kept = found; read = true; return }
        reader.read("/opt/garage/data/drives-" + keys[0] + ".csv", function(text) {
            if (!tab) return                      // closed while this month was being read
            var all = found.concat(F.drives(text))
            if (enough(keys[0], all, n + 1)) { kept = all; read = true; return }
            more(keys.slice(1), all, n + 1)
        })
    }

    Item {
        x: 40 * u; y: 0; width: parent.width - 80 * u; height: 66 * u
        Views { visible: tab.has.both; anchors.verticalCenter: parent.verticalCenter; u: tab.u; names: ["Charge", "Refuelling"]; view: tab.view; onViewChanged: tab.view = view }
        Text1 { visible: !tab.has.both; anchors.verticalCenter: parent.verticalCenter; size: 31 * u; color: Style.ambiance.color_1; text: tab.fuel ? "Since refuelling" : "Since charge" }
        Text1 { anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: 28 * u; color: Style.ambiance.color_info; text: tab.head }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
    }
    Column {                                      // nothing to count from yet
        anchors.centerIn: parent
        spacing: 14 * u
        visible: tab.read && !tab.from
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; size: 40 * u; text: tab.fuel ? "Counts from your next refuelling on" : "Counts from your next charge on" }
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; visible: tab.fuel; size: 27 * u; color: Style.ambiance.color_info; text: "Fills under 6 % are not noticed" }
    }
    Text1 { anchors.centerIn: parent; size: 36 * u; color: Style.ambiance.color_info; visible: !!tab.from && !tab.some; text: "Nothing driven since" }

    Item {                                        // the battery
        id: share
        visible: tab.some && !tab.fuel
        x: 40 * u; y: 80 * u; width: parent.width * 0.5 - 70 * u; height: parent.height - y
        Big { size: 112 * u; small: 32 * u; name: "from the battery"; mark: Style.ambiance.color_power; value: tab.kwh(tab.net); unit: "kWh" }
        Text1 {
            y: 172 * u; size: 30 * u
            visible: tab.has.both
            text: "Won back " + F.unit(tab.sum ? tab.sum.back : 0, 1, "kWh") + (tab.sum && tab.sum.byengine >= 0.05 ? " \u00b7 by the engine " + F.unit(tab.sum.byengine, 1, "kWh") : "")
        }
        Repeater {
            model: tab.split ? 3 : 0
            Rectangle {
                readonly property var parts: [tab.split.motor, tab.split.heat, tab.split.other]
                readonly property real before: !index ? 0 : parts[0] + (index > 1 ? parts[1] : 0)
                x: Math.round(share.width * before / tab.split.all) + (index ? 2 * u : 0); y: 186 * u
                width: Math.max(0, Math.round(share.width * (before + parts[index]) / tab.split.all) - x); height: 28 * u
                color: tab.colours[index]
            }
        }
        Repeater {
            model: tab.split ? ["Driving", "Climate", "Others"] : []
            Item {
                y: (236 + 52 * index) * u; width: share.width; height: 46 * u
                readonly property real part: [tab.split.motor, tab.split.heat, tab.split.other][index]
                Named { anchors.verticalCenter: parent.verticalCenter; mark: tab.colours[index]; size: 32 * u; colour: Style.ambiance.color_white; text: modelData }
                Text1 { anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: 32 * u; color: Style.ambiance.color_1; text: "\u2248 " + F.fixed(parent.part, 1) + " kWh \u00b7 " + F.unit(100 * parent.part / tab.split.all, 0, "%") }
            }
        }
        Text1 { y: 400 * u; size: 25 * u; color: Style.ambiance.color_info; visible: !!tab.split && tab.split.km < 0.97 * tab.sum.km; text: tab.split ? "for " + F.fixed(tab.split.km) + " of " + F.unit(tab.sum.km, 0, "km") : "" }
    }
    Item {                                        // the tank
        visible: tab.some && tab.fuel
        x: 40 * u; y: 80 * u; width: parent.width * 0.5 - 70 * u; height: parent.height - y
        Big { size: 124 * u; small: 34 * u; name: tab.has.fuel + " used"; mark: Style.ambiance.color_orange; value: tab.sum && tab.sum.litres !== undefined ? F.fixed(tab.sum.litres, 1) : F.NONE; unit: "l" }
        Big { y: 210 * u; size: 96 * u; small: 32 * u; name: "Average"; value: tab.sum && tab.sum.km > 1 && tab.sum.litres !== undefined ? F.fixed(100 * tab.sum.litres / tab.sum.km, 1) : F.NONE; unit: "l/100 km" }
        Text1 { y: 410 * u; size: 25 * u; color: Style.ambiance.color_info; text: "Fills under 6 % are not noticed" }
    }
    Rectangle { x: Math.round(parent.width / 2) - 10 * u; y: 66 * u; width: Math.max(1, ScreenInfo.dpiPx(1)); height: parent.height - y; color: Style.ambiance.color_3; visible: tab.some }
    Rows {
        visible: tab.some
        x: parent.width * 0.5 + 20 * u; y: 70 * u; width: parent.width - x - 40 * u; height: parent.height - y
        size: 36 * u
        places: Math.max(6, tab.rows.length)
        rows: tab.rows
    }
}
