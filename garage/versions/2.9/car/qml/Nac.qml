// The car's own screens that Garage can open. Only here Garage talks to the car's program; without it the pages still work.
import QtQuick 2.0
import InternetApi 1.0

QtObject {
    function energy() { InternetApi.requestVehicleScreen(InternetApiTypes.PanelLaunch_Hybrid) }
    function trip() { InternetApi.requestVehicleScreen(InternetApiTypes.PanelLaunch_OBC) }
    function amplify() { InternetApi.requestMultiDriveScreen() }
}
