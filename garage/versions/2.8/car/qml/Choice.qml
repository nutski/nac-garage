// Two or three words of which one is chosen, in the look of the car's own OFF/ON switch.
import QtQuick 2.0
import UiKit 1.0

Row {
    id: choice
    property var names: []
    property int chosen: -1
    property real u: 1
    property real wide: 120 * u
    signal picked(int number)
    Repeater {
        model: choice.names.length
        Item {
            width: choice.wide; height: 84 * u
            Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: touch.pressed }
            Text1 {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: line.top; bottomMargin: 6 * u }
                size: 30 * u
                color: choice.chosen === index ? Style.ambiance.color_white : Style.ambiance.color_info
                text: choice.names[index]
            }
            Rectangle { id: line; y: 60 * u; width: parent.width; height: Math.max(1, 3 * u); color: Style.ambiance.global_toggle_color_up }
            Rectangle { y: line.y; width: parent.width; height: 11 * u; color: line.color; visible: choice.chosen === index }
            MouseArea { id: touch; objectName: "pick " + choice.names[index]; anchors.fill: parent; onClicked: if (choice.chosen !== index) choice.picked(index) }
        }
    }
}
