// What the drive takes or gives back at this moment, and the whole drive so far. In kW if the car sends its battery's power. The 508 does
// not: there it is the needle of the car's own power gauge, in % of the drive power, and the engine and the motor say who does the work.
// The e-2008 does not send it either: its kW are worked out by the recorder (reader/energy.h) and have a "≈".
// While its petrol engine is off, the big number is "about so many kW", worked out from the needle (driving() in Format.js).
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car

Item {
    id: tab
    property var reader: null
    property var has: Car.NOTHING
    readonly property real u: height / 533
    readonly property var live: reader ? reader.live : ({})
    readonly property bool kw: live.kw !== undefined || F.counted(live)
    readonly property bool known: !!reader && reader.on && (kw || live.needle !== undefined)
    readonly property var about: known && !kw ? F.driving(live, has.scale) : undefined
    readonly property bool slowing: known && !kw && live.needle < 0 && live.speed > 0
    readonly property bool pulls: F.motorSaid(live) ? F.motoring(live) : live.needle > 0 && live.speed > 0       // the electric motor drives; without its own word, the needle says so
    readonly property var drive: live.drive || ({})
    readonly property string moment: live.per100 === undefined ? "" : (live.about ? "\u2248 " : "") + F.unit(live.per100, 0, "kWh/100 km")
    property bool fives: false                    // the chart below: every minute, or the car's own values every 5 minutes
    readonly property string every: (live.barmin || 5) + " minutes"        // as set on the car's own page
    readonly property color used: Style.ambiance.color_power
    readonly property color back: Style.ambiance.color_charge
    readonly property color petrol: Style.ambiance.color_orange
    readonly property int flow: known ? live.flow || 0 : 0
    readonly property color flowColor: kw ? [Style.ambiance.color_info, used, back, petrol, back][flow] :
                                       slowing ? back : live.engine ? petrol : pulls ? used : Style.ambiance.color_info
    readonly property string flowText: kw ? ["Nothing used", "Using", "Winning back", "Charged by the engine", "Charging"][flow] :
                                       slowing ? (live.rate === 0 ? "Slowing down" : "Winning back") : flow === 3 ? "Engine is charging" :
                                       live.engine ? (F.motoring(live) ? "Engine and motor" : "Petrol engine") : pulls ? (has.both ? "Electric" : "Using") : live.speed > 0 ? "Rolling" : "Standing"

    Rectangle { id: square; x: 40 * u; y: 53 * u; width: 22 * u; height: width; color: tab.flowColor }
    Text1 {
        anchors { left: square.right; leftMargin: 16 * u; verticalCenter: square.verticalCenter }
        size: 37 * u
        text: tab.known ? tab.flowText : tab.reader ? tab.reader.silent : ""
    }
    Big {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8 * u
        size: 118 * u
        small: 50 * u
        value: !tab.known ? F.NONE : tab.about !== undefined ? "\u2248 " + F.fixed(tab.about) : !tab.kw ? F.fixed(tab.live.needle) : F.kw(tab.live)
        unit: tab.known && !tab.kw && tab.about === undefined ? "%" : "kW"
    }
    Text1 {
        id: per
        anchors { right: parent.right; rightMargin: 40 * u }
        y: 26 * u
        size: (!tab.kw ? 31 : tab.has.climate ? 34 : 37) * u
        color: tab.kw ? Style.ambiance.color_white : Style.ambiance.color_info
        text: !tab.known ? "" : tab.about !== undefined ? "motor, without heating" : !tab.kw ? "of the drive power" : tab.has.climate && tab.drive.moved ? "This drive  " + F.perText(tab.drive, "kWh/100 km") : tab.moment
    }
    Text1 {
        anchors { right: parent.right; rightMargin: 40 * u; top: per.bottom }
        size: 31 * u
        color: Style.ambiance.color_info
        text: tab.about !== undefined ? "needle " + F.fixed(tab.live.needle) + " % \u00b7 engine off" : tab.has.climate ? (tab.known && tab.drive.moved && tab.moment ? "now  " + tab.moment : "") :
              !tab.known || !tab.has.both ? "" : !tab.live.engine ? "petrol engine off" : tab.live.l100 !== undefined ? "petrol " + F.fixed(tab.live.l100, 1) + " l/100 km" :
              tab.live.lh !== undefined ? "petrol " + F.fixed(tab.live.lh, 1) + " l/h" : "petrol engine on"
    }
    LiveBar {
        y: 126 * u
        width: parent.width
        u: tab.u
        known: tab.known
        percent: !tab.kw && tab.live.needle !== undefined
        about: tab.live.about === 1 || tab.has.reach > 0
        value: !tab.known ? 0 : (tab.kw ? tab.live.kw : tab.live.needle) || 0
        highest: (tab.kw ? tab.live.max : tab.live.nmax) || 0
        lowest: (tab.kw ? tab.live.min : tab.live.nmin) || 0
        now: tab.kw ? tab.flowColor : tab.live.needle < 0 ? tab.back : tab.live.engine ? tab.petrol : tab.used; used: tab.used; back: tab.back
    }
    Text1 { x: 40 * u; y: 312 * u; size: 28 * u; color: Style.ambiance.color_info; visible: tab.live.record === 0; text: "Since this page was opened (drives are not recorded)" }
    Row {                                         // this drive: every minute | every 5 minutes
        x: 26 * u; y: 300 * u
        visible: tab.live.record !== 0
        spacing: 10 * u
        Repeater {
            model: ["Minute by minute", "Every " + tab.every]
            Item {
                property bool chosen: tab.fives === (index === 1)
                width: choice.width + 28 * u; height: 50 * u
                Text1 { id: choice; x: 14 * u; y: 12 * u; size: 28 * u; color: parent.chosen ? Style.ambiance.color_white : Style.ambiance.color_info; text: modelData }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(2, 3 * u); color: Style.ambiance.color_1; visible: parent.chosen }
                MouseArea { anchors { fill: parent; topMargin: -14 * tab.u; bottomMargin: -22 * tab.u } onClicked: tab.fives = index === 1 }       // bigger than it looks, for a finger
            }
        }
    }
    Legend {
        anchors { right: parent.right; rightMargin: 40 * u }
        y: 312 * u
        size: 28 * u
        names: [[tab.used, tab.fives ? "Battery" : tab.kw ? "Used" : "Drive power"], [tab.back, "Won back"]].concat(tab.has.both ? [[tab.petrol, tab.fives ? "Petrol" : "Petrol engine on"]] : [])
    }
    DriveChart {
        id: course
        x: 40 * u; y: 356 * u
        width: parent.width - 80 * u; height: 177 * u
        u: tab.u
        drive: tab.reader ? tab.reader.drive : ({})
        bars: tab.fives ? drive.bars || [] : null
        gauge: tab.known && !tab.kw
        hybrid: tab.has.both
    }
    Text1 {
        anchors.horizontalCenter: parent.horizontalCenter; y: 440 * u; size: 28 * u; color: Style.ambiance.color_info         // between two lines of the empty chart
        visible: tab.fives && !(course.bars && course.bars.length)
        text: "The car gives these values every " + tab.every
    }
}
