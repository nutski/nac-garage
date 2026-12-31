// The course of this drive for a page that draws it (Hills.qml): the last minutes second by second, and before that a column for each minute.
// Once a minute the recorder is asked for both of its files; the page says so with its own "want". In between the seconds are added here.
import QtQuick 2.0
import "Near.js" as Near
import "Format.js" as F

Item {
    id: course
    property var reader: null
    property bool on: false                       // the page is seen
    readonly property var live: reader ? reader.live : ({})
    readonly property bool kw: !fuel && (live.kw !== undefined || F.counted(live))
    readonly property bool fuel: F.fuelOnly(live)                     // no drive battery: litres an hour
    readonly property int unit: fuel ? 2 : kw ? 1 : 0
    readonly property string unitText: ["%", "kW", "l/h"][unit]
    readonly property bool known: !!reader && reader.on && (fuel ? live.lh !== undefined : kw || live.needle !== undefined)
    property bool columns: true                   // the files are wanted now
    readonly property string want: columns ? "b" : "c"
    property var drive: ({})                      // drive.json
    property var near: Near.empty()
    property int tick: 0                          // counts the seconds that brought something new

    function second() { if (on && known && Near.add(near, live, unit)) tick++ }
    onLiveChanged: second()
    onOnChanged: if (on) columns = true
    Timer { interval: 60000; repeat: true; running: course.on; onTriggered: course.columns = true }
    Timer {                                       // the files are there a second or two after they were asked for
        property int tries: 0
        interval: 1000; repeat: true; running: course.on && course.columns
        onRunningChanged: tries = 0
        onTriggered: {
            var now = ++tries
            course.reader.json("/tmp/garage/drive.json", function(x) {
                if (!course || !course.columns) return
                var there = x && x.secs !== undefined && course.live.drive && Math.abs(x.secs - course.live.drive.secs) < 10
                if (there) {
                    course.drive = x
                    course.reader.json("/tmp/garage/near.json", function(y) {
                        if (!course) return
                        var all = Near.of(y, course.unit)
                        if (all.t.length) course.near = all
                    })
                }
                if (there || now >= 8) course.columns = false
            })
        }
    }
}
