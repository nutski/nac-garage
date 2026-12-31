.pragma library
.import "Format.js" as F
.import "Trips.js" as T
// The rules and the sums of the games on the page "Break" (Break.qml, Play.qml, Game*.qml). No picture here, so that all of it can be tried without a car (tests/games_test.js).
function clip(x, a, b) { return x < a ? a : x > b ? b : x }

// ---- may a game be open? Only while the car stands: in P, at a cable, or switched off. "" = yes, else why not ----
// alive: the recorder answers. Values that stay the same because the car sleeps are good enough: a car that begins to drive speaks again at once.
function barred(live, car, alive) {
    if (!alive || !live || live.t === undefined) return "Garage does not know whether the car stands"
    if (live.speed > 0 || F.value(car, 439) === 1) return "Only while the car stands"
    if (F.charging(live) || live.plug > 0) return ""                                       // it can't drive away with a cable in it
    var gear = F.value(car, 439)
    if (live.off === 1) return ""
    if (live.speed === undefined) return "Garage does not know whether the car stands"
    return gear === undefined || gear === 0 ? "" : "Put the car in P first"
}

function cable(C, live, past, has) {               // "80 % in \u2248 12 min", "" without a cable. C: Charge.js
    if (!F.charging(live) || !live.charge.steps || !live.charge.steps.length) return ""
    var to = has.engine ? 100 : C.goal(live.soc)
    return T.until(C.charging(live.charge, past, live, to), to) || "charging"
}

// ---- Night run ----
// Three lanes, 0 to 2. Everything ahead has its distance z in metres; the picture shows it at a scale s of 1 (in front) to 0 (the horizon).
var DEEP = 14                                     // how fast the distance shrinks
var FAR = 260                                     // how far one sees
var THEY = 14                                     // how fast all the others drive (m/s)
function scaleAt(z) { return 1 / (1.06 + z / DEEP) }
function depthAt(s) { return DEEP * (1 / s - 1.06) }
function bendAt(pos) { return Math.sin(pos / 610) * 0.75 + Math.sin(pos / 233 + 1) * 0.35 }        // -1 to 1: the road ahead turns left or right
function nightBegin(rnd) {
    var g = {pos: 0, v: 30, energy: 1, lane: 1, at: 1, things: [], next: 50, rows: 0, hit: 0, got: 0, over: false}
    if (rnd) [90, 145, 200].forEach(function(z) { nightRow(g, rnd, z) })
    return g
}
function nightTurn(g, by) { g.lane = clip(g.lane + by, 0, 2) }
function nightRow(g, rnd, z) {                       // the next ones: one or two cars side by side, always with a way through, and often enough a cell to pick up
    var free = Math.floor(rnd() * 3), two = rnd() < Math.min(0.65, 0.15 + g.pos / 9000), kinds = ["grey", "yellow", "red"], first = true
    for (var i = 0; i < 3; i++) if (i !== free && (two || (first && rnd() < 0.5) || (first && i === (free === 2 ? 1 : 2)))) { g.things.push({z: z || FAR, lane: i, kind: kinds[Math.floor(rnd() * 3)]}); first = false }
    if (++g.rows % 3 === 0) g.things.push({z: (z || FAR) + 3, lane: free, kind: "cell"})
}
function nightStep(g, dt, rnd) {
    if (g.over) return g
    var most = 40 + 30 * (1 - Math.exp(-g.pos / 4200)), way
    g.v += clip(most - g.v, -40 * dt, 14 * dt)
    way = g.v * dt
    g.pos += way
    g.at += (g.lane - g.at) * Math.min(1, dt * 11)
    g.hit = Math.max(0, g.hit - dt); g.got = Math.max(0, g.got - dt)
    g.energy -= dt * (0.022 + g.v * 0.0006)
    var near = g.v - THEY
    g.things.forEach(function(t) {
        t.z -= near * dt
        if (t.done || t.z > 3 || t.z < -4 || Math.abs(t.lane - g.at) > 0.6) return
        t.done = true
        if (t.kind === "cell") { g.energy = Math.min(1, g.energy + 0.3); g.got = 0.6 }
        else { g.energy -= 0.3; g.hit = 0.8; g.v = THEY * 0.6 }
    })
    g.things = g.things.filter(function(t) { return t.z > -8 && !(t.done && t.kind === "cell") && t.z < FAR + 60 })
    g.next -= Math.max(0, near) * dt
    if (g.next <= 0) { nightRow(g, rnd); g.next = 24 + near * 0.95 }                        // about as much time from one row to the next, a little less when it goes fast
    if (g.energy <= 0) { g.energy = 0; g.over = true }
    return g
}

