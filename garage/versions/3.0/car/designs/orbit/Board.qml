// The drawing board of a design: always 1920 x 720 dots, made smaller as a whole when only the middle of the screen is free.
import QtQuick 2.0

Item {
    readonly property real fit: parent ? Math.min(parent.width / 1920, parent.height / 720) : 1
    width: 1920; height: 720
    transformOrigin: Item.TopLeft
    scale: fit > 0 ? fit : 1
    x: parent ? Math.round((parent.width - 1920 * scale) / 2) : 0; y: parent ? Math.round((parent.height - 720 * scale) / 2) : 0
}
