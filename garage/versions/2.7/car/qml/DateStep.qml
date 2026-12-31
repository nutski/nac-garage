// A day, chosen with minus and plus for the day, the month and the year: the car's slider is too coarse for 31 days. The days run on into the next month.
import QtQuick 2.0
import UiKit 1.0
import "Dates.js" as D

Row {
    id: step
    property var value: ({y: 2027, m: 1, d: 1})
    property real u: 1
    signal picked(var day)
    function move(by, what) {
        var d = what === "d" ? D.addDays(value, by) : D.addMonths(value, what === "m" ? by : 12 * by)
        if (d.y >= 2020 && d.y <= 2049) picked(d)
    }
    Repeater {
        model: ["d", "m", "y"]
        Row {
            property string what: modelData
            StepButton { objectName: what + " down"; sign: "picto_moin"; u: step.u; onStepped: step.move(-times, what) }
            Text1 {
                width: (what === "m" ? 180 : what === "d" ? 60 : 100) * step.u
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignHCenter
                size: 36 * step.u
                text: what === "d" ? String(step.value.d) : what === "m" ? D.MONTHS[step.value.m - 1] : String(step.value.y)
            }
            StepButton { objectName: what + " up"; sign: "picto_plus"; u: step.u; onStepped: step.move(times, what) }
        }
    }
}
