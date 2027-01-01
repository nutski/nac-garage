// Papers: inspection, insurance, vignettes and your own reminders, with what comes next in each. The car's own service numbers stand below them.
// A tap on a line changes, renews or deletes it (Paper.qml). When it reminds: Dates.js; the reminder itself is on the start page (Home.qml).
import QtQuick 2.0
import UiKit 1.0
import "Format.js" as F
import "Dates.js" as D

Page {
    id: page
    property var garage: null
    property var reader: null
    property string want: "c"
    property int every: 2000
    readonly property bool papers: true           // no reminder over this page: what is due is orange in the list (Home.qml)
    readonly property var list: garage ? garage.papers : []
    readonly property var now: garage ? garage.day : new Date()
    readonly property var km: reader && reader.live.odo !== undefined ? reader.live.odo : undefined
    readonly property string service: reader ? D.service(F.value(reader.car, 632), F.value(reader.car, 633)) : ""       // not a paper, and not reminded: the car does that
    title: "Papers"
    taken: garage ? garage.taken : 0

    function edit(old, e) { editor.old = old; editor.e = e; editor.said = ""; editor.sure = false; editor.typing = false; editor.visible = true }
    function renew(id) {                          // from the reminder on the start page: the same again, filled in
        var p = list.filter(function(x) { return x.id === id })[0]
        if (p) edit(p, D.renewed(p, now, km))
    }
    onListChanged: if (garage && garage.renew && list.length) { var id = garage.renew; garage.renew = 0; renew(id) }
    onGarageChanged: if (garage) garage.readPapers()

    ListView {
        id: view
        anchors { left: parent.left; leftMargin: 30 * page.u; right: scroller.left; top: parent.top; bottom: add.top; bottomMargin: 8 * page.u }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: page.list.length + (page.service !== "" ? 1 : 0)
        delegate: Item {
            readonly property var paper: index < page.list.length ? page.list[index] : null
            readonly property bool late: !!paper && D.orange(paper, page.now, page.km)
            width: view.width; height: view.height / 5
            Rectangle { anchors.fill: parent; color: Style.ambiance.global_button_background_color_down; visible: touch.pressed }
            Text1 { id: name; width: 430 * page.u; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; size: 36 * page.u; text: paper ? D.title(paper) : "Service, from the car" }
            Text1 {
                x: 440 * page.u; anchors.baseline: name.baseline; size: 28 * page.u; color: Style.ambiance.color_info
                text: paper ? D.about(paper) : ""
            }
            Text1 {
                anchors { right: parent.right; rightMargin: 16 * page.u; baseline: name.baseline }
                size: 34 * page.u
                color: late ? Style.ambiance.color_orange : paper ? Style.ambiance.color_1 : Style.ambiance.color_info
                text: paper ? D.ahead(paper, page.now, page.km) : page.service
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Math.max(1, ScreenInfo.dpiPx(1)); color: Style.ambiance.color_3 }
            MouseArea { id: touch; objectName: paper ? "paper " + paper.id : "service"; anchors.fill: parent; enabled: !!paper; onClicked: page.edit(paper, D.editing(paper, page.now)) }
        }
    }
    Scroller { id: scroller; anchors { right: parent.right; rightMargin: 10 * page.u; top: view.top; bottom: view.bottom } width: ScreenInfo.dpiPx(56); list: view; line: view.height / 5 }
    Text1 {
        visible: page.list.length === 0
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: view.verticalCenter }
        width: parent.width - 120 * page.u; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3
        size: 34 * page.u; color: Style.ambiance.color_info
        text: "Nothing yet. Add the inspection, the insurance, vignettes or a reminder of your own, and Garage says when they are due."
    }
    LabelButton {
        id: add
        objectName: "add paper"
        anchors { right: parent.right; rightMargin: 20 * page.u; bottom: parent.bottom; bottomMargin: 10 * page.u }
        width: 220 * page.u; height: 84 * page.u
        visible: page.list.length < 12
        text: "Add"
        onClicked: page.edit(null, null)
    }

    Paper {
        id: editor
        visible: false
        parent: page                              // over the header too: it has its own back arrow
        anchors.fill: parent
        garage: page.garage
        reader: page.reader
        list: page.list
        onDone: visible = false
    }
}