// ---- Beat yourself ----
// A drive of your own as a road: its length, its hills and its time. "You, in the car" drives as fast as it was, minute by minute. What the drive takes is worked out in the same way for both
// (rolling, air, climbing, what is won back). What the car really took is more than that sum: heating and lights, which both have, and every stop on the way, which only the real drive had.
// So the rest is added by the metre, all of it to the drive that really was (it ends with the car's own number), and OTHERS of it to yours.
var POINTS = 600                                  // heights along the road
var PLAY = 75                                     // a drive takes so many seconds here
var OTHERS = 0.85
function suits(d, has) { return d.km >= 2 && d.km <= 60 && !(T.ran(d) && !has.fuelOnly) && (d.cm || []).filter(function(x) { return x > 0 }).length >= 4 && cost(d, has) > 0 }
function cost(d, has) { return has.fuelOnly ? d.litres : F.net(d) }                          // kWh, or litres
function filled(list) {                           // heights with holes: the straight way over them
    var out = list.slice(), i, k, j
    for (i = 0; i < out.length; i++) if (out[i] === null || out[i] === undefined) {
        for (k = i - 1; k >= 0 && out[k] === null; ) k--
        for (j = i; j < list.length && (list[j] === null || list[j] === undefined); ) j++
        out[i] = k < 0 ? (j < list.length ? list[j] : 0) : j >= list.length ? out[k] : out[k] + (list[j] - out[k]) / (j - k)
    }
    return out
}
function heightsOf(d) {                           // {real, list: metres at the end of each column}
    var m = d.cm, real = d.high && d.highkm >= 0.9 * d.km && d.high.filter(function(x) { return x !== null }).length >= 4
    if (real) return {real: true, list: filled(d.high.slice(0, m.length))}
    var use = d.cused && d.cused.length ? d.cused.map(function(x, i) { return x - (d.cback[i] || 0) }) : d.cup && d.cup.length ? d.cup.map(function(x, i) { return x - (d.cdown[i] || 0) }) : d.cml || []
    var all = 0, far = 0, h = 0, list = [], low, most
    m.forEach(function(x, i) { if (x > 0) { all += use[i] || 0; far += x } })
    m.forEach(function(x, i) { h += x > 0 && far ? (use[i] || 0) - all * x / far : 0; list.push(h) })     // up where it took more than on average, down where it took less: it ends as high as it began
    low = Math.min.apply(null, list.concat([0])); most = Math.max.apply(null, list.concat([0]))
    var k = most > low ? Math.min(120, 14 * far / 1000) / (most - low) : 0
    return {real: false, list: list.map(function(x) { return x * k })}
}
function track(d, has) {                          // the road, and what "you, in the car" did on it
    var h = heightsOf(d), m = d.cm.slice(), ends = [], far = 0, side = d.column || 60, i, k, x
    m.forEach(function(x) { far += Math.max(0, x); ends.push(far) })
    var t = {m: far, real: h.real, unit: has.fuelOnly ? "l" : "kWh", cost: cost(d, has), step: far / (POINTS - 1), h: [], when: [], took: [], mass: has.mass || 1500, drive: d}
    var places = [0].concat(ends), tops = [0].concat(h.list)
    for (i = 0, k = 0; i < POINTS; i++) {
        x = i * t.step
        while (k < places.length - 2 && places[k + 1] < x) k++
        var w = places[k + 1] - places[k], f = w > 0 ? clip((x - places[k]) / w, 0, 1) : 0, s = (1 - Math.cos(Math.PI * f)) / 2
        t.h.push(tops[k] + (tops[k + 1] - tops[k]) * s)
    }
    for (var pass = 0; pass < 3; pass++) t.h = t.h.map(function(y, i, l) { return (l[Math.max(0, i - 2)] + 2 * y + l[Math.min(POINTS - 1, i + 2)]) / 4 })
    var time = 0, wh = 0, at = 0, column = 0
    t.when.push(0); t.took.push(0)
    for (i = 1; i < POINTS; i++) {
        x = i * t.step
        while (at < x - 1e-6 && column < m.length) {
            var speed = m[column] > 0 ? m[column] / side : 0
            if (!speed) { time += side; wh += 600 * side; column++; continue }             // it stood
            var part = Math.min(x, ends[column]) - at
            time += part / speed; wh += push(speed, slope(t, at), t.mass) * part + 600 * part / speed; at += part
            if (at >= ends[column] - 1e-6) column++
        }
        t.when.push(time); t.took.push(wh)
    }
    t.secs = time
    t.pace = clip(time / PLAY, 3, 40)
    t.per = has.fuelOnly ? 1 / (3.6e6 * 2.6) : 1 / 3.6e6                                   // J -> kWh, or litres: a litre gives about 2.6 kWh at the wheels
    t.rest = (t.cost - wh * t.per) / t.m
    return t
}
function along(list, t, x) { var i = clip(x / t.step, 0, POINTS - 1), k = Math.min(POINTS - 2, Math.floor(i)); return list[k] + (list[k + 1] - list[k]) * (i - k) }
function slope(t, x) { var i = clip(Math.floor(x / t.step), 0, POINTS - 2); return (t.h[i + 1] - t.h[i]) / t.step }
function push(v, slope_, mass) { var f = mass * 9.81 * (0.01 + slope_) + 0.39 * v * v; return f > 0 ? f / 0.9 : f * 0.7 }         // J for one metre: rolling, climbing, air; downhill some of it comes back
function placeAt(t, secs) {                       // metres of "you, in the car" after so many seconds of the drive
    var a = 0, b = POINTS - 1
    if (secs >= t.when[b]) return t.m
    while (b - a > 1) { var c = (a + b) >> 1; if (t.when[c] <= secs) a = c; else b = c }
    return (a + (t.when[b] > t.when[a] ? (secs - t.when[a]) / (t.when[b] - t.when[a]) : 0)) * t.step
}
function runBegin() { return {x: 0, v: 8, wh: 0, secs: 0, over: false} }
function runStep(r, t, dt, power, letGo) {       // dt: seconds here; the drive goes t.pace times as fast
    if (r.over) return r
    var left = dt * t.pace
    while (left > 0 && !r.over) {
        var s = Math.min(0.25, left), g = 9.81 * (0.01 + slope(t, r.x)) + 0.39 * r.v * r.v / t.mass, own = 0
        left -= s
        if (power) own = Math.min(2.6, 60000 / t.mass / Math.max(r.v, 4))
        else if (letGo) own = r.v > 1 ? -1.6 : 0
        r.v = clip(r.v + (own - g) * s, 0, 36.1)                                           // 130 km/h
        if (!power && r.v < 2) r.v = 2                                                     // it never stands for good: it creeps on
        var way = r.v * s
        r.wh += (own > 0 ? own * t.mass * way / 0.9 : own * t.mass * way * 0.7) + 600 * s
        r.x += way; r.secs += s
        if (r.x >= t.m) { r.x = t.m; r.over = true }
    }
    return r
}
function compare(r, t) {                          // up to here: {mine, yours: kWh or l, less: how much less than you, late: seconds later than you (below 0: earlier)}
    var mine = r.wh * t.per + r.x * t.rest * (t.rest > 0 ? OTHERS : 1), yours = along(t.took, t, r.x) * t.per + r.x * t.rest
    return {mine: mine, yours: yours, less: yours - mine, late: r.secs - along(t.when, t, r.x)}
}
function won(r, t) { var c = compare(r, t); return r.over && c.less > 0 && c.late <= 0.02 * t.secs }
function points(r, t) { var c = compare(r, t); return won(r, t) ? Math.max(1, Math.round(1000 * c.less / c.yours)) : 0 }       // tenths of a % less than you

