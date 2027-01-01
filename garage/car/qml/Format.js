.pragma library
.import "Fields.js" as Fields
// Numbers, times and file lines for Garage's pages.

var NONE = "--"

function fixed(x, digits) {                       // 1286, 12 860 or -18, with a real minus sign
    if (x === undefined || x === null || isNaN(x)) return NONE
    var s = Math.abs(x).toFixed(digits || 0).split(".")
    var minus = x < 0 && Number(s.join(".")) !== 0
    if (s[0].length > 4) s[0] = s[0].replace(/\B(?=(\d{3})+$)/g, " ")
    return (minus ? "\u2212" : "") + s.join(".")
}
// All reader, trip and history quantities remain metric.
var packagedUK = false
var uk = packagedUK
function configure(conf) { uk = packagedUK || conf.units === "uk" }
// car, metric or uk: what was chosen on the page "Settings" (DATA/settings.txt, units=), as long as garage.conf still says what it said then (unitsfrom=). Otherwise the installer had the last word.
function chosen(conf, saved) {
    var own = /(?:^|\n)units=(car|metric|uk)(?:\r?\n|$)/.exec(saved || ""), from = /(?:^|\n)unitsfrom=(\w+)/.exec(saved || ""), said = conf.units === "uk" || conf.units === "metric" ? conf.units : "car"
    return own && from && from[1] === said ? own[1] : said
}
// what the car's own menu is set to (DATA/measure.txt, helper.sh asks the NAC for it), "" = it was never heard
function heard(text) { var m = /^(metric|uk)\s*$/.exec(text || ""); return m ? m[1] : "" }
function units(choice, heard, conf) { return choice !== "car" ? choice : heard || (conf.units === "uk" ? "uk" : "metric") }
function distance(x) { return uk && x != null ? x / 1.609344 : x }
function economy(x, fuel) {
    if (!uk) return x
    return x > 0 && isFinite(x) ? distance(100) * (fuel ? 4.54609 : 1) / x : undefined
}
function label(name) {
    if (!uk) return name
    if (name && name.indexOf("km ") === 0) return "mi" + name.slice(2)
    if (name === "km") return "mi"
    if (name === "km/h") return "mph"
    if (name === "l/100 km") return "UK MPG"
    if (name === "kWh/100 km" || name === "kWh per 100 km") return "mi/kWh"
    return name
}
function inverse(name) { return uk && (name === "l/100 km" || name === "kWh/100 km") }
function unit(x, digits, name) {
    if (name === "km" || name === "km/h" || (name && name.indexOf("km ") === 0)) x = distance(x)
    if (inverse(name)) { x = economy(x, name === "l/100 km"); digits = Math.max(1, digits || 0) }
    var s = fixed(x, digits)
    return s === NONE ? s : s + " " + label(name)
}
function time(secs) {
    if (secs === undefined || isNaN(secs)) return NONE
    var m = Math.round(secs / 60)
    return m < 60 ? m + " min" : Math.floor(m / 60) + " h " + (m % 60 < 10 ? "0" : "") + m % 60
}

// one value of the car: car = {number: raw value} as in car.json, key = a name or number of Fields.js
function value(car, key) {
    var n = Fields.KEY[key] || key, f = Fields.TABLE[n], x = car[n]
    if (!f || f.unsure || x === undefined || f.none && f.none.indexOf(x) >= 0) return undefined
    return f.map ? x : x * (f.mul === undefined ? 1 : f.mul) + (f.add || 0)
}
function word(car, key) {
    var n = Fields.KEY[key] || key, f = Fields.TABLE[n], x = car[n]
    return x === undefined || !f || !f.map || f.map[x] === undefined ? NONE : f.map[x]
}

// How full the battery is. The car only says it when it changes. Before its first word since the start it is known from the last drive, and marked with a "\u2248" (reader/early.h).
function level(live) { return live.soc !== undefined ? live.soc : live.socabout }
function levelText(live) { return (live.soc === undefined && live.socabout !== undefined ? "\u2248 " : "") + fixed(level(live)) }
function percent(live) { var s = levelText(live); return s === NONE ? s : s + " %" }
function charging(live) { return !!live.charge && live.charge.on === 1 }
function low(live) { return live.remind !== undefined || level(live) <= 15 }

