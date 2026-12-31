.pragma library
// The last minutes of the drive, second by second, for the pages that draw it as a landscape (Hills.qml). The recorder keeps them (reader/near.h); a page takes them from there when
// it is opened and once a minute, and adds what comes in between by itself. t = seconds since the drive began; used, back = kW, or % of the drive power, or litres an hour (unit: 1, 0, 2); gauge = heating and
// climate in %; engine = 1 while the petrol engine runs.
var MOST = 900                                    // 15 minutes of seconds
function empty() { return {t: [], used: [], back: [], gauge: [], engine: []} }
function of(x, unit) {                              // the recorder's file. Nothing in it, or another unit: empty
    var n = x && x.used && x.back ? x.used.length : 0
    if (!n || x.back.length !== n || Number(x.kw || 0) !== Number(unit)) return empty()
    var zero = x.used.map(function() { return 0 })
    return {t: x.used.map(function(_, i) { return x.secs - n + 1 + i }), used: x.used, back: x.back, gauge: x.gauge || zero, engine: x.engine || zero.slice()}
}
function add(near, live, unit) {                    // -> true if something was added
    var d = live.drive, x = Number(unit) === 2 ? live.lh : Number(unit) ? live.kw : live.needle
    if (!d || x === undefined) return false
    var n = near.t.length, back = live.wins !== undefined ? live.wins : Math.max(0, -x), all = [near.t, near.used, near.back, near.gauge, near.engine]
    if (n && d.secs < near.t[n - 1] - 5) { all.forEach(function(a) { a.length = 0 }); n = 0 }                // another drive has begun
    if (n && d.secs < near.t[n - 1] + 0.5) return false
    ;[d.secs, x + back, back, live.gauge || 0, live.engine ? 1 : 0].forEach(function(v, i) { all[i].push(v) })
    if (n >= MOST + 60) all.forEach(function(a) { a.splice(0, 60) })
    return true
}
