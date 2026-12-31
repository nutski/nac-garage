// Chrome: three cream instruments with chrome rings in a wooden dashboard. Left the power, in the middle the battery, right the consumption (at a cable: outside).
import QtQuick 2.0
import "../../qml/Format.js" as F
import "../../qml"

Item {
    id: art
    property var stage: null
    readonly property color ink: "#2c2118"
    readonly property color pale: "#7a6a55"
    readonly property color cream: "#f0e4c8"
    Facts { id: f; stage: art.stage }
    Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: "wood.jpg" }
    Board {
        Image { x: 90; y: 110; asynchronous: true; source: "ring.png"; width: 500; height: 500; smooth: true }
        Image { x: 660; y: 40; asynchronous: true; source: "ring.png"; width: 600; height: 600; smooth: true }
        Image { x: 1330; y: 110; asynchronous: true; source: "ring.png"; width: 500; height: 500; smooth: true }

        Dial {
            x: 134; y: 154; width: 412; height: 412
            ink: art.ink; hand: "#a8231a"; hub: "#3a2d22"; slim: true; wordSize: 28; wordAt: 0.68
            on: f.dialOn; at: f.dialAt; parts: f.dialParts
            words: f.dialWords
            zones: f.fuel ? [[1 - 1 / f.revs, 1, "#b5402f"]] : [[0, 1 / 3, "#8aa35a"]]
        }
        Text1 { x: 90; width: 500; horizontalAlignment: Text.AlignHCenter; y: 404; size: 26; color: art.pale; text: f.fuel ? "Engine, x 1000" : f.cable ? "Charging" : f.kw ? "Power, kW" : f.powerUnit.charAt(0) === "k" ? "Power, dial in %" : "Power, %" }
        Value { x: 90; width: 500; horizontalAlignment: Text.AlignHCenter; base: 490; size: 40; color: art.ink; text: f.fuel ? f.rpmText : f.power + (f.powerUnit ? " " + f.powerUnit : "") }

        Dial {
            x: 712; y: 92; width: 496; height: 496
            ink: art.ink; hand: "#a8231a"; hub: "#3a2d22"; slim: true; wordSize: 34; wordAt: 0.72
            on: f.soc !== undefined; at: f.part
            words: [[0, "0"], [0.2, "20"], [0.4, "40"], [0.6, "60"], [0.8, "80"], [1, "100"]]
            zones: [[0, 0.15, "#b5402f"]]
        }
        Text1 { x: 660; width: 600; horizontalAlignment: Text.AlignHCenter; y: 390; size: 27; color: art.pale; text: f.store + ", %" }
        Text1 { x: 660; width: 600; horizontalAlignment: Text.AlignHCenter; y: 432; size: 48; color: art.ink; text: f.rangeText === "--" ? f.socText + (f.socUnit ? " %" : "") : f.rangeText + " " + F.label("km") }
        Row {                                     // the drums of the trip counter
            x: 960 - width / 2; y: 506; spacing: 4
            Repeater {
                model: 5
                Rectangle {
                    readonly property string s: { var t = f.moved && f.d.km !== undefined ? String(Math.floor(F.distance(f.d.km) * 10)) : "0"; while (t.length < 5) t = "0" + t; return t.slice(-5) }
                    width: 34; height: 46; radius: 3; color: index === 4 ? "#a8231a" : "#241b14"
                    Text1 { anchors.centerIn: parent; size: 34; color: art.cream; text: parent.s.charAt(index) }
                }
            }
        }

        Dial {
            x: 1374; y: 154; width: 412; height: 412
            ink: art.ink; hand: "#a8231a"; hub: "#3a2d22"; slim: true; wordSize: 28; wordAt: 0.68
            on: (f.electric || f.fuel) && !f.cable ? f.per100 !== undefined : f.electric ? f.live.temp !== undefined : !f.cable ? f.share !== undefined : f.live.temp !== undefined
            at: f.cable ? ((f.live.temp || 0) + 20) / 60 : f.fuel ? Math.min(1, (f.per100 || 0) / 15) : f.electric ? (f.per100 || 0) / 40 : (f.share || 0) / 100
            parts: f.cable ? 6 : f.fuel ? 3 : f.electric ? 8 : 10
            words: f.cable ? [[0, "\u221220"], [1 / 3, "0"], [2 / 3, "20"], [1, "40"]] : f.fuel ? [[0, "0"], [1 / 3, "5"], [2 / 3, "10"], [1, "15"]] : f.electric ? [[0, "0"], [0.25, "10"], [0.5, "20"], [0.75, "30"], [1, "40"]] : [[0, "0"], [0.5, "50"], [1, "100"]]
        }
        Text1 { x: 1330; width: 500; horizontalAlignment: Text.AlignHCenter; y: 404; size: 26; color: art.pale; text: f.cable ? "Outside, \u00b0C" : f.electric || f.fuel ? f.perUnit : "Electric, %" }
        Value { x: 1330; width: 500; horizontalAlignment: Text.AlignHCenter; base: 490; size: 40; color: art.ink; text: f.cable ? f.outside : f.electric || f.fuel ? f.per : f.list[1][1] }

        Text1 { x: 60; y: 28; size: 48; color: art.cream; text: f.clock }
        Text1 { x: 210; y: 40; size: 34; color: art.cream; text: f.air }
        Text1 { anchors { right: parent.right; rightMargin: 60 } y: 36; width: Math.min(implicitWidth, 560); elide: Text.ElideRight; size: 34; color: art.cream; text: f.song ? f.song : f.mode }
        Rectangle {                               // a brass plate for the words
            anchors.horizontalCenter: parent.horizontalCenter; y: 650; width: Math.max(420, plate.width + 80); height: 56; radius: 8
            visible: plate.text !== ""
            gradient: Gradient { GradientStop { position: 0; color: f.loud ? "#a9c46a" : "#e2c98c" } GradientStop { position: 1; color: f.loud ? "#7d9a42" : "#b2935a" } }
            Text1 { id: plate; anchors.centerIn: parent; size: 30; color: art.ink; text: f.say ? f.say : f.doing }
        }
        Value { x: 60; base: 690; size: 32; color: art.cream; text: f.fuel ? "Now " + f.power + (f.powerUnit ? " " + f.powerUnit : "") : f.cable ? "Came in " + f.list[0][1] : "Won back " + f.won }
        Value { anchors { right: parent.right; rightMargin: 60 } base: 690; size: 32; color: art.cream; text: f.cable ? "At the cable " + f.list[1][1] : f.cost ? "About " + f.cost : "" }
    }
}
