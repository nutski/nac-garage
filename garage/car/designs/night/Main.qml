// Night: almost nothing, in a warm and dark light. The battery, the range, the time; a thin line for the power.
import QtQuick 2.0
import "../../qml/Format.js" as F
import "../../qml"

Item {
    id: art
    property var stage: null
    readonly property color warm: "#c98a4b"
    readonly property color dim: "#6b4a2b"
    Facts { id: f; stage: art.stage }
    Rectangle { anchors.fill: parent; color: "black" }
    Board {
        Text1 { x: 120; y: 96; size: 220; color: art.warm; text: f.socText }
        Text1 { x: 120; y: 350; size: 40; color: art.dim; text: f.soc === undefined ? "" : f.charging ? "%, charging" : f.fuel ? "% in the tank" : "%" }
        Text1 { width: 1920; horizontalAlignment: Text.AlignHCenter; y: 96; size: 220; color: art.warm; text: f.rangeText }
        Text1 { width: 1920; horizontalAlignment: Text.AlignHCenter; y: 350; size: 40; color: art.dim; text: f.range === undefined ? "" : F.label("km") }
        Text1 { anchors { right: parent.right; rightMargin: 120 } y: 96; size: 220; color: art.warm; text: f.clock }
        Text1 { anchors { right: parent.right; rightMargin: 120 } y: 350; size: 40; color: art.dim; text: f.air }

        Rectangle { x: 120; y: 500; width: 1680; height: 2; color: "#2c1f12" }
        Rectangle { x: 680; y: 490; width: 2; height: 22; color: art.dim }                                    // zero
        Rectangle { visible: !f.cable; x: f.wins ? 680 - width : 680; y: 498; height: 6; radius: 3; width: f.wins ? 560 * f.pull : 1120 * f.push; color: f.wins ? "#6f8a2c" : art.warm }
        Rectangle { visible: f.cable; x: 120; y: 498; height: 6; radius: 3; width: 1680 * f.part; color: "#6f8a2c" }
        Text1 { width: 1920; horizontalAlignment: Text.AlignHCenter; y: 560; size: 38; color: f.loud ? art.warm : art.dim; text: f.loud ? f.loud : !f.known || f.cable ? f.calm : f.power === "--" ? "" : f.power + " " + f.powerUnit }
    }
}
