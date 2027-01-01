// A text that stands on a line, whatever signs are in it: "≈" comes from another font that is higher and would push it down.
import QtQuick 2.0
import "../../qml"

Text1 {
    property real base: 0                         // where the line is
    y: base - baselineOffset
}
