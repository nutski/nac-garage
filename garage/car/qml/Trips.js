.pragma library
.import "Format.js" as F
// What Garage works out from the kept drives and from the time at the cable. The car says none of it, so the pages show it with "\u2248" (days and km are counted).
// drives = F.drives(...): the newest first. Not enough to go by: undefined, and the page shows "--".
var DAY = 86400000
function dayAt(d, secs) { var c = F.clock({start: d.start + secs, zone: d.zone}); return Math.round(Date.UTC(c.getUTCFullYear(), c.getUTCMonth(), c.getUTCDate()) / DAY) }
function today(now) { return Math.round(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()) / DAY) }
function ran(d) { return d.enginesecs > 0 || d.litres > 0 }                       // the petrol engine, in this drive

// ---- days without petrol (hybrid) ----
// The day the engine ran the last time is 0, the next one is 1. all: it never ran in the kept drives, so it may be more. best: the longest so far
function petrolFree(drives, now) {
    if (!drives.length) return undefined
    var out = {days: 0, km: 0, all: false, best: 0}, before = dayAt(drives[drives.length - 1], 0) - 1, i
    for (i = drives.length - 1; i >= 0; i--) if (ran(drives[i])) { out.best = Math.max(out.best, dayAt(drives[i], 0) - before - 1); before = dayAt(drives[i], drives[i].secs) }
    for (i = 0; i < drives.length && !ran(drives[i]); i++) out.km += drives[i].km
    out.all = i === drives.length
    out.days = Math.max(0, today(now) - before)
    out.best = Math.max(out.best, out.days)
    return out
}
function freeNow(free, live) {                    // the same, with the drive that is under way
    var d = live && live.drive || {}
    if (!free) return undefined
    if (live && live.engine === 1 || d.enginesecs > 0) return {days: 0, km: 0, all: false, best: free.best}
    return {days: free.days, km: free.km + (d.moved ? d.km || 0 : 0), all: free.all, best: free.best}
}
function days(n) { return n + (n === 1 ? " day" : " days") }
function freeText(free) { return (free.all && free.days ? "\u2265 " : "") + days(free.days) }

// ---- how far one % of the battery takes you ----
function clean(d) { return !ran(d) && d.km >= 2 && d.soc0 !== undefined && d.soc1 !== undefined && d.soc0 - d.soc1 >= 3 }       // whole %, so not from too few of them
function pace(drives) {                           // {one: km for 1 %, off: how much the drives differ, km: from how many} of the last 100 km
    var km = 0, pct = 0, list = [], i, v = 0
    for (i = 0; i < drives.length && km < 100; i++) if (clean(drives[i])) { list.push(drives[i]); km += drives[i].km; pct += drives[i].soc0 - drives[i].soc1 }
    if (km < 20 || pct < 10) return undefined
    var one = km / pct
    list.forEach(function(d) { var p = d.soc0 - d.soc1; v += p / pct * Math.pow(d.km / p - one, 2) })
    return {one: one, off: Math.max(0.04, Math.min(0.2, Math.sqrt(v) / one)), km: km}
}
function reach(p, soc) { return !p || soc === undefined ? undefined : [Math.floor(soc * p.one * (1 - p.off)), Math.ceil(soc * p.one * (1 + p.off))] }       // from .. to km

