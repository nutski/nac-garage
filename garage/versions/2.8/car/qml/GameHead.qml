// The upper edge of a game: the way out, its name, and at the right the battery and how long the cable still needs.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: head
    property var play: null
    property string name
    property bool plain: false                    // only the way out
    width: parent ? parent.width : 0; height: 96
    Rectangle { x: 30; y: 16; width: 70; height: 70; radius: 35; color: out.pressed ? "#59ffffff" : "#26ffffff" }
    Text1 { x: 30 + (70 - width) / 2 - 3; y: 16 + (70 - height) / 2 - 3; size: 56; font.family: Style.ambiance.font_2; text: "\u2039" }
    Text1 { visible: !head.plain; x: 124; y: 50 - height / 2; size: 36; text: head.name }
    MouseArea { id: out; objectName: "game out"; width: 124; height: 104; onClicked: head.play.closed() }
    Item {
        visible: !head.plain && !!head.play && head.play.level !== ""
        anchors.fill: parent
        Text1 { id: cable; anchors { right: parent.right; rightMargin: 44; baseline: level.baseline } size: 30; color: "#9aa7b4"; text: head.play && head.play.cable ? "  \u00b7  " + head.play.cable : "" }
        Text1 { id: level; anchors.right: cable.left; y: 50 - height / 2; size: 30; text: head.play ? head.play.level : "" }
        Cell { anchors { right: level.left; rightMargin: 14 } y: 50 - height / 2; height: 24; part: head.play ? (head.play.live.soc !== undefined ? head.play.live.soc : head.play.live.socabout || 0) / 100 : 0; charging: !!head.play && !!head.play.live.charge && head.play.live.charge.on === 1 }
    }
}
