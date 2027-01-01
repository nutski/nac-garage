// A number with the car's own slider and its two buttons, minus and plus.
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F

Item {
    id: stepper
    property bool known: true                     // false: nobody set this value yet, "--"
    property real value: 0
    property real from: 0
    property real to: 100
    property real step: 1
    property int digits: 0
    property string unit
    property string zero                          // a word for the value 0
    property string shown                         // words in place of the number
    property real u: 1
    property real room: 170 * u                   // for the number on the left
    signal moved(real value)
    height: 106 * u

    function set(x) {
        x = Math.max(from, Math.min(to, Math.round((x - from) / step) * step + from))
        x = Number(x.toFixed(4))
        if (known && Math.abs(x - value) < step / 10) return
        moved(x)
    }
    Text1 {
        anchors.verticalCenter: parent.verticalCenter
        x: stepper.room - width
        size: 38 * u
        text: !stepper.known ? F.NONE : stepper.shown ? stepper.shown : stepper.zero && stepper.value === 0 ? stepper.zero : F.fixed(stepper.value, stepper.digits) + (stepper.unit ? " " + stepper.unit : "")
    }
    Slider {                                      // the car's ButtonSlider is this with buttons of 170 pixels, which leaves too little of the line
        id: slider
        anchors { left: parent.left; leftMargin: stepper.room + 20 * u; right: parent.right; rightMargin: -22 * u; verticalCenter: parent.verticalCenter }
        minimum: stepper.from
        maximum: stepper.to
        stepSize: stepper.step
        value: stepper.value
        showProgress: false
        spacing: 10 * u                               // so that the ring at the end of the line does not cover the minus or the plus
        onValueUpdated: stepper.set(value)
        decreaseArea: StepButton { z: -1; u: stepper.u; sign: "picto_moin"; onStepped: stepper.set(stepper.value - times * stepper.step) }
        increaseArea: StepButton { z: -1; u: stepper.u; sign: "picto_plus"; onStepped: stepper.set(stepper.value + times * stepper.step) }
    }
}
