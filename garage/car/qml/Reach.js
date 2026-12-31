.pragma library
.import "Format.js" as F
.import "Trips.js" as T
// How far the battery takes an electric car on each kind of road, at the present temperature, with the heating on and with it off. All of it is worked out: the pages show it with "\u2248".
//
// What 100 km take, in kWh, is put together out of
//   the wheels      4.1; in the cold 0.9 % more for each degree below 15
//   the air         0.0146 x (km/h : 3.6)^2; in the cold it is denser
//   stop and go     in town 5.9, on a country road through its villages 1.5
//   what is always on   0.5 kW, for as long as the way takes
//   heating or cooling  as much as this drive has shown, else about 0.055 kW for each degree below 20
// The first four are laid through what this very model (50 kWh, 136 hp) took in a test at about 15 degrees: 14.0 in town, 13.8 at 90 km/h, 17.8 at 110, 23.6 at 130 (fdrive.cz).
// Your own way of driving comes in as one factor: what your drives took, against what this sum says for their speed and temperature. It begins at 1 and counts fully after some 100 km.
var ROADS = [{name: "City", mean: 30, air: 45, stop: 5.94}, {name: "B roads", mean: 60, air: 75, stop: 1.5},
             {name: "Highway 100", mean: 100, air: 100, stop: 0}, {name: "Highway 110", mean: 110, air: 110, stop: 0}, {name: "Highway 120", mean: 120, air: 120, stop: 0}]
