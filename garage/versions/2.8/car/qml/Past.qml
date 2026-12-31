// What the pages work out from the kept drives (Trips.js). The files are read once, month by month with a pause between them, so that the pages stay quick.
import QtQuick 2.0
import "Format.js" as F
import "Trips.js" as T
import "Reach.js" as R

Item {
    id: past
    property var reader: null
    property var has: null
    property var drives: []                       // of the last months (Trips.js, READ), the newest first
    property var charges: []                      // the times at the cable, the newest first
    property var keys: []                         // months still to be read
    property var now: new Date()
    property bool ready: false
    readonly property var live: reader ? reader.live : ({})
    readonly property bool battery: !!has && has.battery
    readonly property bool wanted: !!has && has.known
    readonly property real start: has && has.reach ? has.reach : 0
    property var habit                            // Reach.js: what the kept drives say of your way of driving, and
    property var look                             // how far the battery goes on each kind of road. Only for the car whose numbers are known
    property var cruise                           // the speed that is being kept (Reach.js)
    readonly property var slower: R.slower(look, cruise ? cruise.at : undefined)           // ... and what 10 km/h less would give
    readonly property string cost: R.slowerText(slower)
    readonly property var pace: start ? (look && look.one ? {one: look.one} : undefined) : battery ? T.pace(drives) : undefined          // km with 1 % of the battery
    readonly property var reach: start ? (look ? [look.from, look.to] : undefined) : T.reach(pace, live.soc)              // from .. to
    readonly property var seasons: battery && ready && !start ? T.seasons(drives, [-10, 0, 10, 20, 30]) : []
    property real from: 0                         // recording was switched on again then: what was driven before that, nobody knows
    readonly property bool recorded: live.record !== 0
    readonly property var whole: ready && recorded ? drives.filter(function(d) { return d.start >= past.from }) : []         // without a hole up to now
    readonly property var kept: !!has && has.both ? T.petrolFree(whole, now) : undefined
    readonly property var free: T.freeNow(kept, live)                                      // days without petrol
    readonly property var since: !battery ? undefined : T.sinceLast(whole, live, now)                              // what came into the battery since the last drive
    readonly property real one: !battery ? 0 : has.both ? has.percent : T.onePercent(drives, has.percent)             // kWh in 1 % of the battery. The 508's is from its battery's own computer (Diagbox): what goes in is a little more than what comes out while driving

    function begin() {
        if (!reader || !wanted) return
        drives = []; ready = false; now = new Date()
        reader.read("/opt/garage/data/settings.txt", function(text) { if (!past) return; var m = /(?:^|\n)from=(\d+)/.exec(text); past.from = m ? Number(m[1]) : 0 })
        reader.read("/opt/garage/data/charges.csv", function(text) { if (!past) return; past.charges = T.charges(text) })
        reader.read("/opt/garage/data/months.csv", function(text) { if (!past) return; past.keys = F.lastMonths(text, new Date()).slice(0, T.READ); next.restart() })
    }
    onReaderChanged: begin()
    onWantedChanged: begin()
    Timer {
        id: next
        interval: 150
        onTriggered: {
            if (!past.keys.length) { past.ready = true; return }
            var key = past.keys[0]
            past.keys = past.keys.slice(1)
            past.reader.read("/opt/garage/data/drives-" + key + ".csv", function(text) {
                if (!past) return
                past.drives = past.drives.concat(F.drives(text))
                next.restart()
            })
        }
    }
    property real secs: 0
    property real looked: 0
    function lookAgain() {
        if (!start) return
        looked = Date.now()
        if (!habit) habit = R.habits(drives, start, live.climate)
        look = R.look(live, reader ? reader.car : {}, habit)
    }
    onReadyChanged: if (ready) { habit = undefined; lookAgain() }
    onLiveChanged: {                              // a drive has ended, or a day: read again
        if (start) cruise = R.cruise(cruise, live.speed, Date.now() / 1000)
        if (Math.abs(Date.now() - looked) > 2000) lookAgain()                          // every two seconds is enough
        var s = live.drive ? live.drive.secs : 0
        if (ready && (s < secs || new Date().getDate() !== now.getDate())) begin()
        secs = s
    }
}
