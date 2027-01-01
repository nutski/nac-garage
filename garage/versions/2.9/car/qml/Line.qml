// A thin line from one point to another.
import QtQuick 2.0
import UiKit 1.0

Rectangle {
    property real u: 1
    property var from                             // [x, y]
    property var to
    x: from[0] * u; y: from[1] * u
    width: Math.sqrt(Math.pow(to[0] - from[0], 2) + Math.pow(to[1] - from[1], 2)) * u
    height: Math.max(1, 2 * u)
    transformOrigin: Item.TopLeft
    rotation: Math.atan2(to[1] - from[1], to[0] - from[0]) * 180 / Math.PI
    antialiasing: rotation % 90 !== 0
    color: Style.ambiance.color_info
}