// ---- winter and summer ----
// How far an electric car usually gets, as a part of what it does in mild weather: about 60 % at -12 degrees, 74 % at 0, all of it at 21 (Geotab, 14 million drives of 116
// kinds of cars, geotab.com/blog/ev-heat-pump-range-efficiency). In between a straight line. It only stands in for temperatures at which this car has not been driven yet.
var USUAL = [[-12, 0.60], [0, 0.74], [21, 1]]
function usual(temp) {
    if (temp >= 21) return 1
    var a = USUAL[temp < 0 ? 0 : 1], b = USUAL[temp < 0 ? 1 : 2]
    return Math.max(0.5, a[1] + (b[1] - a[1]) * (temp - a[0]) / (b[0] - a[0]))
}
function seasons(drives, temps) {                 // [{temp, km: of a full battery, own: from drives at about that temperature}], [] = not enough to go by
    var km = 0, pct = 0, mild = 0, some = drives.filter(function(d) { return clean(d) && d.temp !== undefined })
    some.forEach(function(d) { var p = d.soc0 - d.soc1; km += d.km; pct += p; mild += d.km / usual(d.temp) })
    if (km < 20 || pct < 10) return []
    return temps.map(function(temp) {
        var k = 0, p = 0
        some.forEach(function(d) { if (Math.abs(d.temp - temp) <= 5) { k += d.km; p += d.soc0 - d.soc1 } })
        var own = k >= 30 && p >= 20
        return {temp: temp, km: Math.round(own ? 100 * k / p : 100 * mild / pct * usual(temp)), own: own}
    })
}

// ---- won back on one long way of slowing down (live.stretch of the recorder) ----
function wonText(s) { return [F.unit(s.kwh, 2, "kWh"), F.unit(s.km, 1, "km")].filter(function(x) { return x !== F.NONE }).join(" \u00b7 ") }
function wonNews(live) { var s = live && live.stretch; return s && s.ago < 45 ? wonText(s) : "" }        // while it lasts, and for a moment after it

