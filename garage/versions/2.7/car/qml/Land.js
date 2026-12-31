.pragma library
// The shape of the landscape: from the start of the drive (left) to now (right). The last minutes get the most room, the start is always still there.
// Where seconds were collected they are drawn, before that the recorder's average of each minute. Nothing is made up: no value, no hill.
var BEND = 0.62
function age(part, last) { return last * Math.pow(1 - part, 1 / BEND) }              // part 0..1 from left to right -> seconds ago
function place(secs, last) { return 1 - Math.pow(Math.max(0, Math.min(1, secs / last)), BEND) }

function columnsOf(drive) {                       // {side, up, down, engine, heat}: values of the middle of each column. kW from Wh, or % on average; heat: always % of the car's gauge
    var list = function(now, kept) { return now && now.length ? now : kept && kept.length ? kept : [] }              // of this drive, or of a kept one (Format.js, drives)
    var used = list(drive.used, drive.cused), side = drive.column || 60, kw = used.length > 0, k = kw ? 3.6 / side : 1
    if (!kw && !list(drive.up, drive.cup).length && list(drive.ml, drive.cml).length)        // no battery: litres an hour out of the ml of each column
        return {side: side, up: list(drive.ml, drive.cml).map(function(x) { return x * 3.6 / side }), down: [], engine: (drive.engine || []).map(function(x) { return x / 100 }), heat: []}
    var up = kw ? used : list(drive.up, drive.cup), down = kw ? list(drive.back, drive.cback) : list(drive.down, drive.cdown), own = kw ? list(drive.byengine, drive.cbyengine) : []
    return {side: side, up: up.map(function(x) { return x * k }), down: down.map(function(x, i) { return (x + (own[i] || 0)) * k }), engine: (drive.engine || []).map(function(x) { return x / 100 }), heat: list(drive.gauge && drive.gauge.length ? drive.gauge : [], drive.cgauge)}
}
function between(list, x) {                       // straight line between two columns
    var i = Math.max(0, Math.min(list.length - 1, Math.floor(x))), j = Math.min(list.length - 1, i + 1), f = Math.max(0, Math.min(1, x - i))
    return list.length ? list[i] + (list[j] - list[i]) * f : 0
}
function shape(near, drive, now, n) {             // -> {up, down, engine, heat}, n values each
    var out = {up: [], down: [], engine: [], heat: []}, last = Math.max(60, now), c = columnsOf(drive), first = near.t.length ? near.t[0] : 1e9, k = 0
    for (var i = 0; i < n; i++) {
        var a = now - age(i / (n - 1), last), b = now - age(Math.min(1, (i + 1) / (n - 1)), last), u = 0, d = 0, e = 0, h = 0, count = 0
        if (b >= first) {
            while (k < near.t.length - 1 && near.t[k + 1] <= a) k++
            for (var j = k; j < near.t.length && (near.t[j] < b || !count); j++) { u += near.used[j]; d += near.back[j]; e += near.engine[j]; h += near.gauge[j]; count++ }
        }
        // a hole in the seconds: there the minutes have to do
        if (count && Math.abs(near.t[k] - a) > 30) count = 0
        if (count && k < near.t.length - 1 && near.t[k + 1] - near.t[k] < 5 && b - a < near.t[k + 1] - near.t[k]) {      // a second is wider than a step: a straight line to the next one, no stairs
            var f = Math.max(0, Math.min(1, (a - near.t[k]) / (near.t[k + 1] - near.t[k])))
            u = near.used[k] + (near.used[k + 1] - near.used[k]) * f; d = near.back[k] + (near.back[k + 1] - near.back[k]) * f; e = near.engine[k]; h = near.gauge[k]; count = 1
        }
        if (count) { out.up.push(u / count); out.down.push(d / count); out.engine.push(e / count); out.heat.push(h / count) }
        else {
            var at = a / c.side - 0.5
            out.up.push(a < 0 ? 0 : between(c.up, at)); out.down.push(a < 0 ? 0 : between(c.down, at)); out.engine.push(a < 0 ? 0 : between(c.engine, at)); out.heat.push(a < 0 ? 0 : between(c.heat, at))
        }
    }
    return out
}
function whole(drive, n) {                        // an older drive from its first to its last minute, for the pale hills behind
    var c = columnsOf(drive), out = []
    for (var i = 0; i < n; i++) out.push(between(c.up, i / (n - 1) * Math.max(0, c.up.length - 1)))
    return out
}
function road(high, side, now, end) {              // the height of the road: [[0..1 from left to right, 0 lowest..1 highest], ...] in pieces, null where it is not known. end: metres above the start now
    var known = (high || []).filter(function(x) { return x !== null }), out = [], piece = null
    if (known.length < 3) return []
    if (end !== undefined) known.push(end)
    var low = Math.min.apply(null, known), most = Math.max.apply(null, known), span = Math.max(40, most - low), from = low - (span - (most - low)) / 2       // little ups and downs stay little: 40 m at least
    high.forEach(function(x, i) {
        if (x === null) { piece = null; return }
        if (!piece) out.push(piece = [])
        piece.push([place(now - Math.min(now, (i + 0.5) * side), now), (x - from) / span])
    })
    if (piece && end !== undefined) piece.push([1, (end - from) / span])
    return out.filter(function(p) { return p.length > 1 })
}
function smooth(list, reach) {                    // round tops instead of teeth
    var out = [], weight = [], sum = 0, i, j
    for (j = -reach; j <= reach; j++) { weight.push(Math.exp(-4.5 * j * j / (reach * reach))); sum += weight[weight.length - 1] }
    for (i = 0; i < list.length; i++) {
        var x = 0
        for (j = -reach; j <= reach; j++) x += list[Math.max(0, Math.min(list.length - 1, i + j))] * weight[j + reach]
        out.push(x / sum)
    }
    return out
}
var STEPS = [[50, 100, 150, 200], [10, 20, 30, 50, 75, 100], [5, 10, 15, 20, 30, 40, 60, 80]]                  // %, kW, l/h
function top(unit, highest) {                     // of the scale: it holds everything that is drawn
    var s = STEPS[Number(unit)]
    for (var i = 0; i < s.length; i++) if (highest <= s[i]) return s[i]
    return s[s.length - 1]
}
function runs(engine) {                           // [[from, to], ...] where the petrol engine ran for more than half of the time
    var out = [], from = -1
    for (var i = 0; i <= engine.length; i++) {
        var on = i < engine.length && engine[i] > 0.5
        if (on && from < 0) from = i
        if (!on && from >= 0) { out.push([from, i]); from = -1 }
    }
    return out
}
function times(now) {                             // which moments get a name below: [seconds ago, name], from the left; none of them lies on its neighbour
    var out = [[now, "start"]], last = 0.07
    ;[[14400, "4 h ago"], [7200, "2 h ago"], [3600, "1 h ago"], [1800, "30 min ago"], [900, "15 min ago"], [300, "5 min ago"], [60, "1 min ago"]].forEach(function(x) {
        var p = place(x[0], now)
        if (x[0] < now * 0.85 && p - last > 0.15 && p < 0.93) { out.push(x); last = p }
    })
    return out
}
function greeting(clock) { var h = Number(clock.split(":")[0]); return h >= 4 && h < 11 ? "Good morning" : h >= 18 || h < 4 ? "Good evening" : "Ready to go" }
