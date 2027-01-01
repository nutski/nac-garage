// A line of the page "Settings": name and explanation on the left, the control on the right, the car's thin line below.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: line
    property real u: 1
    property string name
    property string note
    width: parent.width; height: 108 * u
    Text1 { id: first; y: line.note ? 20 * u : (parent.height - height) / 2; size: 34 * u; text: line.name }
    Text1 { anchors { top: first.bottom; topMargin: 2 * u } size: 24 * u; color: Style.ambiance.color_info; text: line.note }
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
}
