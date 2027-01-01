// One tile of the start page: the car's own tile button with a small value below the name.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: tile
    property string icon                          // a file in /opt/garage/icons, or an image of the car ("image://...")
    property alias text: button.text
    property string value
    property bool warn: false                     // the value in orange: something is due
    signal tapped()

    TwoToneButton {
        id: button
        width: Math.min(implicitWidth, tile.width)       // five in a row are a little narrower than the car's own
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.max(0, Math.round((parent.height - height - plain.height) / 2)) }
        directSource: tile.icon.indexOf("image:") === 0 ? tile.icon : "file:///opt/garage/icons/" + tile.icon
        onClicked: tile.tapped()
    }
    Text1 { id: plain; visible: false; size: Style.ambiance.font_size_16; text: "0" }                    // the height of a line: with a "\u2248" from another font it may be more, and nothing may move by that
    Text1 {
        id: valueLabel
        anchors.horizontalCenter: parent.horizontalCenter
        y: button.y + button.height + plain.baselineOffset - baselineOffset
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        fontSizeMode: Text.HorizontalFit; minimumPixelSize: Math.round(size * 0.7)         // seven tiles in a row are narrow: smaller, not cut off
        elide: Text.ElideRight
        size: Style.ambiance.font_size_16
        color: tile.warn ? Style.ambiance.color_orange : Style.ambiance.color_1
        text: tile.value
    }
}
