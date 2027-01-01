.pragma library
// Papers: inspection, insurance, vignettes and your own reminders, as /opt/garage/data/papers.txt holds them (helper.sh writes it):
//   id;kind;name;first day;last day;km at the start;km when due;reminded by date;reminded by km
// Days are whole calendar days, counted with Date.UTC: never with hours, or summer time makes a day too few. No QML in here: node tests it (tests/dates_test.js).

var MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
var LONG = {itp: "Inspection (ITP)", rca: "Insurance (RCA)", vignette: "Vignette", other: ""}
var SHORT = {itp: "ITP", rca: "RCA", vignette: "Vignette", other: ""}
var COUNTRIES = ["Romania", "Hungary", "Bulgaria", "Austria", "Slovakia", "Czechia", "Slovenia", "Moldova", "Switzerland"]
var OWN = ["Tyres", "First-aid_kit", "Fire_extinguisher", "Road_tax", "Cabin_filter"]     // "_" is shown as a space

// ---- days ----
function number(d) { return Date.UTC(d.y, d.m - 1, d.d) / 86400000 }
function fromNumber(n) { var x = new Date(n * 86400000); return {y: x.getUTCFullYear(), m: x.getUTCMonth() + 1, d: x.getUTCDate()} }
function daysIn(y, m) { return new Date(Date.UTC(y, m, 0)).getUTCDate() }
function parse(text) {                            // "2027-01-28" -> {y, m, d}, or null when there is no such day
    var s = /^(20[2-4][0-9])-([0-9][0-9])-([0-9][0-9])$/.exec(text || "")
    if (!s) return null
    var d = {y: Number(s[1]), m: Number(s[2]), d: Number(s[3])}
    return d.m >= 1 && d.m <= 12 && d.d >= 1 && d.d <= daysIn(d.y, d.m) ? d : null
}
function iso(d) { return d.y + "-" + (d.m < 10 ? "0" : "") + d.m + "-" + (d.d < 10 ? "0" : "") + d.d }
function addDays(d, n) { return fromNumber(number(d) + n) }
function addMonths(d, n) {                        // 31 January and one month: the last day of February
    var all = d.y * 12 + d.m - 1 + n, y = Math.floor(all / 12), m = all - y * 12 + 1
    return {y: y, m: m, d: Math.min(d.d, daysIn(y, m))}
}
function today(now) { return {y: now.getFullYear(), m: now.getMonth() + 1, d: now.getDate()} }
function known(now) { return now.getFullYear() >= 2026 }   // right after a start the NAC may show an old time: then no days are said
function date(d, year) { return d.d + " " + MONTHS[d.m - 1] + (year ? " " + d.y : "") }
function short(d) { return d.d + " " + MONTHS[d.m - 1].slice(0, 3) + " " + d.y }

// ---- the file ----
function read(text) {
    var out = []
    String(text || "").split("\n").forEach(function(line) {
        var f = line.replace(/\r$/, "").split(";")
        if (line.charAt(0) === "#" || f.length !== 9 || !/^([1-9]|1[0-2])$/.test(f[0]) || LONG[f[1]] === undefined) return
        var km = function(x) { return /^[0-9]{1,6}$/.test(x) ? Number(x) : null }
        out.push({id: Number(f[0]), kind: f[1], name: f[2], first: parse(f[3]), last: parse(f[4]), km0: km(f[5]), km1: km(f[6]), seen: f[7], seenKm: f[8]})
    })
    return out
}

// ---- what a paper is called, and how far it is ----
function own(p) { return p.kind === "other" }
function spoken(name) { return String(name).replace(/_/g, " ") }
function title(p) { return own(p) ? spoken(p.name) : p.kind === "vignette" ? "Vignette " + spoken(p.name) : LONG[p.kind] }
function tag(p) { return own(p) ? spoken(p.name) : SHORT[p.kind] }
function left(p, now) {                           // days to the last valid day, 0 on it, below 0 when it is over; null: not known
    return !p.last || !known(now) ? null : number(p.last) - number(today(now))
}
function kmLeft(p, km) { return p.km1 === null || km === undefined || km === null ? null : p.km1 - km }

