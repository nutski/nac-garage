// The end of a round: what came out, and once more.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: end
    property string title
    property string text
    property bool good: false                     // a new best, or won
    property string button: "Again"
    signal again()
    anchors.fill: parent
    Rectangle { anchors.fill: parent; color: "#b3000000" }
    MouseArea { anchors { fill: parent; topMargin: 104 } }                                  // the way out stays free
    Rectangle { anchors.centerIn: parent; width: 860; height: 400; radius: 34; color: "#f20d141d"; border { width: 2; color: end.good ? "#7fe08a" : "#40ffffff" } }
    Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 196; size: 64; color: end.good ? "#7fe08a" : "white"; text: end.title }
    Text1 { anchors.horizontalCenter: parent.horizontalCenter; y: 290; size: 32; color: "#c3ccd5"; maximumLineCount: 3; horizontalAlignment: Text.AlignHCenter; lineHeight: 1.15; text: end.text }
    Rectangle { x: (parent.width - width) / 2; y: 430; width: 320; height: 96; radius: 26; color: press.pressed ? "#734fb8ff" : "#334fb8ff"; border { width: 2; color: "#4fb8ff" } Text1 { anchors.centerIn: parent; size: 36; text: end.button } }
    MouseArea { id: press; objectName: "game again"; x: (parent.width - width) / 2; y: 420; width: 360; height: 116; onClicked: end.again() }
}
