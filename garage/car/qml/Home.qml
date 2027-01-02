// Garage's start page. Loaded by the tile on the car's Applications page, unloaded on close.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Mods.js" as M
import "Car.js" as Car
import "Trips.js" as T
import "Dates.js" as D
import "Parts.js" as P

Item {
    id: garage
    signal closeRequested()
    property bool shown: true                     // set by the tile's page: false while the car shows another screen
    property var conf: ({})
    property var kept: ({})                       // what the owner chose on the page "Pages" (Parts.js, saved)
    readonly property var has: Car.of(conf)       // what drives this car and what belongs to it; all pages ask here
    property var mods: []
    property var prices: []                       // one entry for each day a price began, see Format.js
    property var question: []                     // changed mods of this start that nobody said yes to yet
    property var news: null                       // what happened since Garage was open the last time (Mods.js), told once
    property string manual: ""                    // why the car could not be read, so that its details are set by hand (helper.sh, detect)
    // what the NAC's own picture plugin calls this car, like R83_PHEV_Perfo: its drawing positions are an object named after it. "" if it cannot be told
    function carName() {
        try { return String(Carline.positioningData.__carlineData).split("(")[0] } catch (e) { return "" }
    }
    Timer {                                       // once, when Garage has been open for a moment: helper.sh sets car, drive and picture by the name
        interval: 4000; running: garage.read
        onTriggered: {
            var name = garage.carName()
            if (/^[PR]\d\d/.test(name) && garage.conf.detect !== "off" && reader.guarded && reader.asking === "") reader.ask("named " + name, 20, function(ok, text) { })
        }
    }
    property string fault: ""                     // a page of Garage that cannot be opened
    property real massageAt: 0
    property string opening: ""                   // the seat whose massage screen was asked for, until there is an answer
    property string unopened: ""                  // why it did not open
    property bool read: false                     // garage.conf was read: only then it is clear which tiles there are
    property string design: ""                    // the design that is on the stage (Stage.qml)
    readonly property string design_: sub.item && sub.item.design !== undefined ? design : ""         // ... while it is there: then it says by itself what there is to say
    property string first: ""                     // the design that opens together with Garage, or "live": the page Live
    readonly property string warning: !reader.guarded ? "Garage's guard is not running. Please restart the NAC." :
                                      !reader.recorder ? "The drive recorder is not running. If it stays like this, restart the NAC." :
                                      reader.full ? "Drives can't be saved at the moment: no room on the NAC." : ""
    readonly property string won: T.wonNews(reader.live)                                   // a long way of slowing down: what came back
    property var papers: []                       // the owner's papers, DATA/papers.txt (Dates.js): read at the start and after every change
    property var day: new Date()                  // for the days a paper still has: looked at again every minute
    property int renew: 0                         // "Renewed" on a reminder: the page Papers opens this one, filled in
    readonly property var odo: reader.live.odo    // km, for the reminders by distance
    readonly property var dueNow: part("papers") && reader.news >= 2 && !(reader.live.speed > 0) ? D.due(papers, day, odo) : []      // never while the car moves
    property bool noted: false                    // "Plug me in" was read
    readonly property bool asks: reader.live.remind !== undefined
    readonly property bool plug: asks && !noted
    onAsksChanged: if (!asks) noted = false       // the next time it is said again
    function part(name) { return P.OWN.indexOf(name) >= 0 ? P.on(name, conf, kept) : conf[name] === "on" }       // parts with a line of their own in garage.conf
    function shows(name) { return P.on(name, conf, kept) }                                                     // every other app (Parts.js)
    readonly property bool torque: reader.live.nm !== undefined                                                // the car has said its engine's torque: only then is there a page "Power"
    readonly property var partsHas: { var h = {}; for (var k in has) h[k] = has[k]; h.torque = torque; return h }
    function screenOn(app, name) { return P.screen(app, name, partsHas, conf, kept) }                           // one screen of an app
    function firstScreen(app) { return P.first(app, partsHas, conf, kept) }
    function readKept(then) { reader.read("/opt/garage/data/settings.txt", function(text) { garage.kept = P.saved(text); F.showHills(part("height")); if (then) then(text) }) }

    Component.onCompleted: {
        reader.read("/opt/garage/garage.conf", function(text) {
            var c = {}
            text.split("\n").forEach(function(line) {
                var w = line.trim().split("=")
                if (w.length === 2 && line[0] !== "#") c[w[0]] = w[1]
            })
            garage.conf = c
            readKept(function(saved) {
                garage.chosen = F.chosen(c, saved)
                garage.listen(function() {
                    garage.read = true
                    readPrices()
                    if (garage.part("papers")) readPapers()
                    begin()
                })
            })
        })
        readMods()
        reader.read("/tmp/garage/ask", function(text) { garage.question = M.asked(text) })
        reader.read("/opt/garage/state/news", function(text) { garage.news = M.news(text) })
        reader.read("/tmp/garage/manual", function(text) { garage.manual = text.trim() })
    }
    property string units: "metric"               // or uk. The tiles below ask for it, to be written anew when it changes; every other page is made anew when it opens
    property string chosen: "car"                 // car, metric or uk: car = as the car's own menu is set
    property string heard: ""                     // that one: metric, uk, or "" if the car never said it
    function measure(choice) { chosen = choice; var to = F.units(chosen, heard, conf); F.configure({units: to}); units = to }
    function listen(then) { reader.read("/opt/garage/data/measure.txt", function(text) { garage.heard = F.heard(text); garage.measure(garage.chosen); if (then) then() }) }
    Timer { interval: 5000; repeat: true; triggeredOnStart: true; running: garage.shown && garage.read && garage.chosen === "car" && sub.status === Loader.Null; onTriggered: garage.listen() }      // only on the start page: another one would show half of it anew
    function readMods() { reader.json("/tmp/garage/mods.json", function(x) { if (x) garage.mods = x }) }
    function readPrices() { reader.read("/opt/garage/data/prices.csv", function(text) { garage.prices = F.prices(text, garage.conf) }) }
    function readPapers() { reader.read("/opt/garage/data/papers.txt", function(text) { garage.papers = D.read(text) }) }
    // A reminder was seen: here at once, then in the file, one wish after the other (only one can be under way).
    function seenPapers(items) {
        var steps = {}, words = []
        items.forEach(function(x) { steps[x.paper.id] = x; words.push("paper seen " + x.paper.id + " " + (x.date || "-") + " " + (x.km || "-")) })
        papers = papers.map(function(p) {
            var x = steps[p.id], c = {}
            if (!x) return p
            for (var k in p) c[k] = p[k]
            if (x.date) c.seen = x.date
            if (x.km) c.seenKm = x.km
            return c
        })
        function send(i) { if (i < words.length) reader.ask(words[i], 10, function() { send(i + 1) }) }
        send(0)
    }

    // The car's own massage screen. helper.sh asks the NAC for it (garage-seat), that also works in a car without i-Cockpit Amplify. If the NAC does not take it, the older way is tried:
    // leave a mark, then open the car's Amplify page, which reads it and goes on to that screen. A car without Amplify stays where it is, and the reason is there to read.
    function massage(seat) {
        if (opening !== "" || Date.now() - massageAt < 5000) return // a second tap would ask a second time
        massageAt = Date.now(); opening = seat; unopened = ""
        if (garage.conf.massage_start === "on") reader.write("/tmp/garage/start-massage", seat + " " + Date.now(), function() { askScreen(seat) })
        else askScreen(seat)
    }
    function askScreen(seat) {
        reader.ask("massage " + seat, 20, function(ok, text) {
            var again = opening === ""            // it was late, and that was said already
            opening = ""
            unopened = ok ? "" : text
            if (!ok && !again) reader.write("/tmp/garage/open-massage", seat + " " + Date.now(), function() { if (nac.item) nac.item.amplify() })
        })
    }
    function open(page) {
        if (page === "energy" || page === "trip") { if (nac.item) nac.item[page]() }
        else sub.source = page + ".qml"
    }
    // The design that was chosen on the page "Designs", or Live as chosen on "Settings", opens by itself. If it did not get as far as its first picture the last time, it does not: then the
    // start page is there.
    function begin() {
        reader.read("/opt/garage/state/design", function(text) {
            var name = text.trim()
            if (name === "live" ? has.known && shows("live") : name && part("designs")) reader.read("/tmp/garage/designs", function(whole) {
                if (name !== "live" && whole.split("\n").indexOf(name) < 0) return       // a damaged one, or one that was taken away, is not in this list
                garage.first = name
                reader.read("/tmp/garage/opening", function(unfinished) {
                    if (unfinished.trim() === "" && !garage.question.length && !garage.news && sub.status === Loader.Null) garage.show(name)
                })
            })
        })
    }
    function show(name) {
        reader.write("/tmp/garage/opening", name + "\n")
        if (name !== "live") design = name
        sub.source = name === "live" ? "Live.qml" : "Stage.qml"
        opened.restart()
    }
    Timer { id: opened; interval: 5000; onTriggered: reader.write("/tmp/garage/opening", "") }
    onCloseRequested: if (opened.running) reader.write("/tmp/garage/opening", "")         // left at once: that was no fault
    function broken(page) {                       // said here, and noted for the laptop's "status"
        sub.source = ""
        fault = page
        reader.write("/tmp/garage/broken", page + "\n")
    }

    Timer { interval: 60000; repeat: true; running: garage.shown; triggeredOnStart: true; onTriggered: garage.day = new Date() }
    // Two minutes behind another screen: close, so that nothing of Garage stays in memory.
    Timer { interval: 120000; running: !garage.shown; onTriggered: garage.closeRequested() }
    Loader { id: nac; source: "Nac.qml" }
    Reader {
        id: reader
        running: garage.shown
        want: sub.item ? sub.item.want : "c"
        every: sub.item ? sub.item.every : 2000
    }

    property alias past: older
    Past { id: older; reader: garage.read ? reader : null; has: garage.has }                  // what the pages work out from the kept drives

    Page {
        anchors.fill: parent
        visible: sub.status !== Loader.Ready
        title: "Garage"
        taken: garage.taken
        note: garage.read && !garage.warning && !garage.won ? garage.has.name : ""
        onBack: garage.closeRequested()

        Grid {
            id: grid
            visible: garage.read
            anchors { fill: parent; topMargin: ScreenInfo.dpiPx(8); bottomMargin: ScreenInfo.dpiPx(8) }
            columns: Math.max(garage.part("designs") || garage.has.known ? 5 : 4, Math.ceil(visibleChildren.length / 2))        // two rows, however many tiles there are
            property int w: width / columns         // whole pixels: otherwise the thin line under an icon may be lost
            property int h: height / 2
            Tile {
                visible: garage.has.known && garage.shows("mycar")
                width: grid.w; height: grid.h; icon: "car"; text: "My car"; onTapped: garage.open("MyCar")
                property string level: garage.has.battery ? F.percent(reader.live) : F.unit(F.value(reader.car, 487), 0, "%")       // of the battery, or of the tank
                property var range: F.value(reader.car, garage.has.battery ? 346 : 755)
                value: garage.units === "" || level === F.NONE ? "" : level + (range === undefined ? "" : " \u00b7 " + F.unit(range, 0, "km"))
            }
            Tile {
                visible: garage.has.known && garage.shows("live")
                width: grid.w; height: grid.h; icon: "live"; text: "Live"; onTapped: garage.show("live")
                readonly property var now: reader.on && (reader.live.kw !== undefined || reader.live.needle !== undefined || F.fuelOnly(reader.live) && reader.live.lh !== undefined) ? F.powerNow(reader.live, garage.has.scale) : null
                value: now ? now.text + " " + now.unit : ""
            }
            Tile {
                visible: garage.has.known && garage.shows("drives")
                width: grid.w; height: grid.h; icon: "drives"; text: "Drives"; onTapped: garage.open("Drives")
                property var drive: reader.live.drive
                value: garage.units === "" ? "" : reader.live.record === 0 ? "not recorded" : !drive || !drive.moved ? (older.free && older.free.days ? T.freeText(older.free) + ", no petrol" : "") : (garage.has.climate ? F.per100(drive) !== undefined : garage.has.both && F.allElectric(drive)) ? F.perText(drive, "kWh/100 km") : garage.has.battery ? (drive.back !== undefined ? F.least(drive, 1) + F.unit(drive.back, 1, "kWh won back") : F.unit(drive.won, 1, "km won back").replace(F.NONE, "")) :
                       drive.litres !== undefined && drive.km > 1 ? F.unit(100 * drive.litres / drive.km, 1, "l/100 km") : ""
            }
            Tile {
                visible: garage.shows("health")
                width: grid.w; height: grid.h; icon: "bolt"; text: "12 V & alerts"; onTapped: garage.open("Health")
                property var volt: F.value(reader.car, 399)
                value: volt === undefined ? "" : F.unit(volt, 1, "V")
            }
            Tile {
                visible: garage.part("papers")
                width: grid.w; height: grid.h; icon: "papers"; text: "Papers"; onTapped: garage.open("Papers")
                readonly property var soon: D.next(garage.papers, garage.day, garage.odo)
                value: soon.text; warn: soon.orange
            }
            Tile {
                width: grid.w; height: grid.h; icon: "mods"; text: "Mods"; onTapped: garage.open("Mods")
                value: garage.mods.length ? M.running(garage.mods) + " on" : ""
            }
            Tile { width: grid.w; height: grid.h; visible: garage.part("designs") && garage.has.known; icon: "designs"; text: "Designs"; value: garage.first && garage.first !== "live" ? garage.first.charAt(0).toUpperCase() + garage.first.slice(1) : ""; onTapped: garage.open("Designs") }
            Tile { width: grid.w; height: grid.h; visible: garage.has.massage && garage.has.seats !== "passenger" && garage.shows("massage"); icon: "seat_left"; text: "Massage"; value: garage.opening === "driver" ? "opening\u2026" : "driver"; onTapped: garage.massage("driver") }
            Tile { width: grid.w; height: grid.h; visible: garage.has.massage && garage.has.seats !== "driver" && garage.shows("massage"); icon: "seat_right"; text: "Massage"; value: garage.opening === "passenger" ? "opening\u2026" : "passenger"; onTapped: garage.massage("passenger") }
            Tile { width: grid.w; height: grid.h; icon: "garage"; text: "About"; onTapped: garage.open("About") }
            Tile { width: grid.w; height: grid.h; icon: "settings"; text: "Settings"; onTapped: garage.open("Settings") }
            Tile { width: grid.w; height: grid.h; visible: garage.part("sport"); icon: "sport"; text: "Sport"; onTapped: garage.open("Sport") }
            Tile { width: grid.w; height: grid.h; visible: garage.part("break"); icon: "break"; text: "Break"; onTapped: garage.open("Break") }
            // the car's own screens; beside the two massage tiles there is no room for them, they stay within reach on the page "My car". The electric car's trip computer has nothing to add (the page "Trips" has its numbers), so there is no way to it
            Tile { width: grid.w; height: grid.h; visible: garage.has.battery && garage.shows("energy") && !(garage.has.massage && garage.shows("massage")); icon: "image://ambiance/PP_secondary/Hybride"; text: "Energy"; onTapped: garage.open("energy") }
            Tile { width: grid.w; height: grid.h; visible: !garage.has.climate && garage.shows("trip") && !(garage.has.massage && garage.shows("massage") && garage.part("sport")); icon: "image://ambiance/PP_secondary/ODB"; text: "Trip computer"; onTapped: garage.open("trip") }
        }
        Text1 {                                   // the safe way when nobody knows what drives this car
            visible: garage.read && !garage.has.known
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: ScreenInfo.dpiPx(10) }
            size: ScreenInfo.dpiPx(17)
            color: Style.ambiance.color_orange
            text: "Garage does not know what drives this car. My car and Drives stay away; drives are kept all the same."
        }
        Sheet {                                   // after a restart with a change: is it good?
            id: keep
            property bool done: false
            visible: garage.question.length > 0
            title: done ? "Done" : garage.question.length > 1 ? "Keep these changes?" : "Keep this change?"
            text: done ? said : garage.question.join("\n") + "\nIt counts since this start of the NAC. Without an answer everything is as before from the next start on."
            buttons: done ? ["Close"] : ["Keep", "Take back", "Later"]
            property string said
            onChosen: {
                if (done || number === 2) { garage.question = []; return }
                busy = true; warning = ""
                reader.ask(number ? "undo" : "keep", number ? 130 : 15, function(ok, text) {
                    keep.busy = false
                    if (!ok) keep.warning = text
                    else if (number === 0) garage.question = []
                    else { keep.said = text; keep.done = true; garage.readMods() }
                })
            }
        }
        Sheet {                                   // what happened while nobody looked
            visible: garage.news !== null && garage.question.length === 0
            title: garage.news ? garage.news.title : ""
            text: garage.news ? garage.news.text : ""
            buttons: garage.news && garage.news.mods ? ["Mods", "Close"] : ["Close"]
            onChosen: {
                var mods = garage.news.mods && number === 0
                garage.news = null
                reader.write("/tmp/garage/request", Date.now() + " told end\n")        // nobody waits for the answer: if it is lost, it is told once more
                if (mods) garage.open("Mods")
            }
        }
        Sheet {                                   // the car could not be read: its details are the owner's to set. Not with Detect the car: OFF
            visible: garage.manual !== "" && garage.conf.detect !== "off" && garage.news === null && !garage.question.length && garage.fault === ""
            title: "Set your car's details"
            text: garage.manual + " Check the car, massage and rear motor in Settings, Config. Detect the car: OFF there stops this message."
            buttons: ["Settings", "Close"]
            onChosen: {
                garage.manual = ""
                if (number === 0) garage.open("Settings")
            }
        }
        Sheet {
            visible: garage.fault !== ""
            title: "This page can't be opened"
            text: "The rest of Garage works. Installing Garage again brings the page back."
            buttons: ["Close"]
            onChosen: garage.fault = ""
        }
        Sheet {
            visible: garage.unopened !== "" && garage.fault === ""
            title: "The massage screen did not open"
            text: garage.unopened
            buttons: ["Close"]
            onChosen: garage.unopened = ""
        }
    }

    Loader {
        id: sub
        anchors.fill: parent
        onStatusChanged: if (status === Loader.Error) garage.broken(String(source).replace(/^.*\//, ""))
        onLoaded: { item.garage = garage; item.reader = reader }
    }
    Connections { target: sub.item; ignoreUnknownSignals: true; onBack: sub.source = "" }
    // in the header, over whichever page is open: the battery, and what there is to say
    readonly property real taken: (battery.visible ? battery.width + ScreenInfo.dpiPx(24) : 0) + (chill.visible ? chill.width + ScreenInfo.dpiPx(24) : 0)
    Level {
        id: battery
        objectName: "battery level"
        anchors { right: parent.right; rightMargin: Style.ambiance.global_margin_4 }
        height: Style.ambiance.fcb_header_height
        visible: garage.read && garage.has.battery && garage.design_ === "" && !(sub.item && sub.item.level === true)
        live: reader.live
        range: reader.live.range !== undefined ? reader.live.range : F.value(reader.car, 346)        // car.json is not read on every page
    }
    Cold {                                        // the engine is still cold: beside the battery, or alone in a car without one
        id: chill
        objectName: "engine cold"
        anchors { right: battery.visible ? battery.left : parent.right; rightMargin: battery.visible ? ScreenInfo.dpiPx(24) : Style.ambiance.global_margin_4 }
        y: Math.round((Style.ambiance.fcb_header_height - height) / 2)
        visible: on && garage.read && garage.design_ === "" && !(sub.item && sub.item.cold === true)
        live: reader.live
    }
    Text1 {
        anchors { right: parent.right; rightMargin: Style.ambiance.global_margin_4 + garage.taken }
        height: Style.ambiance.fcb_header_height
        width: parent.width * 0.42                // the longest title, "12 V & alerts", needs the rest
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
        size: ScreenInfo.dpiPx(18)
        color: garage.warning ? Style.ambiance.color_orange : Style.ambiance.color_charge
        text: garage.warning ? garage.warning : garage.won ? "Won back in one go: " + garage.won : ""
        visible: text !== "" && garage.design_ === ""
    }
    Sheet {                                       // what is due of the papers, once for each step (Dates.js). After "Keep this change?" and the news, over any page and design
        id: remind
        visible: garage.dueNow.length > 0 && !garage.question.length && garage.news === null && !(sub.item && (sub.item.papers === true || sub.item.playing === true))
        anchors.topMargin: Style.ambiance.fcb_header_height
        title: "Reminder"
        text: garage.dueNow.slice(0, 5).map(function(x) { return D.sentence(x, garage.day, garage.odo) }).join("\n") + (garage.dueNow.length > 5 ? "\n\u2026 and " + (garage.dueNow.length - 5) + " more" : "")
        buttons: garage.dueNow.length !== 1 ? ["OK", "Show"] : ["OK", garage.dueNow[0].paper.kind === "other" ? "Done" : "Renewed"]
        onChosen: {
            var items = garage.dueNow
            garage.seenPapers(items)
            if (number === 0) return
            if (items.length === 1) garage.renew = items[0].paper.id
            garage.open("Papers")
        }
    }
    Sheet {                                       // switched off with less in the battery than the owner's limit, and no cable in: the recorder decides it (reader/moments.h)
        visible: garage.plug && garage.design_ === "" && !remind.visible
        anchors.topMargin: Style.ambiance.fcb_header_height
        title: "Plug me in"
        text: "Battery " + F.unit(reader.live.soc, 0, "%") + (F.value(reader.car, 346) === undefined ? "" : ", enough for " + F.unit(F.value(reader.car, 346), 0, "km")) + ".\nYou get this below " + reader.live.remind + " %, see Settings."
        buttons: ["OK"]
        onChosen: garage.noted = true
    }
}