// ---- when it reminds: one step, said once. The steps of days: w30 w23 w16 w9, then d7..d0, x1..x7, xw2 xw3 ...; of km: k1000 k500 k100, kx0 kx500 ...
function step(p, now) {
    var n = left(p, now)
    if (n === null) return ""
    if (n < 0) return -n <= 7 ? "x" + -n : "xw" + (Math.floor((-n - 1) / 7) + 1)
    if (p.first && number(p.last) - number(p.first) + 1 <= 31) return n <= 3 ? "d" + n : ""       // a short one: only from three days before
    return n > 30 ? "" : n > 23 ? "w30" : n > 16 ? "w23" : n > 9 ? "w16" : n > 7 ? "w9" : "d" + n
}
function kmStep(p, km) {
    var n = kmLeft(p, km)
    if (n === null || n > 1000) return ""
    return n > 500 ? "k1000" : n > 100 ? "k500" : n >= 0 ? "k100" : "kx" + 500 * Math.floor((-n - 1) / 500)
}
function rank(s) {                                // the later step has the higher one; a clock that is behind must not bring an older step back
    var m = /^(w|d|x|xw|k|kx)([0-9]+)$/.exec(s || "")
    if (!m) return 0
    var n = Number(m[2])
    return m[1] === "w" ? {30: 1, 23: 2, 16: 3, 9: 4}[n] || 0 : m[1] === "d" ? 17 - n : m[1] === "x" ? 20 + n : m[1] === "xw" ? 30 + n : m[1] === "k" ? {1000: 1, 500: 2, 100: 3}[n] || 0 : 10 + n / 500
}
function orange(p, now, km) { return step(p, now) !== "" || kmStep(p, km) !== "" }
function reached(s) {                             // of a step of days: the most days that can be left when it is said; else null
    var m = /^(w|d|x|xw)([0-9]+)$/.exec(s || "")
    if (!m) return null
    var n = Number(m[2])
    return m[1] === "x" ? -n : m[1] === "xw" ? 6 - 7 * n : n
}
function due(papers, now, km) {                   // [{paper, date: step or "", km: step or ""}]: what has to be said now
    var out = []
    papers.forEach(function(p) {
        var s = step(p, now), k = kmStep(p, km), n = left(p, now), seen = p.seen
        // A step that is still more than a week off was said by a clock that ran ahead: it does not count. (One that is behind shows the time of its last run.)
        if (n !== null && reached(seen) !== null && n > reached(seen) + 7) seen = ""
        if (rank(s) <= rank(seen)) s = ""
        if (rank(k) <= rank(p.seenKm)) k = ""
        if (s || k) out.push({paper: p, date: s, km: k})
    })
    return out
}

// ---- the words ----
function thousands(n) { return String(Math.abs(n)).replace(/\B(?=(\d{3})+$)/g, " ") }
function days(n) { return n === 1 ? "1 day" : n + " days" }
function sentence(item, now, km) {                // one line of the reminder
    var p = item.paper, t = title(p), lines = []
    if (item.date) {
        var n = left(p, now), when = date(p.last, p.last.y !== now.getFullYear())
        lines.push(n < 0 ? (own(p) ? t + " was due on " + when + "." : t + " has run out, on " + when + ".")
                         : t + (own(p) ? " is due " : " ends ") + (n === 0 ? "today." : n === 1 ? "tomorrow, on " + when + "." : "in " + n + " days, on " + when + "."))
    }
    if (item.km) {
        var k = kmLeft(p, km)
        lines.push(k >= 0 ? t + " is due in " + thousands(k) + " km, at " + thousands(p.km1) + " km." : t + " is due: " + thousands(k) + " km over " + thousands(p.km1) + " km.")
    }
    return lines.join("\n")
}
function ahead(p, now, km) {                      // the right end of a line in the list: "74 days", "2 350 km"
    var n = left(p, now), k = kmLeft(p, km), said = []
    if (n !== null) said.push(n > 0 ? days(n) : n === 0 ? "today" : days(-n) + " ago")
    if (k !== null) said.push(k >= 0 ? thousands(k) + " km" : thousands(k) + " km over")
    return said.join(" or ")
}
function about(p) {                               // the middle of a line in the list
    var said = []
    if (p.last) said.push((own(p) ? "on " : "valid to ") + short(p.last))
    if (p.km1 !== null) said.push("at " + thousands(p.km1) + " km")
    return said.join(" or ")
}
function next(papers, now, km) {                  // what comes next, for the tile: {text, orange}. What is due comes first
    var best = null, key = null
    papers.forEach(function(p) {
        var n = left(p, now), k = kmLeft(p, km), o = orange(p, now, km)
        if (n === null && k === null) return
        var here = [o ? 0 : 1, n === null ? 1 : 0, n === null ? k : n]
        if (!key || here[0] < key[0] || here[0] === key[0] && (here[1] < key[1] || here[1] === key[1] && here[2] < key[2])) { best = p; key = here }
    })
    if (!best) return {text: "", orange: false}
    var n = left(best, now), k = kmLeft(best, km), byKm = k !== null && (n === null || kmStep(best, km) !== "" && step(best, now) === "")
    return {text: tag(best) + " \u00b7 " + (byKm ? (k >= 0 ? thousands(k) + " km" : thousands(k) + " km over")
                                                 : n > 0 ? days(n) : n === 0 ? "today" : own(best) ? "due" : "run out"), orange: orange(best, now, km)}
}
function service(days_, km) {                     // the car's own service numbers (fields 632 and 633), or "" when it has not said them
    var said = []
    if (days_ !== undefined && days_ !== null) said.push(days(Math.round(days_)))
    if (km !== undefined && km !== null) said.push(thousands(Math.round(km)) + " km")
    return said.join(" or ")
}

