// Minus or plus beside a slider: the car's own sign and ring, at half the size, so that the line keeps its room.
import QtQuick 2.0
import UiKit 1.0

Item {
    id: button
    property string sign
    property real u: 1
    signal stepped(int times)
    width: 90 * u; height: 106 * u
    IconHighlightButton {
        anchors.centerIn: parent
        width: 2 * button.width; height: 2 * button.height
        scale: 0.5
        iconSource: button.sign
        releaseSoundId: "tactile"
        longPressInterval: BaseButton.LongPressInterval_Fast
        onClicked: button.stepped(1)
        onMaintainedPress: button.stepped(5)
    }
}
