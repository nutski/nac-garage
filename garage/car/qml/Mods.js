.pragma library
// The mods of nac_unchained as the page "Mods" shows them: names, explanations, and what can be adjusted. Mods and settings that are
// newer than this file are listed too, but only to be read. garage\tests\mods_known.py says what a newer nac_unchained has added.

var INFO = {
    "01": {name: "Android Auto starts by itself", text: "Android Auto opens as soon as the phone is plugged in, without a tap on the screen, as CarPlay does.",
           when: "A change counts from the next time the phone is plugged in."},
    "02": {name: "Wireless phone", laptop: true,
           text: "Android Auto and CarPlay without the cable. The NAC has to be a Wi-Fi hotspot for it and switches its Bluetooth off meanwhile."},
    "03": {name: "Phone on the whole screen", text: "Android Auto and CarPlay over the whole width of the screen, without the panels at the sides. It changes some bytes in the NAC's own program files and puts exactly those back when it is switched off."},
    "04": {name: "Map copy for the cluster", laptop: true, text: "The older way to bring the phone's map to the cluster. \u201cPhone map in the cluster\u201d took its place; the two are never installed together."},
    "05": {name: "Smoother screen and touch", text: "The NAC draws 49 instead of 24 pictures a second and reacts to a touch 0.09 s sooner; Android Auto is asked for 60 pictures a second. From version 4 on the map of CarPlay can be moved with a finger."},
    "06": {name: "Phone map in the cluster", text: "The phone's own navigation in the instrument cluster: its map, and the next turn on the right.",
           sure: "Unplug the phone first. The map goes away at once and only comes back after a restart of the NAC.", unplug: true},
    "07": {name: "Less in the background", laptop: true, text: "Five programs that only take measurements for the maker do not start. It is switched with the laptop only."},
    "08": {name: "Rear camera", text: "The camera picture over the whole width of the screen, larger and sharper, with its view buttons at the left and more contrast (since nac_unchained 2.2). For one camera at the back and, new, for a front and a rear one, where the picture is stretched. Only one mod can draw the camera."},
    "09": {name: "Themes", text: "Two more colour themes, Sapphire and Cashmere. The car only offers them when its coding allows all eight."},
    "10": {name: "Navi key and music", text: "The Navi key opens Android Auto or CarPlay as you left it, or the phone's map. Held for 2 seconds it opens the car's own navigation, as without a phone. And the phone's music in the instrument cluster: title and artist, with CarPlay also the cover. With Android Auto the source is then called \u201cUSB\u201d. Each setting changes a few bytes in the NAC's own program files; they are put back when it is switched off."},
    "28": {name: "Front and rear camera", again: true, text: "The camera picture over the whole width of the screen, sharper and with more contrast. Pressing the Car key twice opens the front camera. Only for cars with a camera in front and one behind, so not for the e-2008. If it makes trouble it switches itself off, and the car's own picture is back."},
    "29": {name: "Battery over the phone", text: "The battery over Android Auto and CarPlay, at the right: as a card, small, or as a panel. Swipe down from the upper edge at the right to call it, and once more to take it away; it stays as you left it. Needs \u201cPhone on the whole screen\u201d."}
}
var NOT_FOR = {"29": ["508-diesel"], "28": ["e2008", "508-pse", "508-diesel"]}       // 28 those of a front and a rear one (VisioPark 2), 08 (since 2.2) both
var CAMERAS = ["08", "28"]                  // only one of them on a car, never two
var WHEN = "A change counts after the next restart of the NAC."

function name(id, mod) {                          // a mod newer than this list: by the name of its folder, "11-lane-colours" -> "11 lane colours"
    return INFO[id] ? INFO[id].name : mod && mod.name ? "Mod " + mod.name.replace(/-/g, " ") : "Mod " + id
}
function text(mod) { return INFO[mod.id] ? INFO[mod.id].text : "This mod is newer than this version of Garage, so Garage only shows it. It is changed with the laptop." }
function switchable(id) { return !!INFO[id] && !INFO[id].laptop }

// the other camera mod that is on the car (also switched off or only partly there), the one that is switched on first. null: none
function rival(id, all) {
    if (CAMERAS.indexOf(id) < 0 || !all) return null
    var others = all.filter(function(m) { return m.id !== id && CAMERAS.indexOf(m.id) >= 0 && m.mark !== "none" })
    return others.filter(function(m) { return m.mark === "on" })[0] || others[0] || null
}
// what stands in orange below a mod: two camera mods on the car, which only a hand can have put there
function clash(mod, all) {
    var other = mod.mark === "none" ? null : rival(mod.id, all)
    if (!other) return ""
    return mod.mark !== "on" && other.mark === "on" ? "First switch off \u201c" + name(other.id) + "\u201d" : "Two camera mods are on this car: only one can draw the camera"
}