// ---- at the cable ----
function charges(text) {                          // charges.csv, the newest first
    var all = []
    text.split("\n").forEach(function(line) {
        var w = line.split(";")
        if (line[0] === "#" || w.length < 7 || !Number(w[0])) return
        var steps = w[6].split(",").map(function(x) { return x.split(":").map(Number) })
        if (steps.every(function(x) { return x.length === 2 && !isNaN(x[0] + x[1]) }) && steps[steps.length - 1][1] === Number(w[3]))     // the last one tells whether the line is whole
            all.push({start: Number(w[0]), secs: Number(w[1]), soc0: Number(w[2]), soc1: Number(w[3]), temp: w[4] === "" ? undefined : Number(w[4]), kw: Number(w[5]) || undefined, steps: steps})
    })
    return all.reverse().slice(0, 100)
}
function given(drives) {                          // {kwh, pct} of the drives that took 5 % or more
    var out = {kwh: 0, pct: 0}
    drives.forEach(function(d) { if (clean(d) && F.own(d) && d.soc0 - d.soc1 >= 5) { out.kwh += F.net(d); out.pct += d.soc0 - d.soc1 } })
    return out
}
function onePercent(drives, otherwise) { var g = given(drives); return g.pct >= 30 ? g.kwh / g.pct : otherwise }          // kWh in 1 % of the battery: from this car's own drives, else the known size
function holds(drives) { var g = given(drives); return g.pct >= 100 ? 100 * g.kwh / g.pct : undefined }                  // kWh of a full battery, about: whole % are rough, so only after a whole battery of driving
function holdsNow(drives) { var m = months(drives); return m.length ? m[m.length - 1].kwh : holds(drives) }                    // as the page of the months has it: a battery gives less in winter
// ---- the ways that are driven again and again ----
// Nobody says where the car is, so a way is known by its length (within 5 % and 0.2 km) and by when it begins (within an hour and a half). There and back are two ways: one in the morning,
// one in the evening. TIMES drives on at least three days make one. {km, minute: of the day, n, list: its drives, the newest first}, the most frequent first
var TIMES = 4
function minuteOf(d) { return Math.floor(((d.start / 60 + (d.zone === undefined ? -new Date(d.start * 1000).getTimezoneOffset() : d.zone)) % 1440 + 1440) % 1440) }          // as F.clock()
function apart(a, b) { var x = Math.abs(a - b) % 1440; return Math.min(x, 1440 - x) }
function regular(drives) {
    var all = []
    drives.slice(0, 400).forEach(function(d) {
        if (!(d.km >= 2)) return
        var m = minuteOf(d), best, off = 1, n = all.length
        for (var i = 0; i < n; i++) {             // the NAC is slow: most ways are out by their length alone
            var w = all[i], a = d.km > w.km ? d.km - w.km : w.km - d.km, room = 0.05 * w.km + 0.2
            if (a >= room * off) continue
            var x = Math.max(a / room, apart(m, w.minute) / 90)
            if (x < off) { off = x; best = w }
        }
        if (!best) { all.push({km: d.km, minute: m, n: 1, list: [d]}); return }
        best.n++; best.list.push(d)
        best.km += (d.km - best.km) / best.n
        var step = m - best.minute; if (step > 720) step -= 1440; if (step < -720) step += 1440
        best.minute = (best.minute + step / best.n + 1440) % 1440
    })
    var most = all.reduce(function(x, w) { return Math.max(x, w.n) }, 0)                  // one that is rare beside the others is chance
    return all.filter(function(w) { var on = {}; w.list.forEach(function(d) { on[dayAt(d, 0)] = 1 }); return w.n >= Math.max(TIMES, most / 6) && Object.keys(on).length >= 3 }).sort(function(a, b) { return b.n - a.n }).slice(0, 5)
}
function middle(list) { var l = list.filter(function(x) { return x !== undefined && !isNaN(x) }).sort(function(a, b) { return a - b }), n = l.length; return !n ? undefined : n % 2 ? l[(n - 1) / 2] : (l[n / 2 - 1] + l[n / 2]) / 2 }
function perOf(d, fuel) { var x = fuel ? F.litres100(d) : ran(d) ? undefined : F.per100(d); return x > 0 ? x : undefined }                                // kWh; with a hybrid's petrol engine it says nothing. fuel: a car without a drive battery, litres
// What a way usually takes (the middle one of its drives), and the last time. If there are three others at about the same temperature (5 degrees), only those: else winter is laid against summer
function usualOf(way, fuel) {
    var per = function(d) { return perOf(d, fuel) }, last = way.list[0], others = way.list.slice(1), near = last.temp === undefined ? [] : others.filter(function(d) { return d.temp !== undefined && Math.abs(d.temp - last.temp) <= 5 && per(d) !== undefined })
    var some = near.length >= 3 ? near : others, pick = function(f) { return middle(some.map(f)) }
    var points = way.list.map(per).filter(function(x) { return x !== undefined }).slice(0, 24).reverse()
    return {last: {per: per(last), secs: last.secs, temp: last.temp}, usual: {per: pick(per), secs: pick(function(d) { return d.secs }), temp: pick(function(d) { return d.temp }), n: some.length, near: some === near},
            points: points, least: fuel ? 1 : 3, white: per(last) === undefined ? -1 : points.length - 1}                                      // white: the dot of the last time, if it has one
}
function hillsOf(way) {                           // "120 m up, 90 m down": the way is the same each time, so the middle one of its drives
    var some = way.list.map(function(d) { return F.hill(d, 0) }).filter(function(h) { return h })
    return !some.length ? "" : F.fixed(middle(some.map(function(h) { return h.up }))) + " m up, " + F.fixed(middle(some.map(function(h) { return h.down }))) + " m down"
}
function compared(t) {                            // in words
    var a = t.usual.per, b = t.last.per, p = a >= (t.least || 3) && b !== undefined ? Math.round(100 * (b / a - 1)) : undefined, m = Math.round((t.last.secs - t.usual.secs) / 60)
    // below 3 kWh/100 km, on a way downhill, a percentage says nothing
    var words = p === undefined ? [] : [p > 2 ? p + " % more than usual" : p < -2 ? -p + " % less than usual" : "As usual"]
    if (Math.abs(m) >= 2) words.push(Math.abs(m) + " min " + (m > 0 ? "longer" : "faster"))
    return words.join(", ") + (words.length && p !== undefined && t.usual.near ? ", against " + t.usual.n + " drives as cold as that".replace("cold", t.last.temp >= 18 ? "warm" : "cold") : "")
}
function clockText(minute) { var m = Math.round(minute / 5) * 5 % 1440; return Math.floor(m / 60) + ":" + F.two(m % 60) }

