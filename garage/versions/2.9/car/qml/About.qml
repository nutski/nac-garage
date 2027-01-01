// About Garage: who made it, the licence, and which version this is. Only text; nothing is read from the car.
import QtQuick 2.0
import UiKit 1.0

Page {
    id: page
    property var garage: null
    property var reader: null
    property string want: "l"
    property int every: 5000
    property string version: ""
    title: "About"

    onReaderChanged: if (reader) reader.read("/opt/garage/run/version", function(text) { if (page) page.version = text.trim() })

    Text1 {
        x: 60 * page.u; y: 30 * page.u; size: 56 * page.u
        text: "Garage"
    }
    Text1 {
        x: 60 * page.u; y: 100 * page.u; size: 28 * page.u
        color: Style.ambiance.color_info
        text: page.version === "" ? "" : "Version " + page.version
    }
    Text1 {
        x: 60 * page.u; y: 170 * page.u; width: parent.width - 120 * page.u; size: 30 * page.u; maximumLineCount: 12
        wrapMode: Text.WordWrap
        text: "Made by bogdancraciun67, for the NAC Wave 4 of Peugeot and sister cars.\n" +
              "Copyright \u00a9 2026 bogdancraciun67. Free to use, to test and to share; not for sale or any commercial use (PolyForm Noncommercial 1.0.0).\n" +
              "github.com/bogdancraciun67/nac-garage"
    }
    Text1 {
        x: 60 * page.u; y: 410 * page.u; width: parent.width - 120 * page.u; size: 24 * page.u; maximumLineCount: 8
        wrapMode: Text.WordWrap
        color: Style.ambiance.color_info
        text: "Garage only reads what the car sends and only adds its own pages. It is not a product of Peugeot or Stellantis, and comes without any warranty: the car's own displays and warnings stay the reference. Tested on a 508 Hybrid and an e-2008; other cars are being tried with their owners."
    }
}
