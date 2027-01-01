.pragma library
// What the owner wants to see (Settings, page "Pages"). Two have a word about it:
//   the installer: garage.conf. A part that has its own line (OWN) is on where that line says "on"; every other one is on unless hide= names it (a list, with commas)
//   the car:       DATA/settings.txt, show.NAME=on:off = "on, and garage.conf said off then". It counts as long as garage.conf still says the same; changed in the
//                  installer since, the installer counts again
// About, Mods and Settings are always there. run/garage.sh (shown, for run/helper.sh and the recorder) has the same rule: tests/shown.csv holds both to it.
// An app without a screen named here has none to choose. "has": what the car must have (Car.js) for the part to be in the list at all; "noclimate" = not the electric
// car, whose page "Trips" has the numbers of the car's trip computer.
var OWN = ["sport", "papers", "designs", "break", "height"]
var APPS = [
    {id: "mycar", name: "My car", has: "known", screens: [["overview", "Overview", "battery"], ["battery", "Battery", "battery"], ["range", "Range", "battery"], ["engine", "Engine", "engine"], ["consumers", "Consumers", "climate"], ["trips", "Trips"]]},
    {id: "live", name: "Live", has: "known", screens: [["consumption", "Consumption"], ["charging", "Charging", "battery"], ["power", "Power", "torque"]]},
    {id: "drives", name: "Drives", has: "known", screens: [["now", "Now", "battery"], ["drive", "This drive"], ["since", "Since", "known"], ["charges", "Charges", "battery"], ["last", "Last drives"], ["regular", "Regular", "known"], ["history", "History"]]},
    {id: "health", name: "12 V & alerts", screens: [["battery", "12 V battery"], ["alerts", "Alerts"], ["service", "Service"]]},
    {id: "papers", name: "Papers"}, {id: "designs", name: "Designs", has: "known"}, {id: "massage", name: "Massage", has: "massage"}, {id: "sport", name: "Sport"},
    {id: "break", name: "Break"}, {id: "energy", name: "Energy", has: "battery"}, {id: "trip", name: "Trip computer", has: "noclimate"}, {id: "height", name: "Hills"}
]

function app(id) { return APPS.filter(function(a) { return a.id === id })[0] }
// "torque": an engine whose car says its torque (the 508 Hybrid never does). has.torque: false = not heard; undefined = not asked, then the engine is enough
function belongs(need, has) { return !need || (need === "noclimate" ? !has.climate : need === "torque" ? !!has.engine && has.torque !== false : !!has[need]) }
function word(name, conf) { return OWN.indexOf(name) >= 0 ? conf[name] === "on" : (conf.hide || "").replace(/\s/g, "").split(",").indexOf(name) < 0 }
function saved(text) {                            // DATA/settings.txt -> {name: {want, then}}
    var out = {}
    ;(text || "").split("\n").forEach(function(line) {
        var m = line.trim().match(/^show\.([a-z.]+)=(on|off):(on|off)$/)
        if (m && !out[m[1]]) out[m[1]] = {want: m[2] === "on", then: m[3] === "on"}      // the first one, as the script reads it
    })
    return out
}
function on(name, conf, kept) {
    var installer = word(name, conf), car = kept ? kept[name] : undefined
    return car && car.then === installer ? car.want : installer
}
// the screens of an app that this car has and that are wanted, by their names. None wanted: all the car has, so that no app is ever empty
function screens(id, has, conf, kept) {
    var all = (app(id).screens || []).filter(function(s) { return belongs(s[2], has) }).map(function(s) { return s[0] })
    var some = all.filter(function(s) { return on(id + "." + s, conf, kept) })
    return some.length ? some : all
}
function screen(id, name, has, conf, kept) { return screens(id, has, conf, kept).indexOf(name) >= 0 }
// where the first of them stands among the tabs of the page (the tabs of the page are in the order of this list); 0 if the car has none
function first(id, has, conf, kept) {
    var list = screens(id, has, conf, kept)
    return list.length ? app(id).screens.map(function(s) { return s[0] }).indexOf(list[0]) : 0
}
// the lines of the page "Pages": the apps (id "") or the screens of one app. {key: the name in settings.txt, name, shown, more: the app has screens to choose}
function rows(id, has, conf, kept) {
    var massage = has.massage && on("massage", conf, kept)          // its two tiles take the room of these two (Home.qml): no switch that does nothing
    if (!id) return APPS.filter(function(a) { return belongs(a.has, has) && !(a.id === "energy" && massage) && !(a.id === "trip" && massage && on("sport", conf, kept)) }).map(function(a) {
        return {key: a.id, name: a.name, shown: on(a.id, conf, kept), more: (a.screens || []).filter(function(s) { return belongs(s[2], has) }).length > 1}
    })
    var list = screens(id, has, conf, kept)
    return app(id).screens.filter(function(s) { return belongs(s[2], has) }).map(function(s) { return {key: id + "." + s[0], name: s[1], shown: list.indexOf(s[0]) >= 0, more: false} })
}