// ---- a month in review ----
// drives: of that month; before: of the month before it; both as F.drives() gives them. A month that is not over yet is laid beside the same days of the one before.
// {days: [{km, petrol}] for each day of the month, first: weekday of the 1st (0 = Monday), on: days driven, open: the last day that counts, one, other: numbers of a month, longest, best}
var FEW = 5                                       // with fewer drives there is no best one, and nothing to compare
function monthOf(drives, both) {                  // the numbers of one month. per: as on the page "History"; a hybrid's only from its drives without petrol, as everywhere
    var s = F.unknown(F.sum(drives)), warm = 0, far = 0
    drives.forEach(function(d) { if (d.temp !== undefined) { warm += d.temp * d.km; far += d.km } })
    var some = both ? F.sum(drives.filter(function(d) { return !ran(d) })) : s, per = some.used ? F.per100(some) : undefined
    return {sum: s, drives: drives.length, km: s.km, per: per > 0 ? per : undefined, temp: far > 0 ? warm / far : undefined}
}
function review(drives, before, year, month, now, has) {
    var count = new Date(year, month + 1, 0).getDate(), present = year === now.getFullYear() && month === now.getMonth(), open = present && now.getDate() < count ? now.getDate() : 0
    var day = function(d) { return Math.max(1, Math.min(31, F.clock(d).getUTCDate())) }, days = [], out = {on: 0, open: open, first: (new Date(year, month, 1).getDay() + 6) % 7}
    for (var i = 0; i < count; i++) days.push({km: 0, petrol: false})
    drives.forEach(function(d) { var x = days[Math.min(day(d), count) - 1]; if (!x.km) out.on++; x.km += d.km; if (has.both && ran(d)) x.petrol = true })
    out.days = days
    out.one = monthOf(drives, has.both)
    if (drives.length < FEW) return out
    var other = open ? before.filter(function(d) { return day(d) <= open }) : before, per = function(d) { return has.fuelOnly ? F.litres100(d) : perOf(d) }
    if (other.length >= FEW) out.other = monthOf(other, has.both)
    drives.forEach(function(d) {
        if (!out.longest || d.km > out.longest.km) out.longest = d
        if (d.km >= 5 && per(d) > 0 && (!out.best || per(d) < per(out.best))) out.best = d
    })
    return out
}
function reviewRows(r, has, prices, both) {        // [name, this month, the one before]; both: [cost, cost before] in words
    var f = function(name, get, digits, unit) { return [name].concat([r.one].concat(r.other ? [r.other] : []).map(function(m) { return F.unit(get(m), digits, unit).trim() })) }
    var rows = [f("Distance", function(m) { return m.km }, 0, "km")]
    if (has.both) rows.push(f("Electric", function(m) { return F.electric(m.sum) }, 0, "%")); else rows.push(f("Drives", function(m) { return m.drives }, 0, ""))
    rows.push(has.fuelOnly ? f(F.label("l/100 km"), function(m) { return F.economy(F.litres100(m.sum), true) }, 1, "") : f(F.label("kWh/100 km"), function(m) { return F.economy(m.per, false) }, 1, ""))
    rows.push(has.engine ? f(has.fuel, function(m) { return m.sum.litres }, 1, "l") : ["Won back"].concat([r.one].concat(r.other ? [r.other] : []).map(function(m) { return F.least(m.sum, 1) + F.unit(m.sum.back, 0, "kWh") })))
    rows.push(f("Outside", function(m) { return m.temp }, 0, "\u00b0C"))
    if (both[0]) rows.push(["Cost, about"].concat(r.other ? both : both.slice(0, 1)))
    return rows
}

