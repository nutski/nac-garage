// Digits made of seven bars, as in the first digital clocks and dashboards. Bars that are off glow a little.
import QtQuick 2.0

Item {
    id: digits
    property string text                          // digits, "-", "." and blanks
    property real size: 100                       // height
    property int cells: 1                         // at least so many places
    property color lit: "#3dff8f"
    property real ghost: 0.08
    readonly property real wide: size * 0.56
    readonly property real gap: size * 0.14
    readonly property real thick: size * 0.115
    readonly property var chars: split(text)
    width: chars.length * (wide + gap) - gap; height: size
    function split(s) {                           // [[character, with a dot behind it], ...]
        var out = [], t = s.replace(/\u2212/g, "-").replace(/[^0-9.\- ]/g, "")
        for (var i = 0; i < t.length; i++) if (t.charAt(i) === "." && out.length) out[out.length - 1][1] = true; else out.push([t.charAt(i), false])
        while (out.length < cells) out.unshift([" ", false])
        return out
    }
    readonly property var bars: ({"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g", " ": ""})
    // x, y, lies: of each bar, in parts of the digit
    readonly property var places: [["a", 0, 0, 1], ["b", 1, 0, 0], ["c", 1, 1, 0], ["d", 0, 2, 1], ["e", 0, 1, 0], ["f", 0, 0, 0], ["g", 0, 1, 1]]
    Repeater {
        model: digits.chars.length
        Item {
            id: one
            readonly property var c: digits.chars[index] || [" ", false]
            readonly property string on: digits.bars[c[0]] || ""
            x: index * (digits.wide + digits.gap); width: digits.wide; height: digits.size
            Repeater {
                model: 7
                Rectangle {
                    readonly property var p: digits.places[index]
                    readonly property real t: digits.thick
                    readonly property real half: (digits.size - t) / 2
                    x: p[3] ? t * 0.62 : p[1] * (digits.wide - t); y: p[3] ? p[2] * half : p[2] * half + t * 0.62
                    width: p[3] ? digits.wide - 1.24 * t : t; height: p[3] ? t : half - 0.24 * t
                    radius: t * 0.42; antialiasing: true
                    color: digits.lit; opacity: one.on.indexOf(p[0]) >= 0 ? 1 : digits.ghost
                }
            }
            Rectangle { visible: one.c[1]; width: digits.thick * 1.05; height: width; radius: width * 0.3; x: digits.wide + digits.gap / 2 - width / 2; y: digits.size - height; color: digits.lit }
        }
    }
}
