// What lies over Android Auto and CarPlay (mod 29): the battery, as a card, small, or as a panel over the whole side. It lies in the car's right climate band, which mod 03 makes invisible while the phone fills
// the screen. nacu29-corner writes /tmp/nacu29, see corner.c; here it is only drawn. Nothing here takes a touch, and while no phone is there nothing runs.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: corner
    property bool on: false                       // the band is invisible now
    property var it: null                         // what the file says: [there, level, km, temperature, charging, kW, km of this drive, kWh/100 km]
    property int style: 0                         // STYLE in the mod's config: 0 card, 1 the battery only, 2 the panel over the whole side
    readonly property bool there: on && !!it && it[0] === "1"
    readonly property bool about: !!it && it[1].charAt(0) === "~"
    readonly property string level: it ? it[1].replace("~", "") : ""
    readonly property real part: level === "" ? 0 : Math.max(0, Math.min(1, Number(level) / 100))
    onOnChanged: it = null
    Component.onCompleted: {
        var c = new XMLHttpRequest()
        c.onreadystatechange = function() {
            if (c.readyState !== XMLHttpRequest.DONE || !corner) return
            var m = /(?:^|\n)STYLE=([0-9])/.exec(c.responseText || "")
            corner.style = m ? Number(m[1]) : 0
        }
        c.open("GET", Qt.resolvedUrl("config"))
        c.send()
    }
    function look() {
        var r = new XMLHttpRequest()
        r.onreadystatechange = function() {
            if (r.readyState !== XMLHttpRequest.DONE || !corner) return
            var w = (r.responseText || "").split("\n")[0].split(";")
            corner.it = w.length >= 5 ? w : null
        }
        r.open("GET", "file:///tmp/nacu29")
        r.send()
    }
    Timer { interval: 400; repeat: true; running: corner.on; triggeredOnStart: true; onTriggered: corner.look() }

    readonly property color fill: it && it[4] === "1" ? "#7fe08a" : level !== "" && part <= 0.15 ? "#ff9a3d" : "#4fb8ff"
    readonly property string percent: level === "" ? "--" : (about ? "\u2248 " : "") + level + " %"
    function said(i) { return it && it.length > i && it[i] !== "" ? it[i] : "" }
    function temperature() { var t = said(3).replace(/\.0$/, ""); return (t || "--") + " \u00b0C" }

    Rectangle {                                   // 0: the card
        visible: corner.style !== 1 && corner.style !== 2 && y > -140
        x: 22; width: 276; height: 138; radius: 26
        y: corner.there ? 22 : -150
        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        color: "#eb0a0f16"
        Rectangle { x: 26; y: 34; width: 50; height: 27; radius: 5; color: "transparent"; border { width: 2; color: "#d8dee6" } }
        Rectangle { x: 77; y: 41; width: 4; height: 13; radius: 2; color: "#d8dee6" }
        Rectangle { x: 30; y: 38; width: 42 * corner.part; height: 19; radius: 2; color: corner.fill }
        Label { x: 100; y: 47 - height / 2; maximumLineCount: 1; font.pixelSize: 46; color: "white"; text: corner.percent }
        Label { x: 26; y: 100 - height / 2; maximumLineCount: 1; font.pixelSize: 31; color: "#6fdcf5"; text: corner.it ? (corner.it[2] || "--") + " km" : "" }
        Label { x: 250 - width; y: 100 - height / 2; maximumLineCount: 1; font.pixelSize: 31; color: "white"; text: corner.it ? corner.temperature() : "" }
    }
    Rectangle {                                   // 1: the battery only, small
        visible: corner.style === 1 && y > -80
        x: 298 - width; width: small.x + small.width + 24; height: 68; radius: 34
        y: corner.there ? 16 : -90
        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        color: "#eb0a0f16"
        Rectangle { x: 24; y: 22; width: 44; height: 24; radius: 5; color: "transparent"; border { width: 2; color: "#d8dee6" } }
        Rectangle { x: 69; y: 28; width: 4; height: 12; radius: 2; color: "#d8dee6" }
        Rectangle { x: 28; y: 26; width: 36 * corner.part; height: 16; radius: 2; color: corner.fill }
        Label { id: small; x: 88; y: 34 - height / 2; maximumLineCount: 1; font.pixelSize: 38; color: "white"; text: corner.percent }
    }
    Rectangle {                                   // 2: the panel over the whole side
        id: panel
        visible: corner.style === 2 && y > -720
        x: 20; width: 300; height: 720
        y: corner.there ? 0 : -720
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        color: "#eb0a0f16"
        readonly property string kw: corner.said(5)
        Label { x: 28; y: 46 - height / 2; maximumLineCount: 1; font.pixelSize: 24; color: "#9aa4b0"; text: "Battery" }
        Label { x: 28; y: 108 - height / 2; maximumLineCount: 1; font.pixelSize: corner.about ? 62 : 80; color: "white"; text: corner.percent }
        Label { x: 28; y: 176 - height / 2; maximumLineCount: 1; font.pixelSize: 38; color: "#6fdcf5"; text: corner.it ? (corner.it[2] || "--") + " km" : "" }
        Rectangle { x: 28; y: 208; width: 244; height: 12; radius: 6; color: "#2b3138"; Rectangle { width: 244 * corner.part; height: 12; radius: 6; color: corner.fill } }
        Label { x: 28; y: 262 - height / 2; maximumLineCount: 1; font.pixelSize: 24; color: "#9aa4b0"; text: Number(panel.kw.replace("~", "")) < 0 ? "Coming back" : "Using" }
        Label { x: 28; y: 316 - height / 2; maximumLineCount: 1; font.pixelSize: 56; color: "white"; text: panel.kw === "" ? "-- kW" : (panel.kw.charAt(0) === "~" ? "\u2248 " : "") + panel.kw.replace(/[~-]/g, "") + " kW" }
        Column {
            x: 28; y: 388; width: 244
            Repeater {
                model: [["This drive", corner.said(6) ? corner.said(6) + " km" : "--"], ["kWh/100 km", corner.said(7) || "--"], ["Outside", corner.temperature()]]
                Item {
                    width: 244; height: 62
                    Rectangle { width: 244; height: 1; color: "#39414a" }
                    Label { y: 32 - height / 2; maximumLineCount: 1; font.pixelSize: 24; color: "#9aa4b0"; text: modelData[0] }
                    Label { x: 244 - width; y: 32 - height / 2; maximumLineCount: 1; font.pixelSize: 30; color: "white"; text: modelData[1] }
                }
            }
        }
    }
}
