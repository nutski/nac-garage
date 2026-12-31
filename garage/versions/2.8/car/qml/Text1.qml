// One line of text in the car's font. "size" in pixels.
import QtQuick 2.0
import UiKit 1.0

Label {
    property real size: ScreenInfo.dpiPx(24)
    font.pixelSize: Math.max(8, Math.round(size))
    maximumLineCount: 1
    color: Style.ambiance.color_white
}
