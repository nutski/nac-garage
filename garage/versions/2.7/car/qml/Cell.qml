// A small picture of a battery that is filled to "part" (0..1).
import QtQuick 2.0
import UiKit 1.0

Item {
    id: cell
    property real part: 0
    property bool charging: false
    property bool low: false
    property color rest: Style.ambiance.color_1   // its colour while there is nothing to say
    readonly property int rim: Math.max(1, Math.round(height * 0.09))
    width: Math.round(height * 2.25)
    Rectangle { anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 2 * cell.rim; height: parent.height / 2; color: Style.ambiance.color_white }
    Rectangle {
        id: shell
        width: parent.width - 2 * cell.rim; height: parent.height; radius: cell.rim
        color: "transparent"; border { width: cell.rim; color: Style.ambiance.color_white }
        Rectangle {
            x: 2 * cell.rim; y: x
            width: Math.round((shell.width - 4 * cell.rim) * Math.max(0, Math.min(1, cell.part))); height: shell.height - 4 * cell.rim
            color: cell.charging ? Style.ambiance.color_charge : cell.low ? Style.ambiance.color_orange : cell.rest
        }
    }
}
