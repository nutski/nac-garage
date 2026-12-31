// Claws: light at both sides, numbers in the middle. Left the power (green: it comes back), right the battery.
import QtQuick 2.0
import "../../qml/Format.js" as F
import "../../qml"

Item {
    id: art
    property var stage: null
    readonly property color cyan: "#65e6fc"
    readonly property color green: "#a4dc1e"
    readonly property color orange: "#ff8126"
    readonly property color soft: "#8398ae"
    Facts { id: f; stage: art.stage }
    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#05080d" } GradientStop { position: 0.7; color: "#0a121c" } GradientStop { position: 1; color: "#020305" } } }
    Board {
        Claws { x: 40; y: 90; part: Math.max(f.push, f.pull); light: f.wins ? art.green : f.engine ? art.orange : art.cyan }
        Claws { x: 1320; y: 90; mirrored: true; part: f.part; light: f.low ? art.orange : f.charging ? art.green : art.cyan }

        Text1 { x: 60; y: 26; size: 46; text: f.clock }
        Text1 { x: 205; y: 36; size: 32; color: art.soft; text: f.air }
        Text1 { anchors { right: parent.right; rightMargin: 60 } y: 36; size: 32; color: art.soft; text: f.mode }
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 36; width: Math.min(implicitWidth, 900); elide: Text.ElideRight; size: 32; color: art.soft; text: f.song }

        Item {
            x: 620; y: 130; width: 680; height: 420
            Big { x: 0; y: 0; size: 124; small: 42; value: f.power; unit: f.powerUnit }
            Text1 { x: 0; y: 158; width: 330; elide: Text.ElideRight; size: 30; color: art.soft; text: f.doing }
            Big { anchors.right: parent.right; y: 0; width: implicitWidth; size: 124; small: 42; value: f.socText; unit: f.socUnit }
            Text1 { anchors.right: parent.right; y: 158; size: 30; color: art.soft; text: f.range === undefined ? "" : f.rangeText + " " + F.label("km") }
            Rectangle { y: 218; width: parent.width; height: 2; color: "#24384c" }
            Repeater {
                model: Math.min(4, f.list.length)
                Item {
                    x: index % 2 * 360; y: 242 + Math.floor(index / 2) * 92; width: 320; height: 84
                    Text1 { size: 26; color: art.soft; text: f.list[index] ? f.list[index][0] : "" }
                    Value { base: 70; size: 42; text: f.list[index] ? f.list[index][1] : "" }
                }
            }
        }
        Text1 { x: 300; y: 604; width: 1320; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; size: 34; color: f.loud ? art.green : "white"; text: f.say }
        Text1 { x: 60; y: 610; size: 28; color: art.soft; text: f.cable ? "Charging" : f.wins ? "Won back" : f.fuel ? "Fuel now" : "Power" }
        Text1 { anchors { right: parent.right; rightMargin: 60 } y: 610; size: 28; color: art.soft; text: f.store }
    }
}
