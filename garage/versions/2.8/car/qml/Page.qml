// The frame of every Garage page, in the look of the car's own sub pages: back arrow, title, line, content.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: page
    property string title
    property string note                          // small text on the right
    property real taken: 0                        // at the right end of the header: the battery (Level.qml)
    default property alias content: body.data
    readonly property real u: body.height / 631   // the unit of the pages without tabs: 1 on the 10-inch screen
    signal back()

    Rectangle { anchors.fill: parent; color: Style.ambiance.global_content_background_color }
    Image { anchors.fill: parent; source: Style.ambiance.secondaryScreenBackgroundImageSource }
    MouseArea { anchors.fill: parent }            // touches do not reach the page below

    Item {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: Style.ambiance.fcb_header_height

        BackButton {
            id: arrow
            width: ScreenInfo.dpiPx(80)
            height: parent.height
            onClicked: page.back()
            VerticalSeparator { anchors.right: parent.right; visible: !arrow.pressed }
        }
        Label {
            anchors { left: arrow.right; leftMargin: Style.ambiance.global_margin_4; right: noteLabel.left; verticalCenter: parent.verticalCenter }
            color: Style.ambiance.global_header_font_color
            font.capitalization: Style.ambiance.global_header_font_capitalize
            font.family: Style.ambiance.global_header_font_family
            font.pixelSize: Style.ambiance.global_header_font_size
            font.weight: Font.Light
            elide: Text.ElideRight
            maximumLineCount: 1
            text: page.title
        }
        Label {
            id: noteLabel
            anchors { right: parent.right; rightMargin: Style.ambiance.global_margin_4 + page.taken; verticalCenter: parent.verticalCenter }
            color: Style.ambiance.color_info
            text: page.note
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Style.ambiance.global_header_bottom_line_height
            color: Style.ambiance.global_header_bottom_line_color
        }
    }
    Item {
        id: body
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
    }
}