// ---- Duel ----
// The table: from 40 to w - 40 and from 100 to 685, goals between 290 and 495. Two pushers, one puck.
var TABLE = {top: 100, bottom: 685, side: 40, goal: [290, 495], puck: 32, pusher: 66, end: 7}
function duelBegin(w, to) { return {w: w, x: w / 2 + (to || 0) * w * 0.12, y: 392, vx: 0, vy: 0, a: {x: w * 0.17, y: 392, vx: 0, vy: 0}, b: {x: w * 0.83, y: 392, vx: 0, vy: 0}} }
function pusher(p, x, y, left, w, dt) {           // follows the finger, but stays on its own half and is not faster than an arm
    var r = TABLE.pusher, tx = left ? clip(x, TABLE.side + r, w / 2 - r) : clip(x, w / 2 + r, w - TABLE.side - r), ty = clip(y, TABLE.top + r, TABLE.bottom - r)
    var dx = tx - p.x, dy = ty - p.y, far = Math.sqrt(dx * dx + dy * dy), most = 4200 * dt, k = far > most ? most / far : 1
    p.vx = dt > 0 ? dx * k / dt : 0; p.vy = dt > 0 ? dy * k / dt : 0
    p.x += dx * k; p.y += dy * k
}
function duelStep(g, dt) {                        // -> -1 a goal of the left one, 1 of the right one, 0 none
    for (var n = 0; n < 4; n++) {
        var s = dt / 4, r = TABLE.puck
        g.x += g.vx * s; g.y += g.vy * s
        g.vx *= 1 - 0.28 * s; g.vy *= 1 - 0.28 * s
        if (g.y < TABLE.top + r) { g.y = TABLE.top + r; g.vy = Math.abs(g.vy) * 0.94 }
        if (g.y > TABLE.bottom - r) { g.y = TABLE.bottom - r; g.vy = -Math.abs(g.vy) * 0.94 }
        var open = g.y > TABLE.goal[0] + 10 && g.y < TABLE.goal[1] - 10
        if (g.x < TABLE.side + r) { if (open) { if (g.x < TABLE.side - r) return 1 } else { g.x = TABLE.side + r; g.vx = Math.abs(g.vx) * 0.94 } }
        if (g.x > g.w - TABLE.side - r) { if (open) { if (g.x > g.w - TABLE.side + r) return -1 } else { g.x = g.w - TABLE.side - r; g.vx = -Math.abs(g.vx) * 0.94 } }
        ;[g.a, g.b].forEach(function(p) {
            var dx = g.x - p.x, dy = g.y - p.y, far = Math.sqrt(dx * dx + dy * dy) || 1, need = TABLE.puck + TABLE.pusher
            if (far >= need) return
            var nx = dx / far, ny = dy / far, into = (g.vx - p.vx) * nx + (g.vy - p.vy) * ny
            g.x = p.x + nx * need; g.y = p.y + ny * need
            if (into < 0) { g.vx -= 1.85 * into * nx; g.vy -= 1.85 * into * ny }
            g.y = clip(g.y, TABLE.top + r, TABLE.bottom - r)
        })
        var v = Math.sqrt(g.vx * g.vx + g.vy * g.vy)
        if (v > 2300) { g.vx *= 2300 / v; g.vy *= 2300 / v }
    }
    return 0
}
function robot(g, dt) {                           // plays the right half as long as nobody touches it: it guards its goal and hits what comes near, not perfectly
    var mine = g.x > g.w / 2 - 30, tx = mine && g.vx < 500 ? g.x + 30 : g.w * 0.86, ty = mine ? g.y : 392 + (g.y - 392) * 0.45, p = g.b, k = Math.min(1, dt * (mine ? 5.2 : 3))
    if (mine && g.x > p.x) { tx = g.w - 120; ty = 392 }                                    // the puck is behind it: back to the goal
    pusher(p, p.x + (tx - p.x) * k, p.y + (ty - p.y) * k, false, g.w, dt)
}

