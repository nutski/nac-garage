// The whole width of the screen for a page of Garage: without the car's two climate bands, and with the page's own window as wide as the screen. For a design (Stage.qml) and a game (Play.qml).
//
// In the car every page is a window of its own, exactly as big as the page's outermost item (UiKit's Screen: 1,280 wide, between the bands), and what reaches beyond it is cut off: so Horizon
// was seen on 28 December 2026. The car's window follows that item. So it is made as wide as the screen while this is wanted and the bands are away, and gets its own place and width back as
// soon as one of these ends.
import QtQuick 2.0
import QtQuick.Window 2.2
import UiKit 1.0

Item {
    id: wide
    objectName: "wide"
    property var reader: null
    property bool shown: false                    // the page is seen, and Garage's guard is at work
    property bool over: false                     // the bands lie over it for a moment
    readonly property bool beside: ScreenInfo.displayCategory === ScreenInfo.WHD                    // only the wide screen has bands beside the pages
    property var frame: null                      // that item
    property var own: null                        // its own place and width, while it has ours
    readonly property var pane: Window.contentItem                     // as big as the window really is (Window.width is newer than the NAC's Qt)
    property real glass: pane ? pane.width : ScreenInfo.width
    property bool stuck: false                    // it did not follow
    readonly property int side: own ? own.x : 0   // this wide is the part under one of the bands
    readonly property bool spread: shown && beside && bands.can && !stuck
    property bool ready: false                    // it is known which width it gets: only then something is drawn, once
    onSpreadChanged: if (spread) take(); else give()
    function take() {
        for (var i = wide.parent; i && !frame; i = i.parent) if (i.objectName === "Screen") frame = i
        if (!frame || own) return
        own = {x: frame.x, width: frame.width}
        frame.x = 0; frame.width = ScreenInfo.width
        follow.looks = 0; follow.restart()
    }
    function give() {
        if (frame && own) { frame.x = own.x; frame.width = own.width }
        own = null
    }
    Timer {                                       // Counted in looks, not in time: while the NAC loads a design everything stands still, the news about the window too
        id: follow
        property int looks: 0
        interval: 400; repeat: true
        onTriggered: if (!wide.own || wide.glass >= ScreenInfo.width) stop(); else if (++looks >= 8) { stop(); wide.stuck = true }
    }
    Connections { target: bands; onLookedChanged: wide.ready = true }
    Timer { interval: 1200; running: !wide.ready; onTriggered: wide.ready = true }
    Component.onCompleted: if (!beside) ready = true
    Component.onDestruction: give()
    Bands { id: bands; reader: wide.reader; wide: wide.shown && wide.beside; over: wide.over }
}
