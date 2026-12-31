// GTI 1984: two square instruments with orange needles, a trip computer with glowing digits between them, and the little lamps of an old dashboard.
import QtQuick 2.0
import "../../qml"

Item {
    id: art
    property var stage: null
    readonly property color red: "#e0241b"
    readonly property color amber: "#ff7a1a"
    readonly property color ink: "#f2efe6"
    readonly property color soft: "#a49f94"
    Facts { id: f; stage: art.stage }
    Rectangle { anchors.fill: parent; color: "#0b0b0c" }
    Board {
        Canvas {                                  // the grain of the plastic, once
            anchors.fill: parent
            onPaint: {
                var g = getContext("2d"), y
                var c = g.createLinearGradient(0, 0, 0, height)
                c.addColorStop(0, "#1d1d1f"); c.addColorStop(0.5, "#121213"); c.addColorStop(1, "#0a0a0b")
                g.fillStyle = c; g.fillRect(0, 0, width, height)
                g.fillStyle = "rgba(255,255,255,0.018)"
                for (y = 0; y < height; y += 4) g.fillRect(0, y, width, 1)
            }
        }
        Rectangle { y: 84; width: parent.width; height: 7; color: art.red }
        Rectangle { y: 97; width: parent.width; height: 2; color: art.red }
        Rectangle { y: 640; width: parent.width; height: 2; color: art.red }
        Rectangle { y: 647; width: parent.width; height: 7; color: art.red }

        Text1 { x: 60; y: 20; size: 44; color: art.ink; text: f.clock }
        Text1 { x: 200; y: 28; size: 32; color: art.soft; text: f.outside }
        Text1 { anchors { right: parent.right; rightMargin: 60 } y: 28; size: 32; color: art.soft; text: f.mode }
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 28; width: Math.min(implicitWidth, 1000); elide: Text.ElideRight; size: 32; color: f.loud ? art.amber : art.soft; text: f.loud ? f.loud : f.song }

        Repeater {                                // the two square instruments
            model: 2
            Item {
                id: square
                readonly property bool left_: index === 0
                x: left_ ? 60 : 1380; y: 128; width: 480; height: 480
                Rectangle { anchors.fill: parent; radius: 46; color: "#050506"; border { width: 5; color: "#36363a" } }
                Rectangle { anchors { fill: parent; margins: 13 } radius: 36; color: "transparent"; border { width: 2; color: art.red } }
                Dial {
                    anchors { fill: parent; margins: 22 }
                    ink: art.ink; hand: art.amber; hub: "#26262a"; wordSize: 32
                    from: -125; to: 125
                    on: square.left_ ? f.dialOn : f.soc !== undefined
                    at: square.left_ ? f.dialAt : f.part
                    parts: square.left_ ? f.dialParts : 10
                    words: square.left_ ? f.dialWords :
                                          [[0, "0"], [0.2, "20"], [0.4, "40"], [0.6, "60"], [0.8, "80"], [1, "100"]]
                    zones: square.left_ ? f.fuel ? [[1 - 1 / f.revs, 1, "#e0241b"]] : [[0, 1 / 3, "#4f8f2a"], [5 / 6, 1, "#e0241b"]] : [[0, 0.15, "#e0241b"]]
                }
                Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 414; size: 26; color: art.soft; text: square.left_ ? (f.fuel ? "ENGINE x 1000" : f.cable ? "CHARGING" : f.powerUnit === "" || f.powerUnit.charAt(0) === f.scaleUnit.charAt(0) ? "POWER " + f.scaleUnit : "DIAL IN " + f.scaleUnit) : f.store.toUpperCase() + " %" }
                Value {
                    anchors.horizontalCenter: parent.horizontalCenter; base: 402; size: 52; color: art.ink
                    text: square.left_ ? f.power + (f.powerUnit ? " " + f.powerUnit : "") : f.socText + (f.socUnit ? " %" : "")
                }
            }
        }

        Rectangle { x: 580; y: 128; width: 760; height: 236; radius: 18; color: "#120804"; border { width: 4; color: "#36363a" } }
        Text1 { x: 612; y: 144; size: 26; color: art.amber; opacity: 0.8; text: f.cable ? "CHARGED TO, %" : "RANGE, KM" }
        Digits { x: 650; y: 190; size: 140; cells: 3; lit: art.amber; ghost: 0.07; text: f.cable ? (f.soc === undefined ? "--" : String(Math.round(f.soc))) : f.range === undefined ? "--" : String(Math.round(f.range)) }
        Column {
            x: 1000; y: 160; spacing: 12
            Repeater {
                model: 3
                Item {
                    readonly property var fact: f.list[index] || ["", ""]
                    width: 310; height: 52
                    Value { base: 38; size: 26; color: art.amber; opacity: 0.8; text: parent.fact[0] }
                    Value { anchors.right: parent.right; base: 38; size: 32; color: art.amber; text: parent.fact[1] }
                }
            }
        }
        Row {                                     // the lamps
            x: 580; y: 392; spacing: 20
            Repeater {
                model: f.fuel ? [["ENGINE", "#7fd43c"], ["COLD", "#5db8ff"], ["SPORT", "#ff9a1a"], ["ICE", "#5db8ff"], ["REFUEL", "#ff3a2a"]] :
                                [["CHARGE", "#7fd43c"], ["WON BACK", "#7fd43c"], ["PETROL", "#ff9a1a"], ["ICE", "#5db8ff"], ["PLUG IN", "#ff3a2a"]]
                Rectangle {
                    readonly property bool lit: (f.fuel ? [f.engine, f.cold, f.live.mode === 1, f.frost, f.low] : [f.charging, f.wins && !f.cable, f.engine, f.frost, f.plug || f.low])[index]
                    width: 136; height: 76; radius: 10
                    color: lit ? modelData[1] : "#17171a"; border { width: 2; color: "#36363a" }
                    Text1 { anchors.centerIn: parent; size: 22; color: parent.lit ? "#0b0b0c" : "#5c5a56"; text: modelData[0] }
                }
            }
        }
        Text1 { x: 580; y: 496; width: 760; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; size: 40; color: art.ink; text: f.cable ? f.until : f.doing }
        Text1 { x: 580; y: 556; width: 760; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; size: 28; color: art.soft; text: f.cable || !f.known ? "" : f.calm }
        Row {
            x: 60; y: 668
            Repeater {
                model: Math.max(0, f.list.length - 3)
                Item { height: 40; width: 1800 / Math.max(1, f.list.length - 3)
                    Value { id: fact_; base: 30; size: 28; color: art.soft; text: f.list[index + 3] ? f.list[index + 3][0] : "" }
                    Value { x: fact_.width + 16; base: 30; size: 28; color: art.ink; text: f.list[index + 3] ? f.list[index + 3][1] : "" }
                }
            }
        }
    }
}
