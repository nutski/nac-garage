// The charges, a month at a time, or a year month by month (Trips.js, chargeList). What goes into the battery, worked out from the %: a wall box counts more. "parked" is the time the car stood:
// the real charging time is known only when the screen was awake at the cable.
import QtQuick 2.0
import QtQuick 2.0 as Quick
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car
import "Trips.js" as T

Item {
    id: tab
    property var reader: null
    property var has: Car.NOTHING
    readonly property real u: height / 533
    readonly property var today: new Date()
    property bool byYear: false
    property int year: today.getFullYear()
    property int month: today.getMonth()
    property var marks: []
    property var cable: []
    property var known: []                        // months with drives (months.csv), "2026-12"
    property var files: ({})                      // the drives of the months read, {"2026-12": [...]}
    property bool ready: false                    // marks and the list of months are read
    property var drives: []                       // of the months this view needs, the newest first
    property string waiting: ""                   // the month that is being read
    readonly property var all: ready ? T.chargeList(marks, cable, drives, one) : []
    readonly property var one: has.percent || learned(drives)
    readonly property string key: F.monthKey(year, month)
    readonly property var list: all.filter(function(c) { return byYear ? T.monthOf_(c.when).slice(0, 4) === String(year) : T.monthOf_(c.when) === key })
    readonly property var sums: T.chargeSums(list)
    readonly property var lines: byYear ? months(list) : list.map(T.chargeRow)
    readonly property bool newest: byYear ? year >= today.getFullYear() : year * 12 + month >= today.getFullYear() * 12 + today.getMonth()
    readonly property string oldestMonth: {
        var x = known.slice()
        marks.forEach(function(m) { if (m.kind === "charge") x.push(T.monthOf_(m.stop)) })
        cable.forEach(function(c) { x.push(T.monthOf_(c.start)) })
        return x.sort()[0] || key
    }
    readonly property bool oldest: byYear ? String(year) <= oldestMonth.slice(0, 4) : key <= oldestMonth

    function learned(list) { var g = T.given(list); return g.pct >= 30 ? g.kwh / g.pct : undefined }     // another car: kWh in 1 % from its own drives
    function months(list) {                       // a year: the newest month first
        var out = []
        for (var m = 11; m >= 0; m--) {
            var k = F.monthKey(year, m), some = list.filter(function(c) { return T.monthOf_(c.when) === k })
            if (!some.length) continue
            var s = T.chargeSums(some)
            out.push([F.MONTHS[m], "+" + s.pct + " %", s.kwh === undefined ? "" : "\u2248 " + F.fixed(s.kwh, 0) + " kWh", s.n + (s.n === 1 ? " charge" : " charges"), s.kw ? "\u2248 " + F.fixed(s.kw, s.kw < 10 ? 1 : 0) + " kW" : F.NONE])
        }
        return out
    }
    onReaderChanged: begin()
    Component.onCompleted: begin()
    property bool begun: false
    function begin() {
        if (begun || !reader) return
        begun = true
        reader.read("/opt/garage/data/marks.csv", function(text) {
            if (!tab) return
            marks = T.marks(text)
            reader.read("/opt/garage/data/charges.csv", function(text) {
                if (!tab) return
                cable = T.charges(text)
                reader.read("/opt/garage/data/months.csv", function(text) {
                    if (!tab) return
                    known = Object.keys(F.months(text)).sort()
                    ready = true
                    need()
                })
            })
        })
    }
    onKeyChanged: need()
    onByYearChanged: need()
    function wanted() {                           // the months whose drives this view needs, and the ones before and after them: a charge between two drives has one on each side
        var out = [], i
        if (byYear) for (i = 0; i < 12; i++) out.push(F.monthKey(year, i))
        else out.push(key)
        var before = known.filter(function(k) { return k < out[0] }).pop()
        if (before) out.unshift(before)
        var after = known.filter(function(k) { return k > out[out.length - 1] })[0]
        if (after) out.push(after)
        return out.filter(function(k) { return known.indexOf(k) >= 0 || k === F.monthKey(today.getFullYear(), today.getMonth()) })
    }
    function need() {
        if (!ready || waiting) return
        var missing = wanted().filter(function(k) { return !files[k] })
        if (!missing.length) {
            var all_ = []
            wanted().reverse().forEach(function(k) { all_ = all_.concat(files[k]) })
            drives = all_
            return
        }
        waiting = missing[0]
        reader.read("/opt/garage/data/drives-" + missing[0] + ".csv", function(text) {
            if (!tab) return
            var f = {}
            for (var k in files) f[k] = files[k]
            f[waiting] = F.drives(text)
            files = f; waiting = ""
            need()
        })
    }
    function show(whole) {
        byYear = whole
        if (!whole && newest) { year = today.getFullYear(); month = today.getMonth() }
    }
    function go(step) {
        if (byYear) { year += step; return }
        var m = year * 12 + month + step
        year = Math.floor(m / 12); month = m % 12
    }

    Row {                                         // December | 2026
        x: 40 * u; y: 6 * u
        spacing: 24 * u
        Repeater {
            model: [F.MONTHS[tab.month], String(tab.year)]
            Item {
                property bool chosen: tab.byYear === (index === 1)
                width: Math.max(name.width + 36 * u, 100 * u); height: 56 * u
                Text1 { id: name; anchors.centerIn: parent; size: 36 * u; color: parent.chosen ? Style.ambiance.color_white : Style.ambiance.color_info; text: modelData }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(2, 3 * u); color: Style.ambiance.color_1; visible: parent.chosen }
                MouseArea { objectName: index ? "charges year" : "charges month"; anchors { fill: parent; topMargin: -6 * tab.u; bottomMargin: -10 * tab.u } onClicked: tab.show(index === 1) }
            }
        }
    }
    Row {                                         // back and forward in time
        anchors { right: parent.right; rightMargin: 24 * u } y: 6 * u
        Repeater {
            model: ["\u2039", "\u203a"]
            Item {
                property bool possible: index ? !tab.newest : !tab.oldest
                width: 90 * u; height: 60 * u
                Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: tap.pressed }
                Text1 { anchors.centerIn: parent; size: 54 * u; font.family: Style.ambiance.font_2; color: parent.possible ? Style.ambiance.color_white : Style.ambiance.color_4; text: modelData }
                MouseArea { id: tap; objectName: index ? "charges on" : "charges back"; anchors { fill: parent; topMargin: -6 * tab.u; bottomMargin: -10 * tab.u } enabled: parent.possible; onClicked: tab.go(index ? 1 : -1) }
            }
        }
    }
    Row {                                         // the sums
        x: 40 * u; y: 80 * u; spacing: 50 * u
        visible: tab.list.length > 0
        Big { size: 66 * u; small: 32 * u; value: tab.sums.kwh === undefined ? "+" + tab.sums.pct : "\u2248 " + F.fixed(tab.sums.kwh, 0); unit: tab.sums.kwh === undefined ? "%" : "kWh" }
        Big { visible: tab.sums.kwh !== undefined; size: 66 * u; small: 32 * u; value: "+" + tab.sums.pct; unit: "%" }
        Big { size: 66 * u; small: 32 * u; value: String(tab.sums.n); unit: tab.sums.n === 1 ? "charge" : "charges" }
        Big { size: 66 * u; small: 32 * u; value: tab.sums.kw ? "\u2248 " + F.fixed(tab.sums.kw, tab.sums.kw < 10 ? 1 : 0) : F.NONE; unit: "kW on average" }
    }
    Rectangle { x: 40 * u; y: 170 * u; width: parent.width - 80 * u; height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_1 }
    Quick.ListView {
        id: rows
        x: 40 * u; y: 176 * u; width: parent.width - 80 * u; height: parent.height - y
        clip: true
        boundsBehavior: Quick.Flickable.StopAtBounds
        snapMode: Quick.ListView.SnapToItem
        model: tab.lines.length
        delegate: Item {
            id: line
            property var cell: tab.lines[index] || ["", "", "", "", ""]
            width: rows.width; height: rows.height / 5
            readonly property var at: tab.byYear ? [0, 0.25, 0.42, 0.6, 1] : [0, 0.14, 0.34, 0.47, 1]
            Repeater {
                model: 5
                Text1 {
                    x: index === 4 ? line.width - width : line.width * line.at[index]
                    width: index === 4 ? line.width * (tab.byYear ? 0.25 : 0.40) : implicitWidth
                    horizontalAlignment: index === 4 ? Text.AlignRight : Text.AlignLeft
                    fontSizeMode: Text.HorizontalFit; minimumPixelSize: Math.round(22 * tab.u)
                    anchors { baseline: parent.top; baselineOffset: line.height * 0.64 }     // one line for all: some signs come from another font
                    size: index === 4 ? 30 * tab.u : 34 * tab.u
                    color: index === 4 ? Style.ambiance.color_1 : Style.ambiance.color_white
                    text: line.cell[index]
                }
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
        }
    }
    Text1 { anchors.centerIn: rows; size: 36 * u; color: Style.ambiance.color_info; visible: tab.ready && !tab.waiting && !tab.lines.length; text: "No charge noticed" }
}