// The car's own bars (Energy > Statistics), one every 5 minutes, or 10, 30, 60 as set there: [used, won back: kWh/100 km, petrol: 0.1 l/100 km, metres,
// minutes], null = not known.
// They end at 50, 20 and 25 l: such a bar means "or more", and so does a sum with it. While the car stands they are at the top too.
var TOP = [50, 20, 250], ENDS = {898: 50, 904: 50, 911: 20}
function full(bars) { return [0, 1].map(function(k) { return bars.filter(function(b) { return b[3] >= 10 && b[k] >= TOP[k] }).length }) }
// before the kWh of a drive or of a sum; k: 0 used, 1 won back. The e-2008's are worked out (reader/energy.h): "\u2248". But what its battery gave is the car's own count,
// for as many km as it vouches for ("sure")
function least(d, k) { return !own(d) && d.full && d.full[k] ? "\u2265 " : d.from === "counter" && !(k === 0 && d.sure > 0.3 && d.sure >= 0.9 * d.km) || d.about > 0 ? "\u2248 " : "" }
function own(d) { return d.from === "power" || d.from === "counter" }                                            // not from the car's bars
function upTo(car, key, digits, name) { var x = value(car, key), s = unit(x, digits, name); return x >= ENDS[key] && s !== NONE ? (inverse(name) ? "\u2264 " : "\u2265 ") + s : s }      // one value of the car
function every(bars) { return Math.min.apply(null, bars.map(function(b) { return b[4] || 5 }).concat(bars.length ? [] : [5])) }         // minutes of one (the shortest)
function minutes(bars) { return bars.reduce(function(sum, b) { return sum + (b[4] || 5) }, 0) }
function fives(bars, n) {                         // for a chart, n of them put together by the way driven: {up, down, low, over, overDown: one was at its top}
    var out = {up: [], down: [], low: [], over: false, overDown: false}, one = every(bars), all = []
    bars.forEach(function(b) {                    // the length was changed on the way: a longer one is drawn as several short ones
        for (var i = 0, k = Math.round((b[4] || 5) / one); i < k; i++) all.push([b[0], b[1], b[2], b[3] / k])
    })
    for (var i = 0; i < all.length; i += n) {
        var m = 0, s = [0, 0, 0]
        all.slice(i, i + n).forEach(function(b) {
            if (b[3] < 100) return                // the car stood: "for 100 km" says nothing then
            m += b[3]
            for (var k = 0; k < 3; k++) s[k] += (b[k] || 0) * b[3]
            if (b[0] >= TOP[0]) out.over = true
            if (b[1] >= TOP[1]) out.overDown = true
        })
        out.up.push(m ? s[0] / m : 0); out.down.push(m ? s[1] / m : 0); out.low.push(m ? s[2] / m / TOP[2] : 0)
    }
    return out
}

// ---- the battery's power ----
// As the car says it, or worked out (live.about: the e-2008, reader/energy.h): then with a "\u2248", and one digit below 10. plain: without a minus sign
function kw(live, plain) {
    var x = plain ? Math.abs(live.kw) : live.kw
    if (x === undefined || isNaN(x)) return NONE
    return (live.about ? "\u2248 " : live.edge ? (x > 0 ? "> " : "< ") : "") + fixed(x, live.about && Math.abs(x) < 9.95 ? 1 : 0)
}

// ---- the e-2008: one motor of 100 kW, so everything in kW and never in % of a needle that goes to 200 ----
// The recorder works its kW out (reader/energy.h). At a cable there are none for a while: then "--"
function counted(live) { return !!live.climate && live.climate.pieces !== undefined }
// The highest and lowest power of a drive, in words. Drives kept before Garage 2.1 only have the needle: 100 % are 50 kW, below 0 one % is 0.56 kW
function ends(e, d, one) {
    if (e.max === undefined && e.nmax !== undefined) return one ? "\u2248 " + fixed(e.nmax * 0.5) + " \u00b7 " + unit(e.nmin * 0.56, 0, "kW") : fixed(e.nmax) + " \u00b7 " + unit(e.nmin, 0, "%")
    return (d.from === "counter" ? "\u2248 " : "") + fixed(e.max) + " \u00b7 " + unit(e.min, 0, "kW")
}
function byNeedle(d) {                            // ... and their minutes: {used, back} in Wh. Below 40 km/h the needle's % are worth as much less as the speed
    var of_ = function(list, one, full) { return (list || []).map(function(x, i) { var v = d.cm && d.cm[i] !== undefined ? 3.6 * d.cm[i] / d.column : full; return x * one * Math.min(1, v / full) * d.column / 3.6 }) }
    return {used: of_(d.cup, 0.5, 40), back: of_(d.cdown, 0.56, 34)}
}

