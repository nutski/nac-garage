// A big thin number as in the car's own displays, with its unit and a small title above.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: big
    property string name
    property color mark: "transparent"            // small square before the title
    property string value
    property string unit
    property real size: 100                       // height of the number
    property real small: size * 0.34              // title and unit
    property bool toRight: false                    // lined up on the right
    implicitHeight: (name ? small * 1.35 : 0) + size
    // "at least" and "about" are not in the font of the big numbers, and another, much bolder one would step in: they are drawn in the car's text font
    readonly property string sign: /^[\u2248\u2265] /.test(value) ? value.charAt(0) : ""
    readonly property real before: sign ? signLabel.width + size * 0.12 : 0
    baselineOffset: number.y + number.baselineOffset
    implicitWidth: before + number.width + unitLabel.width + small

    Row {
        id: titleRow
        visible: big.name !== ""
        spacing: big.small * 0.4
        Rectangle { visible: big.mark.a > 0; width: big.small * 0.65; height: width; color: big.mark; anchors.verticalCenter: parent.verticalCenter }
        Text1 { text: big.name; size: big.small; color: Style.ambiance.color_info }
    }
    Text1 {
        id: signLabel
        visible: big.sign !== ""
        anchors { right: number.left; rightMargin: big.size * 0.12; baseline: number.baseline; baselineOffset: -big.size * 0.1 }
        text: big.sign
        size: big.size * 0.6
    }
    Text1 {
        id: number
        anchors.bottom: parent.bottom
        x: big.toRight ? unitLabel.x - big.small * 0.3 - width : big.before
        text: big.sign ? big.value.slice(2) : big.value
        size: big.size
        lineHeight: 0.9
        font.family: Style.ambiance.font_4
        font.wordSpacing: -0.3 * big.size         // "12 860": this font has a very wide space
    }
    Text1 {
        id: unitLabel
        anchors { baseline: number.baseline }
        x: big.toRight ? big.width - width : big.before + number.width + big.small * 0.3
        text: big.unit
        size: big.small
    }
}
