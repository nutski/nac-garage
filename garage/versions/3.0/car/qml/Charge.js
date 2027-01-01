.pragma library
.import "Trips.js" as T
// How fast the battery of the e-2008 (50 kWh, 46 of them to be used) can be charged: by how full and how warm it is. Peugeot has no such table. This one is put together from what
// owners and testers have measured on cars with this battery (e-208, Corsa-e, e-2008), so everything from here is "about". A charger can always give less.
// The battery's temperature is worked out too (live.cell, reader/cell.h). The sums about warmth are the same here and there.
var KWH = 0.46                                    // in one %
var WARM = [[0, 70], [8, 99], [16, 99], [20, 95], [22, 76], [48, 76], [52, 50], [65, 50], [68, 43], [71, 43], [74, 27], [84, 27], [88, 11], [93, 10], [100, 3]]       // [%, kW] from 25 degrees on
var COLD = [[-20, 0.1], [-10, 0.3], [-5, 0.4], [0, 0.5], [5, 0.6], [10, 0.65], [15, 0.68], [21, 0.9], [25, 1]]                                                    // [degrees, part of it]
var HOME = 6.6, SOCKET = 2                        // kW that arrive in the battery from a wallbox with 7.4 kW, from an ordinary socket with 2.3

function line(points, x) {                        // straight between two points, level beyond the ends
    var i = 1
    while (i < points.length - 1 && x > points[i][0]) i++
    var a = points[i - 1], b = points[i]
    return a[1] + (b[1] - a[1]) * Math.max(0, Math.min(1, (x - a[0]) / (b[0] - a[0])))
}
function power(soc, temp) {                       // kW at the most
    var early = 1 - 0.3 * line([[35, 0], [45, 1]], soc) * line([[10, 1], [15, 0]], temp)          // a cold one slows down earlier
    var x = line(WARM, soc) * line(COLD, temp) * early
    return temp < 15 ? Math.min(75, x) : x
}
function warms(kw, temp) { return Math.pow(kw / 0.395, 2) * 0.1 * Math.pow(2, (20 - temp) / 25) / 1000 }         // kW of heat in its own resistance
// Charging from soc to "to", with "most" kW from the charger: {minutes, temp: at the end, points: [%, kW, minutes, degrees] for each %}. It gets warmer on the way, and faster by that
function way(soc, to, temp, outside, most) {
    var out = {minutes: 0, temp: temp, points: []}
    for (var at = soc; at < to; at++) {
        var kw = Math.max(0.5, Math.min(most || 1000, power(at + 0.5, out.temp))), hours = KWH * Math.min(1, to - at) / kw
        out.points.push([at, kw, out.minutes, out.temp])
        for (var left = hours; left > 0; left -= 0.05) {
            var h = Math.min(0.05, left)
            out.temp += (warms(kw, out.temp) / 0.1 - (out.temp - outside) / 16 - Math.max(0, out.temp - 30) * 2) * h
        }
        out.minutes += 60 * hours
    }
    return out
}
function goal(soc) { return soc >= 78 ? 100 : 80 }          // the same on every page; not known yet: 80
// What the page says: {now: kW that a fast charger could give at this moment, to: 80 or 100 %, fast, home, socket: minutes until then, warmer: what 25 degrees would give}, or undefined
function plan(soc, temp, outside) {
    if (soc === undefined || temp === undefined || soc >= 100) return undefined
    var to = goal(soc), air = outside === undefined ? temp : outside
    return {now: power(soc, temp), to: to, fast: way(soc, to, temp, air).minutes, home: way(soc, to, temp, air, HOME).minutes, socket: way(soc, to, temp, air, SOCKET).minutes, warm: power(soc, 25)}
}
// At a cable: as Trips.js has it from the rising %, and against this map: {..., most: the charger's kW, as far as they are the limit, times: what the battery takes against what was thought}.
// Less than the battery would take now: the charger is the limit, until the battery takes even less. About as much, or more: the battery is, and warmer or colder than thought.
// A fast charger slows down on the way, and the map says by how much
function charging(c, past, live, target) {
    var p = T.charging(c, past ? past.one : 0, past ? past.charges : [], target)
    if (p.rate === undefined || live.cell === undefined) return p
    var s = c.steps, k = s.length - 1, i = T.rateFrom(s, k), air = live.temp === undefined ? live.cell : live.temp
    var colder = 2 * live.cell - way(s[i][1], s[k][1], live.cell, air).temp                // about as warm as it was two minutes ago
    var could = (s[k][1] - s[i][1]) / way(s[i][1], s[k][1], colder, air).minutes, poor = p.rate < 0.8 * could                    // % a minute, over the same % as the measured ones
    p.most = poor ? 60 * KWH * p.rate : undefined
    p.times = poor ? 1 : p.rate / could
    if (!p.least) return p
    var late = Math.max(0, c.secs - s[k][0]) / 60
    p.minutes = Math.max(0, way(p.now, target, live.cell, air, p.most).minutes / p.times - late)
    p.least = false
    return p
}
function measured(steps) {                        // the car's own curve: [[%, kW]] from the seconds at which each % was reached. The first % was met somewhere in its middle
    var out = []
    for (var i = 2; i < steps.length; i++) {
        var from = i - 1
        while (from > 1 && steps[i][0] - steps[from][0] < 45) from--                       // over a little time, a single % is too rough
        var secs = steps[i][0] - steps[from][0]
        if (secs > 0) out.push([(steps[i][1] + steps[from][1]) / 2, KWH * 3600 * (steps[i][1] - steps[from][1]) / secs])
    }
    return out
}
