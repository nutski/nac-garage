// Do you know your car? Ten questions out of your own drives, two answers each.
import QtQuick 2.0
import UiKit 1.0
import "Games.js" as G

Item {
    id: game
    property var play: null
    property var all: null                        // the questions
    property int at: 0
    property int hits: 0
    property int said: -1                         // the card that was touched
    property bool isBest: false
    readonly property var drives: play ? play.drives : null
    readonly property bool over: !!all && all.length > 0 && at >= all.length
    readonly property var q: all && all.length ? all[Math.min(at, all.length - 1)] : null
    onDrivesChanged: if (drives) begin()

    function begin() { all = G.questions(drives, play.has, Math.random); at = 0; hits = 0; said = -1; isBest = false }
    function say(i) { if (said >= 0 || over) return; said = i; if (i === q.right) hits++; next.restart() }
    function on() { next.stop(); if (said < 0) return; said = -1; at++; if (over) isBest = play.score("quiz", hits) }
    Timer { id: next; interval: 3500; onTriggered: game.on() }

    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#0b1522" } GradientStop { position: 1; color: "#13263a" } } }
    MouseArea { anchors.fill: parent; objectName: "quiz on"; onClicked: game.on() }
    GameHead { play: game.play; name: "Do you know your car?" }
    Text1 { visible: !!game.all && !game.all.length; anchors.centerIn: parent; size: 36; maximumLineCount: 2; horizontalAlignment: Text.AlignHCenter; text: "Garage needs a few more drives of yours\nbefore it can ask you something" }
    Item {
        anchors.fill: parent
        visible: game.q !== null && !game.over
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 128; size: 46; text: game.q ? game.q.ask : "" }
        Repeater {
            model: 2
            Rectangle {
                id: card
                readonly property var it: game.q ? game.q.cards[index] : ({title: "", note: "", line: []})
                readonly property bool good: game.said >= 0 && !!game.q && game.q.right === index
                readonly property bool wrong: game.said === index && !good
                readonly property color line: good ? "#7fe08a" : wrong ? "#ff9a3d" : "#4fb8ff"
                x: index ? game.width / 2 + 30 : game.width / 2 - 30 - width; y: 214; width: Math.min(810, game.width / 2 - 80); height: 330; radius: 30
                color: touch.pressed ? "#2effffff" : "#12ffffff"; border { width: good || wrong ? 4 : 2; color: good ? "#7fe08a" : wrong ? "#ff9a3d" : "#30ffffff" }
                Text1 { x: 42; y: 32; size: 44; text: card.it.title }
                Text1 { x: 42; y: 92; size: 28; color: "#9aa7b4"; text: card.it.note }
                Row {                             // the drive's energy, as small bars
                    id: bars
                    x: 42; y: 158; height: 136
                    readonly property real most: Math.max.apply(null, card.it.line.concat([1]))
                    readonly property real one: (card.width - 84) / Math.max(1, card.it.line.length)
                    Repeater { model: card.it.line.length; Item { width: bars.one; height: bars.height; Rectangle { anchors.bottom: parent.bottom; width: Math.max(2, parent.width - 3); height: Math.max(2, parent.height * (card.it.line[index] || 0) / bars.most); radius: 2; color: card.line; opacity: 0.8 } } }
                }
                MouseArea { id: touch; objectName: "card " + index; anchors.fill: parent; onClicked: if (game.said < 0) game.say(index); else game.on() }
            }
        }
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 580; size: 36; visible: game.said >= 0; color: game.q && game.said === game.q.right ? "#7fe08a" : "#ff9a3d"; text: game.q ? (game.said === game.q.right ? "Right: " : "No: ") + game.q.answer : "" }
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 648; size: 26; color: "#9aa7b4"; text: "Question " + (game.at + 1) + " of " + G.ROUNDS + " \u00b7 " + game.hits + " right" }
    }
    GameEnd { visible: game.over; good: game.hits >= 8; title: game.hits + " of " + G.ROUNDS; text: (game.hits >= 9 ? "You know your car very well" : game.hits >= 6 ? "You know your car" : "It still has secrets") + (game.isBest ? "\nYour best result so far" : ""); onAgain: game.begin() }
}
