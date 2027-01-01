// One line for each mod: name, what is not as usual, the car's switch and the button with the explanation.
import QtQuick 2.0
import QtQuick 2.0 as Quick
import UiKit 1.0
import "Format.js" as F
import "Mods.js" as M

Item {
    id: tab
    property var page_: null                      // Mods.qml
    readonly property real u: height / 533
    readonly property var garage: page_ ? page_.garage : null
    readonly property var all: garage ? garage.mods : []
    readonly property bool can: garage !== null && garage.part("switches")
    property string busy                          // the mod that is being switched
    property var said: null                       // {id, ok, text}: the last answer

    function flip(id, to) {
        busy = id; said = null
        page_.reader.ask("mod " + id + " " + to, 130, function(ok, text) {
            tab.busy = ""; tab.said = {id: id, ok: ok, text: text}
            tab.garage.readMods()
        })
    }
    function usage() {
        var s = page_ ? page_.status : ({})
        if (s.cpu === undefined) return "Not started"
        return F.fixed(100 * s.cpu / Math.max(1, s.up), 2) + " % of one processor core \u00b7 " + F.fixed(s.kb / 1024, 1) + " MB of memory" + (s.record === 0 ? " \u00b7 drives are not recorded" : "")
    }

    Quick.ListView {                              // Qt's plain list: the car's own one also talks to the speech service
        id: list
        anchors { fill: parent; leftMargin: 25 * u; rightMargin: scroller.needed ? 200 * u : 25 * u }
        clip: true
        boundsBehavior: Quick.Flickable.StopAtBounds
        model: tab.all.length + 1
        property real line: height / 5
        delegate: Item {
            id: line
            readonly property bool last: index >= tab.all.length
            readonly property var mod: last ? ({id: "", mark: "on", live: "on"}) : tab.all[index]
            readonly property var answer: tab.said && tab.said.id === mod.id ? tab.said : null
            readonly property bool there: mod.mark !== "none"
            readonly property bool own: tab.can && there && !last && M.switchable(mod.id)
            property string note: last ? tab.usage() : tab.busy === mod.id ? "One moment" : answer ? answer.text : M.note(mod, tab.garage.conf.car, tab.all)
            width: list.width; height: list.line
            Text1 {
                id: first
                y: line.note ? 20 * u : (parent.height - height) / 2
                anchors { left: parent.left; right: controls.left }
                elide: Text.ElideRight
                size: 34 * u
                color: line.there ? Style.ambiance.color_white : Style.ambiance.color_info
                text: line.last ? "Garage's reader" : M.name(line.mod.id, line.mod)
            }
            Text1 {
                anchors { top: first.bottom; topMargin: 2 * u; left: parent.left; right: controls.left }
                elide: Text.ElideRight
                size: 24 * u
                color: line.answer && !line.answer.ok || line.mod.tripped || !line.last && M.clash(line.mod, tab.all) ? Style.ambiance.color_orange : Style.ambiance.color_info
                text: line.note
            }
            Row {
                id: controls
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 10 * u
                ToggleSwitch {
                    visible: line.own
                    anchors.verticalCenter: parent.verticalCenter
                    checkable: false
                    enabled: tab.busy === ""
                    checked: line.mod.mark === "on"
                    onClicked: if (M.INFO[line.mod.id].sure) sheet.ask(line.mod.id, checked ? "off" : "on"); else tab.flip(line.mod.id, checked ? "off" : "on")
                }
                Text1 {
                    visible: !line.own && line.there
                    width: 170 * u
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter
                    size: 32 * u
                    color: line.last || line.mod.live === "on" ? Style.ambiance.color_1 : Style.ambiance.color_info
                    text: line.last ? (tab.page_ && tab.page_.status.online === 1 ? "running" : "waiting") : line.mod.live === "on" ? "on" : "off"
                }
                VerticalSeparator { visible: !line.last; anchors.verticalCenter: parent.verticalCenter; height: 60 * u }
                IconButton {
                    visible: !line.last
                    anchors.verticalCenter: parent.verticalCenter
                    width: 128 * u; height: line.height
                    iconSource: "0079_N73Information_Little"
                    onClicked: sheet.tell(line.mod)
                }
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3; visible: !line.last }
        }
    }
    Scroller { id: scroller; list: list; line: list.line; anchors { top: parent.top; bottom: parent.bottom; right: parent.right; rightMargin: 25 * u; topMargin: 6 * u; bottomMargin: 6 * u } width: 160 * u }

    Sheet {
        id: sheet
        property string id_
        property string to                        // "" = only an explanation
        property string heading
        visible: id_ !== ""
        function tell(mod) {
            to = ""; id_ = mod.id; warning = M.warning(mod)
            heading = M.name(mod.id, mod)
            text = M.text(mod) + (mod.mark === "none" || !M.INFO[mod.id] ? "" : "\n" + (M.INFO[mod.id].when || M.WHEN)) + (mod.mark !== "none" && mod.version ? "\nVersion " + mod.version : "")
            buttons = ["Close"]
        }
        function ask(id, want) { id_ = id; to = want; heading = M.name(id); warning = ""; text = M.INFO[id].sure; buttons = ["Switch " + want, "Cancel"] }
        title: id_ ? heading : ""
        onChosen: {
            var id = id_, want = number === 0 ? to : ""
            id_ = ""
            if (want) tab.flip(id, want)
        }
    }
}
