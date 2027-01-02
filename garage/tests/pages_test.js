// pages_test.js - tests the two scripts behind Garage's pages (car/qml/Format.js and Mods.js) with node, without the NAC:
// the costs against numbers worked out by hand, the settings of the mods against the rules of helper.sh.
const fs = require("fs"), path = require("path"), vm = require("vm")
process.env.TZ = "Europe/Bucharest"
const qml = path.join(__dirname, "..", "car", "qml")
function load(file, more) {
    const text = fs.readFileSync(path.join(qml, file), "utf8").replace(/^\.pragma.*$/m, "").replace(/^\.import.*$/gm, "")
    const box = Object.assign({}, more)
    vm.runInNewContext(text, box)
    return box
}
const F = load("Format.js", {Fields: load("Fields.js")}), M = load("Mods.js")
let checks = 0, bad = 0
function ok(name, got, want) {
    checks++
    got = JSON.stringify(got); want = JSON.stringify(want)
    if (got !== want) { bad++; console.log(`FAIL  ${name}: ${got} instead of ${want}`) }
}
function near(name, got, want) { checks++; if (!(Math.abs(got - want) < 1e-9)) { bad++; console.log(`FAIL  ${name}: ${got} instead of ${want}`) } }
const day = s => new Date(s).getTime() / 1000

// ---- prices
const file = "# from;one kWh;one litre;% lost while charging;money\n2026-12-23;1.35;7.90;12;lei\n2027-01-15;1.50;8.10;10;lei\n"
const p = F.prices(file, {price_kwh: "9", price_litre: "9"})
ok("prices: two lines, garage.conf does not count any more", p.map(x => x.from), ["2026-12-23", "2027-01-15"])
ok("prices: none anywhere", F.prices("", {price_kwh: "", price_litre: "", money: "\u20ac"}), [])
ok("prices: rubbish", F.prices("hello\n2026-1-2;1;1;1;lei\n2026-12-23;1\n", {}), [])
ok("prices: from garage.conf", F.prices("", {price_kwh: "0.30", price_litre: "1.80", money: "\u20ac"}), [{from: "", kwh: 0.3, litre: 1.8, lost: 12, money: "\u20ac"}])
ok("prices: Windows line ends", F.prices(file.replace(/\n/g, "\r\n")).map(x => x.money), ["lei", "lei"])
ok("price of a day before the first line", F.priceOn(p, "2026-12-01").kwh, 1.35)
ok("price of the day it begins", F.priceOn(p, "2027-01-15").kwh, 1.5)
ok("price of the day before", F.priceOn(p, "2027-01-14").kwh, 1.35)
ok("day of a drive just after midnight, local time", F.dayKey({start: day("2027-01-15T00:05:00")}), "2027-01-15")
// one drive: 4.2 kWh used, 1.0 won back, 0.2 from the engine, 1.5 l: 3.0 kWh from the battery = 3.0/0.88 from the socket
const drive = {start: day("2026-12-24T08:00:00"), used: 4.2, back: 1.0, byengine: 0.2, litres: 1.5}
near("one drive", F.cost([drive], p).lei, 1.35 * 3.0 / 0.88 + 7.9 * 1.5)
near("the same drive after the new price", F.cost([Object.assign({}, drive, {start: day("2027-01-20T08:00:00")})], p).lei, 1.5 * 3.0 / 0.9 + 8.1 * 1.5)
near("two drives, each with its own price", F.cost([drive, Object.assign({}, drive, {start: day("2027-01-20T08:00:00")})], p).lei, 1.35 * 3.0 / 0.88 + 1.5 * 3.0 / 0.9 + (7.9 + 8.1) * 1.5)
// more in the battery than before: that is worth something to the next drives, so in a sum it counts; nobody reads "-1.53 lei"
const gave = {start: drive.start, used: 1, back: 2, byengine: 0, litres: 0}
near("more won back than used: less to buy later", F.cost([gave], p).lei, -1.35 / 0.88)
ok("more won back than used costs nothing", F.costText(F.cost([gave], p)), "0.00 lei")
near("a month with such a drive: the same from its drives and from its sums", F.costAt(F.sum([drive, gave]), F.monthPrice(p, "2026-12")), F.cost([drive, gave], p).lei)
near("electric car, no litres", F.cost([{start: drive.start, used: 10, back: 1.2}], p).lei, 1.35 * 8.8 / 0.88)
ok("no price: no cost", F.cost([drive], []), {})
ok("prices of 0: no cost", F.cost([drive], F.prices("2026-12-23;0;0;12;lei\n")), {})
const mixed = F.prices("2026-12-01;0.30;1.80;10;eur\n2026-12-23;1.35;7.90;12;lei\n")
ok("two currencies are not added up", Object.keys(F.cost([drive, Object.assign({}, drive, {start: day("2026-12-05T08:00:00")})], mixed)), ["lei", "\u20ac"])
ok("text of two currencies", F.costText({"\u20ac": 3.6, lei: 1234.5}), "3.60 \u20ac + 1235 lei")
ok("text of one", F.costText({lei: 16.45}), "16.45 lei"); ok("text of none", F.costText({}), "")
ok("a month with one price", F.monthPrice(p, "2026-12").kwh, 1.35); ok("a month in which it changed", F.monthPrice(p, "2027-01"), undefined); ok("a later month", F.monthPrice(p, "2027-02").kwh, 1.5)
// a month as a sum gives the same as its drives one by one, as long as the price is the same
const some = [3, 9, 17].map((n, i) => ({start: day(`2027-02-0${i + 1}T10:00:00`), used: n, back: n / 5, byengine: i / 10, litres: i, km: 10 * n, ekm: 8 * n, secs: 600}))
near("a month from its sums", F.costAt(F.sum(some), F.monthPrice(p, "2027-02")), F.cost(some, p).lei)

// ---- what drives this car: the same table as for the reader (reader_test.py, part kinds)
const Car = load("Car.js")
fs.readFileSync(path.join(__dirname, "powertrain.csv"), "utf8").split(/\r?\n/).filter(x => x && x[0] !== "#").forEach(x => {
    const [car, powertrain, kind] = x.split(";"), conf = {}
    if (car) conf.car = car
    if (powertrain) conf.powertrain = powertrain
    ok("powertrain " + x, Car.of(conf).kind, kind)
})
const has = conf => { const h = Car.of(conf); return Object.keys(h).filter(k => h[k] === true).join(" ") }
ok("the 508", [has({car: "508"}), Car.of({car: "508"}).name, Car.of({car: "508"}).carline], ["known engine battery both massage", "508 Hybrid", 30])
// ---- what the owner wants to see (Settings, page "Pages"): car/qml/Parts.js
const P = load("Parts.js"), qmlOf = name => fs.readFileSync(path.join(qml, name), "utf8")
const confOf = text => Object.fromEntries(text.split("\n").map(l => l.trim().split("=")).filter(w => w.length === 2 && w[0][0] !== "#"))
// the same cases as for run/garage.sh (script_test.sh, part 4)
for (const line of fs.readFileSync(path.join(__dirname, "shown.csv"), "utf8").split("\n").filter(l => l && l[0] !== "#")) {
    const [name, conf, kept, want] = line.split(";")
    ok("shown.csv: " + name + ", " + conf + ", " + kept, P.on(name, confOf(conf.replace(/\|/g, "\n")), P.saved(kept.replace(/\|/g, "\n"))) ? "on" : "off", want.trim())
}
ok("helper.sh knows the same names", qmlOf("../run/helper.sh").match(/SHOWS="([^"]+)"/)[1].split(/\s+/).sort(),
    [].concat(...P.APPS.map(a => [a.id].concat((a.screens || []).map(s => a.id + "." + s[0])))).sort())
