// The car with its battery, motors and wheels, drawn with the car's own pictures, and the values beside the parts they belong to.
// A value the car does not send is "--". The electric car also has what is worked out, with a "\u2248": kW, the warmth of its battery, the least and the most range (Reach.js).
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Car.js" as Car

Item {
    id: tab
    property var owner: null                      // the page: v(), has, car, live
    property var past: null                       // Past.qml
    readonly property var look: past ? past.look : undefined                                // how far it goes: at least, at most
    readonly property var drive: live.drive && live.drive.moved ? live.drive : ({})
    readonly property var heat: F.splitNow(live).heat                                      // kW of heating and climate
    readonly property real u: height / 533
    readonly property var has: owner ? owner.has : Car.NOTHING
    readonly property bool hybrid: has.both       // a petrol engine beside the motor
    readonly property var live: owner ? owner.live : ({})
    readonly property var car: owner ? owner.car : ({})
    function v(key) { return owner ? owner.v(key) : undefined }

    // the pictures: from the car's own list, and if that does not answer, the same ones as files. For a car whose number is known better than the list may say (the 508 PSE), the files come first
    property int source_: 0                       // which of the two, 2 none
    function link(part) {
        var list = "image://carline/asset_PHEV/" + part, files = has.carline ? "file:///media/datastore/ui/HMIResources/Universes/Pixel_hd/projects/carline_" + has.carline + "/images/asset_PHEV/" + part + ".png" : ""
        return part === "" || source_ > 1 ? "" : (has.byNumber ? [files, list] : [list, files])[source_]
    }
    function failed() { later.start() }           // not in the middle of loading
    Timer { id: later; interval: 1; onTriggered: if (tab.source_ < 2) tab.source_++ }

    readonly property var level: F.level(live)
    readonly property int bars: level === undefined ? 0 : Math.max(0, Math.min(8, Math.round(level / 12.5)))
    readonly property int flow: live.flow || 0    // 1 using, 2 winning back, 3 charged by the engine, 4 at the cable
    readonly property bool counts: live.kw !== undefined || has.reach > 0                  // kW, not the % of a needle
    readonly property bool moves: live.speed > 0
    // the 508 says what its motor does (3: it charges, driven by the wheels or by the engine); the e-2008 only shows it in the power of its battery, or without that in the power of its drive
    readonly property int motor: hybrid ? live.motor || 0 : flow === 2 ? 2 : moves && (live.kw === undefined ? live.needle > 0 : flow === 1) ? 1 : 0
    readonly property bool rear: hybrid && has.rear          // a second motor at the back (508 PSE)
    readonly property int motor2: rear ? live.motor2 || 0 : 0
    readonly property string rearText: live.motor2 === undefined ? F.NONE : ["Off", "Driving", "Slowing the car"][motor2] || F.NONE
    readonly property string motorText: hybrid ? (live.motor === undefined ? F.NONE : ["Off", "Driving", "Slowing the car", live.needle < 0 ? "Slowing the car" : "Charging"][motor] || F.NONE) :
                                        live.kw === undefined && live.needle === undefined ? F.NONE : ["At rest", "Driving", "Winning back"][motor]
    readonly property var won: live.drive ? live.drive.won : undefined      // km won by slowing down, as the car counts them
    readonly property var rpm: v(370) === undefined ? v(366) : v(370)
    readonly property bool engine: hybrid && live.engine === 1

    Item {                                        // from behind to the front, as on the car's own page
        id: whole
        x: (parent.width - 1280 * u) / 2 + 62 * u; y: -49 * u
        CarPart { page: tab; part: "batterie/batt_empty"; at_x: 627; at_y: 283; wide: 216; high: 136 }
        CarPart { page: tab; part: tab.bars ? "batterie/batt_0" + tab.bars : ""; at_x: 627; at_y: 283; wide: 216; high: 136 }
        CarPart { page: tab; must: false; part: tab.rear ? "mel_ar/mel_ar_off" : ""; at_x: 751; at_y: 266; wide: 192; high: 88 }       // the rear motor with its cable, and over it the green or blue one
        CarPart { page: tab; must: false; part: tab.rear ? "mel_ar/mel_ar_" + (["off", "traction", "charge"][tab.motor2] || "off") : ""; at_x: 751; at_y: 266; wide: 192; high: 88 }
        CarPart { page: tab; part: "mel_ar/wheel_ar"; at_x: 667; at_y: 216; wide: 424; high: 320 }
        CarPart { page: tab; part: "mel_av/wheel_av"; at_x: 279; at_y: 303; wide: 504; high: 320 }
        CarPart { page: tab; part: !tab.hybrid ? "" : tab.engine ? "mth/motor_th_on" : "mth/motor_th_off"; at_x: 453; at_y: 300; wide: 128; high: 136 }
        CarPart { page: tab; part: tab.motor > 1 ? "mel_av/mel_av_off" : ""; at_x: 460; at_y: 354; wide: 264; high: 136 }       // the car's green motor comes without its cable: the grey one below keeps it
        CarPart { page: tab; part: "mel_av/mel_av_" + (["off", "traction", "charge", "charge"][tab.motor] || "off"); at_x: 460; at_y: 354; wide: 264; high: 136 }
        CarPart { page: tab; part: "carline_Bkg"; at_x: 325; at_y: 98; wide: 744; high: 536 }
        // from the texts to the parts; the places are those of the picture above
        Item {
            x: -62 * u; y: 49 * u
            Line { u: tab.u; visible: tab.hybrid; from: [250, 147]; to: [440, 147] }
            Line { u: tab.u; visible: tab.hybrid; from: [440, 147]; to: [564, 283] }
            Line { u: tab.u; from: [332, 447]; to: [420, 447] }
            Line { u: tab.u; from: [420, 447]; to: [580, 363] }
            Line { u: tab.u; from: [792, 277]; to: [792, 61] }
            Line { u: tab.u; from: [tab.hybrid ? 792 : 424, 61]; to: [tab.hybrid ? 860 : 792, 61] }
            Repeater {                            // the tyres at their wheels: front left, front right, rear left, rear right
                model: [[766, 467, 660], [422, 381, 661], [1072, 283, 662], [798, 143, 663]]
                Rectangle {
                    readonly property string state_: F.word(tab.car, modelData[2])
                    readonly property bool bad: state_ === "low" || state_ === "flat"
                    visible: word.text !== F.NONE            // the 508 has never sent anything about its tyres
                    x: modelData[0] * u; y: modelData[1] * u; width: word.width + 26 * u; height: 34 * u; radius: height / 2
                    color: Qt.rgba(0, 0, 0, 0.8)
                    border { width: Math.max(1, 2 * u); color: bad ? Style.ambiance.color_orange : state_ === "OK" ? Style.ambiance.color_charge : Style.ambiance.color_4 }
                    Text1 { id: word; anchors.centerIn: parent; size: 22 * u; color: parent.bad ? Style.ambiance.color_orange : Style.ambiance.color_white; text: parent.state_ === "not monitored" ? F.NONE : parent.state_ }
                }
            }
        }
    }

    Column {
        visible: tab.hybrid
        x: 25 * u; y: 14 * u
        Text1 { size: 25 * u; color: Style.ambiance.color_info; text: "PETROL ENGINE" }
        Text1 { size: 40 * u; text: tab.rpm === undefined ? F.NONE : tab.rpm > 0 ? F.unit(tab.rpm, 0, "rpm") : "Off" }
        Item { width: 1; height: 4 * u }
        Repeater {
            model: [["Coolant", 403, "\u00b0C"], ["Oil", 486, "\u00b0C"], ["Fuel", 487, "%"], ["Fuel range", 755, "km"]]
            Row {
                spacing: 12 * u
                Text1 { size: 27 * u; color: Style.ambiance.color_info; text: modelData[0] }
                Text1 { size: 27 * u; text: F.unit(tab.v(modelData[1]), 0, modelData[2]) }
            }
        }
    }
    Column {
        x: 25 * u; y: 346 * u
        Text1 { size: 25 * u; color: Style.ambiance.color_info; text: tab.rear ? "ELECTRIC MOTORS" : "ELECTRIC MOTOR" }
        Text1 { visible: !tab.rear; size: 40 * u; text: tab.motorText }
        Repeater {
            model: tab.rear ? [["Front", tab.motorText], ["Rear", tab.rearText]] : []
            Row {
                spacing: 12 * u
                Text1 { width: 70 * u; size: 30 * u; color: Style.ambiance.color_info; text: modelData[0] }
                Text1 { size: 30 * u; text: modelData[1] }
            }
        }
        Item { width: 1; height: 4 * u }
        Row {
            spacing: 12 * u
            Text1 { id: gives; size: 27 * u; color: Style.ambiance.color_info; text: !tab.counts ? "Drive power" : tab.live.kw < 0 ? "Battery gets" : "Battery gives" }
            Item {                                // so that a "\u2248", which has another line, stands on this one
                width: power.width; height: gives.height
                Text1 { id: power; y: gives.baselineOffset - baselineOffset; size: 27 * u; text: tab.counts ? F.kw(tab.live, true) + (tab.live.kw === undefined ? "" : " kW") : F.unit(tab.live.needle, 0, "%") }
            }
        }
    }
    Item {                                        // on the e-2008 at the left: its roof is higher, and no engine needs that place
        x: tab.hybrid ? parent.width - 410 * u : 25 * u; y: 14 * u
        Text1 { size: 25 * u; color: Style.ambiance.color_info; text: "BATTERY" }
        Text1 { id: percent; y: 22 * u + 60 * u - size; size: (text.length > 4 ? 50 : 60) * u; text: F.levelText(tab.live) }
        Text1 { anchors { left: percent.right; leftMargin: 10 * u; baseline: percent.baseline } size: 30 * u; color: Style.ambiance.color_info; text: "%" }
        Column {
            visible: !tab.has.reach
            x: Math.max(155 * u, percent.width + 58 * u); y: 24 * u
            Text1 { size: 27 * u; text: tab.live.kw === undefined ? F.unit(tab.won, 1, "km") : F.kw(tab.live, true) + " kW" }
            Text1 { size: 27 * u; color: Style.ambiance.color_info; text: tab.live.kw === undefined ? "won back" : tab.live.kw > 0 ? "going out" : tab.live.kw < 0 ? "coming in" : "at rest" }
        }
        Column {
            x: tab.has.reach ? Math.max(145 * u, percent.width + 52 * u) : Math.max(290 * u, percent.width + 193 * u); y: 24 * u
            Text1 { size: 27 * u; text: F.unit(tab.v(346), 0, "km") }
            Text1 { size: 27 * u; color: Style.ambiance.color_info; text: tab.hybrid ? "EV range" : "range" }
        }
        Item {
            visible: tab.has.reach > 0
            x: Math.max(265 * u, percent.width + 172 * u); y: 24 * u
            Text1 { id: far; visible: false; size: 27 * u; text: "0" }
            Text1 { y: far.baselineOffset - baselineOffset; size: 27 * u; text: F.about(tab.live.cell, 0, "\u00b0C") }
            Text1 { y: far.height; size: 27 * u; color: Style.ambiance.color_info; text: "inside" }
        }
    }
    Item {                                        // the electric car: how far at least and at most, and what this drive takes
        visible: tab.has.reach > 0
        x: 25 * u; y: 122 * u; width: 350 * u
        Text1 { size: 34 * u; text: tab.look ? "\u2248 " + F.fixed(F.distance(tab.look.from)) + " to " + F.unit(tab.look.to, 0, "km") : F.NONE }
        Item {
            id: way
            y: 48 * u; width: 330 * u; height: 12 * u
            readonly property real one: tab.look && tab.look.to > 0 ? width / Math.max(tab.look.to, tab.v(346) || 0) : 0
            Rectangle { width: tab.look ? tab.look.to * way.one : 0; height: parent.height; radius: 3 * u; color: Style.ambiance.color_power; opacity: 0.35 }
            Rectangle { width: tab.look ? tab.look.from * way.one : 0; height: parent.height; radius: 3 * u; color: Style.ambiance.color_power }
            Rectangle { visible: tab.look !== undefined && tab.v(346) !== undefined; x: (tab.v(346) || 0) * way.one - width / 2; y: -5 * u; width: Math.max(2, 4 * u); height: parent.height + 10 * u; color: Style.ambiance.color_white }
        }
        Text1 { y: 68 * u; size: 25 * u; color: Style.ambiance.color_info; text: "least and most, by road and heating" }
        Text1 { y: 114 * u; size: 25 * u; color: Style.ambiance.color_info; text: "THIS DRIVE" }
        Text1 { y: 136 * u; size: 40 * u; text: F.perText(tab.drive, "kWh/100 km") }
        Text1 { y: 182 * u; size: 27 * u; color: Style.ambiance.color_info; text: tab.won === undefined ? "" : F.unit(tab.won, 1, "km") + " won back" }
    }
    Column {
        visible: tab.has.reach > 0
        x: parent.width - 160 * u; y: 14 * u
        Text1 { size: 25 * u; color: Style.ambiance.color_info; text: "CLIMATE" }
        Text1 { size: 36 * u; text: tab.heat === undefined ? F.NONE : F.about(tab.heat, 1, "kW") }
        Text1 { size: 27 * u; color: Style.ambiance.color_info; text: F.unit(tab.live.gauge, 0, "%") }
    }
    Column {
        x: parent.width - 160 * u; y: 346 * u
        Text1 { size: 25 * u; color: Style.ambiance.color_info; text: "12 V" }
        Text1 { size: 40 * u; text: F.unit(tab.v(399), 1, "V") }
        Text1 { size: 25 * u; color: Style.ambiance.color_info; text: "OUTSIDE" }
        Text1 { size: 34 * u; text: F.unit(tab.v(405), 1, "\u00b0C") }
    }
}
