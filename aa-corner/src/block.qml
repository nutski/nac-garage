    // >>> NACU 29-aa-corner: battery, range and outside temperature over Android Auto and CarPlay. Not in the band, which is invisible then, but beside it in the same window.
    // Only this loader is added here; if its file has a fault or is gone, the band is as before. The uninstaller removes these lines.
    // The car builds the band first and puts it on the screen only afterwards, so the loader follows its parent: a parent looked for once is not there yet (30.12).
    Loader {
        id: nacu29Corner
        parent: @ROOT@.parent ? @ROOT@.parent : @ROOT@
        x: parent === @ROOT@ ? 0 : @ROOT@.x; y: parent === @ROOT@ ? 0 : @ROOT@.y; width: 320; height: 720
        source: "file:///opt/nac-unchained/features/29-aa-corner/Corner.qml"
        onParentChanged: console.log("NACU29 corner " + (parent === @ROOT@ ? "is still inside the band" : "is beside the band"))
        Binding { target: nacu29Corner.item; property: "on"; value: @ROOT@.nacu03Hidden === true }
    }
    // <<< NACU 29-aa-corner
