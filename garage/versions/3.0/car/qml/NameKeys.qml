// A name for a vignette or an own reminder, typed on a small keyboard of Garage's own: whether a page like this can use the car's is not known.
// Above the keys, names to tap. A space is kept as "_" (papers.txt, helper.sh); 18 signs at most.
import QtQuick 2.0
import UiKit 1.0
import "Dates.js" as D

Item {
    id: keys
    property string name
    property var names: []
    property real u: width / 1280
    signal done(string name)
    function type(c) {
        if (name.length >= 18) return
        if (c === "_") { if (name !== "" && name.charAt(name.length - 1) !== "_") name += c; return }
        name += name === "" || name.charAt(name.length - 1) === "_" ? c.toUpperCase() : c.toLowerCase()
    }
    Rectangle { anchors.fill: parent; color: Style.ambiance.global_content_background_color }
    MouseArea { anchors.fill: parent }

    Text1 { id: typed; x: 30 * u; y: 14 * u; width: 900 * u; size: 46 * u; text: keys.name === "" ? "Name" : D.spoken(keys.name); color: keys.name === "" ? Style.ambiance.color_info : Style.ambiance.color_white }
    LabelButton { objectName: "key OK"; anchors { right: parent.right; rightMargin: 30 * u } y: 4 * u; width: 220 * u; height: 80 * u; text: "OK"; enabled: keys.name !== ""; onClicked: keys.done(keys.name.replace(/_$/, "")) }

    Flow {                                        // names to tap
        x: 30 * u; y: 92 * u; width: parent.width - 60 * u; spacing: 10 * u
        Repeater {
            model: keys.names.length
            Item {
                width: word.implicitWidth + 44 * keys.u; height: 58 * keys.u
                Rectangle { anchors.fill: parent; radius: height / 2; color: tap.pressed ? Style.ambiance.global_button_background_color_down : "transparent"; border.width: Math.max(1, 2 * keys.u); border.color: Style.ambiance.color_1 }
                Text1 { id: word; anchors.centerIn: parent; size: 28 * keys.u; text: D.spoken(keys.names[index]) }
                MouseArea { id: tap; objectName: "name " + keys.names[index]; anchors.fill: parent; onClicked: keys.name = keys.names[index] }
            }
        }
    }
    Column {                                      // the keys
        id: board
        anchors { bottom: parent.bottom; bottomMargin: 8 * keys.u; horizontalCenter: parent.horizontalCenter }
        spacing: 6 * keys.u
        Repeater {
            model: ["1234567890", "QWERTYUIOP", "ASDFGHJKL-", "ZXCVBNM _<"]
            Row {
                property string line: modelData
                spacing: 6 * keys.u
                anchors.horizontalCenter: parent.horizontalCenter
                Repeater {
                    model: line.replace(" ", "").length
                    Item {
                        property string sign: line.replace(" ", "").charAt(index)
                        width: (sign === "_" ? 240 : sign === "<" ? 160 : 112) * keys.u; height: 76 * keys.u
                        Rectangle { anchors.fill: parent; radius: 6 * keys.u; color: press.pressed ? Style.ambiance.global_button_background_color_down : "#16212c" }
                        Text1 { anchors.centerIn: parent; size: (sign === "<" ? 30 : 34) * keys.u; text: sign === "_" ? "space" : sign === "<" ? "delete" : sign }
                        MouseArea { id: press; objectName: "key " + sign; anchors.fill: parent; onClicked: if (sign === "<") keys.name = keys.name.slice(0, -1); else keys.type(sign) }
                    }
                }
            }
        }
    }
}