// ---- kW from the needle ----
// The power for driving, or won back (below 0), worked out from the needle; scale: see Car.js. undefined = not known at this moment: with the petrol
// engine on the needle shows engine and motor together, and not every drive mode has been measured. Then the page shows the needle's %.
function driving(live, scale) {
    var line = scale && live.engine === 0 ? scale.modes[live.mode] : undefined, n = live.needle
    if (!line || n === undefined) return undefined
    if (n < 0) return live.rate === undefined ? undefined : -live.rate * scale.km       // the range won is counted by the car, also when the needle is at its end
    for (var i = 1; i < line.length - 1 && n > line[i][0]; i++) { }
    var a = line[i - 1], b = line[i]
    return a[1] + (b[1] - a[1]) * (n - a[0]) / (b[0] - a[0])
}
// A car without a drive battery (the recorder says so): then "now" is what the engine drinks. l/100 km while it drives, l/h while it stands; the marker in the landscape is l/h.
function fuelOnly(live) { return live.powertrain === "petrol" || live.powertrain === "diesel" }
function fuelNow(live) {
    var lh = live.lh, moves = live.speed > 5, runs = live.engine === 1, per = moves && live.l100 !== undefined
    return {
        value: lh || 0, about: undefined, unit: lh === undefined ? "" : per ? label("l/100 km") : "l/h", text: lh === undefined ? NONE : fixed(per ? economy(live.l100, true) : lh, !uk && per && live.l100 >= 99.95 ? 0 : 1),
        doing: !runs ? (live.speed > 0 ? "Rolling, engine off" : "Engine off") : moves ? (lh < 0.15 ? "Rolling without fuel" : "Driving") : live.speed > 0 ? "Driving slowly" : "Idling",
        more: per && lh > 0 ? fixed(lh, 1) + " l/h" : ""
    }
}
function litres100(d) { return d.km > 1 && d.litres !== undefined ? 100 * d.litres / d.km : undefined }
// What drives the car at this moment, for Horizon and the page "Live": {value: for the marker in the landscape, text: the number with its sign, unit, doing: in words, more: what stands
// behind the words}. In kW if it is known, else the needle's %.
// the electric motor drives: the front one, or the one at the back (508 PSE)
function motoring(live) { return live.motor === 1 || live.motor2 === 1 }
function motorSaid(live) { return live.motor !== undefined || live.motor2 !== undefined }
function powerNow(live, scale) {
    if (fuelOnly(live)) return fuelNow(live)
    if (live.kw === undefined && counted(live)) return {value: 0, about: undefined, unit: "kW", text: NONE, doing: live.plug ? "At the cable" : "Standing", more: ""}
    var kw_ = live.kw !== undefined, x = (kw_ ? live.kw : live.needle) || 0, out = kw_ ? undefined : driving(live, scale), engine = live.engine === 1, moves = live.speed > 0
    return {
        value: x, about: out, unit: kw_ || out !== undefined ? "kW" : "%",
        text: out !== undefined ? "\u2248 " + fixed(out) : !kw_ ? fixed(live.needle) : live.edge && x > 0 ? "\u2265 " + fixed(x) : kw(live),
        doing: kw_ ? (x < 0 ? (live.flow === 3 ? "Charged by the engine" : live.flow === 4 ? "Charging" : "Winning back") : x > 0 ? "Using" : "Nothing used") :
               x < 0 && moves ? (live.rate === 0 ? "Slowing down" : "Winning back") : live.flow === 3 ? "Engine is charging" : engine ? (motoring(live) ? "Engine and motor" : "Petrol engine") :
               moves ? (x > 0 ? "Electric" : "Rolling") : "Standing",
        more: kw_ ? "" : out !== undefined ? "needle " + unit(live.needle, 0, "%") : "of the drive power"
    }
}