// one line below the name: what is not as usual
function note(mod, car, all) {
    if (mod.mark === "none") {
        if (NOT_FOR[mod.id] && NOT_FOR[mod.id].indexOf(car) >= 0) return "Not for this car"
        if (all && rival(mod.id, all)) return "Not together with \u201c" + name(rival(mod.id, all).id) + "\u201d"
        if (mod.id === "04" && all.some(function(m) { return m.id === "06" && m.mark !== "none" })) return "Not together with \u201c" + INFO["06"].name + "\u201d"
        return "Not installed. Needs the laptop"
    }
    if (all && clash(mod, all)) return clash(mod, all)
    if (mod.tripped) return mod.why ? "Switched itself off: " + mod.why : "It stepped aside by itself: something did not work"
    if (mod.by === "recovery") return "Switched off by the recovery, because the NAC did not start properly"
    if (mod.live !== "none" && mod.mark !== mod.live) return (mod.mark === "on" ? "On" : "Off") + " after the next restart of the NAC"
    if (mod.id === "29" && all) {                 // it is drawn where 03 has made the band invisible
        var three = all.filter(function(m) { return m.id === "03" })[0]
        if (!three || three.live !== "on") return "Needs \u201c" + INFO["03"].name + "\u201d"
        if (three.set && String(three.set.SIDEBARS) === "0") return "Needs \u201cHide the panels at the sides\u201d (Adjust)"
    }
    if (!INFO[mod.id]) return "Newer than this Garage. Changed with the laptop"
    return ""
}
function warning(mod) {                           // for the explanation behind the "i"
    if (!mod.tripped) return ""
    return (mod.why ? "It switched itself off: " + mod.why : "It stepped aside by itself: something did not work") +
        (INFO[mod.id] && INFO[mod.id].again ? ". Switched off and on again it gets a new try." : ". More about it on the laptop.")
}
function installed(all) { return all.filter(function(m) { return m.mark !== "none" }).length }
function running(all) { return all.filter(function(m) { return m.live === "on" }).length }

// the question after a restart, from the lines of /tmp/garage/ask: "mod 05 on" is what taking back would do
function asked(text) {
    return text.split("\n").map(function(line) {
        var w = line.trim().split(" ")
        if (w[0] === "mod" && INFO[w[1]]) return "\u201c" + name(w[1]) + "\u201d is " + (w[2] === "on" ? "off" : "on") + "."
        if (w[0] === "config" && INFO[w[1]]) return "\u201c" + name(w[1]) + "\u201d has new settings."
        return ""
    }).filter(function(x) { return x })
}

// What happened since Garage was open the last time, from the lines of /opt/garage/state/news -> {title, text, mods} or null. Who writes them:
// garage.sh "crash PROGRAM" and "tripped NN ...", helper.sh "interrupted|unconfirmed|lost NN ...", rescue.sh "rescue WHEN;FAILED;TORN;MODS".
var SCREENS = {InternetApplication: "Applications", PpsApplication: "i-Cockpit Amplify"}
var MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
function news(text) {
    var title = "", lines = [], mods = false
    function add(head, line) { title = title || head; lines.push(line) }
    text.split("\n").forEach(function(line) {
        var what = line.split(" ")[0], rest = line.slice(what.length + 1).trim()
        var which = rest.split(" ").filter(function(id) { return INFO[id] }).map(function(id) { return "\u201c" + name(id) + "\u201d" }).join(", ")
        if (what === "crash") add("Garage stepped aside", (SCREENS[rest] ? "\u201c" + SCREENS[rest] + "\u201d" : "A program of the NAC") + " had crashed, and Garage took its pages away. They are back now.")
        if (what === "rescue") {
            var r = rest.split(";"), day = /^(202[5-9]|20[3-9][0-9])-([01][0-9])-([0-3][0-9])/.exec(r[0]), n = r[3] ? r[3].split(",").length : 0
            mods = mods || n > 0
            add("Garage was switched off", "The NAC " + (Number(r[1]) > 0 ? "did not start properly " + Number(r[1]) : "was torn off or restarted with the knob " + (Number(r[2]) || "several")) + " times in a row. Garage" +
                (n ? " and " + n + (n === 1 ? " mod were" : " mods were") : " was") + " switched off" + (day ? " on " + Number(day[3]) + " " + MONTHS[Number(day[2]) - 1] : "") + "." +
                (n ? " The mods stay off until you switch them on again." : ""))
        }
        if (what === "tripped" && which) {
            var one = which.indexOf("\u201d, \u201c") < 0
            mods = true
            add(one ? "A mod switched itself off" : "Mods switched themselves off", which + (one ? " did not work as it should and has" : " did not work as they should and have") +
                " switched " + (one ? "itself" : "themselves") + " off. The car has its own again. \u201cMods\u201d tells more.")
        }
        if (what === "interrupted" && which) add("A change was taken back", "The last change was interrupted. " + which + ": as before.")
        if (what === "unconfirmed" && which) add("A change was taken back", "Nobody confirmed the last change. " + which + ": as before.")
        if (what === "lost" && which) add("Older settings", "The older settings of " + which + " can't be used any more. \u201cStandard\u201d brings the mod's own values.")
    })
    return lines.length ? {title: title, text: lines.join("\n"), mods: mods} : null
}

