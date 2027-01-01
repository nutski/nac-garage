// A few words beside one another, one of them chosen: the views of one half of a page.
import QtQuick 2.0
import UiKit 1.0

Row {
    id: views
    property var names: []
    property int view: 0
    property real u: 1
    Repeater {
        model: views.names
        Item {
            property bool chosen: views.view === index
            width: word.width + 28 * views.u; height: 56 * views.u
            Text1 { id: word; x: 14 * views.u; y: 12 * views.u; size: 31 * views.u; color: parent.chosen ? Style.ambiance.color_white : Style.ambiance.color_info; text: modelData }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(2, 3 * views.u); color: Style.ambiance.color_1; visible: parent.chosen }
            MouseArea { objectName: "view " + index; anchors { fill: parent; topMargin: -6 * views.u; bottomMargin: -16 * views.u } onClicked: views.view = index }
        }
    }
}
