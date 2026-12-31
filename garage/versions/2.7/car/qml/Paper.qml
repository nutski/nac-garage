// One paper, over the list (Papers.qml): a new one (first its kind), one to change, or one that ran out, filled in again. The paper counts: its last day can
// always be changed. Nothing is saved before "Save"; helper.sh checks it and writes it.
import QtQuick 2.0
import UiKit 1.0
import "Dates.js" as D

Page {
    id: paper
    property var garage: null
    property var reader: null
    property var list: []                         // the papers that are there: only one inspection and one insurance
    property var old: null                        // the paper that is changed; null: a new one
    property var e: null                          // what is on the screen (Dates.js: start, editing, renewed); null: the kind is still to be chosen
    property string said
    property bool sure: false                     // "Delete?"
    property bool typing: false                   // the keyboard is open
    readonly property var km: reader && reader.live.odo !== undefined ? reader.live.odo : undefined
    readonly property var now: garage ? garage.day : new Date()
    readonly property var spans: e && e.kind !== "other" ? D.SPANS[e.kind] : []
    readonly property real s: Math.min(u, width / 1280)            // the rows are wide: on the 7-inch screen the width counts
    signal done()
    title: !e ? "Add" : e.again ? "Renew" : old ? D.title(old) : e.kind === "other" ? "Own reminder" : D.LONG[e.kind]
    taken: garage ? garage.taken : 0
    onBack: if (typing) typing = false; else done()

    function change(values) { var c = {}; for (var k in e) c[k] = e[k]; for (var k2 in values) c[k2] = values[k2]; e = c; said = "" }
    function firstDay(d) { change(e.span ? {first: d, last: D.lastDay(e.kind, d, e.span)} : {first: d}) }
    function lasting(n) { var s = spans[n]; change(s ? {span: s, last: D.lastDay(e.kind, e.first, s)} : {span: null}) }
    function lastIs(d) { change({last: d, span: D.spanOf({kind: e.kind, first: e.first, last: d})}) }
    function dueOn(d) { var t = D.today(now); change({last: d, first: D.number(d) >= D.number(t) ? t : d}) }           // an own reminder counts from today
    function spanNumber() { for (var i = 0; i < spans.length; i++) if (e && e.span && spans[i].word === e.span.word) return i; return spans.length }
    function has(kind) { return list.some(function(p) { return p.kind === kind }) }
    function save() {
        if (e.kind === "vignette" && !e.name || e.kind === "other" && !e.name) { typing = true; return }
        if (e.kind === "other" && !e.byDate && !e.byKm) { said = "By date, by distance, or both?"; return }
        var words = D.words(e, km, old)
        if (words === null) { said = "The car has not said its distance yet. Try again in a moment."; return }
        reader.ask(old ? "paper set " + old.id + " " + words : "paper add " + e.kind + " " + words, 10,
                   function(ok, text) { if (ok) { paper.garage.readPapers(); paper.done() } else paper.said = text })
    }
    function remove() {
        reader.ask("paper del " + old.id, 10, function(ok, text) { paper.sure = false; if (ok) { paper.garage.readPapers(); paper.done() } else paper.said = text })
    }

    Column {                                      // a new one: first, what it is
        visible: !paper.e
        anchors.centerIn: parent
        spacing: 24 * paper.s
        Text1 { anchors.horizontalCenter: parent.horizontalCenter; size: 40 * paper.s; color: Style.ambiance.color_info; text: "What do you want to add?" }
        Repeater {
            model: ["itp", "rca", "vignette", "other"]
            LabelButton {
                objectName: "kind " + modelData
                anchors.horizontalCenter: parent.horizontalCenter
                width: 560 * paper.s; height: 96 * paper.s
                visible: !(modelData === "itp" && paper.has("itp")) && !(modelData === "rca" && paper.has("rca"))
                text: modelData === "other" ? "Own reminder" : D.LONG[modelData]
                onClicked: { paper.e = D.start(modelData, paper.now); if (modelData === "vignette") paper.typing = true }
            }
        }
    }

    Column {                                      // what is known about it
        visible: !!paper.e
        x: 30 * paper.s; width: parent.width - 60 * paper.s
        Item {                                    // its name
            visible: !!paper.e && (paper.e.kind === "vignette" || paper.e.kind === "other")
            width: parent.width; height: 100 * paper.s
            Text1 { anchors.verticalCenter: parent.verticalCenter; size: 32 * paper.s; color: Style.ambiance.color_info; text: "Name" }
            Text1 { x: 300 * paper.s; width: parent.width - 560 * paper.s; anchors.verticalCenter: parent.verticalCenter; size: 42 * paper.s; elide: Text.ElideRight
                    text: paper.e ? D.spoken(paper.e.name) : "" }
            LabelButton { objectName: "rename"; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 220 * paper.s; height: 80 * paper.s; text: "Change"; onClicked: paper.typing = true }
        }
        Item {                                    // the first day, or the day it was passed
            visible: !!paper.e && paper.e.kind !== "other"
            width: parent.width; height: 100 * paper.s
            Text1 { anchors.verticalCenter: parent.verticalCenter; size: 32 * paper.s; color: Style.ambiance.color_info; text: paper.e && paper.e.kind === "itp" ? "Passed on" : "First day" }
            DateStep { objectName: "first day"; x: 270 * paper.s; anchors.verticalCenter: parent.verticalCenter; u: paper.s; value: paper.e && paper.e.first ? paper.e.first : D.today(paper.now); onPicked: paper.firstDay(day) }
        }
        Item {                                    // how long
            visible: !!paper.e && paper.e.kind !== "other"
            width: parent.width; height: 100 * paper.s
            Text1 { anchors.verticalCenter: parent.verticalCenter; size: 32 * paper.s; color: Style.ambiance.color_info; text: "Valid for" }
            Choice {
                x: 300 * paper.s; anchors.verticalCenter: parent.verticalCenter; u: paper.s
                wide: (paper.spans.length > 3 ? 115 : 180) * paper.s
                names: paper.spans.map(function(s) { return s.word }).concat("own")
                chosen: paper.spanNumber()
                onPicked: paper.lasting(number)
            }
        }
        Item {                                    // the last day, always shown and can be changed
            visible: !!paper.e && paper.e.kind !== "other"
            width: parent.width; height: 100 * paper.s
            Text1 { anchors.verticalCenter: parent.verticalCenter; size: 32 * paper.s; color: Style.ambiance.color_info; text: "Valid to" }
            DateStep { objectName: "last day"; x: 270 * paper.s; anchors.verticalCenter: parent.verticalCenter; u: paper.s; value: paper.e && paper.e.last ? paper.e.last : D.today(paper.now); onPicked: paper.lastIs(day) }
        }
        Item {                                    // an own reminder: by date
            visible: !!paper.e && paper.e.kind === "other"
            width: parent.width; height: 110 * paper.s
            Text1 { anchors.verticalCenter: parent.verticalCenter; size: 32 * paper.s; color: Style.ambiance.color_info; text: "On a date" }
            ToggleSwitch { objectName: "by date"; x: 270 * paper.s; anchors.verticalCenter: parent.verticalCenter; checkable: false; checked: !!paper.e && paper.e.byDate
                           onClicked: paper.change({byDate: !paper.e.byDate}) }
            DateStep { objectName: "due day"; visible: !!paper.e && paper.e.byDate; x: 455 * paper.s; anchors.verticalCenter: parent.verticalCenter; u: 0.85 * paper.s
                       value: paper.e && paper.e.last ? paper.e.last : D.today(paper.now); onPicked: paper.dueOn(day) }
        }
        Item {                                    // ... by distance
            visible: !!paper.e && paper.e.kind === "other"
            width: parent.width; height: 110 * paper.s
            Text1 { anchors.verticalCenter: parent.verticalCenter; size: 32 * paper.s; color: Style.ambiance.color_info; text: "By distance" }
            ToggleSwitch { objectName: "by distance"; x: 270 * paper.s; anchors.verticalCenter: parent.verticalCenter; checkable: false; checked: !!paper.e && paper.e.byKm
                           onClicked: paper.change({byKm: !paper.e.byKm}) }
            Row {
                visible: !!paper.e && paper.e.byKm
                x: 480 * paper.s; anchors.verticalCenter: parent.verticalCenter
                StepButton { objectName: "km down"; sign: "picto_moin"; u: paper.s; onStepped: paper.change({every: Math.max(1000, paper.e.every - 1000 * times)}) }
                Text1 { width: 330 * paper.s; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; size: 36 * paper.s; text: paper.e ? "every " + D.thousands(paper.e.every) + " km" : "" }
                StepButton { objectName: "km up"; sign: "picto_plus"; u: paper.s; onStepped: paper.change({every: Math.min(500000, paper.e.every + 1000 * times)}) }
            }
        }
        Text1 {                                   // ... at which distance that is
            visible: !!paper.e && paper.e.kind === "other" && paper.e.byKm
            x: 300 * paper.s; size: 28 * paper.s; color: Style.ambiance.color_info
            readonly property var at: !paper.e ? null : !paper.e.again && paper.old && paper.old.km0 !== null && paper.old.km1 - paper.old.km0 === paper.e.every ? paper.old.km1 :
                                      paper.km === undefined ? null : paper.km + paper.e.every
            text: at === null ? "The car has not said its distance yet." : "due at " + D.thousands(at) + " km" + (paper.km === undefined ? "" : ", it is at " + D.thousands(paper.km) + " km now")
        }
    }

    Text1 {
        anchors { left: parent.left; leftMargin: 30 * paper.s; right: buttons.left; rightMargin: 20 * paper.s; verticalCenter: buttons.verticalCenter }
        size: 28 * paper.s; wrapMode: Text.WordWrap; maximumLineCount: 2; color: Style.ambiance.color_orange; text: paper.said
    }
    Row {
        id: buttons
        visible: !!paper.e
        anchors { right: parent.right; rightMargin: 20 * paper.s; bottom: parent.bottom; bottomMargin: 12 * paper.s }
        spacing: 20 * paper.s
        LabelButton { objectName: "delete"; visible: !!paper.old; width: 220 * paper.s; height: 88 * paper.s; text: "Delete"; onClicked: paper.sure = true }
        LabelButton { objectName: "save"; width: 220 * paper.s; height: 88 * paper.s; text: "Save"; onClicked: paper.save() }
    }

    NameKeys {
        anchors.fill: parent
        visible: paper.typing
        onVisibleChanged: if (visible) name = paper.e ? paper.e.name : ""
        names: paper.e && paper.e.kind === "vignette" ? D.COUNTRIES : D.OWN
        onDone: { paper.change({name: name}); paper.typing = false }
    }
    Sheet {
        visible: paper.sure
        title: "Delete this?"
        text: paper.old ? D.title(paper.old) + "\nIts reminders end with it." : ""
        buttons: ["Delete", "Keep it"]
        onChosen: if (number === 0) paper.remove(); else paper.sure = false
    }
}