// ---- the same number on every page ----
// What the battery gave for good, in kWh. Below 0: there is more in it than before, from the engine or from a long way downhill.
function net(d) { return d.used === undefined ? undefined : d.used - (d.back || 0) - (d.byengine || 0) }
// For how many km the kWh are: the car's bars end before the drive does, so what comes from them is for the first part of the way only.
function covered(d) { return d.covered !== undefined ? d.covered : d.used === undefined ? 0 : d.from === "bars" ? d.barkm || 0 : d.km }
// avg: the average of the drive that is under way as the car's own energy page shows it (the 508: without the petrol engine only). Every page takes the consumption from here, so it is the same on all of them
function per100(d) { return d.avg !== undefined ? d.avg : covered(d) > 1 && d.used !== undefined ? 100 * net(d) / covered(d) : undefined }
function allElectric(d) { return per100(d) > 0 && !d.starts && !(d.enginesecs > 0) }                         // of a hybrid: a consumption that means something
function perText(d, name) {                       // "15.8", with a name "15.8 kWh/100 km"
    var x = per100(d), s = fixed(economy(x, false), 1)
    if (s === NONE) return NONE
    var prefix = d.avg === undefined ? least(d, 0) : x >= 50 ? "≥ " : ""
    return (uk ? prefix.replace("≥", "≤") : prefix) + s + (name ? " " + label(name) : "")
}
// % of the way without the petrol engine. The car counts it too (d.share), but from a moment of its own, probably each start of the car; this one fits the
// drive, and months can be added up.
function electric(d) { return d.km > 0 && d.ekm !== undefined ? 100 * d.ekm / d.km : undefined }

// ---- hills ----
var HILLS = true                                   // "Hills" switched off (garage.conf height=, or in the car): no line about hills anywhere. Home.qml sets it
function showHills(on) { HILLS = !!on }
function hillsShown() { return HILLS }
// The height comes from the car's own navigation. A drive that ends higher than it began has put energy into the climb: mass x 9.81 x height. Only the end above the start counts, what goes up
// and comes down again is a wash. mass: Car.js, about; 0 = not known, then there are only the metres.
function hill(d, mass) {                          // {up, down, rise: metres, kwh, flat: kWh/100 km without the climb}, undefined unless the height is known for nearly the whole drive
    if (!HILLS) return undefined
    if (!(d.km >= 1) || !(d.highkm >= 0.9 * d.km)) return undefined
    var h = {up: d.climb, down: d.fall, rise: d.rise}, per = per100(d)
    if (!mass) return h
    h.kwh = mass * 9.81 * d.rise / 3.6e6
    if (per !== undefined && !d.starts && !(d.enginesecs > 0) && own(d) && per - 100 * h.kwh / d.km > 0) h.flat = per - 100 * h.kwh / d.km
    return h
}
function hillText(h) { return fixed(h.up) + " m up \u00b7 " + fixed(h.down) + " m down" }
function flatText(h, d) { return h && h.flat !== undefined && Math.abs(h.flat - per100(d)) >= 0.3 ? "\u2248 " + fixed(h.flat, 1) + " on the flat, without the climb" : "" }

// petrol and diesel, reader/engine.h: metres rolled with the foot off and no fuel; time and litres standing with the engine running
function coastText(d) { return d.coastm === undefined ? NONE : unit(d.coastm / 1000, 1, "km") + (d.km > 1 ? " \u00b7 " + unit(Math.min(100, d.coastm / d.km / 10), 0, "%") : "") }
function idleText(d) { return d.idle === undefined ? NONE : time(d.idle) + " \u00b7 " + unit(d.idleml / 1000, 2, "l") }

// the reader's files: drives-YYYY-MM.csv and months.csv
var DRIVE = ["start", "secs", "moving", "km", "used", "back", "byengine", "litres", "enginesecs", "ekm", "starts", "cold", "soc0", "soc1",
             "temp", "max", "min", "share", "barkm", "barused", "barback", "modes", "column", "cused", "cback", "cbyengine", "cml", "gauge", "cgauge",
             "nmax", "nmin", "won", "wonengine", "gensecs", "bars", "cup", "cdown", "cm", "zone"]         // behind it: "full", which full() works out too, and where the kWh are worked out: km that the car's counter vouches for, highest and lowest kW