// ---- what can be adjusted ----
// fresh: only newer versions of the mod have it; it is offered when it is in the mod's settings file
// key: as in the mod's own settings file (y and zoom together make SRC_FULL, the part of the phone's 800 x 480 picture that the cluster shows;
// since mod 06 v18, release 2.0: CROP_FULL, and CROP_FULL_ROUTE while the phone has a route. Both move together)
var ADJUST = {
    "06": [{key: "inset_bottom", name: "Android Auto: car and cards higher up", from: 0, to: 100, step: 4},
           {key: "y", name: "Picture up / down", from: 0, to: 280, step: 2},
           {key: "zoom", name: "Zoom", from: 100, to: 190, step: 5, unit: "%"},
           {key: "density", name: "Size of writing and signs", from: 100, to: 200, step: 5},
           {key: "theme", name: "Colours", names: ["Phone", "Light", "Dark"], values: [0, 1, 2]},
           {key: "TURNS", name: "Turns beside the map", names: ["Off", "Simple", "All"], values: [0, 15, 17]},
           {key: "CARPLAY_CLUSTER_FPS", name: "CarPlay: pictures a second", from: 5, to: 30, step: 1},
           {key: "CARPLAY_TURNS", name: "CarPlay: turns beside the map", names: ["Off", "On"], values: [0, 1], fresh: true}],
    "05": [{key: "FULL_FRAME_RATE", name: "Screen at 49 pictures a second", names: ["Off", "On"], values: [0, 1]},
           {key: "FAST_TOUCH", name: "Quick touch", names: ["Off", "On"], values: [0, 1]},
           {key: "AA_60FPS", name: "Android Auto at 60 pictures a second", names: ["Off", "On"], values: [0, 1]},
           {key: "CARPLAY_MAP_DRAG", name: "Move the map of CarPlay", names: ["Off", "On"], values: [0, 1], fresh: true}],
    "03": [{key: "SIDEBARS", name: "Hide the panels at the sides", names: ["Off", "On"], values: [0, 1]},
           {key: "CARPLAY_FULLSCREEN", name: "CarPlay too", names: ["Off", "On"], values: [0, 1]}],
    "08": [{key: "MENU", name: "Camera buttons", names: ["Left", "Bottom"], values: ["left", "bottom"], fresh: true, word: true},
           {key: "VIEW", name: "View", names: ["Wide", "Stretched"], values: ["wide", "stretched"], fresh: true, word: true},
           {key: "CONTRAST", name: "Contrast and colours", from: 0, to: 100, step: 5, unit: "%", fresh: true},
           {key: "zoom", name: "Zoom", from: 100, to: 150, step: 5, unit: "%"},
           {key: "zoomy", name: "Zoom around this height", from: 0, to: 100, step: 5, unit: "%", start: 50},
           {key: "rcas", name: "Sharper", from: 0, to: 100, step: 5, unit: "%"}],
    "10": [{key: "NAVI_KEY", name: "The Navi key opens, with a phone", names: ["Car", "Map", "Phone"], values: [0, 1, 2], fresh: true},
           {key: "AA_TRACK_TEXT", name: "Android Auto: title and artist", names: ["Off", "On"], values: [0, 1], fresh: true},
           {key: "CARPLAY_TEXT", name: "CarPlay: title and artist", names: ["Off", "On"], values: [0, 1], fresh: true},
           {key: "CARPLAY_COVER", name: "CarPlay: cover, with the title", names: ["Off", "On"], values: [0, 1], fresh: true},
           {key: "COVER_FRESH", name: "CarPlay: a new cover with each track", names: ["Off", "On"], values: [0, 1], fresh: true},
           {key: "CAR_KEY", name: "Car key held: camera", names: ["Off", "On"], values: [0, 1], fresh: true}],
    "28": [{key: "fullscreen", name: "Whole screen", names: ["Off", "On"], values: [0, 2]},
           {key: "rcas", name: "Sharper", from: 0, to: 100, step: 5, unit: "%"},
           {key: "contrast", name: "Contrast", from: 0, to: 100, step: 5, unit: "%"},
           {key: "vibrance", name: "Colours", from: 0, to: 100, step: 5, unit: "%"},
           {key: "black", name: "Darker black (less at night)", from: 0, to: 30, step: 2},
           {key: "denoise", name: "Less noise in the dark", from: 0, to: 100, step: 5, unit: "%"},
           {key: "double_click_camera", name: "Car key twice: front camera", names: ["Off", "On"], values: [0, 1]}],
    "29": [{key: "STYLE", name: "What is shown over the phone", names: ["Card", "Battery", "Panel"], values: [0, 1, 2], fresh: true},
           {key: "SWIPE", name: "When it is shown", names: ["Always", "By swipe"], values: [0, 1]}]
}
function numbers(text) { return /^\d+(,\d+)+$/.test(text || "") ? text.split(",").map(Number) : null }
function cuts(set) { return !!set && !set.SRC_FULL && (set.CROP_FULL !== undefined || set.SIZE_FULL !== undefined) }      // mod 06 v18 and later
// its layout for each cluster, by the height of the map there: the e-2008's (480 lines) and the 508's (314), out of the author's bases/. route: how much higher the part lies while there is a route
var CUTS = {480: {inset_bottom: 52, y: 96, route: 34, zoom: 125, density: 120}, 314: {inset_bottom: 12, y: 160, route: 12, zoom: 100, density: 120}}
function layout(set) { return CUTS[shape(set)] || null }
// what else decides which rows of the camera settings there are: how many cameras the car has (2 or 1, undefined: not known), the screen
// (7 inches: the camera cannot be laid out anew), and whether mod 28 has the "Car" key
function context(mod, all, screen) {
    return {cameras: mod && mod.cameras, small: screen === "7", full: mod && mod.rest ? mod.rest.full : undefined,
            key28: (all || []).some(function(m) { return m.id === "28" && m.mark === "on" })}
}
function offered(id, set, ctx) { return (ADJUST[id] || []).filter(function(p) {
    var c = ctx || {}
    if (id === "06" && (p.key === "y" || p.key === "zoom") && cuts(set) && !(layout(set) && numbers(set.CROP_FULL))) return false
    if (id === "08" && (p.key === "MENU" || p.key === "VIEW") && (c.small || c.full === "0")) return false
    if (id === "08" && p.key === "VIEW" && c.cameras === 2) return false              // it does nothing there
    if (id === "10" && p.key === "CAR_KEY" && (c.cameras === 1 || (c.key28 && String(set && set.CAR_KEY) !== "1"))) return false     // off is always allowed
    return !p.fresh || (set && set[p.key] !== undefined && set[p.key] !== "") }) }
