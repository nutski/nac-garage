.pragma library
// What drives this car, and what belongs to it. The only place in the pages that decides it: they all ask "has" (Home.qml), and none
// of them asks for the car's name. The reader has the same rule (powertrain() in reader/garaged.c); tests/powertrain.csv holds both to it.
//
// garage.conf says it:  car=508 or car=e2008, written by the laptop tool, which first compares the NAC's own number with the backup of
// that car. Any other car needs  powertrain=petrol, diesel, hybrid or electric  too.  Nothing said, a word nobody knows, or two that do not
// fit together: "unknown". Then every page that depends on it stays away, and nothing is guessed. Drives are still kept, with all values.
// like=508 or like=e2008: a sister model with the same battery and motor. What was measured in that one counts for it too; its pictures and seats do not. It counts only for
// cars that are not in this list. massage=on or off: with massage in its front seats or without, for every car. auto: as the NAC's own coding says (massage_coded, tools/which_car.py), and as in
// this list as long as that is not known. Without a line massage_coded it is a garage.conf from before: then this list counts first, and massage= only for the others.
// rear: a second electric motor at the back (4-wheel drive): the 508 PSE, or rear=on in garage.conf of another hybrid. Nothing was measured in a PSE: no scale or percent.
// map: how fast its battery can be charged at which % and temperature is known (Charge.js), and the recorder says about how warm it is (reader/cell.h).
// reach: kWh in 1 % of the battery while driving at 1 degree; with it the range on each kind of road is worked out (Reach.js). Found on 29 December 2026: 11 % for 3.9 kWh, and the car's own
// range (86 km with 36 % at 15.9 kWh/100 km) says the same.
// mass: kg with one person in it, about (Peugeot's data sheets; the PSE: car databases, the SW is 25 kg more). What a climb costs (Format.js, hill). First counts the owner's mass_kg, then mass_coded,
// which the laptop tool writes for the cars it knows by their coding (tools/which_car.py), then this list or that of like=.
// scale: what the needle of the 508's own power gauge means in kW, because this car does not say its battery's power. The needle shows the share of the full
// power of the chosen drive mode, so 1 % is worth more in Hybrid (225 hp) than in Electric (110 hp). modes: [needle %, kW], straight lines between them;
// km: kWh in one km of range won. Worked out from two recorded drives (reports/508 - kW from the needle.md). Without heating, lights and computers.
var CARS = {
    "508":   {kind: "hybrid",   name: "508 Hybrid", massage: true,  carline: 30, percent: 0.10, mass: 1850,      // carline: number of the car's own pictures, byNumber: take them by that number first (else by what the car's list answers); percent: kWh in 1 % of the battery, about
              scale: {modes: {7: [[0, 0], [100, 32], [200, 77]], 9: [[0, 0], [125, 81], [200, 81]]}, km: 0.18}},
    "e2008": {kind: "electric", name: "e-2008",     massage: false, carline: 25, percent: 0.45, map: true, reach: 0.38, mass: 1640},
    "508-pse": {kind: "hybrid", name: "508 PSE",    carline: 35, byNumber: true, rear: true, mass: 1940},    // 35: the PSE fastback (36 looks like the PSE SW)
    "508-diesel": {kind: "diesel", name: "508 Diesel"}                                  // the 1.5 BlueHDi. No battery: nothing to measure, and no pictures of its drive
}
// picture=: another of Peugeot's own pictures of a drive, by its number (carline), when the one Garage takes is not the owner's car. Only the picture changes.
// 25 e-2008, 26 e-208, 29 508 SW Hybrid, 30 508 Fastback Hybrid, 33 3008 Hybrid, 34 5008 Hybrid, 35 508 PSE Fastback, 36 508 PSE SW: the firmware has a drive picture
// for these alone, none for petrol and diesel. A number of another drive counts for nothing.
var PICTURES = {hybrid: ["29", "30", "33", "34", "35", "36"], electric: ["25", "26"]}
var NAMES = {petrol: "Petrol", diesel: "Diesel", hybrid: "Hybrid", electric: "Electric", unknown: "Car not known"}
var LITRE = {petrol: 8.9, diesel: 10.0}           // kWh of energy in a litre, about

