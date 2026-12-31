// One of the car's own pictures of its hybrid drive, at its place on the 10-inch screen.
import QtQuick 2.0
import UiKit 1.0 as Car                           // the car's list gives its pictures only to the car's own Image, not to the plain one

Car.Image {
    property var page                             // Overview.qml: u, link(), failed()
    property string part                          // "batterie/batt_05"; "" = nothing
    property real at_x
    property real at_y
    property real wide
    property real high
    property bool must: true                       // false: a part that may be missing (the rear motor) does not send all pictures away
    x: at_x * page.u; y: at_y * page.u
    width: wide * page.u; height: high * page.u
    source: page.link(part)
    onStatusChanged: if (status === Image.Error && must) page.failed()
}
