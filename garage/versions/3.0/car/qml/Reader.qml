// Reads the small files of Garage's reader (garaged) while a page is open, tells it so, and hands a page's wishes to the helper.
import QtQuick 2.0

Item {
    id: reader
    property bool running: true                   // false while the car shows another screen
    property string want: "l"                     // l = live values, c = also every value of the car, d = also this drive minute by minute, b = both (the page reads the drive itself), s = sport
    property int every: 1000                      // ms between two looks
    property var live: ({})
    property var car: ({})
    property var drive: ({})
    property var sport: ({})
    property bool on: false                       // the reader runs and the car sends
    property bool looked: false                   // a first answer (or none) is there
    property real changed: 0                      // when the values last had a new time
    property real stamp: -1                       // that time
    property real since: Date.now()               // when this page was shown
    property int news: 0                          // how many new times came since then. The first may still be from before (the recorder writes nothing while no page is open), the second is from now
    property bool recorder: true                  // the recorder answers: it writes at least once a second while a page is open, also when the car sleeps
    readonly property bool full: live.data === 0  // the recorder can't save
    readonly property string silent: !looked ? "" : recorder ? "Waiting for the car" : "No values"
    property bool guarded: true                   // Garage's guard is at work: it writes the time every 2 s
    property string beat: ""
    property real beatAt: Date.now()
    property int turn: 0
    property string asking: ""                    // number of the wish that is under way
    property var answered: null
    property real patience: 0
    property bool late: false                     // the patience is over, but the answer may still come

    function read(path, done) {                   // done(text), text is "" when there is no such file
        var r = new XMLHttpRequest()
        r.onreadystatechange = function() { if (r.readyState === XMLHttpRequest.DONE) done(r.responseText || "") }
        r.open("GET", "file://" + path)
        r.send()
    }
    function write(path, text, done) {
        var r = new XMLHttpRequest()
        r.onreadystatechange = function() { if (r.readyState === XMLHttpRequest.DONE && done) done() }
        r.open("PUT", "file://" + path)
        r.send(text)
    }
    function json(path, done) {                   // done(object), or done(undefined)
        read(path, function(text) {
            var x
            try { x = JSON.parse(text) } catch (e) { }
            done(x)
        })
    }

    // A page can start no program on the NAC. It writes one line, garage.sh sees it within 2 s and starts helper.sh, which
    // checks it, does it and answers. done(true or false, text for the screen); secs: how long an answer may take.
    function ask(words, secs, done) {
        if (asking !== "") { done(false, "The last change is still being made."); return }
        asking = String(Date.now()); answered = done; patience = Date.now() + secs * 1000; late = false
        write("/tmp/garage/request", asking + " " + words + " end\n")
    }
    function tell(ok, text) { try { if (answered) answered(ok, text) } catch (e) { } }      // the page that asked may be closed by now
    function answer(ok, text) { asking = ""; tell(ok, text); if (asking === "") answered = null }
    Timer {
        interval: reader.late ? 3000 : 500; repeat: true; running: reader.asking !== ""
        onTriggered: reader.json("/tmp/garage/answer.json", function(x) {
            if (reader.asking === "") return
            if (x && x.id === reader.asking) reader.answer(x.ok === 1, x.text)
            else if (!reader.guarded) reader.answer(false, "Garage's guard is not running. Please restart the NAC.")
            else if (!reader.late && Date.now() > reader.patience) { reader.late = true; reader.tell(false, "No answer yet. This page will show it when the change has been made.") }
            else if (Date.now() > reader.patience + 600000) { reader.asking = ""; reader.answered = null }
        })
    }

    function fresh(x) {                           // a file with live values came (or not)
        var now = Date.now()
        if (x && x.t !== reader.stamp) { reader.stamp = x.t; reader.changed = now; reader.news++ }
        reader.on = !!x && x.on === 1 && now - reader.changed < 5000
        reader.recorder = now - Math.max(reader.changed, reader.since) < 10000
        reader.looked = true
    }
    function look() {
        if (want === "s") { json("/tmp/garage/sport.json", function(x) { if (reader.want !== "s") return; if (x) reader.sport = x; reader.fresh(x) }); return }
        json("/tmp/garage/live.json", function(x) { if (x && x.t !== reader.stamp) reader.live = x; reader.fresh(x) })
        if (want === "c" || want === "b") json("/tmp/garage/car.json", function(x) { if (x) reader.car = x.v })
        if (want === "d" && (turn++ % Math.max(1, Math.round(5000 / every)) === 0 || drive.secs === undefined)) json("/tmp/garage/drive.json", function(x) { if (x) reader.drive = x })
    }
    function bandsBack(file) {                    // the climate bands as mod 03 wants them, for a page that is closed at this moment (Bands.qml): only what runs here gets its answer
        write(file, "0\n")
        read(file + ".log", function(log) {
            var all = log.match(/ state [012] \(/g), last = all ? all[all.length - 1].charAt(7) : "0"
            if (last !== "0") write(file, last + "\n")
        })
    }
    function here() { write("/tmp/garage/watch", want + " " + Date.now()) }
    function away() { write("/tmp/garage/watch", "x " + Date.now()) }       // the reader stops writing within a second
    onWantChanged: { turn = 0; if (running) here() }
    onRunningChanged: if (running) { since = Date.now(); news = 0 } else away()
    function pulse() {
        read("/tmp/garage/alive", function(text) {
            var now = Date.now()
            if (text !== "" && text !== reader.beat) { reader.beat = text; reader.beatAt = now }
            reader.guarded = now - reader.beatAt < 12000
        })
    }
    Component.onDestruction: if (running) away()

    Timer { interval: reader.every; repeat: true; running: reader.running; triggeredOnStart: true; onTriggered: reader.look() }
    Timer { interval: 5000; repeat: true; running: reader.running; triggeredOnStart: true; onTriggered: { reader.here(); reader.pulse() } }
}