// behind the name of a row that fits one kind of car only, while nobody knows which kind this is
function label(p, ctx) {
    var c = ctx || {}
    return p.name + (c.cameras === undefined && p.key === "VIEW" ? " (one camera)" : c.cameras === undefined && p.key === "CAR_KEY" ? " (two cameras)" : "")
}
// the words at the left, where the settings of mod 08 are changed
function explain(mod, ctx) {
    if (mod.id !== "08" || !offered("08", mod.set, ctx).some(function(p) { return p.key === "MENU" })) return text(mod)
    return "Left: the picture is as high as the screen. Bottom: wider, but not as high." +
        (ctx.cameras === 2 ? " The picture is stretched." : " Wide: you see more to the sides. Stretched: the factory picture, pulled wide.")
}
function others(mod) {                            // [[KEY, VALUE], ...]: every other setting of the mod, only to be read
    var list = [], shown = {SRC_FULL: 1, CROP_FULL: 1, CROP_FULL_ROUTE: 1}
    ;(ADJUST[mod.id] || []).forEach(function(p) { shown[p.key] = 1 })
    ;[mod.set, mod.rest].forEach(function(all) { for (var k in all || {}) if (!shown[k]) list.push([k, all[k]]) })
    return list
}
// as the mods' author ships them; 06 depends on the cluster: 354 lines are to be seen in the 508's (Cirocco), 480 in the e-2008's (Visteon).
// On the Cirocco the car then sits on the lower edge: there it is the height that owners of a 508 recommend for Google Maps, as tools/nac-mods/mods.py installs it
function standard(id, set, ctx) {
    if (id === "06") {
        var tall = Number(set.FULL_HEIGHT) >= 440, own = cuts(set) ? layout(set) : null
        var six = {inset_bottom: tall ? 8 : 60, y: tall ? 0 : 80, zoom: 100, density: 130, theme: 2, TURNS: 17, CARPLAY_CLUSTER_FPS: 15}
        if (cuts(set)) ["inset_bottom", "y", "zoom", "density"].forEach(function(k) { if (own) six[k] = own[k]; else delete six[k] })      // another cluster: no standard is known here
        offered(id, set).forEach(function(p) { if (p.fresh) six[p.key] = 1 })
        return six
    }
    if (id === "08") {                                // the height it zooms around has no known standard
        var eight = {zoom: 100, rcas: 0}, most = {MENU: "left", VIEW: "wide", CONTRAST: 100}
        offered(id, set, ctx).forEach(function(p) { if (p.fresh) eight[p.key] = most[p.key] })
        return eight
    }
    if (id === "28") return {fullscreen: 2, rcas: 70, contrast: 90, vibrance: 85, black: 12, denoise: 0, double_click_camera: 1}
    var s = {}
    offered(id, set, ctx).forEach(function(p) { if (!(p.key === "CAR_KEY" && ctx && ctx.key28)) s[p.key] = p.key === "NAVI_KEY" ? 2 : 1 })
    return s
}
function shape(set) {
    if (cuts(set)) {                              // the place on the cluster, else the shape of the part
        var size = numbers(set.SIZE_FULL), r = numbers(set.CROP_FULL)
        return size ? size[1] : r ? [480, 314, 354].filter(function(h) { return Math.abs(r[3] / r[2] * 800 - h) <= 4 })[0] || 0 : 0
    }
    return Number(set.FULL_HEIGHT) >= 440 ? 480 : 396
}                                                 // lines of the phone's picture at zoom 100
function part(values, set) {                      // up/down and zoom -> the part: x and width in steps of 8, y and height in steps of 2
    var full = shape(set), w = Math.round(80000 / values.zoom / 8) * 8, h = Math.round(full * w / 800 / 2) * 2
    var x = Math.round((800 - w) / 2 / 8) * 8, y = Math.max(0, Math.min(480 - h, 280, Math.round(values.y / 2) * 2))
    return [x, y, w, h]
}
function values(id, set, ctx) {                   // from the mod's own words to the page's sliders; a missing one is undefined, and so is a number that is none
    var v = {}
    offered(id, set, ctx).forEach(function(p) { if (set[p.key] !== undefined && set[p.key] !== "" && (p.word || !isNaN(Number(set[p.key])))) v[p.key] = p.word ? String(set[p.key]) : Number(set[p.key]) })
    var r = id === "06" ? numbers(set.SRC_FULL || (layout(set) && set.CROP_FULL)) : null
    if (r) {
        v.y = r[1]; v.zoom = Math.max(100, Math.min(190, Math.round(80000 / r[2] / 5) * 5))
    }
    if (id === "08") { if (v.zoom === undefined) v.zoom = 100; if (v.rcas === undefined) v.rcas = 0 }
    return v
}
function changes(id, now, before, set, ctx) {     // the words for the helper: only what is different, "" when nothing is
    var words = []
    if (id === "06" && (now.y !== before.y || now.zoom !== before.zoom)) {
        var r = part(now, set)
        words.push(cuts(set) ? "CUT=" + r.concat(Math.max(0, r[1] - layout(set).route)).join(",") : "SRC_FULL=" + r.join(","))
    }
    offered(id, set, ctx).forEach(function(p) {
        if (id === "06" && (p.key === "y" || p.key === "zoom")) return
        if (now[p.key] !== undefined && now[p.key] !== before[p.key]) words.push(p.key + "=" + now[p.key])
    })
    return words.join(" ")
}
function same(a, b) { for (var k in a) if (a[k] !== b[k]) return false; return true }
