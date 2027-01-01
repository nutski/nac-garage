// The small title of a value, with the colour that it has in the picture beside it.
import QtQuick 2.0

Row {
    id: named
    property string text
    property color mark: "transparent"
    property color colour: "white"
    property real size: 26
    spacing: size * 0.45
    Rectangle { visible: named.mark.a > 0; width: named.size * 0.65; height: width; radius: width / 2; color: named.mark; anchors.verticalCenter: parent.verticalCenter }
    Text1 { size: named.size; color: named.colour; text: named.text }
}
