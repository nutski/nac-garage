// The battery in the header of every page: how full it is, and how far that takes you. With "≈" as long as the car has not said it since the start (reader/early.h).
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F

Row {
    id: level
    property var live: ({})
    property var range                            // km
    spacing: ScreenInfo.dpiPx(9)
    Cell { anchors.verticalCenter: parent.verticalCenter; height: ScreenInfo.dpiPx(16); part: (F.level(level.live) || 0) / 100; charging: F.charging(level.live); low: F.low(level.live) }
    Text1 { id: plain; visible: false; size: ScreenInfo.dpiPx(24); text: "0" }              // where the line of a number is: a "\u2248" from another font would move it
    Text1 { y: Math.round((level.height - plain.height) / 2 + plain.baselineOffset - baselineOffset); size: ScreenInfo.dpiPx(24); text: F.percent(level.live) }
    Text1 { anchors.verticalCenter: parent.verticalCenter; size: ScreenInfo.dpiPx(18); color: Style.ambiance.color_info; visible: level.range !== undefined; text: F.unit(level.range, 0, "km") }
}