function numbers(text) { return text ? text.split(",").map(Number) : [] }
// A drive whose kWh cannot be true: more than 3 times what its own minute list adds up to, and more than half a kWh above that (30 December 2026: 0.75 km
// kept with 2.2 kWh, its list 0.2). Only where there is a list for nearly all of its time: the oldest drives have none, and a recorder that started on the way
// (the first one after an installation) has only the end, while the car's counter has all of the ignition.
function wrongKwh(used, list, column, secs) {
    var wh = 0, all = numbers(list)
    all.forEach(function(x) { wh += x })
    return used !== undefined && wh > 0 && all.length * (column || 60) >= 0.8 * secs && used > 3 * wh / 1000 && used - wh / 1000 > 0.5
}
function drives(text, wantColumns) {              // newest first
    var lines = text.split("\n"), all = []
    for (var i = lines.length - 1; i >= 0; i--) {
        var w = lines[i].split(";")
        if (lines[i][0] === "#" || w.length < 22) continue
        var d = {}
        for (var k = 0; k < 21; k++) d[DRIVE[k]] = w[k] === "" ? undefined : Number(w[k])
        ;[27, 29, 30, 31, 32, 33, 38].forEach(function(k) { if (w[k]) d[DRIVE[k]] = Number(w[k]) })
        d.bars = w[34] ? w[34].split(",").map(function(b) { return b.split("/").map(function(x) { return x === "" ? null : Number(x) }) }) : []
        d.full = full(d.bars)
        if (wantColumns) {
            d.column = Number(w[22]) || 60
            ;[23, 24, 25, 26, 28, 35, 36, 37].forEach(function(k) { d[DRIVE[k]] = numbers(w[k]) })
        }
        // the first ten are always numbers in the file. What the car never sent is a 0 there, and is told by the others:
        d.from = d.max !== undefined ? "power" : w[41] ? "counter" : d.barkm ? "bars" : undefined
        if (d.from === "counter") { d.sure = Number(w[41]); if (w[42]) { d.max = Number(w[42]); d.min = Number(w[43]) } }          // the 508 has no kW
        if (w.length > 47 && w[47]) {                                                         // the height, if the navigation said it: metres up, down, end above start, for how many km; and in each column above the start
            d.climb = Number(w[44]); d.fall = Number(w[45]); d.rise = Number(w[46]); d.highkm = Number(w[47])
            if (wantColumns && w[48]) d.high = w[48].split(",").map(function(x) { return x === "" || isNaN(x) ? null : Number(x) })
        }
        if (w.length > 51) { d.coastm = Number(w[49]); d.idle = Number(w[50]); d.idleml = Number(w[51]) }                     // petrol and diesel since 2.7
        if (!d.from) d.used = d.back = d.byengine = undefined                                // neither its power nor its bars
        if (!d.litres && d.enginesecs > 60) d.litres = undefined                             // the engine ran, and drank nothing?
        if (wrongKwh(d.used, w[23], Number(w[22]), d.secs)) d.broken = true                                        // the line stays as it is, the sums leave its kWh out
        all.push(d)
    }
    return all.sort(function(a, b) { return b.start - a.start })
}
function months(text) {                           // {"2026-12": {drives, km, used, back, byengine, litres, ekm, secs, covered, full}, ...}
    var names = ["drives", "km", "used", "back", "byengine", "litres", "ekm", "secs"], all = {}
    text.split("\n").forEach(function(line) {
        var w = line.split(";")
        if (line[0] === "#" || w.length < 9) return
        var m = {}
        names.forEach(function(n, i) { m[n] = Number(w[i + 1]) })
        m.covered = w.length > 9 ? Number(w[9]) : m.km
        m.full = [Number(w[10]) || 0, Number(w[11]) || 0]
        m.about = Number(w[12]) || 0
        all[w[0]] = m
    })
    return all
}
function lastMonths(text, day) {                  // ["2026-12", "2026-11", ...]: this month, the one before, and every other one with drives
    var keys = Object.keys(months(text)), y = day.getFullYear(), m = day.getMonth()
    ;[monthKey(y, m), m ? monthKey(y, m - 1) : monthKey(y - 1, 11)].forEach(function(k) { if (keys.indexOf(k) < 0) keys.push(k) })
    return keys.sort().reverse()
}
function unknown(s) {                             // of sums: kilometres without any energy at all: the car did not say it
    if (s.km > 1 && !s.used) s.used = s.back = s.byengine = undefined
    if (s.km - s.ekm > 1 && !s.litres) s.litres = undefined
    return s
}
function sum(list) {
    var s = {drives: 0, km: 0, used: 0, back: 0, byengine: 0, litres: 0, ekm: 0, secs: 0, about: 0}, far = 0, tops = [0, 0]
    var wrong = 0
    list.forEach(function(d) {
        for (var k in s) s[k] += k === "drives" ? (d.drives === undefined ? 1 : d.drives) : d.broken && (k === "used" || k === "back" || k === "byengine" || k === "about") ? 0
                                  : k === "about" && d.from === "counter" ? d.km : (d[k] || 0)
        if (d.broken) wrong++
        else { far += covered(d); if (d.nokwh) wrong += d.nokwh }        // d: a drive, or the sums of a day
        if (!own(d) && d.full) tops = [tops[0] + d.full[0], tops[1] + d.full[1]]
    })
    s.covered = far; s.full = tops
    if (wrong) s.nokwh = wrong                    // "1 drive without kWh"
    return s
}

var MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
function two(n) { return (n < 10 ? "0" : "") + n }
function monthKey(year, month) { return year + "-" + two(month + 1) }          // month 0..11
// The start of a drive as the NAC's clock showed it then: a Date to be asked with getUTC...() only. The NAC knows no rule for summer time, its zone is
// a fixed number of hours and another one in summer. So each drive keeps its own ("zone", minutes from UTC); without one: the present zone.
function clock(d) { return new Date((d.start + 60 * (d.zone === undefined ? -new Date(d.start * 1000).getTimezoneOffset() : d.zone)) * 1000) }
function when(d, now) {                           // "Today, 14:55"
    var c = clock(d), time = c.getUTCHours() + ":" + two(c.getUTCMinutes())
    var days = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(c.getUTCFullYear(), c.getUTCMonth(), c.getUTCDate())) / 86400000)
    if (days === 0) return "Today, " + time
    if (days === 1) return "Yesterday, " + time
    return c.getUTCDate() + " " + MONTHS[c.getUTCMonth()].slice(0, 3) + ", " + time
}

// scales: the next round number that holds x
function roundUp(x) {
    var steps = [0.5, 1, 2, 4, 5, 8, 10, 15, 20, 30, 40, 50, 80, 100, 150, 200, 300, 400, 500, 800, 1000, 2000, 4000]
    for (var i = 0; i < steps.length; i++) if (x <= steps[i]) return steps[i]
    return x
}
// a drive's columns put together so that at most "most" of them have to be drawn
function together(list, n) {
    if (!list || n < 2) return list || []
    var out = []
    for (var i = 0; i < list.length; i++) { var k = Math.floor(i / n); out[k] = (out[k] || 0) + list[i] }
    return out
}

// ---- where the battery's energy goes (electric car) ----
// The car says the battery's power, and what heating and climate take in % of a highest value it does not name. What garaged learned
// about that value (reader/climate.h) is live.climate: {full: kW at 100 %, off: +-% of it, base: kW of everything else, baseoff: +-kW}.
// So "all" is the car's own value; the three parts are worked out, and the pages say so with a "\u2248".
function splitNow(live) {                         // kW at this moment. What is not known is missing
    var c = live.climate || {}, s = {all: live.kw}
    if (live.gauge === undefined || c.full === undefined) return s
    s.heat = c.full * live.gauge / 100
    if (live.kw === undefined || live.charging) return s
    s.other = c.base
    if (live.speed === 0) s.motor = 0
    else if (!live.edge) s.motor = live.kw - s.heat - s.other      // at the end of its scale the car's value may be anything beyond it
    return s
}
function splitDrive(d, c) {                       // kWh of a drive; c = live.climate, also for older drives
    var s = {all: net(d)}
    if (d.gauge === undefined || !c || c.full === undefined) return s
    s.heat = c.full * d.gauge / 100
    if (s.all === undefined) return s
    s.other = c.base * (d.ready || d.secs || 0) / 3600
    s.motor = s.all - s.heat - s.other
    return s
}
function part(s, name) {                          // in % of all, unknown when a long way downhill gave more than the motor took
    return s.all > 0.05 && s.motor >= 0 && s[name] !== undefined ? 100 * s[name] / s.all : undefined
}
function about(x, digits, name) { var s = unit(x, digits, name); return s === NONE ? s : "\u2248 " + s }

