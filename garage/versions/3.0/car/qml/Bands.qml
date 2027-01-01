// Hides the car's two climate bands while a design fills the screen (Stage.qml). The bands are windows of their own that lie over every page. Mod 03 (True Fullscreen)
// has taught them to look into one small file four times a second: 1 = hidden, touches go through to the page; 2 = there, with a background of their own; 0 = as always.
// Garage uses the same file and changes nothing in the car's programs. Without mod 03 there is no such file: then nothing is written, and a design stays in the middle.
//
// Mod 03's own watcher writes the file only when it has a reason (Android Auto, CarPlay, the camera). So it is looked at once a second here, and given back as that
// watcher has it: the last line of its log says so. If Garage's program ends without giving it back, the guard does (bands_back in garage.sh).
import QtQuick 2.0

Item {
    id: bands
    property var reader: null
    property bool wide: false                     // a design wants the whole screen now
    property bool over: false                     // ... with the bands lying over it for a moment
    property bool can: false                      // mod 03 is at work, and the file takes what is written
    property bool looked: false                   // whether it can is known
    property bool held: false                     // the bands are as we want them, not as the car wants them
    property int refused: 0
    readonly property string file: "/tmp/nacu-projection"
    readonly property string sign: over ? "2" : "1"

    function look() {
        if (!reader || !wide) return
        reader.read(file, function(text) {
            if (!bands || !bands.wide) return
            bands.judge(text.charAt(0))
            bands.looked = true
        })
    }
    function judge(is) {                          // is: what the file says now
        if (is !== "0" && is !== "1" && is !== "2") { can = false; return }
        if (is === sign) { can = true; refused = 0 }
        else if (++refused > 4) { can = false; return }                                  // written again and again, and it does not stay
        else if (refused === 1) can = true
        held = true
        reader.write("/tmp/garage/bands", sign + " " + Date.now() + "\n")                // first this: then the guard knows it, whatever happens next
        if (is !== sign) reader.write(file, sign + "\n")
    }
    function settle(last) {                       // as mod 03 has them
        if (!reader || held) return
        reader.read(file + ".log", function(log) {
            if (!bands || bands.held) return
            var all = log.match(/ state [012] \(/g)
            bands.reader.write(bands.file, (all ? all[all.length - 1].charAt(7) : "0") + "\n")
            if (last) bands.reader.write("/tmp/garage/bands", "")
        })
    }
    onOverChanged: { refused = 0; if (held) look() }                                     // a new word of our own: the old one in the file is no refusal
    onWideChanged: {
        refused = 0
        if (wide) { again.stop(); look() }
        else if (held) { held = false; settle(false); again.restart() }                  // twice: mod 03 may be writing at this very moment
    }
    Timer { interval: 1000; repeat: true; running: bands.wide; onTriggered: bands.look() }
    Timer { id: again; interval: 1500; onTriggered: bands.settle(true) }
    // closed while it was on the screen: then the bands belong back, or stay away if mod 03 wants that by now (a camera over the whole screen in reverse)
    Component.onDestruction: if (held && reader) { reader.bandsBack(file); reader.write("/tmp/garage/bands", "") }
}
