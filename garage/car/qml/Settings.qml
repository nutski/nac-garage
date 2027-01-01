// Settings: what electricity and petrol cost, whether drives are recorded, when the car asks for its cable, and what Garage shows (Parts.js). Saved by helper.sh a moment after the last change.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car
import "Parts.js" as P

Page {
    id: page
    property var garage: null
    property var reader: null
    property string want: "l"
    property int every: 2000
    readonly property var has: garage ? garage.has : Car.NOTHING
    title: "Settings"

    QtObject {
        id: tab
        property real kwh: 0                      // 0 = nobody set it yet
        property real litre: 0
        property real lost: 12
        property string money: F.uk ? "gbp" : "lei"
        property bool changed: false
        property string said
        property bool good: true
        property int limit: -1                    // %: below it the car asks for its cable when it is switched off. 0 = never, -1 = not read yet
        property bool moved: false                // that one was changed
        // what the sliders reach, and where they begin as long as no price is set
        readonly property var scale_: money !== "lei" ? ({kwh: [0.05, 1, 0.35], litre: [1, 2.5, 1.7]}) : ({kwh: [0.3, 4, 1.3], litre: [5, 12, 7.5]})
        readonly property string sign: money === "gbp" ? "£" : money === "eur" ? "\u20ac" : "lei"

        function begin() {                        // what is saved; also after a refusal, so that no price stays here that does not count
            var p = page.garage && page.garage.prices.length ? page.garage.prices[page.garage.prices.length - 1] : null
            if (changed) return
            kwh = p ? p.kwh : 0; litre = p ? p.litre : 0; lost = p ? p.lost : 12
            if (p) money = p.money === "£" ? "gbp" : p.money === "\u20ac" ? "eur" : "lei"
        }
        function change(what, value) { tab[what] = value; changed = true; said = ""; wait.restart() }
        function currency(to) {
            if (to === money) return
            if (to === "gbp" || money === "gbp") {
                kwh = litre = 0
                change("money", to)
                said = "Set your local prices."
                return
            }
            // The other currency: about five lei for one euro, so that the sliders are near the right place. The real price is the owner's to set.
            var k = to === "eur" ? 0.2 : 5
            var near = function(x, step) { return x ? Math.round(x * k / step) * step : 0 }
            money = to
            kwh = Math.max(kwh ? scale_.kwh[0] : 0, Math.min(scale_.kwh[1], near(kwh, 0.01)))
            litre = Math.max(litre ? scale_.litre[0] : 0, Math.min(scale_.litre[1], near(litre, 0.01)))
            change("money", to)
            if (kwh || litre) said = "The prices are only converted roughly. Please set them."
        }
        function wish() { return "price " + (page.has.battery ? kwh.toFixed(2) : "0") + " " + (page.has.engine ? litre.toFixed(2) : "0") + " " + Math.round(lost) + " " + money }
        function save() {
            if (!changed || !(kwh || litre)) { changed = false; return }
            if (page.reader.asking !== "") { wait.restart(); return }
            changed = false
            page.reader.ask(wish(), 10, function(ok, text) { tab.good = ok; tab.said = text; page.garage.readPrices() })
        }
        function record(on) {
            if (page.reader.asking !== "") return
            page.reader.ask("record " + (on ? "on" : "off"), 10, function(ok, text) { tab.good = ok; tab.said = text })
        }
        // what the tile opens first: the start page, the page Live, or a design that was chosen on the page "Designs"
        readonly property string first: page.garage ? page.garage.first : ""
        readonly property var firsts: {               // only what is there to open: a hidden page is not offered
            var list = [{label: "START PAGE", name: ""}]
            if (page.garage && page.garage.shows("live")) list.push({label: "LIVE", name: "live"})
            if (first && first !== "live" && page.garage && page.garage.part("designs")) list.push({label: first.toUpperCase(), name: first})
            return list
        }
        readonly property int chosenFirst: { for (var i = 0; i < firsts.length; i++) if (firsts[i].name === first) return i; return 0 }
        // on | off for a page or a screen (key: its name in Parts.js)
        function showPart(key, on) {
            if (page.reader.asking !== "") return
            var app = key.split(".")[0]
            if (!on && key !== app && P.screens(app, page.garage.partsHas, page.garage.conf, page.garage.kept).length < 2) { good = false; said = "The last screen stays. Switch the whole page off instead."; return }
            page.reader.ask("show " + key + " " + (on ? "on" : "off"), 10, function(ok, text) { tab.good = ok; tab.said = text; if (ok && page && page.garage) page.garage.readKept() })
        }
        function opens(name) {
            if (page.reader.asking !== "") return
            page.reader.ask("design " + name, 10, function(ok, text) { tab.good = ok; tab.said = text; if (ok) page.garage.first = name === "none" ? "" : name })
        }
        function units(to) {
            if (page.reader.asking !== "") return
            page.reader.ask("units " + to, 10, function(ok, text) { tab.good = ok; tab.said = text; if (ok) page.garage.measure(to) })
        }
        function remind(x) { limit = x; moved = true; said = ""; later.restart() }
        function plug() { return "plug " + (limit ? limit : "off") }
        function saveLimit() {
            if (!moved) return
            if (page.reader.asking !== "") { later.restart(); return }
            moved = false
            page.reader.ask(plug(), 10, function(ok, text) { tab.good = ok; tab.said = text; if (!ok) tab.readLimit() })
        }
        function readLimit() {
            page.reader.read("/opt/garage/data/settings.txt", function(text) {
                if (!page || tab.moved) return
                var line = text.match(/(?:^|\n)plug=(\w+)/)
                tab.limit = !line ? 35 : line[1] === "off" ? 0 : Number(line[1]) >= 0 && Number(line[1]) <= 99 ? Number(line[1]) : 35              // as the recorder reads it
            })
        }
    }
    Timer { id: wait; interval: 1500; onTriggered: tab.save() }
    Timer { id: later; interval: 1500; onTriggered: tab.saveLimit() }
    Component.onDestruction: if (reader) {
        if (tab.changed && (tab.kwh || tab.litre)) reader.write("/tmp/garage/request", Date.now() + " " + tab.wish() + " end\n")
        else if (tab.moved) reader.write("/tmp/garage/request", Date.now() + " " + tab.plug() + " end\n")
    }
    onReaderChanged: if (reader) tab.readLimit()

    TabView {
        id: tabs
        anchors.fill: parent
        buttonAreaVisible: false
        initialIndex: 0
        onCurrentIndexChanged: { if (wait.running) { wait.stop(); tab.save() } if (later.running) { later.stop(); tab.saveLimit() } }
        tabs: [
            Tab { name: "Prices"; showTabButton: page.has.known; unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: prices },
            Tab { name: "Garage"; unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: own },
            Tab { name: "Pages"; unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: parts },
            Tab { name: "Config"; unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: ConfigTab { page_: page } },
            Tab { name: "Car Config"; unloadContentWhenHidden: true; asynchronousLoading: false; enableTransitions: false; contentComponent: CarTab { page_: page } }
        ]
    }
    onHasChanged: if (garage && !has.known) tabs.switchToTab(1)          // without a known car there is nothing to have a price

    Component { id: prices; Item {
        Column {
            x: 25 * u; width: parent.width - 50 * u
            SettingsLine {
                visible: page.has.battery
                u: page.u; name: "Electricity"; note: tab.sign + " for one kWh, as on your bill"
                Stepper {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 700 * u; u: page.u
                    from: tab.scale_.kwh[0]; to: tab.scale_.kwh[1]; step: 0.01; digits: 2
                    known: tab.kwh > 0; value: tab.kwh || tab.scale_.kwh[2]
                    onMoved: tab.change("kwh", value)
                }
            }
            SettingsLine {
                visible: page.has.engine
                u: page.u; name: page.has.fuel; note: tab.sign + " for one litre"
                Stepper {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 700 * u; u: page.u
                    from: tab.scale_.litre[0]; to: tab.scale_.litre[1]; step: 0.01; digits: 2
                    known: tab.litre > 0; value: tab.litre || tab.scale_.litre[2]
                    onMoved: tab.change("litre", value)
                }
            }
            SettingsLine {
                visible: page.has.battery
                u: page.u; name: "Lost while charging"; note: "share that does not reach the battery"
                Stepper {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 700 * u; u: page.u
                    from: 0; to: 25; step: 1; unit: "%"
                    value: tab.lost
                    onMoved: tab.change("lost", value)
                }
            }
            SettingsLine {
                visible: page.has.known
                u: page.u; name: "Currency"
                Choice { anchors { right: parent.right; verticalCenter: parent.verticalCenter } u: page.u; names: ["EUR", "LEI", "GBP"]; chosen: ["eur", "lei", "gbp"].indexOf(tab.money); onPicked: tab.currency(["eur", "lei", "gbp"][number]) }
            }
        }
        Text1 {
            x: 25 * u; y: (11 + 108 * (1 + (page.has.battery ? 2 : 0) + (page.has.engine ? 1 : 0))) * u; width: parent.width - 50 * u
            size: 27 * u
            elide: Text.ElideRight
            color: tab.said && !tab.good ? Style.ambiance.color_orange : Style.ambiance.color_info
            text: tab.said ? tab.said : "New prices count from today on. Older drives keep the price they were made with."
        }
    } }
    Component { id: own; Item {
        Column {
            x: 25 * u; width: parent.width - 50 * u
            SettingsLine {
                visible: page.has.battery
                u: page.u; name: "Remind me to plug in"; note: "at switch-off. Seen in Garage and designs"
                Stepper {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 700 * u; u: page.u
                    from: 0; to: 80; step: 5; unit: "%"; zero: "OFF"
                    known: tab.limit >= 0; value: Math.max(0, tab.limit)
                    onMoved: if (tab.limit >= 0) tab.remind(value)
                }
            }
            SettingsLine {
                visible: page.has.known
                u: page.u; name: "Garage opens with"; note: "what you see first"
                Choice {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    u: page.u; wide: 210 * u; names: tab.firsts.map(function(x) { return x.label })
                    chosen: tab.chosenFirst
                    onPicked: { var to = tab.firsts[number].name; if (to === "" || to === "live") tab.opens(to || "none") }
                }
            }
            SettingsLine {
                visible: page.has.known
                u: page.u; name: "Units"; note: !page.garage || page.garage.chosen !== "car" ? "UK: miles, mph and MPG or mi/kWh" : page.garage.heard === "" ? "the car has not said its own yet" : "as in the car's menu, now " + (page.garage.heard === "uk" ? "miles" : "km")
                Choice {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    u: page.u; wide: 160 * u; names: ["CAR", "METRIC", "UK"]
                    chosen: !page.garage ? -1 : ["car", "metric", "uk"].indexOf(page.garage.chosen)
                    onPicked: tab.units(["car", "metric", "uk"][number])
                }
            }
            SettingsLine {
                u: page.u; name: "Record drives"; note: "for the pages \u201cDrives\u201d. Kept on the NAC only"
                Choice {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    u: page.u; names: ["OFF", "ON"]
                    chosen: !page.reader || page.reader.live.record === undefined ? -1 : page.reader.live.record
                    onPicked: tab.record(number === 1)
                }
            }
        }
        Text1 {
            x: 25 * u; y: (11 + 108 * (1 + (page.has.battery ? 1 : 0) + (page.has.known ? 2 : 0))) * u; width: parent.width - 50 * u
            size: 27 * u
            elide: Text.ElideRight
            color: tab.good ? Style.ambiance.color_info : Style.ambiance.color_orange
            text: tab.said
        }
    } }
    Component { id: parts; Item {
        id: sheet
        property string app: ""                   // the page whose screens are listed; "": the pages
        readonly property var list: page.garage ? P.rows(app, page.garage.partsHas, page.garage.conf, page.garage.kept) : []
        readonly property int half: Math.ceil(list.length / 2)         // two columns
        Item {                                    // the way back from the screens of a page
            visible: sheet.app !== ""
            x: 25 * u; width: 420 * u; height: 64 * u
            Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: back.pressed }
            Text1 { anchors.verticalCenter: parent.verticalCenter; size: 34 * u; color: Style.ambiance.color_info; text: sheet.app ? "\u2039 " + P.app(sheet.app).name : "" }
            MouseArea { id: back; objectName: "pages back"; anchors.fill: parent; onClicked: { sheet.app = ""; tab.said = "" } }
        }
        Repeater {
            model: sheet.list.length
            Item {
                id: row
                readonly property var line: sheet.list[index] || ({key: "", name: "", shown: false, more: false})
                x: 25 * page.u + (index < sheet.half ? 0 : sheet.width / 2)
                y: (sheet.app === "" ? 4 : 68) * page.u + (index < sheet.half ? index : index - sheet.half) * 72 * page.u
                width: sheet.width / 2 - 50 * page.u; height: 72 * page.u
                Text1 { anchors.verticalCenter: parent.verticalCenter; width: parent.width - pick.width - 20 * page.u; elide: Text.ElideRight; size: 34 * page.u
                        text: row.line.name + (row.line.more ? "  \u203a" : "") }
                MouseArea { objectName: "screens " + row.line.name; anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: pick.left } enabled: row.line.more; onClicked: { tab.said = ""; sheet.app = row.line.key } }          // the list changes and this row is gone: last
                Choice { id: pick; anchors { right: parent.right; verticalCenter: parent.verticalCenter } u: page.u * 0.82; wide: 100 * page.u; names: ["OFF", "ON"]; chosen: row.line.shown ? 1 : 0; onPicked: tab.showPart(row.line.key, number === 1) }
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
            }
        }
        Text1 {
            x: 25 * u; y: 446 * u; width: parent.width - 50 * u
            size: 27 * u
            elide: Text.ElideRight
            color: tab.said && !tab.good ? Style.ambiance.color_orange : Style.ambiance.color_info
            text: tab.said ? tab.said : "A page that is off still records. About, Mods and Settings are always there."
        }
    } }
    Connections { target: page.garage; ignoreUnknownSignals: true; onPricesChanged: tab.begin() }
    onGarageChanged: tab.begin()
}