// ---- Do you know your car? ----
var ROUNDS = 10, WEEK = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
function title(d) { var c = F.clock(d); return WEEK[c.getUTCDay()].slice(0, 3) + " " + c.getUTCDate() + " " + F.MONTHS[c.getUTCMonth()].slice(0, 3) + ", " + c.getUTCHours() + ":" + F.two(c.getUTCMinutes()) }
function lineOf(d, has) { return F.together(has.fuelOnly ? d.cml : d.cused && d.cused.length ? d.cused : d.cup || [], Math.max(1, Math.ceil(((d.cm || []).length || 1) / 40))) }
function kindsOf(has) {                           // [question, value of a drive, least difference (part of the bigger one), what may stand below, the answer in words]
    var km = function(d) { return F.unit(d.km, 1, "km") }, temp = function(d) { return F.unit(d.temp, 0, "\u00b0C") }, time = function(d) { return F.time(d.secs) }
    var fast = function(d) { return d.moving > 60 ? d.km * 3600 / d.moving : undefined }
    var all = [
        ["Which drive was longer?", function(d) { return d.km }, 0.15, [time, temp], km],
        ["Which drive was faster on average?", fast, 0.15, [km, temp], function(d) { return F.unit(fast(d), 0, "km/h") }]
    ]
    if (has.fuelOnly) return all.concat([
        ["Which drive took more for each kilometre?", F.litres100, 0.08, [km, temp], function(d) { return F.unit(F.litres100(d), 1, "l/100 km") }],
        ["Which drive took more fuel?", function(d) { return d.litres }, 0.15, [time, temp], function(d) { return F.unit(d.litres, 1, "l") }]])
    all.push(["Which drive took more for each kilometre?", function(d) { return T.perOf(d) }, 0.08, [km, temp], function(d) { return F.perText(d, "kWh/100 km") }])
    all.push(["Which drive took more out of the battery?", function(d) { return d.soc0 - d.soc1 >= 3 ? d.soc0 - d.soc1 : undefined }, 0.2, [time, temp], function(d) { return F.unit(d.soc0 - d.soc1, 0, "%") }])
    all.push(["On which drive was more won back?", function(d) { return d.back > 0.1 ? d.back : undefined }, 0.15, [km, temp], function(d) { return F.unit(d.back, 1, "kWh") }])
    if (has.engine) all.push(["On which drive did the petrol engine run longer?", function(d) { return d.enginesecs > 60 ? d.enginesecs : undefined }, 0.15, [km, temp], function(d) { return F.time(d.enginesecs) }])
    return all
}
function hills() { return ["Which drive climbed more?", function(d) { var h = F.hill(d, 0); return h && h.up >= 10 ? h.up : undefined }, 0.2, [function(d) { return F.unit(d.km, 1, "km") }], function(d) { return F.unit(d.climb, 0, "m up") }] }
function questions(drives, has, rnd) {            // ROUNDS of them, [] = not enough drives yet. {ask, cards: [{title, note, line}, {...}], right: 0 or 1, answer}
    var some = drives.filter(function(d) { return d.km >= 2 }).slice(0, 80), kinds = kindsOf(has).concat([hills()]), out = [], used = {}, tries = 0
    if (some.length < 6) return []
    while (out.length < ROUNDS && ++tries < 600) {
        var k = kinds[(out.length + Math.floor(rnd() * kinds.length)) % kinds.length], a = some[Math.floor(rnd() * some.length)], b = some[Math.floor(rnd() * some.length)], x = k[1](a), y = k[1](b)
        var sign = [k[0], Math.min(a.start, b.start), Math.max(a.start, b.start)].join()
        if (a === b || used[sign] || !(x > 0) || !(y > 0) || Math.abs(x - y) < k[2] * Math.max(x, y)) continue
        if (out.length && out[out.length - 1].ask === k[0] && tries < 400) continue            // not the same question twice in a row
        used[sign] = true
        var right = x > y ? 0 : 1, both = [a, b], cards = both.map(function(d) { return {title: title(d), note: k[3].map(function(f) { return f(d) }).filter(function(s) { return s !== F.NONE }).join(" \u00b7 "), line: lineOf(d, has)} })
        out.push({ask: k[0], cards: cards, right: right, answer: k[4](both[right]) + " against " + k[4](both[1 - right])})
    }
    return out.length === ROUNDS ? out : []
}

// ---- the best so far (DATA/scores.txt, written by helper.sh) ----
function scores(text) { var out = {}; (text || "").split("\n").forEach(function(l) { var m = /^(night|quiz|yourself)=(\d{1,6})\s*$/.exec(l); if (m) out[m[1]] = Number(m[2]) }); return out }
function bestText(name, x) { return !x ? "" : name === "night" ? F.unit(x, 0, "m") : name === "quiz" ? x + " of " + ROUNDS : F.unit(x / 10, x < 100 ? 1 : 0, "% less") }
