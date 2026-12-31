// Digital 80s: everything glows in green and amber. The power as a hill of bars, the speed in large digits, the battery as a stack.
import QtQuick 2.0
import "../../qml/Format.js" as F
import "../../qml"

Item {
    id: art
    property var stage: null
    readonly property color green: "#3dff9a"
    readonly property color amber: "#ffb02e"
    readonly property color red: "#ff4d3a"
    readonly property color blue: "#5cc8ff"
    Facts { id: f; stage: art.stage }
    Rectangle { anchors.fill: parent; color: "#020605" }
    Board {
        Canvas {                                  // the glass: a fine grid, once
            anchors.fill: parent
            onPaint: {
                var g = getContext("2d"), i
                g.clearRect(0, 0, width, height); g.fillStyle = "rgba(61,255,154,0.035)"
                for (i = 0; i < width; i += 24) g.fillRect(i, 0, 1, height)
                for (i = 0; i < height; i += 24) g.fillRect(0, i, width, 1)
            }
        }
        // ---- the power
        Text1 { x: 60; y: 34; size: 30; color: art.green; text: f.fuel ? "ENGINE" : f.cable ? "CHARGING" : "POWER" }
        Value { id: power; x: 60; base: 152; size: 84; color: f.fuel ? art.green : f.engine ? art.amber : f.wins ? art.blue : art.green; text: f.fuel ? f.rpmText : f.power }
        Value { x: power.x + power.width + 18; base: 152; size: 40; color: art.green; opacity: 0.7; text: f.fuel ? (f.rpm === undefined ? "" : "rpm") : f.powerUnit }
        Text1 { visible: f.fuel; x: 620; y: 34; size: 30; color: art.amber; text: "FUEL NOW" }
        Value { id: flow; visible: f.fuel; x: 620; base: 152; size: 84; color: art.amber; text: f.power }
        Value { visible: f.fuel; x: flow.x + flow.width + 18; base: 152; size: 40; color: art.amber; opacity: 0.7; text: f.powerUnit }
        Repeater {
            model: 40                             // 13 for what comes back, 27 for what is used; of a petrol or diesel car all 40 for the engine's speed
            Rectangle {
                readonly property int k: f.fuel ? index : index - 13
                readonly property bool lit: k < 0 ? f.pull > (-k - 1) / 13 : f.fuel ? f.rev * 40 > k : f.push > k / 27
                x: 60 + index * 26 + (k < 0 || f.fuel ? 0 : 14); width: 19
                height: k < 0 ? 50 + 8 * -k : 50 + (f.fuel ? 5.8 : 8.6) * k; y: 474 - height
                color: k < 0 ? art.blue : f.fuel ? (k > 34 ? art.red : k > 25 ? art.amber : art.green) : f.engine ? art.amber : k > 21 ? art.red : k > 14 ? art.amber : art.green
                opacity: lit ? 1 : 0.11
            }
        }
        Rectangle { x: 60; y: 482; width: 1053; height: 3; color: art.green; opacity: 0.5 }
        Text1 { x: 60; y: 492; size: 26; color: art.blue; text: f.fuel ? "0" : f.cable ? "INTO THE BATTERY" : "WON BACK" }
        Text1 { visible: !f.fuel; x: 400; y: 492; size: 26; color: art.green; text: "0" }
        Text1 { x: 1113 - width; y: 492; size: 26; color: art.green; text: f.fuel ? f.revs + "000 rpm" : f.most + " " + f.scaleUnit }

        // ---- speed, or at a cable the battery
        Digits { anchors { right: unit.left; rightMargin: 24 } y: 84; size: 236; cells: 3; lit: art.green; ghost: 0.06; text: f.cable ? (f.soc === undefined ? "--" : String(Math.round(f.soc))) : f.known ? String(f.speed) : "--" }
        Text1 { id: unit; x: 1650; y: 278; width: 100; size: 40; color: art.green; opacity: 0.8; text: f.cable ? "%" : F.label("km/h") }
        Text1 { x: 1190; y: 34; size: 30; color: art.green; text: f.cable ? "BATTERY" : "SPEED" }

        // ---- battery: ten blocks
        Text1 { x: 1772; y: 34; size: 30; color: art.green; text: f.socText + (f.socUnit ? " %" : "") }
        Repeater {
            model: 10
            Rectangle {
                x: 1772; y: 84 + index * 39; width: 88; height: 32
                readonly property int k: 9 - index
                color: f.charging ? art.blue : k < 2 ? art.red : k < 4 ? art.amber : art.green
                opacity: f.part * 10 > k + 0.04 ? 1 : 0.11
            }
        }
        // ---- range and what there is to say
        Text1 { x: 1190; y: 372; size: 30; color: art.green; text: "RANGE" }
        Digits { x: 1310; y: 364; size: 104; cells: 3; lit: art.amber; ghost: 0.06; text: f.range === undefined ? "--" : String(Math.round(f.range)) }
        Text1 { x: 1536; y: 424; size: 34; color: art.amber; opacity: 0.8; text: F.label("km") }
        Text1 { x: 1190; y: 492; width: 670; elide: Text.ElideRight; size: 28; color: f.loud ? art.blue : art.green; text: f.say }

        // ---- the row of windows
        Row {
            x: 60; y: 552; spacing: 18
            Repeater {
                model: f.list.length
                Rectangle {
                    width: (1800 - 18 * (f.list.length - 1)) / f.list.length; height: 104
                    color: "transparent"; border { width: 2; color: "#1c7a4b" }
                    Text1 { x: 16; y: 10; size: 24; color: art.green; opacity: 0.75; font.capitalization: Font.AllUppercase; text: f.list[index] ? f.list[index][0] : "" }
                    Value { x: 16; base: 86; size: 40; color: art.green; text: f.list[index] ? f.list[index][1] : "" }
                }
            }
        }
        Text1 { x: 60; y: 674; size: 30; color: art.green; text: f.clock + "    " + f.air + (f.mode ? "    " + f.mode : "") }
        Text1 { anchors { right: parent.right; rightMargin: 60 } y: 674; width: Math.min(implicitWidth, 700); elide: Text.ElideRight; size: 30; color: art.green; opacity: 0.75; text: f.song }
    }
}