// ---- how long a paper is good for, and what "Renewed" proposes. The paper itself counts: the last day can always be changed ----
var SPANS = {
    itp: [{word: "1 year", months: 12}, {word: "2 years", months: 24}, {word: "3 years", months: 36}],
    rca: [{word: "1 month", months: 1}, {word: "6 months", months: 6}, {word: "12 months", months: 12}],
    vignette: [{word: "1 day", days: 1}, {word: "7 days", days: 7}, {word: "10 days", days: 10}, {word: "30 days", days: 30}, {word: "60 days", days: 60}, {word: "90 days", days: 90},
               {word: "1 year", months: 12}]
}
function lastDay(kind, first, span) {             // itp: the same day so many years later. Insurance and vignette: the last day that still counts
    if (span.days) return addDays(first, span.days - 1)
    var end = addMonths(first, span.months)
    if (kind === "itp") return end
    return end.d < first.d ? end : addDays(end, -1)           // when the month is shorter, its last day counts
}
function spanOf(p) {                              // which of the spans this paper had, or null
    var found = null
    ;(SPANS[p.kind] || []).forEach(function(s) { if (p.first && p.last && number(lastDay(p.kind, p.first, s)) === number(p.last)) found = s })
    return found
}
function start(kind, now) {                       // a new one: {first, last, span, name, every}
    var first = today(now), span = kind === "other" ? null : SPANS[kind][kind === "itp" ? 0 : SPANS[kind].length - 1]
    return {kind: kind, name: "", first: first, last: span ? lastDay(kind, first, span) : addMonths(first, 1), span: span, byDate: true, byKm: false, every: 10000}
}
function renewed(p, now, km) {                    // the same again, filled in; it is only saved when the owner says so
    var t = today(now), span = spanOf(p), first = t, last = null
    if (own(p)) {
        if (p.last) last = p.first ? addDays(t, number(p.last) - number(p.first)) : addMonths(t, 12)
    } else {
        var old = p.last ? addDays(p.last, 1) : t
        if (p.kind !== "itp" && p.last && number(old) >= number(t) - 31) first = old          // it goes on where the old one ends
        var long_ = p.first && p.last ? number(p.last) - number(p.first) : 364
        last = span ? lastDay(p.kind, first, span) : addDays(first, long_)
    }
    var every = p.km1 === null ? 10000 : p.km1 - (p.km0 === null ? p.km1 - 10000 : p.km0)
    return {id: p.id, kind: p.kind, name: p.name, first: first, last: last, span: span, byDate: !!last, byKm: p.km1 !== null, every: every, again: true}     // again: the km count from today
}
function editing(p, now) {                        // to change one that is there
    var e = {id: p.id, kind: p.kind, name: p.name, first: p.first || today(now), last: p.last || addMonths(today(now), 1), span: spanOf(p), byDate: !!p.last, byKm: p.km1 !== null}
    e.every = p.km1 !== null && p.km0 !== null ? p.km1 - p.km0 : 10000
    return e
}
function words(e, km, old) {                      // what helper.sh gets: FIRST LAST KM0 KM1 NAME. old: the paper that is changed, it keeps its start
    var km0 = null, km1 = null
    if (e.byKm) {
        km0 = !e.again && old && old.km0 !== null && old.km1 - old.km0 === e.every ? old.km0 : km
        km1 = km0 === null || km0 === undefined ? null : km0 + e.every
        if (km1 === null) return null                    // the car has not said its distance yet
    }
    return [e.kind === "other" && !e.byDate ? "-" : iso(e.first), e.byDate ? iso(e.last) : "-", km0 === null ? "-" : km0, km1 === null ? "-" : km1, e.name || "-"].join(" ")
}
