// Energy used and won back (petrol car: litres): a month day by day, or a year month by month. As far back as the files go.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car

Item {
    id: tab
    property var reader: null
    property var has: Car.NOTHING
    property var prices: []                       // see Format.js
    readonly property real u: height / 533
    readonly property bool hybrid: has.both
    readonly property var today: new Date()
    property bool byYear: false
    property bool reviewed: false                 // the month in review is open
    property int year: today.getFullYear()
    property int month: today.getMonth()
    property string shown: ""                    // whose they are
    property var days: []                         // sums, one for each day of the month
    property var all: ({})                        // sums of all months
    property var drives: []                       // of the month on the screen
    property var split: ({})                      // costs of months in which the price changed, from their drives
    readonly property var list: {                 // what the bars show
        if (!byYear) return days
        var out = []
        for (var m = 0; m < 12; m++) out.push(whole_[F.monthKey(year, m)] || F.sum([]))
        return out
    }
    // months.csv still has the kWh of a drive that is left out now (Format.js, broken): such a month is added up again from its drives, if they are all there
    property var mended: ({})
    readonly property var whole_: { var o = {}; for (var k in all) o[k] = mended[k] || all[k]; return o }         // the months, the mended ones in their place
    onByYearChanged: mend()
    function mend() {
        if (!ready || !reader || !byYear) return
        Object.keys(all).forEach(function(key) {
            if (key.slice(0, 4) !== String(year) || mended[key]) return
            reader.read("/opt/garage/data/drives-" + key + ".csv", function(text) {
                if (!tab) return
                var list_ = F.drives(text), sums = F.sum(list_)
                if (!sums.nokwh || !all[key] || list_.length !== all[key].drives) return
                var out = {}
                for (var k in mended) out[k] = mended[k]
                out[key] = sums
                mended = out
            })
        })
    }
    readonly property var total: F.unknown(F.sum(!byYear && !drives.length && all[shown] ? [all[shown]] : list))     // a month whose drives made room: its sums are still there
    // the car's bars end before a drive does: then the kWh are for less than the whole distance, and it is said for how much
    readonly property string part: has.battery && total.used !== undefined && total.covered < 0.97 * total.km ? ", for " + F.fixed(total.covered) + " of " + F.unit(total.km, 0, "km") : ""
    readonly property string without: has.battery && total.nokwh ? " \u00b7 " + total.nokwh + (total.nokwh === 1 ? " drive" : " drives") + " without kWh" : ""
    readonly property int places: byYear ? 12 : new Date(year, month + 1, 0).getDate()
    readonly property bool newest: byYear ? year >= today.getFullYear() : year * 12 + month >= today.getFullYear() * 12 + today.getMonth()
    readonly property bool oldest: { var k = Object.keys(all).sort()[0] || "9999-99"; return byYear ? String(year) <= k.slice(0, 4) : F.monthKey(year, month) <= k }

    property bool ready: false                    // the reader may be set before year and month have their values
    Component.onCompleted: { ready = true; begin() }
    onReaderChanged: begin()
    function begin() { if (ready && reader) { reader.read("/opt/garage/data/months.csv", function(text) { if (tab) all = F.months(text) }); load() } }
    function load() {
        var key = F.monthKey(year, month)
        if (key !== shown) { days = []; drives = []; shown = key }       // never the numbers of one month under the name of another
        reader.read("/opt/garage/data/drives-" + key + ".csv", function(text) {
            if (!tab || key !== F.monthKey(year, month)) return                             // closed, or already another month
            var by = []
            for (var i = 0; i < new Date(year, month + 1, 0).getDate(); i++) by.push([])
            drives = F.drives(text)
            drives.forEach(function(d) { by[Math.min(F.clock(d).getUTCDate(), by.length) - 1].push(d) })
            days = by.map(F.sum)
        })
    }
    function show(whole) {                        // a year, or a month: the arrows may have gone to another year meanwhile
        byYear = whole
        if (whole) return
        if (newest) { year = today.getFullYear(); month = today.getMonth() }                 // no month that is still to come
        load()
    }
    function go(step) {
        if (byYear) { year += step; return }
        var m = year * 12 + month + step
        year = Math.floor(m / 12); month = m % 12
        load()
    }
    function pick(name) { return list.map(function(x) { return x[name] }) }
    readonly property var net: has.battery ? list.map(function(x) { return Math.max(0, F.net(x) || 0) }) : pick("litres")
    readonly property real high: F.roundUp(Math.max(1, Math.max.apply(null, net.concat([0]))))
    readonly property real most: Math.max.apply(null, pick("back").concat([0]))
    readonly property real litres: Math.max(0.5, Math.max.apply(null, pick("litres").concat([0])))
    readonly property var cost: !prices.length ? ({}) : byYear ? ofYear(year, whole_, split) : F.cost(drives, prices)
    function ofYear(year, all, split) {
        var sums = {}
        for (var m = 0; m < 12; m++) {
            var key = F.monthKey(year, m), p = F.monthPrice(prices, key)
            if (!all[key] || has.battery && all[key].km > 1 && !all[key].used) continue      // without its electricity a month has no cost
            if (p) F.addCost(sums, p, F.costAt(all[key], p))
            else if (split[key]) sums = F.together2(sums, split[key])
        }
        return sums
    }
    onPricesChanged: splitUp()
    onAllChanged: { splitUp(); mend() }
    onYearChanged: mend()
    function splitUp() {                          // these few months cannot be worked out from their sums
        if (!ready || !reader || !prices.length) return
        Object.keys(all).filter(function(key) { return !F.monthPrice(prices, key) }).forEach(function(key) {
            reader.read("/opt/garage/data/drives-" + key + ".csv", function(text) {
                if (!tab) return
                var s = {}
                for (var k in split) s[k] = split[k]
                s[key] = F.cost(F.drives(text), prices)
                split = s
            })
        })
    }

    Row {                                         // December | 2026
        id: names
        x: 40 * u; y: 6 * u
        spacing: 24 * u
        Repeater {
            model: [F.MONTHS[tab.month], String(tab.year)]
            Item {
                property bool chosen: tab.byYear === (index === 1)
                width: Math.max(name.width + 36 * u, 100 * u); height: 56 * u
                Text1 { id: name; anchors.centerIn: parent; size: 36 * u; color: parent.chosen ? Style.ambiance.color_white : Style.ambiance.color_info; text: modelData }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(2, 3 * u); color: Style.ambiance.color_1; visible: parent.chosen }
                MouseArea { anchors { fill: parent; topMargin: -6 * tab.u; bottomMargin: -24 * tab.u } onClicked: tab.show(index === 1) }       // bigger than it looks, for a finger
            }
        }
    }
    Item {                                        // the month in review, over this page (Review.qml)
        visible: !tab.byYear && tab.has.known
        x: names.x + names.width + 24 * u; y: 6 * u; width: more.width + 40 * u; height: 56 * u
        Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: look.pressed }
        Text1 { id: more; anchors.centerIn: parent; size: 36 * u; color: Style.ambiance.color_1; text: "In review \u203a" }
        MouseArea { id: look; objectName: "in review"; anchors { fill: parent; topMargin: -6 * tab.u; bottomMargin: -24 * tab.u } onClicked: tab.reviewed = true }
    }
    Row {                                         // back and forward in time
        anchors { right: parent.right; rightMargin: 24 * u } y: 6 * u
        Text1 { anchors.verticalCenter: parent.verticalCenter; size: 28 * u; color: Style.ambiance.color_info; text: (tab.has.battery ? "kWh" : "Litres") + (tab.byYear ? " per month" : " per day") + tab.part + tab.without }
        Repeater {
            model: ["\u2039", "\u203a"]
            Item {
                property bool possible: index ? !tab.newest : !tab.oldest
                width: 90 * u; height: 60 * u
                Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: tap.pressed }
                Text1 { anchors.centerIn: parent; size: 54 * u; font.family: Style.ambiance.font_2; color: parent.possible ? Style.ambiance.color_white : Style.ambiance.color_4; text: modelData }
                MouseArea { id: tap; anchors { fill: parent; topMargin: -6 * tab.u; bottomMargin: -24 * tab.u } enabled: parent.possible; onClicked: tab.go(index ? 1 : -1) }
            }
        }
    }

    Item {
        id: area
        x: 110 * u; y: 84 * u
        width: parent.width - 150 * u; height: 272 * u
        Repeater {                                // grid lines at the top and the half
            model: 2
            Item {
                y: index * bars.zero / 2
                Rectangle { width: area.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_4 }
                Text1 { x: -width - 12 * u; y: -height / 2; size: 26 * u; color: Style.ambiance.color_info; text: F.fixed(tab.high / (index + 1), tab.high / (index + 1) % 1 ? 1 : 0) }
            }
        }
        Text1 { x: -width - 12 * u; y: bars.zero - height / 2; size: 26 * u; color: Style.ambiance.color_info; text: "0" }
        Chart {
            id: bars
            anchors.fill: parent
            up: tab.net; down: tab.has.battery ? tab.pick("back") : []; low: tab.hybrid ? tab.pick("litres").map(function(x) { return x / tab.litres }) : []
            places: tab.places
            high: tab.high; deep: tab.has.battery ? Math.max(tab.high * 0.3, tab.most) : 0
            lowHeight: tab.hybrid ? 56 * u : 0; lowGap: tab.hybrid ? 14 * u : 0
            upColor: tab.has.battery ? Style.ambiance.color_power : Style.ambiance.color_orange; downColor: Style.ambiance.color_charge; lowColor: Style.ambiance.color_orange
        }
        Rectangle { visible: tab.hybrid; y: parent.height; width: parent.width; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_info }
        Text1 { visible: tab.hybrid; x: -width - 12 * u; y: parent.height - height; size: 26 * u; color: Style.ambiance.color_info; text: "litres" }
        Repeater {
            model: tab.byYear ? 12 : [1, 5, 10, 15, 20, 25, tab.places]
            Text1 {
                property int n: tab.byYear ? index : modelData - 1
                x: bars.step * n + bars.thick / 2 - width / 2; y: area.height + 6 * u
                size: 26 * u; color: Style.ambiance.color_info
                text: tab.byYear ? F.MONTHS[index].slice(0, 3) : modelData
            }
        }
    }
    Rectangle { x: 40 * u; y: 402 * u; width: parent.width - 80 * u; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_4 }
    Row {                                         // totals
        id: sums
        x: 40 * u; y: 408 * u
        property var items: (tab.has.battery ? [[F.least(tab.total, 1) + F.fixed(tab.total.back, tab.total.back < 10 ? 1 : 0), "kWh", "Won back", Style.ambiance.color_charge],
                             [F.least(tab.total, 0) + F.fixed(F.net(tab.total), 0), "kWh", "Battery", Style.ambiance.color_power]] : []).concat(
            tab.has.engine ? [[F.fixed(tab.total.litres, 1), "l", tab.has.fuel, Style.ambiance.color_orange]] : []).concat(
            [[F.fixed(tab.total.km, 0), "km", "Distance", "transparent"]]).concat(
            tab.hybrid ? [[F.fixed(F.electric(tab.total), 0), "% \u00b7 " + F.fixed(tab.total.ekm, 0) + " km", "Electric", "transparent"]]
                       : [[tab.has.battery ? (F.per100(tab.total) === undefined ? "" : F.least(tab.total, 0)) + F.fixed(F.per100(tab.total), 1) : tab.total.km > 1 ? F.fixed(100 * tab.total.litres / tab.total.km, 1) : F.NONE, tab.has.battery ? "kWh/100 km" : "l/100 km", "Average", "transparent"]]).concat(
            Object.keys(tab.cost).slice(0, 1).map(function(k) {       // in two currencies: the second one in small letters behind the first
                return [F.fixed(Math.max(0, tab.cost[k]), tab.cost[k] < 10 ? 2 : 0), k + Object.keys(tab.cost).slice(1).map(function(n) { return " + " + F.fixed(Math.max(0, tab.cost[n]), 0) + " " + n }).join(""), "Cost, about", "transparent"]
            }))
        // long numbers (a whole year): all of them a little smaller, so that they still fit beside each other
        readonly property real need: { var w = 0; items.forEach(function(x) { w += Math.max(x[0].length * 41 + x[1].length * 17 + 14, x[2].length * 15 + 30) + 22 }); return w }
        readonly property real fit: Math.min(1, 1200 / need)
        spacing: (tab.width - 80 * u - childrenWidth) / Math.max(1, items.length - 1)
        property real childrenWidth: { var w = 0; for (var i = 0; i < totals.count; i++) if (totals.itemAt(i)) w += totals.itemAt(i).width; return w }
        Repeater {
            id: totals
            model: sums.items.length
            Item {
                property var it: sums.items[index]
                width: Math.max(number.implicitWidth, title.width); height: 125 * u
                Big { id: number; y: 66 * u * (1 - sums.fit) * 0.8; size: 66 * u * sums.fit; small: 32 * u * sums.fit; value: parent.it[0]; unit: parent.it[1] }
                Row {
                    id: title
                    y: 78 * u; spacing: 10 * u
                    Rectangle { visible: parent.parent.it[3] !== "transparent"; width: 20 * u; height: width; color: parent.parent.it[3]; anchors.verticalCenter: parent.verticalCenter }
                    Text1 { size: 28 * u * Math.max(0.88, sums.fit); color: Style.ambiance.color_info; text: parent.parent.it[2] }
                }
            }
        }
    }
    Loader {
        id: review
        anchors.fill: parent
        active: tab.reviewed
        sourceComponent: Review { has: tab.has; prices: tab.prices; year: tab.year; month: tab.month; oldest: Object.keys(tab.all).sort()[0] || ""; reader: tab.reader }
    }
    Connections { target: review.item; ignoreUnknownSignals: true; onClosed: tab.reviewed = false }
}
