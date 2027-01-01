// Lines of "name ... value" that share the height, with the car's thin lines between them.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: list
    property var rows: []                         // [name, value, open?, warn?]: with "open" the line shows an arrow and can be tapped, with "warn" the value is orange
    property int places: 5                        // the height is shared by this many lines
    property real size: 38
    signal tapped(string what)

    Repeater {
        model: list.rows.length
        Item {
            id: line
            property var row: list.rows[index] || ["", ""]
            y: index * height
            width: list.width
            height: list.height / list.places
            Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: touch.pressed }
            Text1 {
                id: name
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                size: list.size
                text: line.row[0]
            }
            Text1 {
                anchors { left: name.right; leftMargin: list.size * 0.5; right: arrow.left; baseline: name.baseline }
                size: list.size
                horizontalAlignment: Text.AlignRight
                fontSizeMode: Text.HorizontalFit; minimumPixelSize: Math.round(list.size * 0.6)         // too long beside its name: smaller, not cut off
                elide: Text.ElideRight
                color: line.row[3] ? Style.ambiance.color_orange : Style.ambiance.color_1
                text: line.row[1]
            }
            Text1 {
                id: arrow
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                size: list.size * 1.3
                width: line.row[2] ? implicitWidth + list.size * 0.3 : 0
                visible: !!line.row[2]
                horizontalAlignment: Text.AlignRight
                font.family: Style.ambiance.font_2
                text: "\u203a"
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(1, ScreenInfo.dpiPx(1))
                color: Style.ambiance.color_3
                visible: index < list.rows.length - 1
            }
            MouseArea { id: touch; anchors.fill: parent; enabled: !!line.row[2]; onClicked: list.tapped(line.row[2]) }
        }
    }
}
