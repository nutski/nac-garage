// The settings of a mod: what it has now, sliders and choices, and for the map in the cluster a picture of the part that is shown.
// Nothing is changed before "Apply"; helper.sh checks every value again and keeps the settings from before.
// Below them stand all other settings of the mod as they are in its file, also ones newer than Garage: only to be read.
import QtQuick 2.0
import QtQuick 2.0 as Quick
import UiKit 1.0
import "Mods.js" as M

Item {
    id: tab
    property var page_: null                      // Mods.qml
    readonly property real u: height / 533
    readonly property var mods: page_ && page_.garage ? page_.garage.mods.filter(function(m) { return M.offered(m.id, m.set, tab.about(m)).length || M.others(m).length }) : []
    function about(m) { return M.context(m, page_ && page_.garage ? page_.garage.mods : [], page_ && page_.garage ? page_.garage.conf.screen : "") }
    readonly property var order: {
        var ids = mods.map(function(m) { return m.id }), first = ["06", "05", "03", "10", "08", "28"].filter(function(id) { return ids.indexOf(id) >= 0 })
        return first.concat(ids.filter(function(id) { return first.indexOf(id) < 0 }))
    }
    readonly property var ctx: mod ? about(mod) : ({})
    readonly property var rows: mod ? M.offered(mod.id, mod.set, ctx) : []
    readonly property var others: mod ? M.others(mod) : []
    property int at: 0
    readonly property string id_: order[at] || ""
    readonly property var mod: id_ ? mods.filter(function(m) { return m.id === tab.id_ })[0] : null
    readonly property var before: mod ? M.values(mod.id, mod.set || {}, ctx) : ({})
    property var now: ({})
    property bool busy: false
    property string said
    property bool good: true
    readonly property string words: mod && now.of === mod.id ? M.changes(mod.id, now, before, mod.set || {}, ctx) : ""
    onBeforeChanged: reset()
    Component.onCompleted: reset()
    function reset() { var n = {of: id_}; for (var k in before) n[k] = before[k]; now = n }
    function change(key, value) { var n = {}; for (var k in now) n[k] = now[k]; n[key] = value; now = n; said = "" }
    function send(request) {
        busy = true; said = ""
        page_.reader.ask(request, 130, function(ok, text) {
            tab.busy = false; tab.good = ok; tab.said = text
            if (ok) tab.page_.garage.readMods()
        })
    }

    Text1 { visible: tab.order.length === 0; anchors.centerIn: parent; size: 34 * u; color: Style.ambiance.color_info; text: "There is no mod with settings on this NAC" }

    // left: which mod, and what it means
    Text1 { x: 25 * u; y: 16 * u; width: 496 * u; elide: Text.ElideRight; size: 27 * u; color: Style.ambiance.color_info; text: tab.mod ? M.name(tab.id_, tab.mod).toUpperCase() : "" }
    Item {                                        // to the next mod with settings
        visible: tab.order.length > 1
        x: 25 * u; y: 428 * u; width: 496 * u; height: 90 * u
        Repeater {
            model: ["\u2039", "\u203a"]
            Item {
                x: index ? parent.width - width : 0; width: 120 * u; height: parent.height
                Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: tap.pressed }
                Text1 { anchors.centerIn: parent; size: 64 * u; font.family: Style.ambiance.font_2; text: modelData }
                MouseArea { id: tap; anchors.fill: parent; enabled: !tab.busy; onClicked: { tab.said = ""; list.contentY = 0; tab.at = (tab.at + (index ? 1 : tab.order.length - 1)) % tab.order.length } }
            }
        }
        Text1 { anchors.centerIn: parent; size: 28 * u; color: Style.ambiance.color_info; text: "Mod " + (tab.at + 1) + " of " + tab.order.length }
    }
    Item {                                        // the phone's picture of 800 x 480, and the part of it that the cluster shows
        id: frame
        visible: tab.id_ === "06" && tab.rows.length > 0 && !!tab.mod.set
        x: 25 * u; y: 60 * u; width: 496 * u; height: 298 * u
        readonly property real k: width / 800
        readonly property var part: visible && tab.now.zoom ? M.part(tab.now, tab.mod.set) : [0, 0, 800, 480]
        clip: true
        Rectangle { anchors.fill: parent; color: "transparent"; border { width: Math.max(1, 2 * u); color: Style.ambiance.color_info } }
        Rectangle { x: 50 * frame.k; y: 330 * frame.k; width: 700 * frame.k; height: 14 * frame.k; color: Style.ambiance.color_4 }
        Rectangle { x: 180 * frame.k; y: 60 * frame.k; width: 14 * frame.k; height: 400 * frame.k; color: Style.ambiance.color_4 }
        Rectangle { x: 392 * frame.k; y: 40 * frame.k; width: 20 * frame.k; height: 400 * frame.k; color: Style.ambiance.color_power }
        Rectangle {                               // the car: about there it stands in Google Maps, at nine tenths of the height that is left for it
            x: 382 * frame.k; y: (0.9 * (480 - (tab.now.inset_bottom || 0)) - 20) * frame.k; width: 40 * frame.k; height: width; rotation: 45; color: Style.ambiance.color_white
        }
        Rectangle {
            x: frame.part[0] * frame.k; y: frame.part[1] * frame.k; width: frame.part[2] * frame.k; height: frame.part[3] * frame.k
            color: "transparent"
            border { width: Math.max(2, 4 * u); color: Style.ambiance.color_1 }
        }
    }
    Text1 {
        x: 25 * u; y: (frame.visible ? 368 : 66) * u; width: 496 * u
        size: 26 * u
        maximumLineCount: frame.visible ? 1 : 11
        wrapMode: Text.WordWrap
        color: Style.ambiance.color_info
        text: frame.visible ? "In the frame: what the cluster shows" : tab.mod ? M.explain(tab.mod, tab.ctx) : ""
    }

    // right: the values
    Quick.ListView {
        id: list
        x: 575 * u; y: 6 * u; width: parent.width - x - 40 * u; height: 402 * u
        clip: true
        boundsBehavior: Quick.Flickable.StopAtBounds
        snapMode: Quick.ListView.SnapToItem
        model: tab.rows.length + tab.others.length
        delegate: Item {
            id: line
            readonly property var p: tab.rows[index] || ({name: "", key: ""})
            readonly property var other: tab.others[index - tab.rows.length] || null
            readonly property var value: tab.now[p.key]
            width: list.width; height: list.height / 3
            Text1 { y: 6 * u; size: 28 * u; color: Style.ambiance.color_info; text: line.other ? line.other[0] + "   \u00b7   laptop only" : M.label(line.p, tab.ctx) }
            Text1 { visible: !!line.other; y: 48 * u; width: parent.width; elide: Text.ElideRight; size: 34 * u; text: line.other ? (line.other[1] === "" ? "--" : line.other[1]) : "" }
            Loader { y: 34 * u; width: parent.width; height: parent.height - y; sourceComponent: line.other || !line.p.key ? null : line.p.names ? words : slider }
            Component {
                id: slider
                Stepper {
                    u: tab.u
                    room: 150 * u
                    enabled: !tab.busy
                    from: line.p.from || 0; to: line.p.to || 1; step: line.p.step || 1; unit: line.p.unit || ""
                    known: line.value !== undefined
                    value: line.value === undefined ? line.p.start || from : line.value
                    onMoved: tab.change(line.p.key, value)
                }
            }
            Component {
                id: words
                Item {
                    Choice {
                        anchors.right: parent.right
                        u: tab.u
                        wide: (line.p.word ? 160 : 120) * tab.u
                        enabled: !tab.busy
                        names: line.p.names || []
                        chosen: line.p.values ? line.p.values.indexOf(line.value) : -1
                        onPicked: tab.change(line.p.key, line.p.values[number])
                    }
                }
            }
        }
    }
    Rectangle {                                   // where the list stands
        visible: list.contentHeight > list.height + 1
        x: parent.width - 20 * u; y: list.y; width: 6 * u; height: list.height
        color: Style.ambiance.color_4
        Rectangle { width: parent.width; height: list.visibleArea.heightRatio * parent.height; y: list.visibleArea.yPosition * parent.height; color: Style.ambiance.color_1 }
    }

    Rectangle { visible: tab.id_ !== ""; x: 575 * u; y: 414 * u; width: parent.width - x - 40 * u; height: Math.max(1, ScreenInfo.dpiPx(2)); color: Style.ambiance.color_1 }
    Row {
        visible: tab.rows.length > 0 && !tab.busy
        x: 560 * u; y: 420 * u
        LabelButton { width: label.implicitWidth + 40 * u; height: 64 * u; text: "Apply"; enabled: tab.words !== ""; onClicked: tab.send("adjust " + tab.id_ + " " + tab.words) }
        LabelButton { width: label.implicitWidth + 40 * u; height: 64 * u; text: "Back to before"; enabled: !!tab.mod && tab.mod.older === 1; onClicked: tab.send("before " + tab.id_) }
        LabelButton {
            width: label.implicitWidth + 40 * u; height: 64 * u; text: "Standard"
            enabled: tab.rows.length > 0 && !M.same(M.standard(tab.id_, tab.mod.set || {}, tab.ctx), tab.now)
            onClicked: { var s = M.standard(tab.id_, tab.mod.set || {}, tab.ctx); for (var k in s) tab.change(k, s[k]) }
        }
    }
    Text1 { visible: tab.busy; x: 580 * u; y: 434 * u; size: 34 * u; color: Style.ambiance.color_info; text: "One moment" }
    Text1 {                                       // one line or two, between the buttons and the tabs
        visible: tab.id_ !== ""
        x: 580 * u; y: 477 * u; width: parent.width - x - 30 * u; height: 56 * u
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
        size: 22 * u
        color: tab.said && !tab.good ? Style.ambiance.color_orange : Style.ambiance.color_info
        text: tab.said ? tab.said : tab.rows.length === 0 ? "These settings are changed with the laptop." : tab.words !== "" ? "Not applied yet. Only while the car stands." : tab.id_ === "06" ? "Car higher up, size, colours: from the next time the phone is plugged in. The rest: after a restart of the NAC." : "Counts after the next restart of the NAC."
    }
}