var ALWAYS = 0.5, SHOWN = 1                       // kW; the temperature at which the kWh of 1 % were found
function limits(x, a, b) { return Math.max(a, Math.min(b, x)) }
function cold(temp) { return 15 - limits(temp === undefined ? 15 : temp, -25, 15) }
function wheels(road, temp) { return 4.1 * (1 + 0.009 * cold(temp)) + 0.01463 * Math.pow(road.air / 3.6, 2) * 288 / (273 + limits(temp === undefined ? 15 : temp, -25, 40)) + road.stop }       // kWh for 100 km, without what is always on
function heating(temp) { return temp === undefined ? 0.5 : temp < 18 ? 0.055 * (20 - Math.max(-25, temp)) : temp > 24 ? 0.4 + 0.04 * (temp - 24) : 0.15 }          // kW, as long as nothing better is known
function between(speed, temp) {                   // kWh for 100 km at an average speed (while it moved): a straight line between two roads
    var p = [[30, wheels(ROADS[0], temp)], [62, wheels(ROADS[1], temp)], [100, wheels(ROADS[2], temp)], [120, wheels(ROADS[4], temp)]], i = 1
    if (speed <= p[0][0]) return p[0][1]
    while (i < 3 && speed > p[i][0]) i++
    var a = p[i - 1], b = p[i]
    return a[1] + (b[1] - a[1]) * (Math.min(140, speed) - a[0]) / (b[0] - a[0])
}
// climate: live.climate (kW at 100 % of the gauge, kW of everything else)
function own(d, climate) {                        // {km, is, should} of one drive: kWh for moving the car, without what heating and all the rest took. undefined: it says too little
    var km = F.covered(d), net = F.net(d), v = d.moving > 60 ? d.km * 3600 / d.moving : 0, c = climate || {}
    if (!(km >= 1) || net === undefined || !(v > 5) || d.full && d.full[0] > 1 && !F.own(d)) return undefined
    var part = km / d.km, rest = part * ((c.base || ALWAYS) * (d.ready || d.moving) / 3600 + (d.gauge !== undefined && c.full ? c.full * d.gauge / 100 : heating(d.temp) * d.moving / 3600))
    return {km: km, is: net - rest, should: between(v, d.temp) * km / 100}
}
function style(list, climate) {                   // the factor of your own way of driving; list: the newest first, the last 200 km count
    var km = 0, is = 0, should = 0
    list.forEach(function(d) { var x = km < 200 && d ? own(d, climate) : undefined; if (x) { km += x.km; is += x.is; should += x.should } })
    return should > 0 ? limits((30 * 1 + km * is / should) / (30 + km), 0.7, 1.4) : 1
}
function warmth(temp) { return 1 + 0.004 * (limits(temp === undefined ? 15 : temp, -20, 25) - SHOWN) }      // a cold battery gives a little less
function onePercent(list, start) {                // kWh in 1 % of the battery at 1 degree: what is known at first counts as much as 20 % driven
    var kwh = start * 20, pct = 20
    list.forEach(function(d) {
        var p = d.soc0 - d.soc1, part = F.covered(d) / d.km, net = F.net(d)
        if (!(p >= 5) || !(part >= 0.8) || !(net > 0) || pct > 220 || d.full && d.full[0] > 1 && !F.own(d)) return
        var one = net / part / p / warmth(d.temp)
        if (one > 0.6 * start && one < 1.6 * start) { kwh += one * p; pct += p }
    })
    return kwh / pct
}
function usual(list, trips) {                     // kWh for 100 km that this car usually takes: its last 100 km, else the shorter one of its two own trip counters
    var km = 0, kwh = 0
    list.forEach(function(d) { if (km < 100 && F.covered(d) >= 1 && F.net(d) > 0) { km += F.covered(d); kwh += F.net(d) } })
    if (km >= 20) return 100 * kwh / km
    var good = (trips || []).filter(function(t) { return t.km >= 100 && t.per > 5 && t.per < 50 }).sort(function(a, b) { return a.km - b.km })
    return good.length ? good[0].per : undefined
}
// What the drives of the last months say. Worked out when they have been read, not every second
function habits(list, start, climate) { return {style: style(list, climate), one: onePercent(list, start), usual: usual(list, []), drives: list.slice(0, 12)} }
function trips(car) { return [["trip1_kwh", 810], ["trip2_kwh", 807]].map(function(k) { return {per: F.value(car, k[0]), km: F.value(car, k[1])} }) }
// {roads: [{name, on, off: km with and without heating}], one: km with 1 %, own: km as you drive at present, from, to: the least and the most of them, heat: kW, per: kWh/100 km}
function look(live, car, habit, soc, temp) {      // soc: how full, temp: how cold: not given = as they are now
    var d = live.drive && live.drive.moved ? live.drive : undefined, c = live.climate || {}, now = live.temp, level = soc === undefined ? F.level(live) : soc
    if (!habit || level === undefined) return undefined
    var there = temp === undefined ? now : temp, mine = d && d.km >= 2 ? {km: d.km, moving: d.moving, used: d.used, back: d.back, from: d.from, sure: d.sure, gauge: d.gauge, ready: d.ready, temp: now, full: d.full, barkm: d.barkm} : undefined
    var style_ = mine ? style([mine].concat(habit.drives), live.climate) : habit.style
    var kwh = level * habit.one * warmth(there), base = c.base || ALWAYS, need = heating(there)
    if (temp === undefined && mine && c.full && mine.gauge !== undefined && mine.ready > 300) {               // what it has taken so far, the longer the more it counts. The first minutes heat the car up
        var secs = mine.ready, took = c.full * mine.gauge / 100 / (secs / 3600)
        need = (Math.max(took, 0.1) * secs + need * 1200) / (secs + 1200)
    }
    var roads = ROADS.map(function(r) {
        var go = style_ * wheels(r, there)
        return {name: r.name, on: Math.floor(100 * kwh / (go + (base + need) * 100 / r.mean)), off: Math.floor(100 * kwh / (go + base * 100 / r.mean))}
    })
    var typical = habit.usual || usual([], trips(car)), town = ROADS[0], land = ROADS[1]
    var sum = function(t, heat) { return style_ * (wheels(town, t) + wheels(land, t)) / 2 + (base + heat) * 100 / 40 }           // half town, half country
    if (typical === undefined) typical = sum(now, need)
    var last = F.per100(d || {}), km = last === undefined || last <= 0 ? 0 : Math.min(d.km, 20), per = ((last || 0) * km + typical * 10) / (km + 10)
    if (temp !== undefined && now !== undefined) per *= sum(there, heating(there)) / sum(now, heating(now))
    return {roads: roads, one: kwh / level * 100 / per, own: Math.round(100 * kwh / per), per: per, heat: need, kwh: kwh, temp: there, style: style_, rest: base + need,
            from: Math.min.apply(null, roads.map(function(r) { return r.on })), to: Math.max.apply(null, roads.map(function(r) { return r.off }))}
}
// ---- what speed costs: always at the same speed, without a stop
var SPEEDS = [70, 80, 90, 100, 110, 120, 130]
function steady(seen, v) { return 100 * seen.kwh / (seen.style * wheels({air: v, stop: 0}, seen.temp) + seen.rest * 100 / v) }          // km; seen: what look() has given
function speeds(seen) { return SPEEDS.map(function(v) { return {speed: v, km: Math.floor(steady(seen, v)), minutes: Math.round(6000 / v)} }) }
// The speed that is being kept: {v: the mean of the last seconds, since, t, at: in steps of 10, once it has been kept for 20 s, within 10 km/h}. Below 75 km/h there is none. t in seconds
function cruise(was, speed, t) {
    if (!(speed >= 60)) return undefined
    if (!was || t < was.t || t - was.t > 30) return {v: speed, since: t, t: t, at: undefined}
    var v = was.v + (speed - was.v) * (1 - Math.exp((was.t - t) / 12)), at = was.at, since = Math.abs(speed - v) > 10 ? t : was.since
    if (v < 75 || at !== undefined && t - since < 20 && Math.abs(v - at) > 12) at = undefined          // left for good; one car overtaken changes nothing
    else if (t - since >= 20 && (at === undefined || Math.abs(v - at) > 7)) at = Math.round(v / 10) * 10
    return {v: v, since: since, t: t, at: at}
}
function slower(seen, at) {                       // 10 km/h less: {at, to, more: km, longer: minutes for 100 km}. undefined: nothing to tell
    if (!seen || at === undefined) return undefined
    var more = Math.floor(steady(seen, at - 10)) - Math.floor(steady(seen, at))          // as the bars of speeds() say it
    return more >= 1 ? {at: at, to: at - 10, more: more, longer: Math.round(6000 / (at - 10) - 6000 / at)} : undefined
}
function slowerText(s) { return s ? F.fixed(F.distance(s.to)) + " instead of " + F.unit(s.at, 0, "km/h") + ": \u2248 " + F.unit(s.more, 0, "km") + " more" : "" }
function year(live, car, habit, temps) { return temps.map(function(t) { return {temp: t, km: look(live, car, habit, 100, t).own} }) }          // a full battery, from winter to summer
