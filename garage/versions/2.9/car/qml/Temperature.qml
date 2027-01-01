// A temperature with its bar.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F

Item {
    id: temperature
    property string name
    property var value
    property real from: 40
    property real to: 130
    property real u: 1
    height: 110 * u
    Text1 { size: 36 * u; color: Style.ambiance.color_info; text: temperature.name }
    Text1 { anchors.right: parent.right; size: 38 * u; text: F.unit(temperature.value, 0, "\u00b0C") }
    Meter { y: 56 * u; width: parent.width; height: 14 * u; part: temperature.value === undefined ? 0 : (temperature.value - temperature.from) / (temperature.to - temperature.from) }
    Text1 { y: 78 * u; size: 26 * u; color: Style.ambiance.color_info; text: temperature.from }
    Text1 { y: 78 * u; anchors.right: parent.right; size: 26 * u; color: Style.ambiance.color_info; text: temperature.to + " \u00b0C" }
}
