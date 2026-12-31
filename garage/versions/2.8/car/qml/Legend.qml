// Small coloured squares with their names, lined up on the right.
import QtQuick 2.0

Row {
    id: legend
    property var names: []                        // [[colour, name], ...]
    property real size: 27
    spacing: size * 1.4
    Repeater {
        model: legend.names.length
        Row {
            spacing: legend.size * 0.45
            Rectangle { width: legend.size * 0.82; height: width; color: legend.names[index][0]; anchors.verticalCenter: parent.verticalCenter }
            Text1 { size: legend.size; text: legend.names[index][1] }
        }
    }
}
