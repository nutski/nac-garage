// A small table: a line of heads and some lines below. places: right edge of each column (0 = lined up on the left);
// marks: a colour for each line, shown as a small square before its name.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: table
    property var head: []
    property var rows: []
    property var places: []
    property var marks: []
    property real size: 38
    readonly property real line: height / (rows.length + 1)
    Repeater {
        model: table.rows.length + 1
        Item {
            id: row
            property int at: index
            property bool first: index === 0
            property var cells: (first ? table.head : table.rows[index - 1]) || []
            property bool marked: !first && !!table.marks[index - 1]
            y: index * table.line; width: table.width; height: table.line
            Rectangle { visible: row.marked; width: table.size * 0.6; height: width; color: row.marked ? table.marks[row.at - 1] : "transparent"; anchors.verticalCenter: parent.verticalCenter }
            Repeater {
                model: row.cells.length
                Text1 {
                    x: index ? row.width * table.places[index] - width : table.marks.length && !row.first ? table.size : 0
                    anchors.verticalCenter: parent.verticalCenter
                    size: table.size * (row.first ? 0.85 : 1)
                    color: row.first || index ? Style.ambiance.color_1 : Style.ambiance.color_white
                    text: row.cells[index]
                }
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: row.first ? Style.ambiance.color_1 : Style.ambiance.color_3 }
        }
    }
}