// ---- the battery over the months ----
// For each month in which ENOUGH % were driven: {key: "2026-12", kwh: what a full battery gave, off: how unsure that is, temp: mean, pct}, the oldest first. A drive only knows whole %, at its
// beginning and at its end: half a % off each time on average is 0.4 % for one drive, and the car's own kWh are taken for right within 2 %.
var ENOUGH = 40, READ = 15                        // months read from the files: the last two may be too thin for a dot, and the one a year before them has to be there
function months(drives) {
    var all = {}
    drives.forEach(function(d) {
        var p = d.soc0 - d.soc1
        if (!clean(d) || !F.own(d) || p < 5 || !(F.net(d) > 0)) return
        var c = F.clock(d), key = F.monthKey(c.getUTCFullYear(), c.getUTCMonth()), m = all[key] || (all[key] = {key: key, sum: 0, pct: 0, n: 0, warm: 0, warmed: 0})
        m.sum += F.net(d); m.pct += p; m.n++
        if (d.temp !== undefined) { m.warm += d.temp * p; m.warmed += p }
    })
    return Object.keys(all).sort().map(function(k) { return all[k] }).filter(function(m) { return m.pct >= ENOUGH }).slice(-13).map(function(m) {
        var kwh = 100 * m.sum / m.pct
        return {key: m.key, kwh: kwh, off: kwh * Math.sqrt(m.n * 0.16 / m.pct / m.pct + 0.0004), temp: m.warmed ? m.warm / m.warmed : undefined, pct: m.pct}
    })
}
function yearBefore(list) {                       // the same month one year before the last one, if it is there: as cold, so it can be compared
    var last = list[list.length - 1], key = Number(last.key.slice(0, 4)) - 1 + last.key.slice(4)
    return list.filter(function(m) { return m.key === key })[0]
}
function scaleOf(list) {                          // of the chart, in whole steps: at least a fifth of the battery high, so that a little is not made to look like much
    if (!list.length) return {from: 0, to: 1, step: 1}
    var low = Math.min.apply(null, list.map(function(m) { return m.kwh - m.off })), high = Math.max.apply(null, list.map(function(m) { return m.kwh + m.off })), more = Math.max(0, high / 5 - (high - low)) / 2
    var step = [0.5, 1, 2, 5, 10, 20].filter(function(s) { return (high - low + 2 * more) / s <= 4.5 })[0] || 50
    return {from: Math.max(0, Math.floor((low - more) / step) * step), to: Math.ceil((high + more) / step) * step, step: step}
}
function monthName(key, year) { var name = F.MONTHS[Number(key.slice(5)) - 1]; return year ? name + " " + key.slice(0, 4) : name.slice(0, 3) }
function rateFrom(steps, k) { var i = k - 1; while (i > 1 && steps[k][0] - steps[i][0] < 120) i--; return i }        // the step two minutes before step k
function rateAt(steps, k) {                       // % a minute up to step k. The first % was met somewhere in its middle, so it does not count
    var i = rateFrom(steps, k)
    return i < 1 || steps[k][0] <= steps[i][0] ? undefined : 60 * (steps[k][1] - steps[i][1]) / (steps[k][0] - steps[i][0])
}
function placeOf(steps, soc) { for (var i = 0; i < steps.length; i++) if (steps[i][1] >= soc) return i; return -1 }
// {from, now, rate: % a minute, kw, minutes until target, least: it slows down by an amount nobody knows yet, own: as this car did it before}
function charging(c, one, older, target) {
    var s = c.steps, n = s.length, out = {from: s[0][1], now: s[n - 1][1]}, rate = c.on && n > 2 ? rateAt(s, n - 1) : undefined
    if (!rate) return out
    var wait = Math.max(0, c.secs - s[n - 1][0]) / 60
    if (wait * rate > 1) rate = 1 / wait          // the next % is late: it charges more slowly by now
    out.rate = rate
    if (one) out.kw = 60 * rate * one
    if (out.now >= target) { out.minutes = 0; return out }
    var alike = []
    ;(older || []).forEach(function(o) {
        if (alike.length >= 5) return             // the five newest ones that were like this
        var a = placeOf(o.steps, out.now), b = placeOf(o.steps, target), r = a > 1 && b > a ? rateAt(o.steps, a) : undefined
        if (r && r / rate < 1.6 && rate / r < 1.6) alike.push((o.steps[b][0] - o.steps[a][0]) / 60 * r / rate)
    })
    out.own = alike.length > 0
    if (out.own) { alike.sort(function(a, b) { return a - b }); out.minutes = Math.max(0, alike[Math.floor(alike.length / 2)] - wait) }
    else { out.minutes = Math.max(0, (target - out.now) / rate - wait); out.least = one ? out.kw > 15 : rate > 0.5 }       // a fast charger gives less and less
    return out
}
// how long still, in words: "80 % in \u2248 25 min", "Full", or undefined while nobody knows
function until(plan, target) { return plan.minutes === undefined ? undefined : plan.now >= 100 ? "Full" : target + " % in " + (plan.least ? "\u2265 " : "\u2248 ") + F.time(Math.max(1, plan.minutes) * 60) }
function sinceLast(drives, live, now) {           // {was, plus, night}: what came into the battery while the car stood
    var d = drives[0]
    if (!d || d.soc1 === undefined || live.soc === undefined || live.drive && live.drive.moved) return undefined
    return {was: d.soc1, plus: live.soc - d.soc1, night: dayAt(d, d.secs) === today(now) - 1 && now.getHours() < 12}
}
function sinceText(s) {                           // "+36 % since last night, when it was 46 %"
    return !s || s.plus === undefined ? "" : (s.plus > 0 ? "+" + s.plus + " % " : s.plus < 0 ? "\u2212" + -s.plus + " % " : "Nothing charged ") + (s.night ? "since last night" : "since the last drive") + ", when it was " + s.was + " %"
}

