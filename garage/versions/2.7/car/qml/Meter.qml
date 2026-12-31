// A thin bar that is filled to "part" (0..1). Its empty part has the same colour, much darker: the car's own second colour (color_4) is so bright
// in the yellow theme that an empty bar looked like a full one.
import QtQuick 2.0
import UiKit 1.0

Rectangle {
    id: meter
    property real part: 0
    property color fill: Style.ambiance.color_1
    color: Qt.darker(fill, 2.7)
    Rectangle { width: Math.round(parent.width * Math.max(0, Math.min(1, meter.part))); height: parent.height; color: meter.fill }
}