// the tabs of each page are the screens of Parts.js, in that order, and each one asks for its own
const PAGES = {mycar: "MyCar", live: "Live", drives: "Drives", health: "Health"}
const tabsOf = id => [...qmlOf(PAGES[id] + ".qml").matchAll(/Tab \{ name: "([^"]+)"; showTabButton: ([^;]+);/g)].map(m => ({name: m[1], cond: m[2]}))
for (const id in PAGES) {
    ok(PAGES[id] + ".qml: its tabs are the screens", tabsOf(id).map(x => x.name), P.app(id).screens.map(s => s[1]))
    ok(PAGES[id] + ".qml: each asks for its own", tabsOf(id).map(x => (x.cond.match(/page\.on\("(\w+)"\)/) || [])[1]), P.app(id).screens.map(s => s[0]))
}
const CARS = {"the 508": {car: "508"}, "the e-2008": {car: "e2008"}, "the PSE": {car: "508-pse"}, "a diesel": {car: "3008", powertrain: "diesel"}, "a petrol car": {car: "3008", powertrain: "petrol"}, "unknown": {powertrain: "unknown"}}
for (const [who, conf] of Object.entries(CARS)) {
    const has = Car.of(conf)
    // what the pages show (the tab's own condition, with Parts.js) is what Parts.js says; nothing chosen by the owner
    for (const id in PAGES) {
        if (id !== "health" && !has.known) continue
        const is = tabsOf(id).map((x, i) => !!new Function("page", "return " + x.cond)({has, on: s => P.screen(id, s, has, conf, {}), reader: {live: {nm: 1}}}) ? P.app(id).screens[i][0] : null).filter(x => x)
        ok(who + ": " + id + " shows what the list says", is, P.screens(id, has, conf, {}))
    }
}
// the start page, with every app switched off: only Mods, About and Settings stay. The words of each tile's "visible:" as Home.qml has them
const home = qmlOf("Home.qml"), tiles = home.slice(home.indexOf("        Grid {"), home.indexOf("        Text1 {                                   // the safe way"))
const tileList = tiles.split("Tile {").slice(1).map(x => ({text: x.match(/text: "([^"]+)"/)[1], visible: (x.match(/visible: ([^;\n]+)/) || [])[1] || "true"}))
const shownTiles = (conf, kept) => {
    const has = Car.of(conf), garage = {has, conf, shows: n => P.on(n, conf, kept), part: n => P.OWN.indexOf(n) >= 0 ? P.on(n, conf, kept) : conf[n] === "on"}
    return tileList.filter(t => new Function("garage", "return " + t.visible)(garage)).map(t => t.text)
}
const everything = P.APPS.map(a => a.id).join(",")
for (const [who, conf] of Object.entries(CARS)) {
    const none = Object.assign({}, conf, {hide: everything, sport: "off", papers: "off", designs: "off", break: "off"})
    ok(who + ": everything off leaves three", shownTiles(none, {}), ["Mods", "About", "Settings"])
}
ok("the 508, nothing chosen", shownTiles({car: "508", sport: "off", papers: "on", designs: "off", break: "off"}, {}), ["My car", "Live", "Drives", "12 V & alerts", "Papers", "Mods", "Massage", "Massage", "About", "Settings", "Trip computer"])
ok("the e-2008: no massage, the energy screen is there", shownTiles({car: "e2008", sport: "on", papers: "off"}, {}), ["My car", "Live", "Drives", "12 V & alerts", "Mods", "About", "Settings", "Sport", "Energy"])
ok("massage switched off in the car brings the car's own screen back", shownTiles({car: "508", sport: "off", papers: "off"}, P.saved("show.massage=off:on")).filter(x => /Energy|Massage/.test(x)), ["Energy"])
// the lines of the page "Pages"
const names = (conf, app) => P.rows(app, Car.of(conf), conf, {}).map(r => r.name)
ok("Pages for the e-2008", names({car: "e2008"}), ["My car", "Live", "Drives", "12 V & alerts", "Papers", "Designs", "Sport", "Break", "Energy", "Hills"])
ok("Pages for the 508: the massage tiles take the room of Energy, so there is no switch for it", names({car: "508"}), ["My car", "Live", "Drives", "12 V & alerts", "Papers", "Designs", "Massage", "Sport", "Break", "Trip computer", "Hills"])
ok("... with Sport too, none for the trip computer", names({car: "508", sport: "on"}), ["My car", "Live", "Drives", "12 V & alerts", "Papers", "Designs", "Massage", "Sport", "Break", "Hills"])
ok("... massage off brings both", names({car: "508", sport: "on", hide: "massage"}).filter(n => /Energy|Trip/.test(n)), ["Energy", "Trip computer"])
// Power only where the car has said its engine's torque (the 508 Hybrid never does)
const quiet = Object.assign(Car.of({car: "508"}), {torque: false}), loud = Object.assign(Car.of({car: "508"}), {torque: true})
ok("no torque heard: no Power in Pages", [P.rows("live", quiet, {car: "508"}, {}).map(r => r.name), P.rows("live", loud, {car: "508"}, {}).map(r => r.name)], [["Consumption", "Charging"], ["Consumption", "Charging", "Power"]])
ok("... and it is never the last screen that stays", P.screens("live", quiet, {car: "508", hide: "live.consumption,live.charging"}, {}), ["consumption", "charging"])
ok("Pages for a petrol car", names({car: "3008", powertrain: "petrol"}), ["My car", "Live", "Drives", "12 V & alerts", "Papers", "Designs", "Sport", "Break", "Trip computer", "Hills"])
ok("Drives of a petrol car", names({car: "3008", powertrain: "petrol"}, "drives"), ["This drive", "Since", "Last drives", "Regular", "History"])
ok("My car of a petrol car: engine and trips", names({car: "3008", powertrain: "petrol"}, "mycar"), ["Engine", "Trips"])
ok("an app without screens has no arrow", P.rows("", Car.of({car: "508"}), {car: "508"}, {}).filter(r => r.more).map(r => r.name), ["My car", "Live", "Drives", "12 V & alerts"])
// the first screen that is there, by the tab's number
const at = (id, conf, kept) => P.first(id, Car.of(conf), conf, P.saved(kept || ""))
ok("the first screen: as before", [at("mycar", {car: "508"}), at("mycar", {car: "3008", powertrain: "petrol"}), at("drives", {car: "e2008"}), at("drives", {car: "3008", powertrain: "petrol"}), at("live", {car: "508"}), at("health", {car: "508"})], [0, 3, 0, 1, 0, 0])
ok("... when the first is switched off", [at("drives", {car: "e2008"}, "show.drives.now=off:on"), at("mycar", {car: "508"}, "show.mycar.overview=off:on\nshow.mycar.battery=off:on"), at("live", {car: "508"}, "show.live.consumption=off:on"), at("health", {car: "508"}, "show.health.battery=off:on")], [1, 2, 1, 1])
ok("... all switched off: nothing is empty", P.screens("health", Car.of({car: "508"}), {hide: "health.battery,health.alerts,health.service"}, {}), ["battery", "alerts", "service"])
// "Hills" off: nothing says a word about them
const hilly = {km: 10, highkm: 10, climb: 200, fall: 50, rise: 150, used: 2, back: 0.2, byengine: 0, from: "counter", sure: 10}
F.showHills(false); ok("Hills off: no hill", F.hill(hilly, 1500) === undefined && !F.hillsShown(), true); F.showHills(true); ok("... and on again", F.hill(hilly, 1500) !== undefined && F.hillsShown(), true)
// which of the screens of "Drives" a car has: "Since" for every known one, "Charges" only with a battery
const drivesQml = qmlOf("Drives.qml"), shows = name => new Function("page", "return " + drivesQml.match(new RegExp('Tab \\{ name: "' + name + '"; showTabButton: ([^;]+);'))[1])
ok("Drives: Since and Charges for each kind of car", [{car: "508"}, {car: "e2008"}, {car: "3008", powertrain: "petrol"}, {car: "3008", powertrain: "diesel"}, {powertrain: "unknown"}].map(c => ["Since", "Charges"].map(n => !!shows(n)({has: Car.of(c), on: () => true}))),
    [[true, true], [true, true], [true, false], [true, false], [false, false]])
ok("the e-2008", [has({car: "e2008"}), Car.of({car: "e2008"}).name, Car.of({car: "e2008"}).carline], ["known battery climate map", "e-2008", 25])
ok("a petrol car", [has({powertrain: "petrol"}), Car.of({powertrain: "petrol"}).name], ["known engine fuelOnly stopStart", "Petrol"])
ok("a diesel", [has({car: "3008", powertrain: "diesel"}), Car.of({car: "3008", powertrain: "diesel"}).fuel, Car.of({powertrain: "petrol"}).fuel], ["known engine fuelOnly stopStart", "Diesel", "Petrol"])
ok("names of other cars", [["3008", "petrol"], ["208-diesel", "diesel"], ["e208", "electric"], ["e-208", "electric"], ["508-sw", "diesel"], ["ds7", "hybrid"], ["<b>", "petrol"]].map(x => Car.of({car: x[0], powertrain: x[1]}).name), ["3008 Petrol", "208 Diesel", "e-208", "e-208", "508 SW Diesel", "DS7 Hybrid", "Petrol"])
ok("a sister car takes over what was worked out, not the pictures and seats", [["e2008", "electric"], ["508", "hybrid"], ["508", "electric"], ["e2008", "petrol"]].map(x => { const c = Car.of({car: "other", powertrain: x[1], like: x[0]}); return [c.map, c.reach > 0, !!c.scale, c.percent, c.carline, c.massage] }),
    [[true, true, false, 0.45, 0, false], [false, false, true, 0.1, 0, false], [false, false, false, 0, 0, false], [false, false, false, 0, 0, false]])
ok("massage in another car: only if it is said", ["on", "off", undefined].map(x => Car.of({car: "3008", powertrain: "diesel", massage: x}).massage), [true, false, false])
ok("massage seats: the owner's word, then the coding, then the list", [["508", "auto", "on"], ["508", "auto", "off"], ["508", "auto", ""], ["508", "off", "on"], ["508", "on", "off"], ["508", "off", undefined], ["e2008", "auto", "on"], ["e2008", "auto", ""], ["508-pse", "auto", "on"], ["508-pse", "auto", ""],
    ["3008", "auto", "on"], ["3008", "auto", "off"], ["3008", "auto", ""], ["3008", "off", "on"], ["3008", "on", "off"], ["3008", undefined, "on"]].map(x => { const c = {car: x[0], massage: x[1]}; if (x[0] === "3008") c.powertrain = "diesel"; if (x[2] !== undefined) c.massage_coded = x[2]; return Car.of(c).massage }),
    [true, false, true, false, true, true, true, false, true, false, true, false, false, false, true, true])
ok("which massage tiles: by the coding; also with the owner's on; not known: both", [["auto", "on", "driver"], ["auto", "on", "passenger"], ["auto", "on", "both"], ["auto", "on", ""], ["auto", "on", undefined], ["auto", "on", "x"], ["on", "on", "driver"], ["on", "", ""], ["on", "off", "driver"], ["auto", "off", "driver"], ["off", "on", "driver"]].map(x => {
    const c = {car: "508-pse", massage: x[0], massage_coded: x[1]}; if (x[2] !== undefined) c.massage_seats = x[2]; return Car.of(c).seats }), ["driver", "passenger", "both", "both", "both", "both", "driver", "both", "both", "", ""])
const homeText = fs.readFileSync(path.join(qml, "Home.qml"), "utf8")
ok("the massage tiles go by it", [["driver", "seat_left"], ["passenger", "seat_right"]].map(x => { const line = homeText.split("\n").find(l => l.indexOf('"' + x[1] + '"') > 0), when = /visible: ([^;]+);/.exec(line)[1]
    return ["driver", "passenger", "both", ""].map(s => !!eval("(garage => " + when + ")")({has: {massage: s !== "", seats: s}, shows: () => true})) }), [[true, false, true, false], [false, true, true, false]])
const tap = (answers, taps, conf) => {
    const said = [], fn = homeText.slice(homeText.indexOf("function massage(seat)"), homeText.indexOf("function open(page)")).replace("function massage(seat)", "box.massage = function(seat)")
    const box = {garage: {conf: conf || {}}, opening: "", unopened: "", massageAt: 0, said: said, nac: {item: {amplify: () => said.push("amplify")}},
        reader: {ask: (words, secs, done) => { said.push(words); answers.forEach(a => done(a[0], a[1])) }, write: (file, text, done) => { said.push(text.replace(/ .*/, "")); done() }}}
    new Function("box", "with (box) {" + fn + "}")(box)
    taps.forEach(seat => box.massage(seat))
    return [said, box.opening, box.unopened]
}
ok("a tap: straight to the seat's screen, not by way of Amplify; a second tap at once does nothing", tap([[true, "Passed on."]], ["driver", "driver"]), [["massage driver"], "", ""])
ok("open and start: the mark for the screen first, then the screen is asked for", tap([[true, "Passed on."]], ["driver"], {massage_start: "on"}), [["driver", "massage driver"], "", ""])
ok("... and not when it is off", tap([[true, "Passed on."]], ["passenger"], {massage_start: "off"}), [["massage passenger"], "", ""])
ok("no answer yet: it says opening, and does not ask again", tap([], ["passenger", "driver"]), [["massage passenger"], "passenger", ""])
ok("it did not open: the older way, and the reason", tap([[false, "why"]], ["passenger"]), [["massage passenger", "passenger", "amplify"], "", "why"])
ok("late, then good after all", tap([[false, "No answer yet."], [true, "Passed on."]], ["driver"]), [["massage driver", "driver", "amplify"], "", ""])
ok("late, then not: the older way only once", tap([[false, "No answer yet."], [false, "why"]], ["driver"]), [["massage driver", "driver", "amplify"], "", "why"])
ok("another hybrid: no massage, no pictures of this car", [has({powertrain: "hybrid"}), Car.of({powertrain: "hybrid"}).carline], ["known engine battery both", 0])
// the 508 PSE: a car of its own, with a second motor at the back and nothing measured in it
const pse = Car.of({car: "508-pse", powertrain: "hybrid", massage: "on"}), other = Car.of({car: "3008", powertrain: "hybrid", rear: "on"})
ok("own weight: it comes first, 800 to 3500 kg, anything else counts for nothing", [{car: "508"}, {car: "508", mass_kg: "1780"}, {car: "508", mass_kg: " 1780 "}, {car: "508", mass_kg: ""}, {car: "508", mass_kg: "799"}, {car: "508", mass_kg: "3501"},
    {car: "508", mass_kg: "1.7e3"}, {car: "508", mass_kg: "abc"}, {powertrain: "petrol", mass_kg: "1500"}, {powertrain: "petrol"}, {car: "ds7", powertrain: "hybrid", like: "508", mass_kg: "2000"},
    {car: "ds7", powertrain: "hybrid", like: "508"}, {mass_kg: "1500"}].map(c => Car.of(c).mass), [1850, 1780, 1780, 1850, 1850, 1850, 1850, 1850, 1500, 0, 2000, 1850, 0])
ok("... the installer's own numbers are these", vm.runInNewContext("(" + /^MASS = (\{[^}]*\})/m.exec(fs.readFileSync(path.join(__dirname, "..", "tools", "window.py"), "utf8"))[1].replace(/'/g, '"') + ")"), {508: Car.of({car: "508"}).mass, "508-pse": Car.of({car: "508-pse"}).mass, e2008: Car.of({car: "e2008"}).mass})
ok("the PSE", [pse.name, pse.rear, pse.massage, pse.carline, pse.byNumber, pse.scale, pse.mass, pse.percent], ["508 PSE", true, true, 35, true, null, 1940, 0])
ok("the NAC's own coding says the pictures", [["508-pse", "36"], ["508", "29"], ["508", ""], ["508", "0"], ["508", "37"], ["508", "x"]].map(x => Car.of({car: x[0], carline: x[1]}).carline).concat(Car.of({car: "3008", powertrain: "hybrid", carline: "27"}).carline, Car.of({car: "3008", carline: "27"}).carline), [36, 29, 30, 30, 30, 30, 27, 0])
ok("the pictures by number only for the PSE", [Car.of({car: "508"}).byNumber, Car.of({car: "e2008"}).byNumber, Car.of({car: "3008", powertrain: "hybrid"}).byNumber], [false, false, false])
const picked = (car, picture, more) => { const c = Car.of(Object.assign({car: car, picture: picture}, more)); return [c.carline, c.byNumber] }
ok("a chosen picture comes first", [picked("508", "29"), picked("508-pse", "36"), picked("e2008", "26"), picked("3008", "33", {powertrain: "hybrid"})], [[29, true], [36, true], [26, true], [33, true]])
ok("nothing chosen, or a number that does not fit: as before", [picked("508", ""), picked("508", "25"), picked("508", "31"), picked("508", "toString"), picked("e2008", "30"), picked("508-diesel", "30"), picked("508", "29", {powertrain: "electric"})],
    [[30, false], [30, false], [30, false], [30, false], [25, false], [0, false], [0, false]])
ok("the owner's picture comes before the one of the coding, and that before the list", [picked("508-pse", "35", {carline: "36"}), picked("508-pse", "", {carline: "36"}), picked("508", "", {carline: "29"}), picked("508", "30", {carline: "29"})], [[35, true], [36, true], [29, false], [30, true]])
const offered = fs.readFileSync(path.join(__dirname, "..", "tools", "window.py"), "utf8").split("PICTURES = {")[1].split("\nWHEN")[0]
ok("the installer offers just the pictures that the pages take", [...offered.matchAll(/'(\w+)': \[(.*?)\]/g)].map(m => [m[1], [...m[2].matchAll(/'(\d+)'/g)].map(n => n[1]).join(" ")]), [["hybrid", "29 30 33 34 35 36"], ["electric", "25 26"]])
ok("and Car.js has the same", Object.keys(Car.PICTURES).map(k => [k, Car.PICTURES[k].join(" ")]), [["hybrid", "29 30 33 34 35 36"], ["electric", "25 26"]])
ok("rear motor: another hybrid with rear=on, not the 508, not an electric one", [other.rear, Car.of({car: "508", rear: "on"}).rear, Car.of({car: "e2008", rear: "on"}).rear, Car.of({car: "3008", powertrain: "petrol", rear: "on"}).rear], [true, false, false, false])
ok("weight: the owner's word, then the coding, then the list, then the sister", [["508-pse"], ["508-pse", "", "1965"], ["508-pse", "2000", "1965"], ["508-pse", "2,0", "1965"], ["508-pse", "-3"], ["508-pse", "20000"], ["508"], ["e2008"]].map(x => Car.of({car: x[0], mass_kg: x[1], mass_coded: x[2]}).mass)
    .concat([["", "", "508"], ["", "1835", "508"], ["1700", "1835", "508"], ["", "", ""]].map(x => Car.of({car: "3008", powertrain: "hybrid", mass_kg: x[0], mass_coded: x[1], like: x[2]}).mass), Car.of({car: "3008", mass_kg: "1700"}).mass),
    [1940, 1965, 2000, 1965, 1940, 1940, 1850, 1640, 1850, 1835, 1700, 0, 0])
ok("no massage for the PSE unless said", Car.of({car: "508-pse"}).massage, false)
const diesel = Car.of({car: "508-diesel", powertrain: "diesel"})
ok("the 508 diesel", [diesel.name, diesel.kind, diesel.fuelOnly, diesel.battery, diesel.massage, diesel.carline], ["508 Diesel", "diesel", true, false, false, 0])
ok("either motor drives", [F.motoring({motor: 0, motor2: 1}), F.motoring({motor: 1}), F.motoring({motor: 2, motor2: 2}), F.motorSaid({motor2: 0}), F.motorSaid({})], [true, true, false, true, false])
ok("nobody knows: nothing at all, also not the 508's massage", [has({car: "508", powertrain: "electric"}), has({}), Car.NOTHING.name], ["", "", "Car not known"])
// no page may decide it by itself again. (Mods.js and its list ask for the car's name because of the camera mod: equipment, not powertrain.)
const own = fs.readdirSync(qml).filter(f => /\.(qml|js)$/.test(f) && !["Car.js", "Fields.js", "Mods.js", "ModsList.qml", "ConfigTab.qml", "CarTab.qml"].includes(f)).filter(f => /e2008|"508"|conf\.car\b|powertrain/.test(fs.readFileSync(path.join(qml, f), "utf8").replace(/live\.powertrain/g, "")))          // live.powertrain: what the recorder has decided, by the same rule
ok("only Car.js asks for the car", own, [])
// an element's id hides a property or function of the same name in the same file, without any message
const hidden = []
fs.readdirSync(qml).filter(f => f.endsWith(".qml")).forEach(f => {
    const text = fs.readFileSync(path.join(qml, f), "utf8").replace(/\/\/.*$/gm, ""), all = r => [...text.matchAll(r)].map(m => m[1])
    const names = new Set(all(/\bproperty\s+\w+\s+(\w+)/g).concat(all(/\bfunction\s+(\w+)/g)))
    all(/\bid:\s*(\w+)/g).forEach(id => { if (names.has(id)) hidden.push(f + ": " + id) })
})
// these three are always written with their owner in front (tab.words, split.part, list.line)
ok("no id with the name of a property", hidden.filter(x => !["AdjustTab.qml: words", "DriveTab.qml: part", "ModsList.qml: line"].includes(x)), [])
// a handler for "garage" runs before the values that depend on it are worked out
// a missing bracket keeps a whole page from opening; node can't read QML, so the pairs are compared, each with its partner
function brackets(text) {
    const bare = text.replace(/(?<=[(,=:]\s*)\/(?![\/*])(?:\\.|\[(?:\\.|[^\]\\\n])*\]|[^\/\\\n])+\/|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|\/\*[\s\S]*?\*\/|\/\/[^\n]*/g, m => m.replace(/[^\n]/g, " "))
    const open = [], pair = {")": "(", "]": "[", "}": "{"}
    let line = 1
    for (const c of bare) {
        if (c === "\n") line++
        else if ("([{".includes(c)) open.push([c, line])
        else if (pair[c]) { const [o, l] = open.pop() || ["nothing", line]; if (o !== pair[c]) return `line ${line}: ${c} closes ${o} of line ${l}` }
    }
    return open.length ? `line ${open[0][1]}: ${open[0][0]} is never closed` : ""
}
ok("every bracket has its partner", fs.readdirSync(qml).filter(f => /\.(qml|js)$/.test(f)).map(f => [f, brackets(fs.readFileSync(path.join(qml, f), "utf8"))]).filter(x => x[1]), [])
ok("... and a missing one is noticed", brackets("Item {\n  x: f(a ? 1 : (2)\n}") !== "", true)
ok("no page asks for the powertrain too early", fs.readdirSync(qml).filter(f => f.endsWith(".qml") && /onGarageChanged:[^\n]*\bhas\b/.test(fs.readFileSync(path.join(qml, f), "utf8"))), [])

// ---- where the battery's energy goes (electric car): numbers worked out by hand
const c = {full: 6, off: 12, base: 0.4, baseoff: 0.2, steps: 5}
const parts = s => [s.all, s.motor, s.heat, s.other].map(x => x === undefined ? undefined : Math.round(x * 1000) / 1000)
ok("split: driving", parts(F.splitNow({kw: 12, edge: 0, speed: 60, gauge: 50, climate: c})), [12, 8.6, 3, 0.4])
ok("split: slowing down gives back", parts(F.splitNow({kw: -20, edge: 0, speed: 60, gauge: 50, climate: c})), [-20, -23.4, 3, 0.4])
ok("split: standing, the motor takes nothing", parts(F.splitNow({kw: 3, edge: 0, speed: 0, gauge: 50, climate: c})), [3, 0, 3, 0.4])
ok("split: at the end of the car's scale the motor is not known", parts(F.splitNow({kw: 50, edge: 1, speed: 90, gauge: 50, climate: c})), [50, undefined, 3, 0.4])
ok("split: at the cable only heating and climate", parts(F.splitNow({kw: -7, edge: 0, speed: 0, charging: 1, gauge: 50, climate: c})), [-7, undefined, 3, undefined])
ok("split: nothing learned yet", parts(F.splitNow({kw: 12, edge: 0, speed: 60, gauge: 50, climate: {steps: 2}})), [12, undefined, undefined, undefined])
ok("split: the car sends no gauge", parts(F.splitNow({kw: 12, edge: 0, speed: 60, climate: c})), [12, undefined, undefined, undefined])
ok("split: no values at all", parts(F.splitNow({})), [undefined, undefined, undefined, undefined])
// a drive of half an hour: 5 kWh out, 1 back, on average 40 % of 6 kW = 1.2 kWh, 0.4 kW all the time = 0.2 kWh
const trip = {used: 5, back: 1, km: 20, secs: 1900, ready: 1800, gauge: 20}, s = F.splitDrive(trip, c)
ok("split of a drive", parts(s), [4, 2.6, 1.2, 0.2])
ok("its parts make 100 %", ["motor", "heat", "other"].map(k => Math.round(F.part(s, k))), [65, 30, 5])
ok("a drive nobody has the scale for", parts(F.splitDrive(trip, {steps: 1})), [4, undefined, undefined, undefined])
ok("a drive before the gauge was kept", parts(F.splitDrive({used: 5, back: 1, secs: 1800}, c)), [4, undefined, undefined, undefined])
ok("downhill: the motor gave more than it took, no parts in %", [parts(F.splitDrive({used: 2, back: 1.5, secs: 1800, gauge: 20}, c)), F.part(F.splitDrive({used: 2, back: 1.5, secs: 1800, gauge: 20}, c), "heat")], [[0.5, -0.9, 1.2, 0.2], undefined])
ok("no drive", parts(F.splitDrive({}, c)), [undefined, undefined, undefined, undefined])
ok("about", [F.about(1.26, 1, "kW"), F.about(undefined, 1, "kW")], ["\u2248 1.3 kW", "--"])
ok("how full the battery is", [{soc: 51, socabout: 40}, {socabout: 51}, {}, {soc: 0}].map(x => [F.level(x), F.levelText(x), F.percent(x)]), [[51, "51", "51 %"], [51, "\u2248 51", "\u2248 51 %"], [undefined, "--", "--"], [0, "0", "0 %"]])
ok("charging, and little left", [F.charging({}), F.charging({charge: {on: 0}}), F.charging({charge: {on: 1}}), F.low({}), F.low({soc: 15}), F.low({soc: 16}), F.low({soc: 30, remind: 35}), F.low({socabout: 9})], [false, false, true, false, true, false, true, true])
// the reader's lines: with and without the two new fields at the end
const line = "1766400000;1900;1800;20.00;5.000;1.000;0.000;0.000;0;0.00;0;0;80;72;4.0;48;-31;;0.0;0.000;0.000;;60;100,200;10,20;0,0;0,0"
ok("a drive with the gauge", [F.drives(line + ";20.000;40,35\n", true)[0].gauge, F.drives(line + ";20.000;40,35\n", true)[0].cgauge], [20, [40, 35]])
ok("without columns wanted, the sum is still there", [F.drives(line + ";20.000;40,35\n")[0].gauge, F.drives(line + ";20.000;40,35\n")[0].cgauge], [20, undefined])
ok("an older drive has none", [F.drives(line + "\n", true)[0].gauge, F.drives(line + "\n", true)[0].cused], [undefined, [100, 200]])

// ---- what the car never sent is not shown as 0 (review of 1.3)
const bare = F.drives("# head\n1766400000;300;290;4.00;0.000;0.000;0.000;0.000;0;4.00;0;0;;;;;;;0.0;0.000;0.000;;60;0;0;0;0\n")[0]
ok("only a speed: no energy, no battery %, no power", [bare.used, bare.back, bare.byengine, bare.soc0, bare.soc1, bare.max, bare.min], [undefined, undefined, undefined, undefined, undefined, undefined, undefined])
ok("only a speed: the engine never ran, so it drank nothing", bare.litres, 0)
ok("the engine ran without a word about petrol", F.drives("1;900;900;9.00;1.000;0.100;0.000;0.000;400;5.00;1;0;80;78;;9;-3;;0.0;0;0;;60;0;0;0;0")[0].litres, undefined)
ok("from the bars alone: known", F.drives("1;900;900;9.00;1.000;0.100;0.000;0.000;0;9.00;0;0;80;78;;;;;8.0;1.0;0.1;;60;0;0;0;0")[0].used, 1)
ok("such a drive costs nothing that anybody knows", [F.cost([Object.assign({}, bare, {litres: undefined})], p), Object.keys(F.cost([drive], p))], [{}, ["lei"]])
ok("a cost only when all of it is known", [{used: undefined, litres: 0}, {used: undefined, litres: 2, soc0: 80}, {used: 3, starts: 1}, {used: undefined, litres: 2}, {used: 3}].map(d => Object.keys(F.cost([Object.assign({start: 1}, d)], p)).length), [0, 0, 0, 1, 1])
ok("sums of a month without energy", [F.unknown(F.sum([bare])).used, F.unknown(F.sum([bare])).km, F.unknown(F.sum([])).used], [undefined, 4, 0])
const tail = ["1","900","900","9.00","0","0","0","0.500","800","0.00","3","0"].concat(Array(32).fill(""), ["","","","",""], ["1200","300","40"]).join(";")
ok("a diesel since 2.7: rolled without fuel, and stood", [F.coastText(F.drives(tail)[0]), F.idleText(F.drives(tail)[0])], ["1.2 km \u00b7 13 %", "5 min \u00b7 0.04 l"])
ok("a line without them says nothing", [F.drives(line + "\n")[0].coastm, F.coastText({km: 4}), F.idleText({})], [undefined, F.NONE, F.NONE])
ok("newest first, whatever the order in the file", F.drives(["5", "9", "7"].map(s => s + ";1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;1;").join("\n")).map(d => d.start), [9, 7, 5])
// ---- a car that never sends its battery's power: the line the reader wrote for the first recorded drive of the 508 (24 December 2026)
const real = "1798111162;654;566;4.83;1.123;0.385;0.000;0.343;226;2.64;6;1;13;6;7.5;;;55;4.8;1.123;0.385;1:91/1.0,7:32/0.2,9:484/3.6;60;;;;1,25,68,147,33,0,6,27,11,25,0;;;200;-50;2.52;0.25;51;" +
    "25/8/130/2114,22/8/26/2709;5,47,34,41,16,10,19,24,5,9,3;2,7,10,17,6,19,6,20,9,0,0;102,407,527,702,376,574,701,933,416,88,7\n"
const r = F.drives(real, true)[0]
ok("the real drive: its energy comes from the car's bars", [r.from, r.used, r.back, r.byengine, r.max, r.min, r.gauge], ["bars", 1.123, 0.385, 0, undefined, undefined, undefined])
ok("the real drive: needle and range won", [r.nmax, r.nmin, r.won, r.wonengine, r.gensecs], [200, -50, 2.52, 0.25, 51])
ok("the real drive: the bars", [r.bars, r.full], [[[25, 8, 130, 2114], [22, 8, 26, 2709]], [0, 0]])
ok("the real drive: no kW in its columns, but the needle", [r.cused, r.cback, r.cbyengine, r.cup.length, r.cdown.length, r.cm.length, r.cml.length, r.cgauge, r.column], [[], [], [], 11, 11, 11, 11, [], 60])
ok("the real drive in a list without columns", [F.drives(real)[0].cup, F.drives(real)[0].won, F.drives(real)[0].full], [undefined, 2.52, [0, 0]])
near("the real drive: what it costs", F.cost([r], p).lei, 1.35 * (1.123 - 0.385) / 0.88 + 7.9 * 0.343)
ok("its bars in a chart", F.fives(r.bars, 1), {up: [25, 22], down: [8, 8], low: [130 / 250, 26 / 250], over: false, overDown: false})
near("two of them put together count by the way driven", F.fives(r.bars, 2).up[0], (25 * 2114 + 22 * 2709) / (2114 + 2709))
ok("a bar at the top is \"or more\"; one in which the car stood says nothing", F.fives([[50, 0, 250, 40], [50, 1, null, 900], [30, 20, 0, 0]], 1), {up: [0, 50, 0], down: [0, 1, 0], low: [0, 0, 0], over: true, overDown: false})
ok("which sums are \"at least\"", [F.full([[50, 0, 250, 0], [50, 1, null, 79], [22, 20, null, 2500]]), F.full([]), F.full([[50, null, 0, 9]])], [[1, 1], [0, 0], [0, 0]])
ok("the sign before a sum", [[{from: "bars", full: [1, 0]}, 0], [{from: "bars", full: [1, 0]}, 1], [{from: "power", full: [1, 1]}, 0], [{}, 0]].map(x => F.least(...x)), ["\u2265 ", "", "", ""])
ok("one value at the end of its scale", [F.upTo({898: 50}, 898, 0, "kWh/100 km"), F.upTo({898: 22}, 898, 0, "kWh/100 km"), F.upTo({904: 500}, 904, 1, "kWh/100 km"), F.upTo({911: 19}, 911, 0, "x"), F.upTo({}, 898, 0, "x")],
    ["\u2265 50 kWh/100 km", "22 kWh/100 km", "\u2265 50.0 kWh/100 km", "19 x", "--"])
// ---- the e-2008: its kW and kWh are worked out (reader/energy.h). The line of its first recorded drive (28 December 2026)
const counted = "1798491869;654;350;1.93;1.034;0.257;0.000;0.000;0;1.93;0;0;50;50;3.1;;;0;1.90;0.853;0.258;0:101/0.0,3:496/1.9;60;0,0,0,22,173;0,0,0,5,37;;0,0,0,0,0;1.949;6,44,2,7,9;200;-50;1.65;0.00;0;50/5//276/5,44/15/0/1639/5;0,0,0,5,32;0,0,0,1,5;0,0,0,115,431;120;0;0;1.95;101;-27\n"
const w = F.drives(counted, true)[0]
ok("worked out: what a drive has", [w.from, w.used, w.back, w.max, w.min, w.nmax, w.sure, w.cused.length], ["counter", 1.034, 0.257, 101, -27, 200, 1.95, 5])
near("worked out: kWh for 100 km, for the whole way", F.per100(w), 100 * (1.034 - 0.257) / 1.93)
ok("worked out: every sum with it says so, and its bars at the top do not count", [F.least({...w, sure: 1}, 0), F.least(w, 1), F.sum([w, half0()]).about, F.least(F.sum([w, half0()]), 0), F.sum([w]).full], ["\u2248 ", "\u2248 ", 1.93, "\u2248 ", [0, 0]])
function half0() { return {km: 4, used: 1, back: 0.1, from: "power"} }
ok("worked out: what the car's counter vouches for has no sign, and as long as it says nothing it is about", [F.least(w, 0), F.least({...w, km: 0.2, sure: 0.2}, 0), F.perText(w), F.perText({...w, sure: 0.5}, "kWh/100 km")], ["", "\u2248 ", "40.3", "\u2248 40.3 kWh/100 km"])
ok("the car's own average counts, wherever a drive is shown", [F.perText({...w, avg: 40.4}), F.perText({...w, avg: 50}, "kWh/100 km"), F.per100({km: 0.5, used: 0.1, from: "counter", avg: 12.3}), F.perText({km: 0.2, used: 0.1, from: "counter"})], ["40.4", "\u2265 50.0 kWh/100 km", 12.3, "--"])
ok("... and no page works it out by itself", fs.readdirSync(qml).filter(n => /\.qml$/.test(n) && /F\.per100\(|, 904, /.test(fs.readFileSync(path.join(qml, n), "utf8"))), ["Home.qml"])
ok("worked out: \"at least\" says more than \"about\"", F.least(F.sum([w, {km: 3, barkm: 2, used: 1, from: "bars", full: [1, 0]}]), 0), "\u2265 ")
const mix = F.months("2026-12;3;40;6;1;0;0;40;4000;31.5;0;0;12.50\n2026-11;3;40;6;1;0;0;40;4000;31.5;0;0\n")
ok("worked out: a month from its file", [mix["2026-12"].about, F.least(mix["2026-12"], 0), F.least(mix["2026-11"], 0), F.sum([mix["2026-12"], mix["2026-11"]]).about], [12.5, "\u2248 ", "", 12.5])
ok("kW as text", [{kw: 12, edge: 0}, {kw: 50, edge: 1}, {kw: -50, edge: 1}, {kw: 12.4, about: 1}, {kw: 4.23, about: 1}, {kw: -9.96, about: 1}, {kw: -0.04, about: 1}, {}].map(x => F.kw(x)), ["12", "> 50", "< \u221250", "\u2248 12", "\u2248 4.2", "\u2248 \u221210", "\u2248 0.0", "--"])
ok("kW as text, without a minus sign", [{kw: -12, edge: 0}, {kw: -50, edge: 1}, {kw: -4.23, about: 1}, {}].map(x => F.kw(x, true)), ["12", "> 50", "\u2248 4.2", "--"])
ok("worked out, split: it adds up", parts(F.splitNow({kw: 12.4, about: 1, speed: 60, gauge: 50, climate: c})), [12.4, 9, 3, 0.4])
// the live bar's three scales
const livebar = fs.readFileSync(path.join(qml, "LiveBar.qml"), "utf8")
const place = (percent, x, about) => {
    const at = livebar.indexOf("    function place("), code = livebar.slice(at, livebar.indexOf("\n    }", at) + 6), points = /points: (percent \? .*?\]\]) *\/\//.exec(livebar.replace(/: \[\[-50, 0\], \[0, 0.5\], \[50, 1\]\]/, m => m))[1]
    const b = {width: 1200, percent, about}
    b.points = vm.runInNewContext(points, b)
    return vm.runInNewContext(code + "\nplace(" + x + ")", b)
}
ok("the bar in kW: 0 in the middle, both ends, nothing beyond", [-50, -25, 0, 25, 50, 70, -70].map(x => place(false, x)), [0, 300, 600, 900, 1200, 1200, 0])
ok("the bar in %: charging a third, then up to 200", [-50, -25, 0, 50, 100, 150, 200, 250, -60].map(x => place(true, x)), [0, 200, 400, 600, 800, 1000, 1200, 1200, 0])
ok("the bar in kW worked out: a quarter for what is won back, up to 100", [-30, -15, 0, 25, 50, 100, 120, -40].map(x => place(false, x, true)), [0, 150, 300, 525, 750, 1200, 1200, 0])
const old = "# m\n2025-11;1;1;1;1;1;1;1;1\n2024-02;1;1;1;1;1;1;1;1\n"
ok("months to look into: also far back, over New Year", F.lastMonths(old, new Date(2026, 0, 5)), ["2026-01", "2025-12", "2025-11", "2024-02"])
ok("months to look into: nothing kept yet", F.lastMonths("", new Date(2026, 11, 24)), ["2026-12", "2026-11"])
// the page "History" itself: its functions run here with a stand-in for the reader
const history = fs.readFileSync(path.join(qml, "HistoryTab.qml"), "utf8")
const body = name => { const at = history.indexOf("    function " + name + "("); return history.slice(at, history.indexOf("\n    }", at) + 6) }
const box = {F, tab: {}, today: new Date(2026, 11, 24), year: 2026, month: 11, byYear: false, days: [], drives: [], shown: "", asked: [], reader: {read: (f, done) => { box.asked.push([f, done]) }}}
Object.defineProperty(box, "newest", {get: () => box.byYear ? box.year >= 2026 : box.year * 12 + box.month >= 2026 * 12 + 11})
vm.runInNewContext(body("load") + body("show") + body("go"), box)
const file_of = i => box.asked[i][0].slice(-11, -4)
box.load(); box.asked[0][1]("1766400000;1;1;5;2;1;0;0;0;5;0;0;80;78;;9;-3;;0.0;0;0;\n"); ok("History: a month", [file_of(0), F.sum(box.days).km], ["2026-12", 5])
box.show(true); box.go(-1); box.show(false); ok("History: the year back, then its month: that month is read, nothing of the other one stays", [box.year, file_of(1), box.days.length], [2025, "2025-12", 0])
box.asked[0][1]("x"); ok("History: a late answer about the other month is not taken", box.days.length, 0)
box.tab = null; box.asked[1][1]("1734800000;1;1;5;2;1;0;0;0;5;0;0;80;78;;9;-3;;0.0;0;0;\n"); ok("History: an answer after the page was closed changes nothing", box.days.length, 0); box.tab = {}
vm.runInNewContext(body("ofYear"), Object.assign(box, {has: {battery: true}, prices: p}))
ok("History: a year with a month whose power nobody knows: that month has no cost", [box.ofYear(2027, {"2027-02": {km: 50, used: 0, back: 0, byengine: 0, litres: 2}}, {}), Object.keys(box.ofYear(2027, {"2027-02": {km: 50, used: 9, back: 0, byengine: 0, litres: 2}}, {}))], [{}, ["lei"]])
box.go(1); box.go(1); box.show(true); box.go(1); box.show(false); ok("History: never a month that is still to come", [box.year, box.month], [2026, 11])

// ---- the NAC knows no rule for summer time: its zone is a fixed number of hours, another one in summer. Each drive keeps the one it was driven in
const shown = (text, zone) => ({start: Date.parse(text + "Z") / 1000 - 60 * zone, zone})       // a drive that began when the NAC's clock showed this
const stored = d => [d.start, 600, 590, 5, 2, 1, 0, 0, 0, 5, 0, 0, 80, 78, "", 9, -3].concat(Array(21).fill(""), d.zone === undefined ? [] : d.zone).join(";") + "\n"
const inHistory = (year, month, d) => {            // the day of the month's chart that has the drive
    Object.assign(box, {year, month, byYear: false, shown: "", days: [], asked: []}); box.load(); box.asked[0][1](stored(d))
    return box.days.map((x, i) => x.km ? i + 1 : 0).filter(x => x)
}
const evening = shown("2026-12-31T23:30:00", 120), night = shown("2027-06-01T00:30:00", 180), noon = shown("2026-12-24T13:29:00", 120)
process.env.TZ = "Etc/GMT-3"                       // the NAC in summer: UTC + 3
ok("winter drives, looked at in summer", [F.when(noon, new Date(2027, 6, 1)), F.when(evening, new Date(2027, 6, 1)), F.dayKey(evening), inHistory(2026, 11, evening)], ["24 Dec, 13:29", "31 Dec, 23:30", "2026-12-31", [31]])
ok("the evening before, over the change to summer time", F.when(shown("2027-03-27T22:10:00", 120), new Date(2027, 2, 28, 9)), "Yesterday, 22:10")
process.env.TZ = "Etc/GMT-2"                       // the NAC in winter: UTC + 2
ok("a summer night, looked at in winter: June has no 31st", [F.when(night, new Date(2027, 11, 1)), F.dayKey(night), inHistory(2027, 5, night)], ["1 Jun, 0:30", "2027-06-01", [1]])
ok("the same without the zone: not lost, only an hour early", [F.when({start: night.start}, new Date(2027, 11, 1)), inHistory(2027, 5, {start: night.start})], ["31 May, 23:30", [30]])
ok("today", F.when(noon, new Date(2026, 11, 24, 18)), "Today, 13:29")
ok("the zone comes out of the file, also zero and a half hour", [120, 0, -570, undefined].map(z => F.drives(stored({start: 1798111749, zone: z}))[0].zone), [120, 0, -570, undefined])
process.env.TZ = "Europe/Bucharest"

// ---- the mods
const mod = (id, mark, live, more) => Object.assign({id, mark, live: live || mark, tripped: 0, version: ""}, more)
const all = ["01 on", "02 none", "03 on", "04 none", "05 on", "06 on", "07 none", "08 none", "09 on", "10 none", "28 none", "29 none"].map(x => mod(...x.split(" ")))
ok("twelve mods have a name", Object.keys(M.INFO).length, 12)
ok("counts", [M.installed(all), M.running(all)], [5, 5])
ok("nothing to say about a mod that runs", M.note(all[0], "508", all), "")
ok("not installed", M.note(all[1], "508", all), "Not installed. Needs the laptop")
ok("08 is for both kinds of camera since nac_unchained 2.2", [M.note(all[7], "508", all), M.note(all[7], "e2008", all)], ["Not installed. Needs the laptop", "Not installed. Needs the laptop"])
ok("28 is the other way round: for the 508, not for the e-2008", [M.note(all[10], "508", all), M.note(all[10], "e2008", all), M.note(all[10], undefined, all)], ["Not installed. Needs the laptop", "Not for this car", "Not installed. Needs the laptop"])
const with29 = (three, live) => [mod("03", three, live), mod("29", "on", "on")]
ok("29 without 03, or with the bands left where they are", [M.note(mod("29", "on", "on"), "508", [mod("29", "on", "on")]), M.note(mod("29", "on", "on"), "508", with29("none", "none")), M.note(mod("29", "on", "on"), "508", [Object.assign(mod("03", "on", "on"), {set: {SIDEBARS: "0"}}), mod("29", "on", "on")]), M.note(mod("29", "on", "on"), "508", [Object.assign(mod("03", "on", "on"), {set: {SIDEBARS: "1"}}), mod("29", "on", "on")])],
   ["Needs \u201cPhone on the whole screen\u201d", "Needs \u201cPhone on the whole screen\u201d", "Needs \u201cHide the panels at the sides\u201d (Adjust)", ""])
ok("29 needs 03, and says so when it is off", [M.note(mod("29", "on", "on"), "e2008", with29("on")), M.note(mod("29", "on", "on"), "508", with29("off")), M.note(mod("29", "off", "on"), "508", with29("on"))], ["", "Needs \u201cPhone on the whole screen\u201d", "Off after the next restart of the NAC"])
ok("29: the style, since 2.8 of Garage and 1.2 of the mod", [M.values("29", {STYLE: "0", SWIPE: "1"}), M.changes("29", {STYLE: 2, SWIPE: 1}, {STYLE: 0, SWIPE: 1}, {STYLE: "0", SWIPE: "1"}), M.offered("29", {SWIPE: "1"}).length], [{STYLE: 0, SWIPE: 1}, "STYLE=2", 1])
ok("29: swipe or always", [M.values("29", {SWIPE: "1"}), M.standard("29", {SWIPE: "1"}), M.changes("29", {SWIPE: 0}, {SWIPE: 1}, {SWIPE: "1"})], [{SWIPE: 1}, {SWIPE: 1}, "SWIPE=0"])
ok("not together", M.note(all[3], "508", all), "Not together with \u201cPhone map in the cluster\u201d")
ok("switched off, still running", M.note(mod("05", "off", "on"), "508", all), "Off after the next restart of the NAC")
ok("switched on, not running yet", M.note(mod("05", "on", "off"), "508", all), "On after the next restart of the NAC")
ok("its own guard switched it off", M.note(mod("06", "on", "on", {tripped: 1}), "508", all), "It stepped aside by itself: something did not work")
const off28 = mod("28", "on", "off", {tripped: 1, why: "2 crashes in one run"})
ok("28 says why, and how it gets a new try", [M.note(off28, "508", all), M.warning(off28)], ["Switched itself off: 2 crashes in one run", "It switched itself off: 2 crashes in one run. Switched off and on again it gets a new try."])
ok("the others as before", [M.warning(mod("09", "on", "on", {tripped: 1})), M.warning(mod("09", "on"))], ["It stepped aside by itself: something did not work. More about it on the laptop.", ""])
ok("the 508 diesel and the PSE: 08, not 28", ["508-diesel", "508-pse"].map(c => [M.note(all[7], c, all), M.note(all[10], c, all)]), [["Not installed. Needs the laptop", "Not for this car"], ["Not installed. Needs the laptop", "Not for this car"]])
// only one mod may draw the camera
const cams = (a, b, c) => [mod("08", ...a), mod("28", ...b)]
const note = (i, list, car) => [M.note(list[i], car || "3008", list), M.clash(list[i], list)]
ok("08 there, 28 not: said on 28, nothing on 08", [note(1, cams(["on"], ["none"], ["none"])), note(0, cams(["on"], ["none"], ["none"]))], [["Not together with \u201cRear camera\u201d", ""], ["", ""]])
ok("also when 08 is only switched off", note(1, cams(["off"], ["none"], ["none"])), ["Not together with \u201cRear camera\u201d", ""])
ok("28 there: 08 is not", note(0, cams(["none"], ["on"], ["none"])), ["Not together with \u201cFront and rear camera\u201d", ""])
ok("both by hand, both on: in orange on each", [note(0, cams(["on"], ["on"], ["none"])), note(1, cams(["on"], ["on"], ["none"]))], [["Two camera mods are on this car: only one can draw the camera", "Two camera mods are on this car: only one can draw the camera"], ["Two camera mods are on this car: only one can draw the camera", "Two camera mods are on this car: only one can draw the camera"]])
ok("both there, one off: that one cannot be switched on first", [note(1, cams(["on"], ["off"], ["none"]))[1], note(0, cams(["on"], ["off"], ["none"]))[1]], ["First switch off \u201cRear camera\u201d", "Two camera mods are on this car: only one can draw the camera"])
ok("other mods have no rival", [M.clash(all[0], all), M.rival("05", all), M.rival("08", [mod("08", "on")])], ["", null, null])
ok("only with the laptop", ["01", "02", "03", "04", "05", "06", "07", "08", "09", "10", "11", "28", "29"].filter(M.switchable), ["01", "03", "05", "06", "08", "09", "10", "28", "29"])
ok("the question", M.asked("mod 05 on\nconfig 06\n\n"), ["\u201cSmoother screen and touch\u201d is off.", "\u201cPhone map in the cluster\u201d has new settings."])
ok("the question: rubbish", M.asked("mod 99 on\nhello\n"), [])

ok("the recovery switched it off", M.note(mod("05", "off", "off", {by: "recovery"}), "508", all), "Switched off by the recovery, because the NAC did not start properly")

// ---- what is told once
ok("no news", [M.news(""), M.news("\n"), M.news("hello\ninterrupted 99\n"), M.news("unconfirmed\n")], [null, null, null, null])
ok("a crash", M.news("crash InternetApplication\n"), {title: "Garage stepped aside", text: "\u201cApplications\u201d had crashed, and Garage took its pages away. They are back now.", mods: false})
ok("a crash of another program", M.news("crash x\n").text.split(" had")[0], "A program of the NAC")
ok("the recovery, only Garage", M.news("rescue 2026-12-24 18:05;2;0;\n"), {title: "Garage was switched off", text: "The NAC did not start properly 2 times in a row. Garage was switched off on 24 December.", mods: false})
ok("the recovery, with mods", M.news("rescue 2027-01-03 07:05;3;0;01-aa-autostart,05-speed-touch\n"), {title: "Garage was switched off", text: "The NAC did not start properly 3 times in a row. Garage and 2 mods were switched off on 3 January. The mods stay off until you switch them on again.", mods: true})
ok("the recovery, with the knob, no date yet", M.news("rescue 1970-01-01 00:00;0;5;05-speed-touch\n").text, "The NAC was torn off or restarted with the knob 5 times in a row. Garage and 1 mod were switched off. The mods stay off until you switch them on again.")
ok("a mod that switched itself off", M.news("tripped 28\n"), {title: "A mod switched itself off", text: "\u201cFront and rear camera\u201d did not work as it should and has switched itself off. The car has its own again. \u201cMods\u201d tells more.", mods: true})
ok("two of them", M.news("tripped 06 28\n"), {title: "Mods switched themselves off", text: "\u201cPhone map in the cluster\u201d, \u201cFront and rear camera\u201d did not work as they should and have switched themselves off. The car has its own again. \u201cMods\u201d tells more.", mods: true})
ok("one that this Garage does not know", M.news("tripped 77\n"), null)
ok("changes", M.news("interrupted 05\nunconfirmed 06 09\nlost 06\n"), {title: "A change was taken back", text: "The last change was interrupted. \u201cSmoother screen and touch\u201d: as before.\nNobody confirmed the last change. " +
    "\u201cPhone map in the cluster\u201d, \u201cThemes\u201d: as before.\nThe older settings of \u201cPhone map in the cluster\u201d can't be used any more. \u201cStandard\u201d brings the mod's own values.", mods: false})

// ---- adjusting, against the rules of helper.sh
const set06 = {SRC_FULL: "0,80,800,396", FULL_HEIGHT: "354", TURNS: "17", density: "130", theme: "2", CARPLAY_CLUSTER_FPS: "15", inset_bottom: "8"}
const allowed = r => { const [x, y, w, h] = r; return x % 8 === 0 && w % 8 === 0 && y % 2 === 0 && h % 2 === 0 && x >= 0 && x <= 400 && y >= 0 && y <= 280 && w >= 400 && w <= 800 && h >= 200 && h <= 480 && x + w <= 800 && y + h <= 480 }
let v = M.values("06", set06)
ok("06: what the page shows", [Object.keys(v).length, M.same(v, {inset_bottom: 8, y: 80, zoom: 100, density: 130, theme: 2, TURNS: 17, CARPLAY_CLUSTER_FPS: 15})], [7, true])
ok("06: the car higher up in the cluster, only this word", M.changes("06", Object.assign({}, v, {inset_bottom: 72}), v, set06), "inset_bottom=72")
ok("06: the standard height of the car: the 508's cluster, the e-2008's", [M.standard("06", set06).inset_bottom, M.standard("06", {FULL_HEIGHT: "480"}).inset_bottom], [60, 8])
ok("06: the slider reaches the author's height, the 508's and the highest", [8, 60, 100].map(x => (x - M.ADJUST["06"][0].from) % M.ADJUST["06"][0].step), [0, 0, 0])
ok("06: untouched is no change", M.changes("06", v, v, set06), "")
ok("06: the standard is what it was", M.part(M.standard("06", set06), set06), [0, 80, 800, 396])
ok("06: the e-2008's standard", M.part(M.standard("06", {FULL_HEIGHT: "480"}), {FULL_HEIGHT: "480"}), [0, 0, 800, 480])
ok("06: only the part", M.changes("06", Object.assign({}, v, {y: 72}), v, set06), "SRC_FULL=0,72,800,396")
ok("06: colours and turns", M.changes("06", Object.assign({}, v, {theme: 1, TURNS: 0}), v, set06), "theme=1 TURNS=0")
for (const set of [set06, {FULL_HEIGHT: "480"}])
    for (let zoom = 100; zoom <= 190; zoom += 5) for (let y = 0; y <= 280; y += 14) {
        const r = M.part({y, zoom}, set), back = M.values("06", Object.assign({}, set, {SRC_FULL: r.join(",")}))
        checks++
        if (!allowed(r) || Math.abs(back.zoom - zoom) > 5 || Math.abs(r[3] / r[2] * 800 - (set === set06 ? 396 : 480)) > 3) { bad++; console.log(`FAIL  06: zoom ${zoom}, y ${y}: ${r} ${JSON.stringify(back)}`) }
    }
ok("05: three switches", M.changes("05", {FULL_FRAME_RATE: 1, FAST_TOUCH: 0, AA_60FPS: 1}, {FULL_FRAME_RATE: 1, FAST_TOUCH: 1, AA_60FPS: 1}, {}), "FAST_TOUCH=0")
ok("08: a value nobody set stays unknown", M.values("08", {rcas: "0", zoom: "125"}), {zoom: 125, rcas: 0})
ok("08: and is not written", M.changes("08", {zoom: 130, rcas: 0}, {zoom: 125, rcas: 0}, {}), "zoom=130")
// 28: the file as the mod ships it (vp2-camera/28_VP2_Camera/payload/config, or tools/nac-mods/own later)
const set28 = {fullscreen: "2", rcas: "70", contrast: "90", vibrance: "85", black: "12", denoise: "0", double_click_camera: "1"}, v28 = M.values("28", set28)
ok("28: seven rows, more the helper does not take at once", [M.offered("28", set28).length, Object.keys(v28).length], [7, 7])
ok("28: the standard is what the mod ships, and untouched is no change", [M.same(M.standard("28", set28), v28), M.same(v28, M.standard("28", set28)), M.changes("28", v28, v28, set28)], [true, true, ""])
ok("28: every shipped value can be reached with its slider", M.ADJUST["28"].filter(p => p.names ? p.values.indexOf(v28[p.key]) < 0 : (v28[p.key] - p.from) % p.step !== 0 || v28[p.key] < p.from || v28[p.key] > p.to).map(p => p.key), [])
ok("28: only what is different", M.changes("28", Object.assign({}, v28, {black: 6, fullscreen: 0}), v28, set28), "fullscreen=0 black=6")
ok("28: the rest only to be read", M.others({id: "28", set: set28, rest: {shader: "sharp", trace: "0"}}), [["shader", "sharp"], ["trace", "0"]])
// ---- mod 06 since release 2.0: another way to lay out the map. The numbers are those of the author's bases/base-visteon-2008.config and base-cirocco-508.config
const two = {CROP_FULL: "80,96,640,384", CROP_FULL_ROUTE: "80,62,640,384", SIZE_FULL: "800,480", TURNS: "17", density: "120", theme: "2", CARPLAY_CLUSTER_FPS: "15", inset_bottom: "52", CARPLAY_TURNS: "1"}
const two508 = Object.assign({}, two, {CROP_FULL: "0,160,800,314", CROP_FULL_ROUTE: "0,148,800,314", SIZE_FULL: "800,314", inset_bottom: "12"})
const cutOk = w => { const [x, y, a, h, y2] = w.replace("CUT=", "").split(",").map(Number); return [x, y, a, h, y2].every(n => n >= 0) && x % 8 === 0 && a % 8 === 0 && y % 2 === 0 && h % 2 === 0 && y2 % 2 === 0 && x <= 400 && y <= 280 && y2 <= 280 && a >= 400 && a <= 800 && h >= 150 && h <= 480 && x + a <= 800 && y + h <= 480 && y2 + h <= 480 }
for (const [name, set] of [["e-2008", two], ["508", two508]]) {
    const now = M.values("06", set), std = M.standard("06", set)
    ok("06 v18, " + name + ": the standard is the author's base, and untouched is no change", [M.same(std, now), M.same(now, std), M.changes("06", now, now, set)], [true, true, ""])
    ok("06 v18, " + name + ": the part as the author has it, all rows", [M.part(now, set).join(","), M.offered("06", set).length], [set.CROP_FULL, 8])
    const away = Object.assign({}, now, {zoom: 100, y: 0})
    ok("06 v18, " + name + ": from anywhere back to the author's two parts", M.changes("06", std, away, set), "CUT=" + set.CROP_FULL + "," + set.CROP_FULL_ROUTE.split(",")[1])
    for (let zoom = 100; zoom <= 190; zoom += 5) for (let y = 0; y <= 280; y += 14) {
        const w = M.changes("06", Object.assign({}, now, {y, zoom}), Object.assign({}, now, {y: -1}), set), r = w.replace("CUT=", "").split(","), back = M.values("06", Object.assign({}, set, {CROP_FULL: r.slice(0, 4).join(",")}))
        checks++
        if (!cutOk(w) || Math.abs(back.zoom - zoom) > 5) { bad++; console.log(`FAIL  06 v18 ${name}: zoom ${zoom}, y ${y}: ${w}`) }
    }
    const all = M.changes("06", Object.assign({}, now, {inset_bottom: 100, y: 200, zoom: 190, density: 200, theme: 1, TURNS: 15, CARPLAY_CLUSTER_FPS: 30, CARPLAY_TURNS: 0}), now, set)
    ok("06 v18, " + name + ": everything at once: seven words, and the request is short enough", [all.split(" ").length, ("1798000000000 adjust 06 " + all + " end").length < 300], [7, true])
}
ok("06 v18: sizes not known: the shape of the part tells the cluster", [M.shape(Object.assign({}, two, {SIZE_FULL: "auto"})), M.shape(Object.assign({}, two508, {SIZE_FULL: undefined}))], [480, 314])
const other06 = {CROP_FULL: "0,80,800,396", SIZE_FULL: "800,354", inset_bottom: "8", density: "130"}
ok("06 v18, a cluster of another car: no rows for the part, no invented standard", [M.offered("06", other06).filter(p => p.key === "y" || p.key === "zoom").length, M.standard("06", other06).inset_bottom], [0, undefined])
ok("06 v18, the common settings (no numbers): the same", M.offered("06", {SIZE_FULL: "800,480", density: "130"}).filter(p => p.key === "y" || p.key === "zoom").length, 0)
ok("06 v18: the parts are not listed as laptop only", M.others({id: "06", set: two}).map(x => x[0]), ["SIZE_FULL"])
// ---- newer versions of the mods, and what is newer than Garage
const new06 = Object.assign({CARPLAY_TURNS: "1", CLUSTER_PICTURE: "1"}, set06), set10 = {CARPLAY_TEXT: "1", CARPLAY_COVER: "1", COVER_FRESH: "0", AA_TRACK_TEXT: "1"}
ok("06: the turns of CarPlay only when the mod has them", [M.offered("06", set06).length, M.offered("06", new06).length], [7, 8])
ok("06: untouched and standard, new version", [M.changes("06", M.values("06", new06), M.values("06", new06), new06), M.same(M.standard("06", new06), Object.assign(M.values("06", new06), {inset_bottom: 60})), M.standard("06", new06).CARPLAY_TURNS], ["", true, 1])
ok("06: the turns of CarPlay off", M.changes("06", Object.assign({}, M.values("06", new06), {CARPLAY_TURNS: 0}), M.values("06", new06), new06), "CARPLAY_TURNS=0")
ok("05: the old version has three, the new one four", [M.offered("05", {FULL_FRAME_RATE: "1"}).length, M.offered("05", {FULL_FRAME_RATE: "1", CARPLAY_MAP_DRAG: "0"}).length], [3, 4])
ok("05: standard of the old version does not ask for what it has not", Object.keys(M.standard("05", {FULL_FRAME_RATE: "1"})), ["FULL_FRAME_RATE", "FAST_TOUCH", "AA_60FPS"])
ok("10: four switches", [M.changes("10", M.standard("10", set10), M.values("10", set10), set10), M.others({id: "10", set: set10})], ["COVER_FRESH=1", []])
const navi10 = Object.assign({NAVI_KEY: "2"}, set10)
ok("10 of release 2.1: the Navi key comes first, as the author ships it: the phone as it was left", [M.offered("10", navi10).map(p => p.key)[0], M.offered("10", navi10).length, M.standard("10", navi10).NAVI_KEY, M.standard("10", set10).NAVI_KEY], ["NAVI_KEY", 5, 2, undefined])

// ---- mod 08 since nac_unchained 2.2 (two kinds of camera, the buttons at the side) and the "Car" key of mod 10
const eight = {MENU: "left", VIEW: "wide", CONTRAST: "100", zoom: "100", rcas: "0"}, car = (cameras, more) => Object.assign({cameras, small: false}, more)
const keys = (id, set, ctx) => M.offered(id, set, ctx).map(p => p.key)
ok("08 of 2.1: the rows as before", keys("08", {zoom: "125", rcas: "0"}, car(1)), ["zoom", "zoomy", "rcas"])
ok("08 of 2.2: one camera, six rows", keys("08", eight, car(1)), ["MENU", "VIEW", "CONTRAST", "zoom", "zoomy", "rcas"])
ok("two cameras: the view does nothing there", keys("08", eight, car(2)), ["MENU", "CONTRAST", "zoom", "zoomy", "rcas"])
ok("nobody knows: the view, and it says for which car", [keys("08", eight, car()).includes("VIEW"), M.label(M.ADJUST["08"][1], car()), M.label(M.ADJUST["08"][1], car(1)), M.label(M.ADJUST["08"][0], car())], [true, "View (one camera)", "View", "Camera buttons"])
ok("a 7-inch screen, or only sharper (full=0): neither buttons nor view", [keys("08", eight, car(1, {small: true})), keys("08", eight, car(1, {full: "0"}))], [["CONTRAST", "zoom", "zoomy", "rcas"], ["CONTRAST", "zoom", "zoomy", "rcas"]])
const was = M.values("08", eight, car(1))
ok("words stay words", [was.MENU, was.VIEW, was.CONTRAST, was.zoom], ["left", "wide", 100, 100])
ok("a value nobody knows: nothing chosen, nothing written", [M.values("08", {MENU: "right", CONTRAST: "abc", zoom: "100"}, car(1)), M.changes("08", M.values("08", {MENU: "right", CONTRAST: "abc", zoom: "100"}, car(1)), M.values("08", {MENU: "right", CONTRAST: "abc", zoom: "100"}, car(1)), {}, car(1))], [{MENU: "right", zoom: 100, rcas: 0}, ""])
ok("only what is different", M.changes("08", Object.assign({}, was, {MENU: "bottom", CONTRAST: 0}), was, eight, car(1)), "MENU=bottom CONTRAST=0")
ok("six rows are one request", M.changes("08", {MENU: "bottom", VIEW: "stretched", CONTRAST: 5, zoom: 130, zoomy: 40, rcas: 10}, was, eight, car(1)), "MENU=bottom VIEW=stretched CONTRAST=5 zoom=130 zoomy=40 rcas=10")
ok("the standard: as the author ships it, only for the rows that are there", [M.standard("08", eight, car(1)), M.standard("08", eight, car(2)), M.standard("08", {zoom: "125"}, car(1))], [{zoom: 100, rcas: 0, MENU: "left", VIEW: "wide", CONTRAST: 100}, {zoom: 100, rcas: 0, MENU: "left", CONTRAST: 100}, {zoom: 100, rcas: 0}])
const explain = (set, ctx) => M.explain({id: "08", set}, ctx)
ok("the words at the left", [explain(eight, car(1)).includes("Wide: you see more"), explain(eight, car(2)).includes("The picture is stretched"), explain(eight, car(2)).includes("Wide:"), explain({zoom: "125"}, car(1)) === M.text({id: "08"}), explain(eight, car(1, {small: true})) === M.text({id: "08"})], [true, true, false, true, true])
ok("what is not offered is still not listed below, and TWO_CAMERAS is", M.others({id: "08", set: eight, rest: {TWO_CAMERAS: "1"}}), [["TWO_CAMERAS", "1"]])
const ten = {NAVI_KEY: "2", CAR_KEY: "1"}
ok("the Car key held: only two cameras", [keys("10", ten, car(2)).includes("CAR_KEY"), keys("10", ten, car(1)).includes("CAR_KEY"), keys("10", ten, car()).includes("CAR_KEY"), M.label(M.ADJUST["10"].slice(-1)[0], car())], [true, false, true, "Car key held: camera (two cameras)"])
ok("with 28 on it is not offered, but it can be switched off", [keys("10", {NAVI_KEY: "2", CAR_KEY: "0"}, car(2, {key28: true})).includes("CAR_KEY"), keys("10", ten, car(2, {key28: true})).includes("CAR_KEY")], [false, true])
ok("... and Standard does not set it then", [M.standard("10", ten, car(2, {key28: true})).CAR_KEY, M.standard("10", ten, car(2)).CAR_KEY], [undefined, 1])
ok("what the page reads from the list", M.context({id: "10", cameras: 2, rest: {full: "0"}}, [mod("28", "on")], "7"), {cameras: 2, small: true, full: "0", key28: true})
ok("... nothing said: not known", [M.context({id: "08"}, [mod("28", "off")], undefined).cameras, M.context({id: "08"}, [mod("28", "off")], "").key28], [undefined, false])
// every row of the page must get its value from the car's script: a row that the script does not hand over is never shown (mod 29's style was such a one)
const sh = fs.readFileSync(path.join(__dirname, "..", "car", "run", "garage.sh"), "utf8")
const lines_ = /\/\^\(([A-Z0-9_|]+)\)=\/ \{/.exec(sh)[1].split("|"), inside = /w\[k\] ~ \/\^\(([A-Za-z0-9_|]+)\)=\//.exec(sh)[1].split("|")
ok("every row of Adjust gets its value from the car", Object.entries(M.ADJUST).flatMap(([id, rows]) => rows.filter(p => !(id === "06" && (p.key === "y" || p.key === "zoom")) && !lines_.includes(p.key) && !inside.includes(p.key)).map(p => id + " " + p.key)), [])
ok("10: the phone's map instead", M.changes("10", Object.assign({}, M.values("10", navi10), {NAVI_KEY: 1}), M.values("10", navi10), navi10), "NAVI_KEY=1")
ok("06: the other settings, to be read", M.others({id: "06", set: new06, rest: {CARPLAY_TURNS_DELAY_MS: "8000"}}), [["CLUSTER_PICTURE", "1"], ["FULL_HEIGHT", "354"], ["CARPLAY_TURNS_DELAY_MS", "8000"]])
const eleven = mod("11", "on", "on", {name: "11-lane-colours", rest: {LANES: "3"}})
ok("an unknown mod: name, note, no switch", [M.name("11", eleven), M.note(eleven, "508", all), M.switchable("11")], ["Mod 11 lane colours", "Newer than this Garage. Changed with the laptop", false])
ok("an unknown mod: text and settings", [M.text(eleven).slice(0, 17), M.others(eleven), M.offered("11", undefined), M.values("11", {}), M.standard("11", {})], ["This mod is newer", [["LANES", "3"]], [], {}, {}])
ok("an unknown mod that stepped aside says so", M.note(Object.assign({}, eleven, {tripped: 1}), "508", all), "It stepped aside by itself: something did not work")
ok("same", [M.same({a: 1}, {a: 1, b: 2}), M.same({a: 1}, {a: 2})], [true, false])
for (const id in M.ADJUST) for (const q of M.ADJUST[id]) { checks++; if (!(q.names ? q.names.length === q.values.length : q.to > q.from && q.step > 0)) { bad++; console.log("FAIL ", id, q.key) } }
ok("28: all seven at once fit into one request", ("1798019371879 adjust 28 " + M.changes("28", {fullscreen: 0, rcas: 100, contrast: 100, vibrance: 100, black: 30, denoise: 100, double_click_camera: 0}, v28, set28) + " end").length <= 200, true)
// what is asked never gets longer than the helper takes (200 characters)
const long = "1798019371879 adjust 06 " + M.changes("06", {inset_bottom: 100, y: 280, zoom: 195, density: 195, theme: 0, TURNS: 15, CARPLAY_CLUSTER_FPS: 30, CARPLAY_TURNS: 0}, M.values("06", new06), new06) + " end"
ok("the longest wish fits", long.length <= 200 && /^[A-Za-z0-9 .,=_-]+$/.test(long), true)

{   // under the sliders an answer has two lines of about 67 characters (counted on the wide pictures of 26 December 2026)
    const text = fs.readFileSync(path.join(qml, "..", "run", "helper.sh"), "utf8"), when = [...text.match(/^when\(\).*$/m)[0].matchAll(/echo "([^"]*)"/g)].map(m => m[1])
    const said = [...text.matchAll(/(?:refuse|answer [01]|UNUSABLE=|UNREADABLE=) ?"([^"$]*)"/g)].map(m => m[1]).concat(when, when.map(w => "The settings from before are back. " + w))
    ok("every answer of the helper has room under the sliders", [when.length, said.length > 50, said.filter(s => s.length > 125)], [3, true, []])
}
ok("and has no more words than the helper takes", [long.split("=").length - 1 <= 7, /\$# -le 7 \]/.test(fs.readFileSync(path.join(qml, "..", "run", "helper.sh"), "utf8"))], [true, true])

// the months whose drives Charges reads: a charge over the end of a month has one drive on each side
const asked = (byYear, year, month, known) => {
    const text = fs.readFileSync(path.join(qml, "ChargesTab.qml"), "utf8"), at = text.indexOf("    function wanted() {")
    return vm.runInNewContext("(" + text.slice(at, text.indexOf("\n    }\n", at) + 6) + ")()", {byYear, year, month, known, F, today: new Date(2027, 0, 2), key: F.monthKey(year, month)})
}
const kept_ = ["2026-10", "2026-12", "2027-01"]
ok("Charges, a month: also the one with drives before and after it", [asked(false, 2026, 11, kept_), asked(false, 2027, 0, kept_)], [["2026-10", "2026-12", "2027-01"], ["2026-12", "2027-01"]])
ok("... a year: also the first month with drives after it", asked(true, 2026, 0, kept_), ["2026-10", "2026-12", "2027-01"])

// how far back Since reads: a drive that began before midnight and ended after it is in the month it began
const far = (key, mark) => {
    const text = fs.readFileSync(path.join(qml, "SinceTab.qml"), "utf8"), part = name => { const at = text.indexOf("    function " + name + "("); return text.slice(at, text.indexOf("\n", at) + 1 + (name === "monthOf" ? 0 : text.slice(text.indexOf("\n", at) + 1).indexOf("\n    }\n") + 7)) }
    return vm.runInNewContext(part("monthOf") + part("enough") + "\nenough(" + JSON.stringify(key) + ", [], 0)", {F, has: {both: false, fuelOnly: false}, marks: [mark], T: {rise: () => undefined}})
}
const jan1 = Date.UTC(2027, 0, 1, 12) / 1000, dec31 = Date.UTC(2026, 11, 31, 12) / 1000           // noon: the same day in every place's time
ok("Since: the drive of the stop began in December, so December is read", [far("2027-01", {kind: "charge", stop: jan1, was: {start: dec31}}), far("2026-12", {kind: "charge", stop: jan1, was: {start: dec31}}), far("2027-01", {kind: "charge", stop: jan1, was: {start: 0}})], [false, true, true])

// ---- the motor on the page "My car" and on "Now": the same moment must say the same on both
const property = (file, name) => {               // the formula behind a property of a page, without its remarks
    const lines = fs.readFileSync(path.join(qml, file), "utf8").split("\n"), i = lines.findIndex(l => new RegExp(`^    readonly property \\w+ ${name}: `).test(l))
    const out = [lines[i].replace(/^.*?: /, "")]
    for (let k = i + 1; /^ {8,}\S/.test(lines[k]); k++) out.push(lines[k])
    return out.join("\n").replace(/ +\/\/ .*$/gm, "")
}
const moment = (car, live) => {
    const kind = Car.of({car}), box = {live, F, has: kind, hybrid: kind.both, known: true, kw: live.kw !== undefined, flow: live.flow || 0, moves: live.speed > 0}
    for (const [file, name] of [["Overview.qml", "motor"], ["Overview.qml", "motorText"], ["NowTab.qml", "slowing"], ["NowTab.qml", "pulls"], ["NowTab.qml", "flowText"]]) box[name] = vm.runInNewContext(property(file, name), box)
    return [box.motor, box.motorText, box.flowText]
}
ok("e-2008 without kW: pulls", moment("e2008", {needle: 59, flow: 0, speed: 63}), [1, "Driving", "Using"])
ok("e-2008 without kW: slows down", moment("e2008", {needle: -50, flow: 2, speed: 40, rate: 146}), [2, "Winning back", "Winning back"])
ok("e-2008 without kW: rolls, stands", [moment("e2008", {needle: 0, flow: 0, speed: 30}), moment("e2008", {needle: 0, flow: 0, speed: 0})], [[0, "At rest", "Rolling"], [0, "At rest", "Standing"]])
ok("e-2008 with kW: as before", [moment("e2008", {kw: 5, flow: 1, needle: 1, speed: 60}), moment("e2008", {kw: -20, flow: 2, needle: -30, speed: 60}), moment("e2008", {kw: 1, flow: 1, needle: 0, speed: 0})], [[1, "Driving", "Using"], [2, "Winning back", "Winning back"], [0, "At rest", "Using"]])
ok("no value at all: no word about the motor", [moment("e2008", {speed: 0})[1], moment("508", {speed: 0})[1]], ["--", "--"])
ok("508: electric, slowing down, both, rolling", [moment("508", {motor: 1, needle: 57, flow: 1, speed: 50}), moment("508", {motor: 2, needle: -44, flow: 2, speed: 50, rate: 86}), moment("508", {motor: 1, engine: 1, needle: 79, flow: 1, speed: 70}), moment("508", {motor: 0, needle: 0, flow: 0, speed: 20})],
    [[1, "Driving", "Electric"], [2, "Slowing the car", "Winning back"], [1, "Driving", "Engine and motor"], [0, "Off", "Rolling"]])
ok("508: the engine charges, and the engine slows down with the motor", [moment("508", {motor: 3, engine: 1, needle: 4, flow: 3, speed: 10}), moment("508", {motor: 3, engine: 1, needle: -20, flow: 2, speed: 40, rate: 30})], [[3, "Charging", "Engine is charging"], [3, "Slowing the car", "Winning back"]])

// ---- the e-2008 never shows the needle's %, which goes to 200 (29 December 2026: "makes no sense")
{
    const own = {climate: {pieces: 3}, needle: 140, speed: 60}
    ok("who counts its own kW", [F.counted(own), F.counted({climate: {steps: 2}}), F.counted({})], [true, false, false])
    ok("no kW at this moment: none, not the needle", [F.powerNow(own, null), F.powerNow({...own, plug: 1}, null).doing, F.powerNow({needle: 140, speed: 60}, null).unit], [{value: 0, unit: "kW", text: "--", doing: "Standing", more: ""}, "At the cable", "%"])
    ok("highest and lowest: kW, also for a drive kept by Garage 2.0", [F.ends({max: 71, min: -28}, {from: "counter"}, true), F.ends({nmax: 140, nmin: -50}, {from: "bars"}, true), F.ends({nmax: 140, nmin: -50}, {from: "bars"}, false), F.ends({max: 20, min: -9}, {from: "power"}, false)],
        ["\u2248 71 \u00b7 \u221228 kW", "\u2248 70 \u00b7 \u221228 kW", "140 \u00b7 \u221250 %", "20 \u00b7 \u22129 kW"])
    const old = F.byNeedle({column: 60, cup: [40, 40, 0], cdown: [0, 10, 0], cm: [1000, 333.333, 0]})          // 60 and 20 km/h
    ok("its minutes: 40 % at 60 km/h are 20 kW, at 20 km/h half of it", [old.used.map(x => Math.round(x * 3.6 / 60 * 10) / 10), old.back.map(x => Math.round(x * 3.6 / 60 * 10) / 10)], [[20, 10, 0], [0, 3.3, 0]])
    ok("the pages that show a % of the drive power ask first", ["NowTab.qml", "Course.qml"].map(n => /property bool kw: (?:!fuel && \()?live\.kw !== undefined \|\| F\.counted\(live\)/.test(fs.readFileSync(path.join(qml, n), "utf8"))), [true, true])
}

// ---- a petrol or diesel car: litres, no battery
{
    const live = {powertrain: "diesel", engine: 1, speed: 80, lh: 4.4, l100: 5.5}
    const say = x => { const n = F.powerNow({...live, ...x}, null); return [n.value, n.text, n.unit, n.doing, n.more] }
    ok("on the way", say({}), [4.4, "5.5", "l/100 km", "Driving", "4.4 l/h"])
    ok("downhill", say({lh: 0, l100: 0}), [0, "0.0", "l/100 km", "Rolling without fuel", ""])
    ok("standing, engine on and off", [say({speed: 0, lh: 0.7, l100: undefined}), say({speed: 0, engine: 0, lh: 0, l100: undefined})], [[0.7, "0.7", "l/h", "Idling", ""], [0, "0.0", "l/h", "Engine off", ""]])
    ok("setting off: no digit behind a hundred", say({speed: 6, lh: 9, l100: 150}).slice(0, 3), [9, "150", "l/100 km"])
    ok("the car does not say its fuel", say({lh: undefined, l100: undefined}).slice(0, 3), [0, "--", ""])
    ok("average only after a km, and only with litres", [F.litres100({km: 20, litres: 1.3}), F.litres100({km: 0.8, litres: 0.2}), F.litres100({km: 20})], [6.5, undefined, undefined])
    ok("who is one", ["petrol", "diesel", "hybrid", "electric", "unknown"].map(k => F.fuelOnly({powertrain: k})), [true, true, false, false, false])
}

// ---- kW from the needle, by hand: 508, Electric 32 kW at 100 %, 77 at 200; Hybrid 81 at 125; a km of range won is 0.18 kWh
{
    const scale = Car.of({car: "508"}).scale, kw = (more, s) => F.driving(Object.assign({engine: 0, mode: 7, needle: 0, rate: 0}, more), s === undefined ? scale : s)
    near("Electric, needle 28 %", kw({needle: 28}), 8.96); near("Electric, 100 %", kw({needle: 100}), 32); near("Electric, 150 %", kw({needle: 150}), 54.5); near("Electric, the end of the scale", kw({needle: 200}), 77)
    near("Hybrid, needle 28 %", kw({mode: 9, needle: 28}), 18.144); near("Hybrid, 125 %", kw({mode: 9, needle: 125}), 81); near("Hybrid: the motor has no more than that", kw({mode: 9, needle: 200}), 81)
    near("nothing", kw({}), 0); near("winning back: 60 km of range an hour", kw({needle: -31, rate: 60}), -10.8); near("and in Hybrid the same", kw({mode: 9, needle: -31, rate: 60}), -10.8)
    near("the needle is at its end, the car counts on", kw({needle: -50, rate: 152}), -27.36); ok("slowing down without winning: 0, without a minus", F.fixed(kw({needle: -4, rate: 0})), "0")
    ok("not known: engine on, engine not known, Sport, no mode yet, no needle, no word about the range", [{engine: 1}, {engine: undefined}, {mode: 1}, {mode: undefined}, {needle: undefined}, {needle: -9, rate: undefined}].map(x => kw(x)), [null, null, null, null, null, null])
    ok("not for a car without this scale", [kw({needle: 28}, null), Car.of({car: "e2008"}).scale, Car.of({powertrain: "hybrid"}).scale, Car.of({car: "508", powertrain: "petrol"}).scale], [null, null, null, null])
    ok("the scale only goes up, in every mode, from 0 to 200", Object.keys(scale.modes).map(m => { const p = scale.modes[m]; return p[0][0] === 0 && p[p.length - 1][0] === 200 && p.every((q, i) => !i || q[0] > p[i - 1][0] && q[1] >= p[i - 1][1]) }), [true, true])
    // what the page writes at such a moment
    const text = fs.readFileSync(path.join(qml, "NowTab.qml"), "utf8"), pick = (from, to) => { const a = text.indexOf(from); return text.slice(a + from.length, text.indexOf(to, a)) }
    const show = live => { const tab = {live, known: true, has: Car.of({car: "508"}), kw: false, about: F.driving(live, scale)}; return ["        value: !tab", "        unit: tab", "        text: !tab.known ? \"\" : tab.about", "        text: tab.about"].map(s =>
        vm.runInNewContext(s.trim().replace(/^\w+: /, "") + pick(s, s.includes("text: tab") ? "\n    }" : "\n"), {tab, F})) }
    ok("driving electrically", show({engine: 0, mode: 7, needle: 28, speed: 50}), ["\u2248 9", "kW", "motor, without heating", "needle 28 % \u00b7 engine off"])
    ok("winning back", show({engine: 0, mode: 9, needle: -43, rate: 62, speed: 50}), ["\u2248 \u221211", "kW", "motor, without heating", "needle \u221243 % \u00b7 engine off"])
    ok("engine on: % as before", show({engine: 1, mode: 9, needle: 66, speed: 50, l100: 9}), ["66", "%", "of the drive power", "petrol 9.0 l/100 km"])
    ok("Sport, engine off: % as before", show({engine: 0, mode: 1, needle: 12, speed: 50}), ["12", "%", "of the drive power", "petrol engine off"])
}

// ---- the list "Last drives": "\u2265" where a bar of the drive was at the top of the car's scale, as on the page of that drive
const cells = (car, d) => {
    const text = fs.readFileSync(path.join(qml, "LastTab.qml"), "utf8"), from = text.indexOf("    function cells(d) {")
    return vm.runInNewContext(text.slice(from, text.indexOf("\n    }\n", from) + 6) + "\ncells(d)", {F, d, has: Car.of({car}), now: new Date()}).slice(1)
}
const kept = {start: day("2026-12-24T13:34:00"), km: 12, barkm: 10, ekm: 6.6, used: 3.2, back: 0.8, byengine: 0, litres: 0.4, share: 80, moving: 900, from: "bars"}
ok("508: bars within the scale", cells("508", Object.assign({full: [0, 0]}, kept)), ["12.0", "0.8", "2.4", "0.4", "55 %"])
ok("508: used at the top", cells("508", Object.assign({full: [1, 0]}, kept)), ["12.0", "0.8", "\u2265 2.4", "0.4", "55 %"])
ok("e-2008: both at the top, and kW", [cells("e2008", Object.assign({full: [2, 1]}, kept)), cells("e2008", Object.assign({}, kept, {from: "power", full: [0, 0]}))], [["12.0", "\u2265 0.8", "\u2265 2.4", "\u2265 24.0"], ["12.0", "0.8", "2.4", "20.0"]])
ok("508: a drive too short for a bar", cells("508", {start: kept.start, km: 0.8, ekm: 0.8, litres: 0, share: 100, bars: [], full: [0, 0]}), ["0.8", "--", "--", "0.0", "100 %"])

// ---- second review (25 December 2026): the same drive shows the same numbers on every page, and nothing is said for more than it is
// one line of a QML file, "property ... name: expression", run here with stand-ins for what it uses
const rowOf = (file, start, box) => {
    const at = file.indexOf(start); if (at < 0) return "not found: " + start
    return vm.runInNewContext("(" + file.slice(at + start.length, file.indexOf("\n", at)).replace(/\s+\/\/ .*$/, "") + ")", box)
}
const page = name => fs.readFileSync(path.join(qml, name + ".qml"), "utf8")
const colours = {ambiance: {color_charge: "won", color_power: "used", color_orange: "petrol"}}
const thisDrive = (car, d) => {                   // what "This drive" says of it: beside the blue square, and in the row "Electric"
    const t = page("DriveTab"), tab = {d, hybrid: car === "508", known: true, counted: d.used !== undefined, net: rowOf(t, "readonly property real net: ", {F, d})}
    const at = t.indexOf("text: \"Battery: \""), row = t.indexOf("[\"Electric\", ")
    return [car === "e2008" ? rowOf(t, "readonly property string consumption: ", {F, d, known: true}) : vm.runInNewContext("(" + t.slice(at + 6, t.indexOf(" }\n", at)) + ")", {F, tab}), vm.runInNewContext(t.slice(row, t.indexOf("],\n", row) + 1), {F, tab})[1]]
}
const totals = (car, list, cost) => {             // the row of sums in "History", and what stands behind "kWh per day"
    const t = page("HistoryTab"), at = t.indexOf("property var items: ") + 20, has = Car.of({car}), total = F.unknown(F.sum(list))
    const items = vm.runInNewContext("(" + t.slice(at, t.indexOf("\n            }))", at) + 16) + ")", {F, Style: colours, tab: {has, hybrid: has.both, total, cost: cost || {}}})
    return [items.map(x => x[0] + " " + x[1]), rowOf(t, "readonly property string part: ", {F, has, total})]
}
// an electric car without kW: 9.8 km, its bars reach to 4.98 km and say 20 used, 5 won back
const half = {start: day("2026-12-25T10:00:00"), km: 9.8, ekm: 9.8, barkm: 4.98, used: 0.996, back: 0.249, byengine: 0, from: "bars", full: [0, 0], moving: 900}
near("kWh/100 km only for the way the bars are for", F.per100(half), 15)
ok("the same on This drive, in the list and in History", [thisDrive("e2008", half)[0], cells("e2008", half)[3], totals("e2008", [half])[0][3]], ["15.0", "15.0", "15.0 kWh/100 km"])
ok("a drive without any bar adds its km to the distance only", totals("e2008", [half, {km: 3.2, ekm: 3.2, litres: 0}]), [["0.2 kWh", "1 kWh", "13 km", "15.0 kWh/100 km"], ", for 5 of 13 km"])
ok("with kW the whole way counts", [F.per100(Object.assign({}, half, {from: "power"})).toFixed(3), totals("e2008", [Object.assign({}, half, {from: "power"})])[1]], [(74.7 / 9.8).toFixed(3), ""])
ok("no energy, no average", [F.per100({km: 5, from: undefined}), F.per100(Object.assign({}, half, {barkm: 0.6})), cells("e2008", {start: 1, km: 5, bars: [], full: [0, 0]})[3], totals("e2008", [{km: 5}])[0]],
    [undefined, undefined, "--", ["-- kWh", "-- kWh", "5 km", "-- kWh/100 km"]])
// the car's own page can be set to one bar in 10, 30 or 60 minutes
const long30 = [[20, 5, 0, 20000, 30], [30, 4, 0, 30000, 30]]
const axis = (bars) => {                          // the time axis of the chart: its length in minutes, room for so many bars
    const t = page("DriveChart"), box = {F, five: true, bars, drive: {}}
    box.column = rowOf(t, "readonly property real column: ", box)
    const at = t.indexOf("readonly property int minutes: {") + 31
    box.minutes = vm.runInNewContext("(function() " + t.slice(at, t.indexOf("\n    }\n", at) + 6) + ")()", box)
    box.merge = rowOf(t, "readonly property int merge: ", box)
    return [box.minutes, box.minutes * 60 / (box.column * box.merge), F.fives(bars, box.merge).up.length]
}
ok("two bars of 30 minutes fill an hour", axis(long30), [60, 2, 2])
ok("two of 5 minutes, as before", axis([[25, 8, 130, 2114, 5], [22, 8, 26, 2709, 5]]), [30, 6, 2])
ok("a line of Garage 1.5, without the minutes", axis([[25, 8, 130, 2114], [22, 8, 26, 2709]]), [30, 6, 2])
ok("three hours in bars of an hour; nothing yet", [axis([[20, 5, 0, 9000, 60], [20, 5, 0, 9000, 60], [20, 5, 0, 9000, 60]]), axis([])], [[180, 3, 3], [30, 6, 0]])
ok("the length changed on the way: a long one is drawn as wide as it lasted", [axis([[20, 5, 0, 5000, 5], [30, 4, 0, 30000, 30]]), F.fives([[20, 5, 0, 5000, 5], [30, 4, 0, 30000, 30]], 1).up], [[60, 12, 7], [20, 30, 30, 30, 30, 30, 30]])
ok("ten hours of 5-minute bars: at most 120 of them", axis(Array(120).fill([20, 5, 0, 5000, 5]).concat([[20, 5, 0, 5000, 5]])), [720, 72, 61])
ok("no page says \"5 minutes\" by itself", fs.readdirSync(qml).filter(x => /\.qml$/.test(x)).filter(x => /"[^"\n]*\b5[- ]min[^"\n]*"/.test(page(x.slice(0, -4)).replace(/\/\/.*$/gm, ""))), [])
{
    const t = page("DriveTab"), box = {live: {barmin: 30}, known: true, counted: false, past: null, d: {won: 1, secs: 1500}}
    box.every = rowOf(t, "readonly property int every: ", box)
    ok("This drive waits as long as one bar lasts", [box.every, rowOf(t, "readonly property bool waits: ", box), rowOf(t, "readonly property bool waits: ", Object.assign({}, box, {every: 5})), rowOf(t, "readonly property int every: ", {live: {}})], [30, true, false, 5])
}
// "\u2265" also in sums, and for what was won back
const top = Object.assign({}, half, {full: [1, 0]}), low = Object.assign({}, half, {full: [0, 2]})
ok("History: at least, if one bar was at its top", [totals("e2008", [half, top])[0], totals("e2008", [half, low])[0]],
    [["0.5 kWh", "\u2265 1 kWh", "20 km", "\u2265 15.0 kWh/100 km"], ["\u2265 0.5 kWh", "1 kWh", "20 km", "15.0 kWh/100 km"]])
ok("kW are never \"at least\"", totals("e2008", [Object.assign({}, top, {from: "power"})])[0][1], "1 kWh")
const kept12 = "2026-12;4;40.0;6.000;1.500;0.000;2.100;22.0;4000;31.50;1;0\n"
ok("a month from its file: the way its kWh are for, and what was at the top", [F.months(kept12)["2026-12"].covered, F.months(kept12)["2026-12"].full, F.months("2026-12;4;40;6;1;0;2;22;4000\n")["2026-12"].covered], [31.5, [1, 0], 40])
ok("a year from its months", totals("508", [F.months(kept12)["2026-12"], F.sum([]), F.sum([])]), [["1.5 kWh", "\u2265 5 kWh", "2.1 l", "40 km", "55 % \u00b7 22 km"], ", for 32 of 40 km"])
ok("empty months are no drives", F.sum([F.months(kept12)["2026-12"], F.sum([]), F.sum([])]).drives, 4)
ok("a chart in which won back was at its top", [F.fives([[30, 20, 0, 900, 5]], 1).overDown, F.fives([[30, 20, 0, 40, 5]], 1).overDown, F.fives([[50, 3, 0, 900, 5]], 1).overDown], [true, false, false])
// a hybrid whose engine put more into the battery than the motor took; and the car's own share, which began anew when the ignition was off for a minute
const filled = Object.assign({}, kept, {used: 1.0, back: 1.5, full: [0, 0]})
const own508 = {start: 1, km: 13.47, ekm: 13.47, used: 4.041, back: 0.376, byengine: 0, starts: 0, enginesecs: 0, from: "counter", sure: 13.19, avg: 27.2, full: [0, 0]}
ok("the 508's own number, as on its energy page", thisDrive("508", own508)[0], "Battery: 3.7 kWh \u00b7 27.2 kWh/100 km")
ok("... not when the petrol engine drove too", thisDrive("508", Object.assign({}, own508, {avg: undefined, starts: 1, enginesecs: 40, sure: 6}))[0], "Battery: \u2248 3.7 kWh")
{
    const line = Array(44).fill("0"); line[0] = "1766400000"; line[3] = "13.47"; line[4] = "4.041"; line[5] = "0.376"; line[15] = line[16] = ""; line[34] = "30/2/0/2000/5,28/1/0/3000/5"; line[41] = "13.19"; line[42] = line[43] = ""
    const d = F.drives(line.join(";") + "\n", true)[0]
    ok("a kept drive of the 508: no kW, its number, and its bars for the chart", [d.from, d.sure, d.max, d.min, F.fixed(F.per100(d), 1), d.bars.length], ["counter", 13.19, undefined, undefined, "27.2", 2])
}
ok("the battery gained: the same number on three pages", [thisDrive("508", filled)[0], cells("508", filled)[2], totals("508", [filled])[0][1]], ["Battery: \u22120.5 kWh", "\u22120.5", "\u22121 kWh"])
ok("electric: the same share on three pages", [thisDrive("508", kept)[1], cells("508", kept)[4], totals("508", [kept])[0][4]], ["55 % \u00b7 6.6 km", "55 %", "55 % \u00b7 7 km"])
ok("no page takes the car's own share for the drive", fs.readdirSync(qml).filter(x => /\.qml$/.test(x) && /\.share\b/.test(page(x.slice(0, -4)))), [])
ok("a cost below 0 is shown as 0, in both currencies", totals("508", [filled], {lei: -2, "\u20ac": -0.4})[0][5], "0.00 lei + 0 \u20ac")

// ---- seen on the pictures of 25 December 2026: the font of the big numbers has no "\u2265" and no "\u2248", and a long value was cut off in its row
const big = value => {                            // [the sign, what is left for the number, room before the number]
    const t = page("Big"), box = {value, size: 100, signLabel: {width: 40}}; box.big = box
    box.sign = rowOf(t, "readonly property string sign: ", box)
    return [box.sign, rowOf(t.slice(t.indexOf("id: number")), "text: ", box), rowOf(t, "readonly property real before: ", box)]
}
ok("a big number with a sign in front", ["\u2265 0.4", "\u2248 \u221212", "12 860", "\u221250", "--", "> 100", ""].map(big),
    [["\u2265", "0.4", 52], ["\u2248", "\u221212", 52], ["", "12 860", 0], ["", "\u221250", 0], ["", "--", 0], ["", "> 100", 0], ["", "", 0]])
ok("a value too long for its row gets smaller", /fontSizeMode: Text\.HorizontalFit; minimumPixelSize: /.test(page("Rows").slice(page("Rows").indexOf("left: name.right"))), true)

// ---- the list is read month by month. Whoever leaves the tab meanwhile: the answer that is still to come finds nothing of the tab any more
const months = closed => {
    const text = fs.readFileSync(path.join(qml, "LastTab.qml"), "utf8"), from = text.indexOf("    function more(keys) {"), asked = []
    const tab = {F: {drives: t => [t]}, tab: {}, drives: [], looked: false, reader: {read: (p, done) => asked.push([p.slice(-11, -4), done])}}
    try {
        vm.runInNewContext(text.slice(from, text.indexOf("\n    }\n", from) + 6) + "\nmore(['2026-12', '2026-11'])", tab)
        for (let n = 0; n < asked.length; n++) { if (n === closed) tab.tab = tab.drives = tab.looked = tab.reader = null; asked[n][1](asked[n][0]) }
    } catch (e) { return String(e) }
    return [asked.length, tab.drives, tab.looked]
}
ok("the list: both months", months(-1), [2, ["2026-12", "2026-11"], true])
ok("the list: the tab is closed while the first month is being read", months(0), [1, null, null])

for (const name of fs.readdirSync(qml).filter(x => /\.qml$/.test(x) && x !== "Home.qml" && x !== "Reader.qml"))
    for (const m of fs.readFileSync(path.join(qml, name), "utf8").matchAll(/reader\.(?:read|json)\([^\n]*?function\(\w+\) \{([^\n]*)\n([^\n]*)/g))
        ok(`${name}: an answer that comes too late (${m[0].slice(0, 60)})`, /if \((?:x && |!)?(tab|page|stage|bands|past|course|play)\b/.test(m[1] + m[2]) && fs.readFileSync(path.join(qml, name), "utf8").includes("id: " + RegExp.$1 + "\n"), true)

// ---- what the 508 says about its drive mode and its tyres (four recordings, 24 and 26 December 2026): signal 481 always says Hybrid, and nothing ever comes about the tyres
{
    const source = file => fs.readFileSync(path.join(qml, file), "utf8"), has = Car.of({car: "508"})
    const mode = car => vm.runInNewContext("(" + /function mode\(\) \{.*?\}/.exec(source("MyCar.qml"))[0] + ")()", {car, F, has})
    ok("the drive mode is the one that was chosen", [mode({481: 2, 838: 7}), mode({481: 2, 838: 9}), mode({481: 2, 838: 1}), mode({481: 2}), mode({})], ["Electric", "Hybrid", "Sport", "--", "--"])
    const tyres = car => vm.runInNewContext(property("Health.qml", "tyres"), {car}), text = source("Health.qml"), a = text.indexOf("rows: (page.tyres"), rows = text.slice(a + 6, text.indexOf("])\n", a) + 2)
    const alerts = car => Array.from(vm.runInNewContext(rows, {F, page: {car, has, tyres: tyres(car)}}), r => Array.from(r).slice(0, 2).join(" = ") + (r[3] ? " !" : ""))
    ok("no word about the tyres: one line says so", alerts({447: 0, 461: 0}), ["Tyres = no message from the car", "Low range or fuel warning = no", "12 V battery fault = no"])
    ok("as soon as something comes, all of it is there", alerts({447: 0, 660: 16, 661: 2, 662: 16, 663: 16, 664: 7}), ["Front tyres, left and right = OK \u00b7 low !", "Rear tyres, left and right = OK \u00b7 OK", "Tyre monitoring = active", "Low range or fuel warning = no", "12 V battery fault = --"])
    ok("and the car picture has no empty labels at its wheels", /visible: word\.text !== F\.NONE/.test(source("Overview.qml")), true)

    // ---- seen on the pictures of the demo document
    ok("a warning and a fault are orange", [alerts({447: 1, 461: 1}), alerts({447: 0, 660: 8, 661: 16, 662: 4, 663: 16, 664: 7}).slice(0, 2)],
        [["Tyres = no message from the car", "Low range or fuel warning = warning !", "12 V battery fault = fault !"], ["Front tyres, left and right = not monitored \u00b7 OK", "Rear tyres, left and right = flat \u00b7 OK !"]])
    ok("a line with a warning shows its value in orange and gets no arrow", /color: line\.row\[3\] \? Style\.ambiance\.color_orange : Style\.ambiance\.color_1/.test(source("Rows.qml")) && /visible: !!line\.row\[2\]/.test(source("Rows.qml")), true)
    const esave = car => vm.runInNewContext(/\["eSave", (.*?)\],\r?\n/.exec(source("MyCar.qml"))[1], {F, page: {car}})
    ok("eSave: on, on with what is held back, off, not known", [esave({630: 1}), esave({630: 1, 710: 3}), esave({630: 1, 710: 1}), esave({630: 0, 710: 1}), esave({})], ["On", "On", "On, 20 km", "Off", "--"])
    const km = (hybrid, d) => vm.runInNewContext(property("DriveTab.qml", "electricKm"), {hybrid, d})
    ok("electric kilometres: always a number", [km(true, {}), km(true, {ekm: 2.6, km: 4.8}), km(false, {km: 12.5}), km(false, {})], [0, 2.6, 12.5, 0])
    const states = /slowing \? \(live\.rate[^]*?"Standing"/.exec(source("NowTab.qml"))[0].match(/"[A-Z][^"]*"/g).map(s => s.length - 2)
    ok("what the car does stays beside the big number", [states.length, Math.max(...states) <= 18], [9, true])
}

// ---- numbers and times, as before
ok("numbers", [F.fixed(12860), F.fixed(-18), F.fixed(-0.04, 1), F.fixed(undefined), F.fixed(1.35, 2)], ["12 860", "\u221218", "0.0", "--", "1.35"])
ok("a value nobody can read yet is not shown", [F.value({488: 81}, 488), F.value({486: 130}, 486), F.value({486: 255}, 486)], [undefined, 90, undefined])
// ---- what drives the car now, for Horizon and the page "Live"
{
    const scale = {modes: {7: [[0, 0], [100, 32], [200, 77]]}, km: 0.18}, now = (live, s) => { const x = F.powerNow(live, s); return [x.value, x.text, x.unit, x.doing, x.more] }
    ok("power: worked out for the e-2008", [now({kw: 12.34, about: 1, flow: 1}), now({kw: 3.14, about: 1, flow: 1}), now({kw: -9.26, about: 1, flow: 2}), now({kw: 0, about: 1, flow: 0})],
        [[12.34, "\u2248 12", "kW", "Using", ""], [3.14, "\u2248 3.1", "kW", "Using", ""], [-9.26, "\u2248 \u22129.3", "kW", "Winning back", ""], [0, "\u2248 0.0", "kW", "Nothing used", ""]])
    ok("power: as the car says it, at the end of its scale, by the engine, at a cable", [now({kw: 21, flow: 1}), now({kw: 50, edge: 1, flow: 1}), now({kw: -8, flow: 3}), now({kw: -7, flow: 4})],
        [[21, "21", "kW", "Using", ""], [50, "\u2265 50", "kW", "Using", ""], [-8, "\u22128", "kW", "Charged by the engine", ""], [-7, "\u22127", "kW", "Charging", ""]])
    ok("power: from the needle of the 508", [now({needle: 63, engine: 0, mode: 7, speed: 40}, scale), now({needle: -30, engine: 0, mode: 7, speed: 40, rate: 60}, scale), now({needle: 0, engine: 0, mode: 7, speed: 40}, scale), now({needle: 0, engine: 0, mode: 7, speed: 0}, scale)],
        [[63, "\u2248 20", "kW", "Electric", "needle 63 %"], [-30, "\u2248 \u221211", "kW", "Winning back", "needle \u221230 %"], [0, "\u2248 0", "kW", "Rolling", "needle 0 %"], [0, "\u2248 0", "kW", "Standing", "needle 0 %"]])
    ok("power: with its engine only the needle's %", [now({needle: 23, engine: 1, motor: 1, speed: 40, mode: 7}, scale), now({needle: 23, engine: 1, motor: 0, speed: 40, mode: 7}, scale), now({needle: 9, engine: 1, flow: 3, speed: 0, mode: 7}, scale)],
        [[23, "23", "%", "Engine and motor", "of the drive power"], [23, "23", "%", "Petrol engine", "of the drive power"], [9, "9", "%", "Engine is charging", "of the drive power"]])
}
// ---- the landscape: the last minutes second by second (Near.js), and its shape (Land.js)
const Near = load("Near.js"), Land = load("Land.js"), n0 = Near.empty()
const live_ = (secs, needle, engine, more) => Object.assign({drive: {secs: secs}, needle: needle, engine: engine}, more)
ok("seconds: only when there is something", [Near.add(n0, {}, false), Near.add(n0, live_(1), false), Near.add(n0, live_(1, 5, 0), false), Near.add(n0, live_(1, 9, 0), false), Near.add(n0, live_(2, -4, 1), false)], [false, false, true, false, true])
ok("seconds: what is kept", n0, {t: [1, 2], used: [5, 0], back: [0, 4], gauge: [0, 0], engine: [0, 1]})
const nk = Near.empty()
Near.add(nk, {drive: {secs: 7}, kw: 12.5, gauge: 30}, true); Near.add(nk, {drive: {secs: 8}, kw: -9.2, wins: 11, gauge: 30}, true); Near.add(nk, {drive: {secs: 9}, kw: -5}, true)
ok("seconds: won back is what the motor gives, heating and all the rest is used", nk, {t: [7, 8, 9], used: [12.5, 1.8000000000000007, 0], back: [0, 11, 5], gauge: [30, 30, 0], engine: [0, 0, 0]})
const fromFile = {secs: 9, kw: 1, used: [3, 4, 5], back: [0, 1, 0], gauge: [7, 7, 8]}
ok("seconds: the recorder's file", Near.of(fromFile, true), {t: [7, 8, 9], used: [3, 4, 5], back: [0, 1, 0], gauge: [7, 7, 8], engine: [0, 0, 0]})
ok("seconds: of a petrol engine", Near.of({secs: 2, kw: 0, used: [3, 4], back: [0, 1], engine: [1, 0]}, false), {t: [1, 2], used: [3, 4], back: [0, 1], gauge: [0, 0], engine: [1, 0]})
ok("seconds: another unit, damaged, nothing there", [Near.of(fromFile, false), Near.of({secs: 9, kw: 1, used: [1, 2], back: [1]}, true), Near.of(null, true), Near.of({secs: 0, kw: 1, used: [], back: []}, true)].map(x => x.t.length), [0, 0, 0, 0])
const na = Near.of(fromFile, true); ok("seconds: the page goes on where the recorder stopped", [Near.add(na, {drive: {secs: 9}, kw: 6}, true), Near.add(na, {drive: {secs: 10}, kw: 6, gauge: 9}, true), na.t, na.used, na.gauge], [false, true, [7, 8, 9, 10], [3, 4, 5, 6], [7, 7, 8, 9]])
for (let i = 3; i < 5000; i++) Near.add(n0, live_(i, i % 100, 0), false)
ok("seconds: never more than a quarter of an hour and a minute", [n0.t.length <= Near.MOST + 61, n0.t.length >= Near.MOST, n0.t[n0.t.length - 1], Object.keys(n0).every(k => n0[k].length === n0.t.length)], [true, true, 4999, true])
Near.add(n0, live_(1, 7, 0), false); ok("seconds: another drive begins anew", n0, {t: [1], used: [7], back: [0], gauge: [0], engine: [0]})
near("landscape: where a moment is, and back", Land.age(Land.place(300, 1800), 1800), 300)
ok("landscape: the start is on the left, now on the right", [Land.place(1800, 1800), Land.place(0, 1800)], [0, 1])
ok("landscape: the last five of thirty minutes get more than a quarter of the room", Land.place(300, 1800) < 0.75, true)
const flat = Near.empty(); for (let i = 0; i <= 600; i++) Near.add(flat, live_(i, i < 300 ? 40 : -20, i < 300 ? 1 : 0, {gauge: i < 300 ? 50 : 10}), false)
const l1 = Land.shape(flat, {}, 600, 301), mid = Math.round(Land.place(300, 600) * 300)
ok("landscape: 40 % before, 20 % back after, the engine before, half of the heating before", [l1.up[20], l1.down[20], l1.engine[20], l1.heat[20], l1.up[295], l1.down[295], l1.engine[295], l1.heat[295], l1.up.length], [40, 0, 1, 50, 0, 20, 0, 10, 301])
ok("landscape: the change is where it was", [l1.up[mid - 3], l1.up[mid + 3]], [40, 0])
ok("landscape: the engine's part", Land.runs(l1.engine).length === 1 && Land.runs(l1.engine)[0][0] === 0 && Math.abs(Land.runs(l1.engine)[0][1] - mid) <= 2, true)
const l2 = Land.shape(Near.empty(), {column: 60, up: [10, 20, 30, 40], down: [0, 0, 5, 5], engine: [0, 0, 100, 100]}, 240, 101)
ok("landscape: no seconds: the minutes, a straight line between them", [l2.up[0], l2.up[100], Math.round(l2.up[Math.round(Land.place(150, 240) * 100)])], [10, 40, 20])
// a petrol or diesel car: 60 ml in a minute are 3.6 litres an hour
ok("landscape: litres an hour out of ml", (c => [c.up, c.down])(Land.columnsOf({column: 60, ml: [60, 30], engine: [100, 50]})), [[3.6, 1.8], []])
{
    const near = Near.empty()
    ok("the last minutes in litres an hour", [Near.add(near, {drive: {secs: 5}, lh: 2.4, engine: 1}, 2), Near.add(near, {drive: {secs: 6}, needle: 40}, 2), near.used, near.back], [true, false, [2.4], [0]])
    ok("the recorder's file only in its own unit", [2, 1, 0].map(u => Near.of({secs: 2, kw: 2, used: [1, 2], back: [0, 0], engine: [1, 1]}, u).t.length), [2, 0, 0])
    ok("scales: %, kW, litres an hour", [Land.top(0, 60), Land.top(1, 35), Land.top(2, 12), Land.top(2, 500)], [100, 50, 15, 80])
}
const c1 = Land.columnsOf({column: 60, used: [100, 500], back: [50, 0], byengine: [0, 100], engine: [0, 100], gauge: [20, 30]})
ok("landscape: Wh in a minute are kW on average", [c1.side, c1.up.map(Math.round), c1.down.map(Math.round), c1.engine, c1.heat], [60, [6, 30], [3, 6], [0, 1], [20, 30]])
ok("landscape: nothing there, nothing drawn", [Math.max(...Land.shape(Near.empty(), {}, 500, 50).up), Math.max(...Land.shape(Near.empty(), {}, 0, 50).up)], [0, 0])
const few = Land.shape({t: [0, 1, 2, 3], used: [0, 10, 20, 30], back: [0, 0, 0, 0], gauge: [0, 0, 0, 0], engine: [0, 0, 0, 0]}, {}, 3, 301).up, steps = few.slice(1).map((x, i) => Math.abs(x - few[i]))
ok("landscape: the first seconds are a slope, no stairs", Math.max(...steps) < 3, true)
const round = Land.smooth([0, 0, 0, 0, 0, 0, 10, 0, 0, 0, 0, 0, 0], 5)
near("landscape: rounding adds nothing and loses nothing", round.reduce((a, b) => a + b, 0), 10)
ok("landscape: the scale holds everything", [Land.top(false, 0), Land.top(false, 51), Land.top(false, 999), Land.top(true, 10), Land.top(true, 10.1), Land.top(true, 80), Land.top(true, 999)], [50, 100, 200, 10, 20, 100, 100])
ok("landscape: names of moments that never lie on one another", [90, 400, 1200, 5000, 16000].every(now => { const p = Land.times(now).slice(1).map(x => Land.place(x[0], now)); return p.every((x, i) => x > 0.22 && x < 0.93 && (!i || x - p[i - 1] > 0.15)) }), true)
ok("landscape: how it names them", [Land.times(1200), Land.times(4000), Land.times(330)].map(l => l.map(x => x[1])), [["start", "5 min ago", "1 min ago"], ["start", "30 min ago", "15 min ago", "5 min ago"], ["start", "1 min ago"]])
ok("landscape: an older drive from its first to its last minute", Land.whole({column: 60, up: [1, 2, 3]}, 5), [1, 1.5, 2, 2.5, 3])
{   // kept drives have other names for their columns: one of the 508 (needle), one of the e-2008 (Wh)
    const names = vm.runInNewContext("[" + /var DRIVE = \[([^\]]*)\]/.exec(fs.readFileSync(path.join(qml, "Format.js"), "utf8"))[1] + "]")
    const line = more => names.map((n, i) => n in more ? more[n] : i < 10 ? 0 : "").join(";")
    const kept = F.drives([line({start: 1, secs: 180, km: 3, column: 60, cup: "10,20,30", cdown: "0,5,0"}), line({start: 2, secs: 180, km: 3, column: 60, max: 60, cused: "100,200,300", cback: "0,50,0"})].join("\n"), true)
    ok("landscape: kept drives, in % and in Wh", [Land.whole(kept[1], 3), Land.whole(kept[0], 3).map(Math.round)], [[10, 20, 30], [6, 12, 18]])
}
{   // a drive whose kWh cannot be true (30 December 2026) stays in the list, and the sums leave its kWh out
    const line = more => { const n = ["start", "secs", "moving", "km", "used", "back"]; const w = Array(49).fill(""); for (let i = 0; i < 10; i++) w[i] = 0; for (const k in more) w[k] = more[k]; return w.join(";") }
    const list = (wh, n) => Array(n).fill(wh).join(",")
    const bad30 = line({0: 1798700000, 1: 1550, 2: 100, 3: 0.75, 4: 2.207, 5: 0.088, 22: 60, 23: list(8, 26), 41: 0.76})          // list: 0.21 kWh, the whole drive
    const good = line({0: 1798600000, 1: 600, 2: 500, 3: 4, 4: 0.7, 5: 0.1, 22: 60, 23: list(70, 10), 41: 4})
    const late = line({0: 1798500000, 1: 654, 2: 350, 3: 1.93, 4: 1.034, 5: 0.257, 22: 60, 23: list(39, 5), 41: 1.95})            // the recorder started on the way: its list is for 5 of 11 minutes
    const [a, b, c] = F.drives([bad30, good, late].join("\n"))
    ok("an impossible kWh is marked, a right one not, and a short list judges nothing", [a.broken, b.broken, c.broken], [true, undefined, undefined])
    const s = F.sum([a, b])
    near("... its kWh are not in the sum", s.used, 0.7)
    near("... nor in the way the sum is for", s.covered, 4)
    ok("... the km and the drive are, and the sum says how many were left out", [s.km, s.drives, s.nokwh, F.sum([b]).nokwh], [4.75, 2, 1, undefined])
    ok("... nor in the cost", F.costText(F.cost([a], p)), "")
}
// Qt has these names itself: a property of that name keeps the whole page from being loaded, also on the car
const own_ = /\bproperty\s+\w+\s+(top|bottom|left|right|baseline|horizontalCenter|verticalCenter|data|parent|children|resources|states|transitions|state|layer|smooth|clip|x|y|z|width|height|scale|rotation|opacity|visible|enabled|focus|activeFocus|antialiasing|transform|transformOrigin|childrenRect|implicitWidth|implicitHeight)\b/          // without "g": test() would go on from where the last file ended, and miss some
const everyPage = fs.readdirSync(qml).map(f => path.join(qml, f)).concat(fs.readdirSync(path.join(qml, "../designs")).flatMap(d => fs.readdirSync(path.join(qml, "../designs", d)).map(f => path.join(qml, "../designs", d, f)))).filter(f => f.endsWith(".qml"))
ok("no property with a name of Qt itself", everyPage.filter(f => own_.test(fs.readFileSync(f, "utf8"))).map(f => path.basename(f)), [])

ok("units: the page Settings, until the installer says something else", [["metric", ""], ["uk", ""], ["car", ""], [undefined, "plug=35\nunits=uk\nunitsfrom=car\n"], ["uk", "units=metric\nunitsfrom=uk"], ["metric", "units=metric\nunitsfrom=uk\n"], ["uk", "units=uk\nunitsfrom=metric\n"], ["uk", "units=car\nunitsfrom=uk\n"], ["uk", "units=metric\n"], ["metric", "units=miles\nunitsfrom=metric\n"]].map(x => F.chosen({units: x[0]}, x[1])),
    ["metric", "uk", "car", "uk", "metric", "metric", "uk", "car", "uk", "metric"])
ok("units: what the car says only counts for car, and what the installer says as long as the car says nothing", [["car", "uk", "car"], ["car", "metric", "uk"], ["car", "", "car"], ["car", "", "uk"], ["metric", "uk", "car"], ["uk", "metric", "car"]].map(x => F.units(x[0], x[1], {units: x[2]})), ["uk", "metric", "metric", "uk", "metric", "uk"])
ok("units: what was heard", ["uk\n", "metric\n", "", undefined, "miles\n"].map(F.heard), ["uk", "metric", "", "", ""])
F.configure({units: "uk"})
ok("UK distances", [F.unit(1.609344, 1, "km"), F.unit(96.56064, 0, "km/h")], ["1.0 mi", "60 mph"])
ok("economy", [F.unit(5, 1, "l/100 km"), F.perText({avg:20}, "kWh/100 km")], ["56.5 UK MPG", "3.1 mi/kWh"])
ok("inverse boundaries", [F.perText({avg:50}), F.perText({avg:0}), F.unit(undefined, 1, "km"), F.unit(-1, 1, "l/100 km")], ["≤ 1.2", "--", "--", "--"])
ok("GBP", [F.prices("2026-01-01;0.25;1.4;10;gbp")[0].money,F.costText({"£":2,"€":1})], ["£","£2.00 + 1.00 €"])
F.configure({})
ok("metric again", F.unit(5, 1, "l/100 km"), "5.0 l/100 km")

console.log(`${checks} checks, ${bad ? bad + " FAILED" : "ALL PASSED"}`)
process.exit(bad ? 1 : 0)