// ---- what it costs ----
// DATA/prices.csv, one line a day at most: from;one kWh;one litre;% lost while charging;eur|lei. A drive keeps the price of its day;
// drives before the first line count with the first one. As long as there is no such file, the prices of garage.conf count.
function prices(text, conf) {
    var list = []
    ;(text || "").split("\n").forEach(function(line) {
        var w = line.trim().split(";")
        if (!/^\d{4}-\d\d-\d\d$/.test(w[0]) || w.length < 5) return
        list.push({from: w[0], kwh: Number(w[1]) || 0, litre: Number(w[2]) || 0, lost: Number(w[3]) || 0, money: w[4] === "gbp" ? "£" : w[4] === "eur" ? "\u20ac" : w[4]})
    })
    list.sort(function(a, b) { return a.from < b.from ? -1 : 1 })
    if (!list.length && conf && (Number(conf.price_kwh) || Number(conf.price_litre)))
        list.push({from: "", kwh: Number(conf.price_kwh) || 0, litre: Number(conf.price_litre) || 0, lost: 12, money: conf.money || "\u20ac"})
    return list
}
function dayKey(d) { var c = clock(d); return monthKey(c.getUTCFullYear(), c.getUTCMonth()) + "-" + two(c.getUTCDate()) }
function priceOn(prices, day) {
    var p = prices[0]
    for (var i = 1; i < prices.length; i++) if (prices[i].from <= day) p = prices[i]
    return p
}
function costAt(d, p) {                           // of a drive, or of sums with one price: what the battery gave for good, bought from the socket, and the petrol
    return p.kwh * (net(d) || 0) / (1 - p.lost / 100) + p.litre * (d.litres || 0)          // what the engine put into the battery need not be bought later: so drives and months add up to the same
}
function addCost(sums, p, x) { if (p && (p.kwh || p.litre)) sums[p.money] = (sums[p.money] || 0) + x; return sums }
function halfKnown(d) {                           // a part of the energy is not known: then neither is the cost. A petrol car has no battery %, an electric one no engine starts
    return d.used === undefined && (!d.litres || d.soc0 !== undefined) || d.litres === undefined && d.starts > 0
}
function cost(drives, prices) {                   // {"lei": 12.3}, with an entry for each currency
    var sums = {}
    if (prices.length) drives.forEach(function(d) { if (halfKnown(d) || d.broken) return; var p = priceOn(prices, dayKey(d)); addCost(sums, p, costAt(d, p)) })
    return sums
}
function monthPrice(prices, key) {                // the price of a whole month, undefined when it changed within it
    var p = priceOn(prices, key + "-01")
    return p === priceOn(prices, key + "-31") ? p : undefined
}
function together2(a, b) { var s = {}; [a, b].forEach(function(x) { for (var k in x) s[k] = (s[k] || 0) + x[k] }); return s }
function money(x) { return fixed(Math.max(0, x), x < 100 ? 2 : 0) }
function litreCost(drives, prices) {              // like cost(), for the petrol or diesel alone: the page "Since refuelling"
    var sums = {}
    if (prices.length) drives.forEach(function(d) { if (d.litres === undefined) return; var p = priceOn(prices, dayKey(d)); addCost(sums, p, p.litre * d.litres) })
    return sums
}
function costText(sums) { return Object.keys(sums).map(function(k) { return k === "£" ? k + money(sums[k]) : money(sums[k]) + " " + k }).join(" + ") }