function kind(conf) {
    var car = CARS[conf.car], said = conf.powertrain
    if (!said) return car ? car.kind : "unknown"
    return said !== "unknown" && NAMES[said] && (!car || car.kind === said) ? said : "unknown"
}
// mass_kg= in garage.conf: the car with its driver, as its owner knows it. Anything that is not a sensible number counts for nothing
function weight(text) { return /^\s*\d{3,4}\s*$/.test(text || "") && Number(text) >= 800 && Number(text) <= 3500 ? Number(text) : 0 }
function of(conf) {
    var k = kind(conf), known = k !== "unknown", own = CARS[conf.car], twin = CARS[conf.like]
    var car = own ? own : twin && twin.kind === k ? {scale: twin.scale, percent: twin.percent, map: twin.map, reach: twin.reach, mass: twin.mass} : {}
    if (!own) car.name = /^[a-z0-9-]+$/.test(conf.car || "") ? title(conf.car, k) : ""
    var told = /^([1-9]|[12]\d|3[0-6])$/.test(conf.carline || "") ? +conf.carline : 0              // the NAC's own coding, read by the laptop tool (tools/which_car.py): the PSE SW is 36
    var before = conf.massage_coded === undefined, listed = own && own.massage !== undefined
    var massage = before ? (listed ? own.massage : conf.massage === "on") : conf.massage === "on" || conf.massage !== "off" && (conf.massage_coded ? conf.massage_coded === "on" : !!(listed && own.massage))
    var picked = known && PICTURES[k] && PICTURES[k].indexOf(conf.picture) >= 0 ? Number(conf.picture) : 0
    return {
        kind: k,
        known: known,
        engine: k === "petrol" || k === "diesel" || k === "hybrid",      // litres, engine speed, coolant, oil, starts
        fuelOnly: k === "petrol" || k === "diesel",    // no drive battery at all
        fuel: k === "diesel" ? "Diesel" : "Petrol",    // what it drinks, in words
        litre: LITRE[k] || LITRE.petrol,
        battery: k === "hybrid" || k === "electric",   // a drive battery: kW, kWh, won back, range, the car's energy screen
        both: k === "hybrid",                          // electric share, eSave, charged by the engine
        stopStart: k === "petrol" || k === "diesel",   // Stop & Start time. A hybrid switches its engine off all the time, an electric car has none
        climate: k === "electric",                     // what heating and climate take can be worked out (reader/climate.h)
        scale: known && car.scale || null,             // kW from the needle of the car's own power gauge
        percent: known && car.percent || 0,            // kWh in 1 % of the battery, until the drives say it
        map: known && !!car.map,                       // what a fast charger can give: the map of the battery
        reach: known && car.reach || 0,                // how far it goes on each kind of road
        mass: known && (weight(conf.mass_kg) || kg(conf.mass_coded) || car.mass) || 0,              // what a climb costs
        massage: known && massage,
        seats: known && massage ? seats(conf) : "",      // which front seats have it: driver, passenger or both
        rear: known && !!(car.rear || (!own && k === "hybrid" && conf.rear === "on")),
        carline: picked || known && (told || car.carline) || 0,  // 0: no pictures of its drive
        byNumber: !!picked || known && !!car.byNumber,   // a chosen one comes before what the car's list answers
        name: known && car.name || NAMES[k]
    }
}
function seats(conf) {                            // by the coding (massage_seats), also with the owner's massage=on. Not known, or the coding knows of no massage at all: both
    return conf.massage_coded !== "off" && /^(driver|passenger)$/.test(conf.massage_seats || "") ? conf.massage_seats : "both"
}
function kg(text) { return /^[1-3][0-9]{3}$/.test(text || "") ? Number(text) : 0 }
function title(name, k) {                         // "3008-diesel" -> "3008 Diesel", "e208" -> "e-208"
    var words = name.replace(/^e(?=\d)/, "e-").split("-").filter(function(x) { return x && x.toLowerCase() !== k })
    if (words[0] === "e" && /^\d/.test(words[1] || "")) words.splice(0, 2, "e-" + words[1])
    return words.map(function(x) { return /^(gt|sw|hdi|ds\d*|gti)$/.test(x) ? x.toUpperCase() : x === "e-" + x.slice(2) ? x : x.charAt(0).toUpperCase() + x.slice(1) }).join(" ") + (k === "electric" ? "" : " " + NAMES[k])
}
var NOTHING = of({})