// ---- since the last charge or refuelling (the page "Since") ----
// DATA/marks.csv (reader/since.h): kind;stop;next start;odometer km;level before;level after; then the sums of the drive that was open at the stop, as they were then
var MARK = ["start", "km", "secs", "moving", "used", "back", "litres", "gauge", "climb", "fall", "highkm", "ekm", "enginesecs", "coastm", "idle", "idleml", "byengine"]
var SAME = 90                                     // s: a drive that began this close to the one of a mark is that drive
var PARKED = 900                                  // s: a rise between two drives after the first mark counts only when the car stood at least this long; less, and the engine may have done it
function marks(text) {                            // the newest first
    var all = []
    ;(text || "").split("\n").forEach(function(line) {
        var w = line.split(";"), n = w.map(Number)
        if (w.length !== 6 + MARK.length || (w[0] !== "charge" && w[0] !== "fuel") || w[w.length - 1] === "" || n.slice(1).some(isNaN)) return
        var m = {kind: w[0], stop: n[1], next: n[2], odo: n[3], before: n[4], after: n[5], was: {}}
        MARK.forEach(function(k, i) { m.was[k] = n[6 + i] })
        all.push(m)
    })
    return all.sort(function(a, b) { return b.stop - a.stop })
}
function under(live) {                            // the drive that is under way, as a kept one looks; undefined until it has moved
    var d = live && live.drive, out = {}
    if (!d || !d.moved || d.start === undefined) return undefined
    ;["start", "secs", "moving", "km", "used", "back", "byengine", "litres", "ekm", "enginesecs", "starts", "soc0", "soc1", "gauge", "coastm", "idle", "idleml",
      "climb", "fall", "highkm", "from", "sure", "barkm", "full", "ready"].forEach(function(k) { if (d[k] !== undefined) out[k] = d[k] })
    if (out.from === undefined) out.used = out.back = out.byengine = undefined
    return out
}
function less(d, was) {                           // of the drive that was open at the stop, only what came after it
    var out = {}
    for (var k in d) out[k] = d[k]
    MARK.slice(1).forEach(function(k) { if (out[k] !== undefined) out[k] = Math.max(0, out[k] - was[k]) })
    if (out.highkm !== undefined) out.highkm = Math.min(out.highkm, out.km)
    if (out.barkm !== undefined) out.barkm = Math.max(0, out.barkm - was.km)
    if (out.sure !== undefined) out.sure = Math.max(0, out.sure - was.km)
    out.ready = undefined                                                     // seconds with a known power: the stop cannot be told from them
    return out
}
function afterMark(all, m) {                      // the drives since: those that began after the stop, and of the one that was open at it the part after it
    var out = []
    all.forEach(function(d) {
        if (m.was.start && Math.abs(d.start - m.was.start) <= SAME) out.push(less(d, m.was))
        else if (d.start > m.stop) out.push(d)
    })
    return out
}
function noted(marks_, d, b) {                    // a charge mark stands for the stop between the drive b and the next one, d
    return marks_.some(function(m) { return m.kind === "charge" && m.next > b.start + b.secs - SAME && m.stop < d.start + SAME })
}
// the last rise of 3 % or more between two drives, the newest first. marks_ and after: only one that no mark stands for, newer than after
function rise(all, marks_, after) {
    for (var i = 0; i + 1 < all.length; i++) {
        var d = all[i], b = all[i + 1]
        if (after !== undefined && d.start <= after) break
        if (d.soc0 !== undefined && b.soc1 !== undefined && d.soc0 - b.soc1 >= 3 && (after === undefined || d.start - b.start - b.secs >= PARKED && !noted(marks_, d, b)))
            return {list: all.slice(0, i + 1), when: d.start, after: d.soc0}
    }
    return undefined
}
// kind "charge" or "fuel"; kept: the drives of the files, the newest first. {list, when, after: % then, odo: km then}; undefined: not known from when on
function since(kind, all_, kept, live) {
    var now = under(live), all = (now ? [now] : []).concat(kept)
    var m = all_.filter(function(x) { return x.kind === kind })[0]
    var missed = m && kind === "charge" ? rise(all, all_, m.next) : undefined        // a newer one that the recorder did not note
    if (missed) return missed
    if (m) return {list: afterMark(all, m), when: m.next, after: m.after, odo: m.odo}
    return kind === "charge" ? rise(all) : undefined
}
// The sums of those drives. split: where the battery's energy went, only of the drives whose car said its climate gauge (kWh, over km); plain: a hybrid's kWh/100 km of the drives without its engine
function sinceSum(list, climate) {
    var s = F.unknown(F.sum(list))
    ;["moving", "enginesecs", "coastm", "idle", "idleml", "climb", "fall", "highkm"].forEach(function(k) { s[k] = list.reduce(function(a, d) { return a + (d[k] || 0) }, 0) })
    s.coasts = list.some(function(d) { return d.coastm !== undefined })
    var split = {all: 0, motor: 0, heat: 0, other: 0, km: 0}
    list.forEach(function(d) {
        if (d.broken) return
        var x = F.splitDrive(d, climate)
        if (x.motor === undefined) return
        split.all += x.all; split.motor += x.motor; split.heat += x.heat; split.other += x.other; split.km += d.km
    })
    if (split.km > 0) s.split = split
    var plain = F.sum(list.filter(function(d) { return !(d.enginesecs > 0 || d.litres > 0.005) }))
    if (plain.covered > 1 && plain.used) s.plain = {per: 100 * F.net(plain) / plain.covered, km: plain.covered}
    return s
}
// "38 of 43 km" when more than 3 % are missing by the odometer: recording was off, or drives are gone. Only for a mark: it has the odometer of then
function missing(x, sum, live) {
    var made = x && x.odo >= 0 && live && live.odo !== undefined ? live.odo - x.odo : 0
    return made > 0 && sum.km < 0.97 * made && made - sum.km >= 1 ? F.fixed(sum.km) + " of " + F.unit(made, 0, "km") : ""
}

// ---- the charges (the page "Charges") ----
// What came into the battery while the car stood: from the recorder's marks, from the rises between kept drives that no mark stands for, and from charges.csv (at the cable with the screen awake).
// cable: F-independent, charges(text). drives: of the loaded months, the newest first. one: kWh in 1 % of the battery, or undefined. The newest first:
// {when: the stop, from, to, pct, kwh, parked: s; secs, kw: only when charges.csv saw 90 % of it or more, else part (%), partSecs, partKw}
function chargeList(all_, cable, drives, one) {
    var first = Infinity, list = [], taken = []
    all_.forEach(function(m) { if (m.kind === "charge") { first = Math.min(first, m.stop); list.push({when: m.stop, from: m.before, to: m.after, parked: m.next - m.stop, lo: m.stop, hi: m.next}) } })
    for (var i = 0; i + 1 < drives.length; i++) {
        var d = drives[i], b = drives[i + 1], end = b.start + b.secs
        if ((d.start < first || d.start - end >= PARKED && !noted(all_, d, b)) && d.soc0 !== undefined && b.soc1 !== undefined && d.soc0 - b.soc1 >= 3) list.push({when: end, from: b.soc1, to: d.soc0, parked: Math.max(0, d.start - end), lo: end, hi: d.start})
    }
    list.forEach(function(c) {                    // one charge, one line: what charges.csv saw between the stop and the next start belongs to it
        var got = 0, secs = 0
        cable.forEach(function(x, i) { if (!taken[i] && x.start >= c.lo - 120 && x.start <= c.hi + 120) { taken[i] = true; got += Math.max(0, x.soc1 - x.soc0); secs += x.secs } })
        if (got > 0 && secs > 0) { if (got >= 0.9 * (c.to - c.from)) c.secs = secs; else { c.part = got; c.partSecs = secs } }
    })
    cable.forEach(function(x, i) { if (!taken[i] && x.soc1 > x.soc0) list.push({when: x.start, from: x.soc0, to: x.soc1, secs: x.secs}) })       // a charge of 1 or 2 %: no mark, it counts by itself
    list.forEach(function(c) {
        c.pct = c.to - c.from
        if (!one) return
        c.kwh = c.pct * one
        if (c.secs > 0) c.kw = c.kwh * 3600 / c.secs
        else if (c.partSecs > 0) c.partKw = c.part * one * 3600 / c.partSecs
    })
    return list.sort(function(a, b) { return b.when - a.when })
}
function chargeSums(list) {                       // of a month or a year; kw: only over the charges whose time is known
    var s = {n: list.length, pct: 0}, kwh = 0, known = 0, e = 0, t = 0
    list.forEach(function(c) {
        s.pct += c.pct
        if (c.kwh !== undefined) { kwh += c.kwh; known++ }
        if (c.kw !== undefined) { e += c.kwh; t += c.secs }
    })
    if (known && known === list.length) s.kwh = kwh
    if (t > 0) s.kw = e * 3600 / t
    return s
}
function monthOf_(when) { var c = F.clock({start: when}); return F.monthKey(c.getUTCFullYear(), c.getUTCMonth()) }
function chargeRow(c) {                           // the words of one charge: day, levels, added, kWh, time
    var clock_ = F.clock({start: c.when}), time = c.secs > 0 ? F.time(c.secs) + (c.kw ? " \u00b7 \u2248 " + F.fixed(c.kw, c.kw < 10 ? 1 : 0) + " kW" : "")
                 : c.parked !== undefined ? "parked " + F.time(c.parked) + (c.partKw ? " \u00b7 \u2248 " + F.fixed(c.partKw, c.partKw < 10 ? 1 : 0) + " kW for " + c.part + " of " + c.pct + " %" : "") : F.NONE
    return [clock_.getUTCDate() + " " + F.MONTHS[clock_.getUTCMonth()].slice(0, 3), c.from + " \u2192 " + c.to + " %", "+" + c.pct + " %", c.kwh === undefined ? "" : "\u2248 " + F.fixed(c.kwh, c.kwh < 100 ? 1 : 0) + " kWh", time]
}
