// trips_test.js - the sums of car/qml/Trips.js, Charge.js and Reach.js.   node trips_test.js
const fs = require('fs'), path = require('path'), Q = path.join(__dirname, '../car/qml')
const load = (name, use) => { const t = fs.readFileSync(path.join(Q, name), 'utf8').replace(/^\.(pragma|import).*$/gm, ''), n = [...t.matchAll(/^(?:function|var) (\w+)/gm)].map(m => m[1])
    return new Function(...Object.keys(use), t + '\nreturn {' + n.join(',') + '}')(...Object.values(use)) }
const F = load('Format.js', {Fields: load('Fields.js', {})}), T = load('Trips.js', {F})
let checks = 0, bad = 0
const ok = (name, is, note) => { checks++; if (!is) { bad++; console.log('FAIL', name, note === undefined ? '' : JSON.stringify(note)) } }
const near = (name, a, b, off) => ok(name, Math.abs(a - b) <= off, [a, b])
const now = new Date(2026, 11, 28, 14, 0), at = (day, hour) => Date.UTC(2026, 11, day, hour) / 1000
const drive = (day, km, more) => Object.assign({start: at(day, 10), zone: 0, secs: 1800, km, enginesecs: 0, soc0: 80, soc1: 80 - 3 * km}, more)

// days without petrol
const p = (list, live) => T.freeNow(T.petrolFree(list, now), live)
ok('no drives: nothing', p([], {}) === undefined)
ok('the engine ran today', p([drive(28, 5, {enginesecs: 60})], {}).days === 0)
let r = p([drive(28, 5), drive(27, 6), drive(26, 9, {enginesecs: 10})], {drive: {moved: 1, km: 4}})
ok('two days since', r.days === 2 && r.km === 15 && !r.all, r)
r = p([drive(28, 5), drive(26, 6)], {})
ok('it never ran in the kept drives', r.days === 3 && r.all && r.best === 3, r)
ok('it runs now', p([drive(27, 6)], {engine: 1}).days === 0 && p([drive(27, 6)], {drive: {enginesecs: 3}}).days === 0)
r = p([drive(27, 6, {enginesecs: 5}), drive(20, 6, {enginesecs: 5}), drive(18, 6)], {})
ok('the longest so far', r.days === 1 && r.best === 6, r)
r = p([drive(27, 6, {enginesecs: 5, start: at(27, 23) + 3000})], {})
ok('a drive over midnight ends on the next day', r.days === 0, r)

// km for one %
ok('too few km', T.pace([drive(28, 10)]) === undefined)
r = T.pace([drive(28, 12), drive(27, 12)])
near('km for one %', r.one, 1 / 3, 1e-9); near('all alike: 4 %', r.off, 0.04, 1e-9)
ok('from .. to', JSON.stringify(T.reach(r, 60)) === '[19,21]', T.reach(r, 60))
r = T.pace([drive(28, 12), drive(27, 90, {enginesecs: 9}), drive(26, 12, {soc1: 56})])
near('drives with the engine do not count', r.km, 24, 0); ok('they differ', r.off > 0.1 && r.off <= 0.2, r)
ok('no battery %: nothing', T.pace([drive(28, 60, {soc0: undefined})]) === undefined && T.reach(undefined, 50) === undefined)

// winter and summer
ok('the usual curve', T.usual(-12) === .6 && T.usual(0) === .74 && T.usual(21) === 1 && T.usual(35) === 1 && T.usual(-40) === .5 && Math.abs(T.usual(10.5) - .87) < 1e-9)
const cold = Array.from({length: 4}, (x, i) => drive(28 - i, 10, {temp: 4, soc1: 40}))         // 25 km for each 100 %... of a small battery
r = T.seasons(cold, [-10, 0, 20])
near('winter: from its own drives', r[1].km, 25, 0); ok('it says which are its own', !r[0].own && r[1].own && !r[2].own, r)
near('summer: as other cars do', r[2].km, 25 / T.usual(4) * T.usual(20), .51); ok('colder is less', r[0].km < r[1].km && r[1].km < r[2].km, r)
ok('drives with the engine, or without a temperature: nothing', T.seasons(cold.map(d => ({...d, enginesecs: 5})), [0]).length === 0 && T.seasons(cold.map(d => ({...d, temp: undefined})), [0]).length === 0)

// at the cable
const steady = (from, to, each) => Array.from({length: to - from + 1}, (x, i) => [i ? 20 + (i - 1) * each : 0, from + i])
const c = (steps, plus) => ({on: 1, secs: steps[steps.length - 1][0] + (plus || 0), steps})
r = T.charging(c(steady(40, 41, 60)), .45, [], 80)
ok('two steps are too few', r.rate === undefined && r.minutes === undefined && r.from === 40, r)
r = T.charging(c(steady(40, 50, 240)), .45, [], 80)
near('at home: % a minute', r.rate, .25, 1e-9); near('at home: kW', r.kw, 6.75, 1e-9); near('at home: minutes', r.minutes, 120, 1e-6); ok('at home it stays so', r.least === false, r)
near('half a % later', T.charging(c(steady(40, 50, 240), 120), .45, [], 80).minutes, 118, 1e-6)
r = T.charging(c(steady(40, 50, 240), 480), .45, [], 80)
near('the next % is late', r.rate, .125, 1e-9)
const fast = s => { let t = 0, o = [[0, 20]]; for (let x = 21; x <= 90; x++) { t += 60 / (x < 50 ? 2 : 2 - (x - 50) * .04) * s; o.push([Math.round(t), x]) } return o }, whole = fast(1)
const part = whole.filter(x => x[1] <= 45), left = (whole.find(x => x[1] === 80)[0] - whole.find(x => x[1] === 45)[0]) / 60
r = T.charging(c(part), .45, [], 80)
ok('a fast charger for the first time: at least', r.least === true && r.minutes < left, r)
const line = '# x\n5;' + 60 * 40 + ';20;90;4.5;50;' + fast(1.2).map(x => x.join(':')).join(',') + '\n6;100;1;2;;;0:1,x:2\n'
const old = T.charges(line)
ok('half a line of a power cut does not count', T.charges('5;240;20;24;4.5;;0:20,60:21,120:2\n').length === 0 && T.charges('5;240;20;24;4.5;;0:20,60:21,120:24\n').length === 1)
ok('the kept ones', old.length === 1 && old[0].temp === 4.5 && old[0].steps.length === 71, old.length)
r = T.charging(c(part), .45, old, 80)
near('as this car did it before', r.minutes, left, .6); ok('and it says so', r.own && !r.least)
r = T.charging(c(steady(40, 50, 240)), .45, old, 80); ok('a fast one says nothing about home', !r.own)
ok('80 % is reached', T.charging(c(steady(78, 82, 60)), .45, [], 80).minutes === 0)
ok('in words', T.until(T.charging(c(steady(40, 50, 240)), .45, [], 80), 80) === '80 % in \u2248 2 h 00' && T.until({}, 80) === undefined && T.until({minutes: .2, now: 79, least: true}, 80) === '80 % in \u2265 1 min', T.until(T.charging(c(steady(40, 50, 240)), .45, [], 80), 80))
ok('a full battery that still charges a little', T.until(T.charging(c(steady(95, 100, 240), 9000), .45, [], 100), 100) === 'Full')
ok('only the five newest like it count', T.charging(c(part), .45, [1.2, 1.2, 1.2, 1.2, 1.2, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5].map(x => ({steps: fast(x)})), 80).minutes === T.charging(c(part), .45, [1.2, 1.2, 1.2, 1.2, 1.2].map(x => ({steps: fast(x)})), 80).minutes)
near('kWh of one %', T.onePercent([drive(28, 12, {from: 'power', used: 20, back: 2, byengine: 0})], .4), .5, .001)
near('kWh of one %: worked out ones count, the bars do not', T.onePercent([drive(28, 12, {from: 'counter', used: 20, back: 2, byengine: 0}), drive(27, 12, {from: 'bars', used: 90, back: 2, byengine: 0})], .4), .5, .001)
{
    const big = n => Array.from({length: n}, () => drive(28, 12, {from: 'counter', used: 20, back: 2, byengine: 0}))
    ok('a full battery: not known before one was driven', T.holds(big(2)) === undefined && T.holds([]) === undefined); near('a full battery, about', T.holds(big(3)), 50, 1e-9)
    ok('a full battery: the page of the months and the page of charging say the same', T.holdsNow(big(3)) === (T.months(big(3)).slice(-1)[0] || {kwh: T.holds(big(3))}).kwh && T.holdsNow([]) === undefined)
}
near('too little to know', T.onePercent([drive(28, 4, {from: 'power', used: 6, back: 0})], .5), .5, 0)

r = T.sinceLast([drive(27, 13)], {soc: 82, drive: {moved: 0}}, new Date(2026, 11, 28, 7, 12))
ok('since last night', r.was === 41 && r.plus === 41 && r.night, r)
ok('not at noon, not while driving', !T.sinceLast([drive(27, 13)], {soc: 82}, now).night && T.sinceLast([drive(27, 13)], {soc: 82, drive: {moved: 1}}, now) === undefined)
ok('since the last drive, in words', JSON.stringify([{was: 46, plus: 36, night: true}, {was: 46, plus: -2, night: false}, {was: 46, plus: 0, night: false}, undefined, {}].map(T.sinceText)) === JSON.stringify(['+36 % since last night, when it was 46 %', '\u22122 % since the last drive, when it was 46 %', 'Nothing charged since the last drive, when it was 46 %', '', '']))
// ---- how fast it can be charged (Charge.js): against what owners have measured with this battery
const C = load('Charge.js', {T: T}), all = (n, f) => Array.from({length: n}, (_, i) => f(i))
near('warm: about 100 kW at the most', Math.max(...all(101, i => C.power(i, 25))), 99, 0.5)
near('4 degrees, 27 %', C.power(27, 4), 45, 6); near('18 degrees, 52 %', C.power(52, 18), 38, 4); near('18 degrees, 74 %', C.power(74, 18), 20, 3)
ok('warmer is never slower', all(101, s => all(60, t => C.power(s, t - 25) <= C.power(s, t - 24) + 1e-9).every(x => x)).every(x => x))
ok('fuller is never faster, from 16 % on', all(80, t => all(84, s => C.power(s + 17, t - 30) <= C.power(s + 16, t - 30) + 1e-9).every(x => x)).every(x => x))
ok('always something, also outside of the table', [[-3, -60], [0, -40], [100, -40], [120, 90]].every(x => C.power(...x) > 0 && C.power(...x) < 100))
near('20 to 80 % with a warm battery', C.way(20, 80, 25, 20).minutes, 31, 2)
near('10 to 80 % at freezing: twice as long', C.way(10, 80, 0, 0).minutes / C.way(10, 80, 25, 20).minutes, 2.1, 0.25)
near('at home', C.way(30, 80, 10, 10, C.HOME).minutes, 60 * 23 / 6.6, 1)
r = C.way(20, 80, 5, 0)
ok('it gets warmer on the way, but not hot', r.temp > 12 && r.temp < 25 && r.points.length === 60 && r.points[0][0] === 20 && r.points[59][0] === 79, r.temp)
ok('a hot day: the car cools it', C.way(10, 80, 35, 35).temp < 40)
r = C.plan(62, 6, 1)
ok('62 %, 6 degrees', r.to === 80 && r.now > 15 && r.now < 28 && r.warm === 50 && r.fast < r.home && r.home < r.socket, r)
ok('from 78 % on: until it is full', C.plan(79, 6, 1).to === 100 && C.plan(77, 6, 1).to === 80)
ok('not known: nothing', C.plan(undefined, 6) === undefined && C.plan(50, undefined) === undefined && C.plan(100, 6) === undefined)
ok('without an outside temperature', Math.abs(C.plan(50, 10).fast - C.plan(50, 10, 10).fast) < 1e-9)
{   // at a cable: against the map of the battery
    const charge = (from, to, temp, air, most, times) => { let s = 0, steps = [[0, from]]; const w = C.way(from, to, temp, air, most); w.points.forEach(p => { s += 60 * 60 * C.KWH / (p[1] * (times || 1)); steps.push([Math.round(s), p[0] + 1]) }); return {on: 1, secs: Math.round(s), steps: steps, temp: w.temp} }
    const past = {one: C.KWH, charges: []}, at = (c, more) => C.charging(c, past, Object.assign({cell: c.temp, temp: 5}, more), 80)
    let c = charge(20, 50, 12, 5), p = at(c)
    near('a fast charger: minutes until 80 %', p.minutes, C.way(50, 80, c.temp, 5).minutes, 1.5); ok('... and it does not say "at least" any more', p.least === false && p.most === undefined && Math.abs(p.times - 1) < 0.05, p)
    c = charge(20, 50, 12, 5, undefined, 1.3); p = at(c)
    near('a battery that takes more than thought: so much faster', p.minutes, C.way(50, 80, c.temp, 5).minutes / 1.3, 1.5); near('... and it says how much', p.times, 1.3, 0.05)
    c = charge(20, 50, 25, 5, 22); p = at(c)
    near('a charger with 22 kW: it is the limit', p.minutes, C.way(50, 80, c.temp, 5, 22).minutes, 1.5); near('... and it says so', p.most, 22, 0.5)
    c = charge(20, 50, 12, 5, 6.6); p = at(c)
    near('at home', p.minutes, 60 * 30 * C.KWH / 6.6, 2); near('... the wallbox is the limit', p.most, 6.6, 0.1)
    p = C.charging(charge(20, 50, 12, 5), past, {}, 80); ok('nobody knows how warm the battery is: at least so long, as before', p.least === true && p.most === undefined, p)
    c = charge(20, 50, 12, 5); near('the next % is late: that much less', at(Object.assign({}, c, {secs: c.secs + 20})).minutes, at(c).minutes - 1 / 3, 0.4)
    p = C.charging({on: 1, secs: 5, steps: [[0, 50]]}, past, {cell: 5}, 80); ok('just begun: nothing', p.kw === undefined && p.minutes === undefined, p)
    p = C.charging({on: 0, secs: 900, steps: c.steps}, past, {cell: 5}, 80); ok('ended: nothing', p.minutes === undefined, p)
}
r = C.measured([[0, 30]].concat(all(20, i => [12 + 33.12 * i, 31 + i])))          // 1 % in 33.12 s: 50 kW
ok('the measured curve: the first % does not count', r.length === 19 && r.every(x => Math.abs(x[1] - 50) < 0.01) && r[0][0] === 31.5, r.slice(0, 3))
ok('nothing measured yet', C.measured([[0, 30]]).length === 0 && C.measured([]).length === 0 && C.measured([[0, 30], [9, 31]]).length === 0)
ok('two % in the same second', C.measured([[0, 30], [9, 31], [9, 32], [100, 33]]).every(x => isFinite(x[1])))
// ---- the ways that are driven again and again
{
    const way = (day_, h, m, km, per, more) => ({start: Date.UTC(2026, 11, day_, h, m) / 1000, zone: 0, secs: 1320, km, used: km * per / 100, back: 0, from: 'counter', sure: km, temp: 4, ...more})
    const work = [20, 19, 18, 17, 16, 15].flatMap(d => [way(d, 17, 40 - d, 13.1 + d % 2 / 10, 19), way(d, 8, d, 12.4 - d % 3 / 10, 17)]), some = [way(14, 11, 0, 31, 18), way(13, 15, 0, 5, 20), way(12, 8, 5, 25, 16)]
    let r = T.regular(work.concat(some))
    ok('there and back are two ways', r.length === 2 && r.every(w => w.n === 6) && r.map(w => Math.round(w.km)).sort().join() === '12,13', r.map(w => [w.km, w.minute, w.n]))
    const go = r.filter(w => w.minute < 720)[0]
    ok('when, and how far, on average', Math.abs(go.minute - 497.5) < 1 && Math.abs(go.km - 12.3) < .05 && T.clockText(go.minute) === '8:20' && T.clockText(1439) === '0:00' && T.clockText(547) === '9:05', go)
    ok('the newest first', go.list[0].start === work[1].start && go.list.length === 6)
    ok('less than four times, or all in two days: none', T.regular(work.slice(0, 6)).length === 0 && T.regular([1, 1, 1, 2, 2].map((d, i) => way(d, 8, 10 * i, 9, 17))).length === 0 && T.regular([]).length === 0)
    ok('around midnight', T.regular([4, 3, 2, 1].map((d, i) => way(d, i % 2 ? 23 : 0, i % 2 ? 50 : 10, 9, 17))).map(w => Math.round(w.minute) % 1440).join() === '0')
    ok('too short to be one', T.regular(Array.from({length: 9}, (_, i) => way(20 - i, 8, 0, 1.2, 17))).length === 0)
    ok('what is rare beside the others is chance', T.regular([...Array.from({length: 27}, (_, i) => way(27 - i, 8, 0, 12, 17)), ...[1, 2, 3, 4].map(d => way(d, 20, 0, 30, 17))]).length === 1)
    let u = T.usualOf(go)
    ok('as usual', T.compared(u) === 'As usual, against 5 drives as cold as that' && u.usual.secs === 1320 && u.points.length === 6, u)
    const cold = {...go, list: [way(21, 8, 0, 12.4, 23, {temp: -6, secs: 1680}), ...go.list, ...[1, 2, 3].map(d => way(d, 8, 0, 12.4, 20, {temp: -4}))]}
    u = T.usualOf(cold)
    ok('a cold morning against cold ones', Math.abs(u.usual.per - 20) < 1e-9 && u.usual.n === 3 && T.compared(u) === '15 % more than usual, 6 min longer, against 3 drives as cold as that', [u, T.compared(u)])
    u = T.usualOf({...go, list: [way(21, 8, 0, 12.4, 13, {temp: 25, secs: 1200}), ...go.list]})
    ok('nothing as warm as that: against all', !u.usual.near && T.compared(u) === '24 % less than usual, 2 min faster', T.compared(u))
    u = T.usualOf({...go, list: [way(21, 8, 0, 12.4, 13, {enginesecs: 300}), ...go.list]})
    ok('with the petrol engine: only the time', u.last.per === undefined && T.compared(u) === '' && u.points.length === 6, [u, T.compared(u)])
    ok('the last time without a figure: no white dot', u.white === -1 && T.usualOf(go).white === 5, u)
    ok('hardly anything usual, downhill: no percentage', T.compared({usual: {per: 0.35, secs: 1300}, last: {per: 18, secs: 1600}}) === '5 min longer', T.compared({usual: {per: 0.35, secs: 1300}, last: {per: 18, secs: 1600}}))
    ok('nothing known of the energy', T.compared(T.usualOf({...go, list: go.list.map(d => ({start: d.start, km: 12, secs: 1300}))})) === '')
}
// ---- the battery over the months
{
    const at = (key, day_) => Date.UTC(Number(key.slice(0, 4)), Number(key.slice(5)) - 1, day_, 7) / 1000
    const one = (key, day_, p, kwh, more) => ({start: at(key, day_), zone: 0, secs: 1500, km: 20, soc0: 80, soc1: 80 - p, used: kwh * 1.2, back: kwh * .2, from: 'counter', sure: 20, temp: 4, ...more})
    const month = (key, full, more) => Array.from({length: 8}, (_, i) => one(key, 3 * i + 1, 10, full / 10, more))
    let m = T.months([...month('2026-12', 38), ...month('2026-11', 40, {temp: 11})])
    ok('one for each month, the oldest first', m.map(x => x.key).join() === '2026-11,2026-12' && Math.abs(m[0].kwh - 40) < 1e-9 && Math.abs(m[1].kwh - 38) < 1e-9 && m[0].temp === 11 && m[1].pct === 80, m)
    ok('how unsure: more with fewer %', m[1].off > .02 * 38 && m[1].off < 1.2 && T.months(month('2026-12', 38).slice(0, 4))[0].off > m[1].off, m)
    ok('too little in a month: none', T.months(month('2026-12', 38).slice(0, 3)).length === 0 && T.months([]).length === 0)
    ok('what does not count: by bars, with petrol, a few %, a gain, no %', T.months([...month('2026-12', 38), one('2026-12', 2, 40, 1, {from: 'bars', barkm: 20}), one('2026-12', 2, 40, 1, {enginesecs: 5}), one('2026-12', 2, 4, 9), one('2026-12', 2, 30, -2), one('2026-12', 2, 30, 1, {soc0: undefined})])[0].kwh.toFixed(6) === '38.000000')
    ok('the clock of the place decides the month', T.months(month('2026-12', 38).map(d => ({...d, start: Date.UTC(2026, 10, 30, 23) / 1000, zone: 120})))[0].key === '2026-12')
    const years = T.months([...month('2025-12', 39), ...month('2026-06', 41), ...month('2026-12', 38)])
    for (const [name, day, gone] of [['with the new month still empty', 3, ['2026-12']], ['with two thin months', 28, ['2026-12', '2026-11']]]) {          // what Past.qml reads must reach back far enough
        const keys = []; for (let i = 0; i < 20; i++) { const d = new Date(2025, 4 + i, 1); keys.push(d.getFullYear() + '-' + F.two(d.getMonth() + 1)) }
        const full = keys.filter(k => !gone.includes(k)), read = F.lastMonths(full.map(k => k + ';8;160;30;4;0;0;160;9000;160;0;0').join('\n'), new Date(2026, 11, day)).slice(0, T.READ)
        const m = T.months([].concat(...read.filter(k => full.includes(k)).map(k => Array.from({length: 8}, (_, i) => ({start: Date.UTC(+k.slice(0, 4), +k.slice(5) - 1, i + 1, 7) / 1000, zone: 0, km: 20, soc0: 80, soc1: 70, used: 4.6, back: 0.8, from: 'counter', temp: 4})))))
        ok('a year before, ' + name, m[m.length - 1].key === full[full.length - 1] && !!T.yearBefore(m) && m.length <= 13, [read, m.map(x => x.key)]) }
    ok('a year before', T.yearBefore(years).key === '2025-12' && T.yearBefore(m) === undefined)
    for (const list of [[], m, years, m.slice(1), T.months(month('2026-12', 8.9))]) { const s = T.scaleOf(list), n = (s.to - s.from) / s.step
        ok('the scale holds every dot, in whole steps, and is not too narrow', list.every(x => x.kwh - x.off >= s.from && x.kwh + x.off <= s.to && (s.to - s.from) >= x.kwh / 5) && n >= 1 && n <= 7 && Math.abs(n - Math.round(n)) < 1e-9 && s.from >= 0, s) }
    ok('names', T.monthName('2026-12') === 'Dec' && T.monthName('2026-03', true) === 'March 2026')
}
// ---- how far on each kind of road (Reach.js)
{
    const R = load('Reach.js', {F, T}), test = (air, mean, stop) => R.wheels({air, stop: stop || 0}, 15) + 50 / mean
    near('measured in town: 14.0', test(45, 30, 5.94), 13.97, .1); near('at 90 km/h: 13.8', test(90, 90), 13.8, .1); near('at 110: 17.75', test(110, 110), 17.75, .6); near('at 130: 23.55', test(130, 130), 23.55, .1)
    const car = {810: 5469, 807: 2887, 20007: 149, 20008: 165}, none = R.habits([], .38), live = {soc: 36, temp: 1, climate: {full: 5.5, base: .4}}
    let x = R.look(live, car, none)
    ok('from the first minute on: five roads', x.roads.map(r => r.name).join() === 'City,B roads,Highway 100,Highway 110,Highway 120' && x.roads.every(r => r.on > 0 && r.on < r.off), x)
    ok('faster is less, and least and most are of them', x.roads[2].on > x.roads[3].on && x.roads[3].on > x.roads[4].on && x.from === x.roads[4].on && x.to === x.roads[1].off, x)
    near('at first as the car itself has counted its last long way: 16.5', x.per, 16.5, 1e-9)
    const drive = {moved: 1, km: 24.9, moving: 2134, secs: 2340, ready: 2340, gauge: 10.4, used: 4.93, back: 1, from: 'counter', sure: 24.9, avg: 15.8}, day29 = {...live, climate: {full: 6.5, base: .5}, drive}
    x = R.look(day29, car, none)
    near('29 December 2026: as far as the car said, 86 km', x.own, 86, 3); near('its heating, kW', x.heat, 1.04, .05); near('km with 1 %', x.one, x.own / 36, .02)
    const again = {...drive, avg: undefined, temp: 1, soc0: 47, soc1: 36}, some = R.habits(Array(6).fill(again), .38, day29.climate)
    ok('kWh in 1 %: learned, and near the 0.36 of these drives', some.one > .355 && some.one < .38 && none.one === .38, some.one)
    near('the consumption of the kept drives', some.usual, 100 * 3.93 / 24.9, 1e-6)
    const heavy = {...again, used: 6.4, soc1: 32}, light = {...again, used: 4.2}, f = list => R.style(list, day29.climate)
    ok('your own way of driving', f([]) === 1 && f([heavy]) > 1.05 && f([light]) < .95 && f(Array(9).fill({...again, used: 40})) === 1.4 && f([{...again, km: .5}, {km: 9}, {}, undefined]) === 1, [f([heavy]), f([light])])
    ok('whoever drives with a heavy foot gets less far on every road', R.look(day29, car, R.habits(Array(6).fill(heavy), .38, day29.climate)).roads.every((r, i) => r.on < x.roads[i].on))
    ok('drives without kWh, or with bars at their top, say nothing', R.onePercent([{km: 20, soc0: 50, soc1: 40}, {...again, from: 'bars', barkm: 24, full: [3, 0]}, {...again, soc1: 45}], .38) === .38)
    const y = R.year(day29, car, none, [-10, 0, 10, 20, 30]).map(s => s.km)
    ok('winter is less than summer, and great heat a little less again', y[0] < y[1] && y[1] < y[2] && y[2] < y[3] && y[4] < y[3] && y[4] > y[2], y)
    ok('a full battery', R.look(day29, car, none, 100).roads.every((r, i) => Math.abs(r.on - x.roads[i].on / .36) < 3))
    ok('nothing known: nothing', R.look({temp: 1}, car, none) === undefined && R.look(live, car, undefined) === undefined)
    x = R.look({soc: 50}, {}, none)
    ok('no temperature, no trips: still a number', x.own > 60 && x.own < 160 && x.roads.every(r => r.on > 60), x)
    ok('known from the last drive only', R.look({socabout: 36, temp: 1}, car, none).own > 0)
    // what speed costs
    {
        const seen = R.look(day29, car, none), full = R.look({soc: 100, temp: 15, climate: {base: .5}}, {}, none), s = R.speeds(seen)
        ok('the faster the shorter, and by more each time', s.length === 7 && s.every((x, i) => !i || x.km < s[i - 1].km) && s.map(x => x.minutes).join() === '86,75,67,60,55,50,46', s)
        near('the same as the range on that highway', s[4].km, seen.roads[3].on, 1); near('... at 120', s[5].km, seen.roads[4].on, 1)
        for (const [v, per] of [[90, 13.8], [110, 17.8], [130, 23.6]]) near(`as in the test at ${v} km/h, without heating, kWh/100 km`, 100 * full.kwh / R.steady({...full, rest: .5, style: 1}, v), per, .6)
        const keep = (list, was) => list.reduce((c, v) => { t++; return R.cruise(c, v, t) }, was)
        let t = 1000, c = keep(Array(15).fill(118))
        ok('not before twenty seconds', c.at === undefined, c)
        c = keep(Array(10).fill(118), c); ok('then in steps of ten', c.at === 120, c)
        c = keep(Array(40).fill(113), c); ok('a little slower: the text stays', c.at === 120, c)
        c = keep(Array(40).fill(101), c); ok('clearly slower: the new one', c.at === 100, c)
        c = keep([98, 90, 88, 95, 102], c); ok('behind a truck for a moment: it stays', c.at === 100, c)
        c = keep(Array(40).fill(70), c); ok('a country road: none', c.at === undefined, c)
        ok('in town, or not known: none', R.cruise(c, 50, t + 1) === undefined && R.cruise(c, undefined, t + 1) === undefined)
        ok('after a hole it begins anew', R.cruise({v: 120, since: 0, t: 100, at: 120}, 120, 200).at === undefined && R.cruise({v: 120, since: 90, t: 100, at: 120}, 120, 50).at === undefined)
        c = keep([...Array(200)].map((_, i) => i % 20 < 10 ? 62 : 100), undefined); ok('now 62, now 100: that is no kept speed', c.at === undefined, c)
        t += 100; let steps = new Set(); c = keep(Array(40).fill(80), undefined)
        for (const v of [...[...Array(13)].map((_, i) => 80 + 4 * i), ...Array(60).fill(130)]) { c = keep([v], c); steps.add(c.at) }
        ok('from 80 to 130: no speed in between is called kept', c.at === 130 && [...steps].every(x => x === undefined || x === 80 || x === 130), [...steps])
        c = keep([...Array(8).fill(112), ...Array(3).fill(130)], keep(Array(60).fill(110), undefined)); ok('one car overtaken: the text stays', c.at === 110, c)
        ok('the sentence says what the bars say', [...Array(81)].every((_, i) => [-10, -6, 0, 8, 20, 30].every(temp => { const x = R.look({soc: 20 + i, temp}, car, none), b = R.speeds(x); return b.slice(1).every((y, k) => { const l = R.slower(x, y.speed); return (l ? l.more : 0) === Math.max(0, b[k].km - y.km) }) })))
        const less = R.slower(seen, 120)
        ok('110 instead of 120', less.to === 110 && less.longer === 5 && less.more === s[4].km - s[5].km && R.slowerText(less) === `110 instead of 120 km/h: \u2248 ${less.more} km more`, less)
        ok('nothing to tell: no text', R.slower(seen, undefined) === undefined && R.slower(undefined, 120) === undefined && R.slower(R.look({soc: 1, temp: 1}, car, none), 90) === undefined && R.slowerText(undefined) === '')
    }
    ok('empty battery: 0', R.look({soc: 0, temp: 1}, car, none).own === 0 && R.look({soc: 0, temp: 1}, car, none).to === 0)
    for (const temp of [-40, -25, 0, 15, 25, 48]) for (const d of [undefined, {...drive, avg: 50}, {...drive, avg: 0.1, used: 1}, {moved: 1, km: 3, moving: 0, used: 0, back: 0, from: 'counter'}]) { const z = R.look({...day29, temp, drive: d}, car, some)
        ok(`always a number (${temp})`, [z.own, z.from, z.to, z.heat, z.one].every(n => isFinite(n) && n >= 0) && z.from <= z.to, z) }
}

// hills
const L = load('Land.js', {}), up = (more) => Object.assign({km: 10, highkm: 9.8, climb: 180, fall: 60, rise: 120, used: 2, back: 0.2, byengine: 0, from: 'counter', sure: 10}, more)
r = F.hill(up(), 1640)
near('the energy of 120 m', r.kwh, .536, .001); near('without the climb', r.flat, 18 - 5.36, .01)
ok('in words', F.hillText(r) === '180 m up \u00b7 60 m down' && F.flatText(r, up()) === '\u2248 12.6 on the flat, without the climb', [F.hillText(r), F.flatText(r, up())])
ok('downhill it would have been more', F.hill(up({rise: -120}), 1640).flat > 23)
ok('up and down again: nothing to say', F.flatText(F.hill(up({rise: 3}), 1640), up()) === '')
ok('the height for a part of the way only: nothing', F.hill(up({highkm: 8.9}), 1640) === undefined && F.hill(up({highkm: undefined}), 1640) === undefined && F.hill({}, 1640) === undefined)
ok('a car whose weight is not known: metres only', F.hill(up(), 0).flat === undefined && F.hill(up(), 0).up === 180)
ok('the petrol engine ran: no kWh on the flat', F.hill(up({starts: 1}), 1850).flat === undefined && F.hill(up({enginesecs: 9}), 1850).flat === undefined)
ok('more energy in the climb than used: nothing', F.hill(up({rise: 900}), 1640).flat === undefined)
const kept24 = '1766400000;600;500;10.00;2.0;0.2;0;0;0;10;0;0;80;76;5' + ';'.repeat(27) + '10.00;;;180;60;120;9.80;1,,5\n'
r = F.drives(kept24, true)[0]
ok('from the file', r.climb === 180 && r.fall === 60 && r.rise === 120 && r.highkm === 9.8 && JSON.stringify(r.high) === '[1,null,5]', r)
ok('a line of an older Garage', F.drives(kept24.replace(/;180;.*/, ''), true)[0].climb === undefined && F.drives(kept24.replace(/;180;.*/, ';;;;;'), true)[0].highkm === undefined)
const way = {list: [up({climb: 100, fall: 20}), up({climb: 120, fall: 30}), up({climb: 300, fall: 40, highkm: 2}), up({climb: 110, fall: 40})]}
ok('a way: the middle one', T.hillsOf(way) === '110 m up, 30 m down', T.hillsOf(way)); ok('a way without heights', T.hillsOf({list: [{km: 5}]}) === '')
r = L.road([0, 10, null, 30, 40, 100], 60, 330, 120)
ok('the road in pieces', r.length === 2 && r[0].length === 2 && r[1].length === 4 && r[1][3][0] === 1 && r[1][3][1] === 1 && r[0][0][1] === 0 && r[0][0][0] < r[0][1][0], r)
r = L.road([0, 1, 2, 1], 60, 240, 1); ok('a flat road stays flat', r[0].every(p => p[1] > .4 && p[1] < .6), r)
ok('too few heights: no line', L.road([0, 5], 60, 120, 5).length === 0 && L.road(undefined, 60, 9).length === 0 && L.road([null, null, null], 60, 180).length === 0)
for (const [name, kg] of [['508', 1850], ['e2008', 1640]]) ok('the weight of the ' + name, load('Car.js', {}).of({car: name}).mass === kg)
ok('another car has none, a sister has it', load('Car.js', {}).of({car: 'x', powertrain: 'petrol'}).mass === 0 && load('Car.js', {}).of({car: 'e208', powertrain: 'electric', like: 'e2008'}).mass === 1640)

// a month in review
const E = {both: false, fuelOnly: false, engine: false}, H = {both: true, fuelOnly: false, engine: true, fuel: 'Petrol'}, P = {both: false, fuelOnly: true, engine: true, fuel: 'Petrol'}
const m = (day, km, used, more) => Object.assign({start: Date.UTC(2026, 11, day, 10) / 1000, zone: 0, secs: 1800, km, used, back: 0, byengine: 0, litres: 0, ekm: km, from: 'counter', sure: km, enginesecs: 0, temp: 5}, more)
const nov = day => ({start: Date.UTC(2026, 10, day, 10) / 1000}), six = [m(28, 10, 1.5), m(26, 40, 8), m(20, 12, 2.4), m(20, 8, 1.2, {temp: 9}), m(3, 3, .3), m(1, 20, 4)]
const early = [2, 5, 9, 11, 25, 27, 29, 30].map(d => m(d, 10, 2, nov(d)))
r = T.review(six, early, 2026, 11, now, E)
ok('the days', r.days.length === 31 && r.days[19].km === 20 && r.days[1].km === 0 && r.on === 5 && r.first === 1, r.days)       // 1 December 2026: a Tuesday
ok('the same days of the month before', r.open === 28 && r.other.drives === 6 && r.other.km === 60, r.other)
near('as the page History has it', r.one.per, F.per100(F.sum(six)), 1e-9); near('the warmth by the way', r.one.temp, (5 * 85 + 9 * 8) / 93, 1e-9)
ok('the longest and the best', r.longest.km === 40 && r.best === six[0], [r.longest, r.best])
r = T.review(six, early, 2026, 11, new Date(2027, 0, 3), E); ok('a month that is over: all of the one before', r.open === 0 && r.other.drives === 8)
r = T.review(six.slice(0, 4), early, 2026, 11, now, E); ok('too few drives', !r.other && !r.best && !r.longest && r.one.km === 70)
r = T.review(six, early.slice(0, 3), 2026, 11, now, E); ok('too few before', !r.other && !!r.best)
r = T.review([], [], 2026, 11, now, E); ok('none', r.on === 0 && r.one.km === 0 && r.one.per === undefined)
const mixed = six.map((d, i) => i === 1 ? {...d, litres: 1.5, enginesecs: 900, ekm: 10, starts: 1, used: 1} : d)
r = T.review(mixed, [], 2026, 11, now, H); near('a hybrid: without its petrol drives', r.one.per, 100 * 9.4 / 53, 1e-9); ok('the day with petrol', r.days[25].petrol && !r.days[27].petrol && r.best !== mixed[1])
r = T.reviewRows(T.review(mixed, early, 2026, 11, now, H), H, [], ['12.00 lei', '9.00 lei'])
ok('the lines of a hybrid', JSON.stringify(r.map(x => x[0])) === '["Distance","Electric","kWh/100 km","Petrol","Outside","Cost, about"]' && r[3][1] === '1.5 l' && r[5][2] === '9.00 lei', r)
r = T.review(six.map(d => ({...d, used: undefined, back: undefined, litres: d.km * .06, from: undefined, enginesecs: 900})), [], 2026, 11, now, P)
ok('the lines of a petrol car', T.reviewRows(r, P, [], ['', '']).map(x => x.join(' ')).join('|') === 'Distance 93 km|Drives 6|l/100 km 6.0|Petrol 5.6 l|Outside 5 \u00b0C', T.reviewRows(r, P, [], ['', '']))

// since the last charge or refuelling (3.0)
const S = at(20, 8), mark = (kind, stop, start, more) => [kind, stop, stop + 3600, 1000, kind === 'fuel' ? 17 : 30, kind === 'fuel' ? 57 : 90,
    start, 4, 600, 500, 1.0, 0.2, 0.3, 40, 10, 5, 3, 4, 100, 200, 60, 20, 0.1].map((x, i) => i && more && more[i] !== undefined ? more[i] : x).join(';')
let ms = T.marks('# kind;\n' + mark('charge', S + 900, S) + '\n' + mark('fuel', S + 2000, S) + '\n' + mark('charge', S - 9000, S - 9900) + '\nrubbish\ncharge;1;2\nother;' + mark('charge', S, S).slice(7) + '\n' + mark('charge', S, S).replace(/;0\.1$/, ';') + '\n')
ok('the marks, newest first, rubbish is left out', ms.length === 3 && ms[0].kind === 'fuel' && ms[1].stop === S + 900 && ms[1].before === 30 && ms[1].after === 90 && ms[1].was.km === 4 && ms[1].was.byengine === 0.1, ms)
const kd = (start, km, used, more) => Object.assign({start, zone: 0, km, secs: 1800, moving: 1500, used, back: used * .1, byengine: 0, litres: 0, ekm: km, enginesecs: 0, gauge: 90, from: 'counter', soc0: 80, soc1: 70, climb: 100, fall: 80, highkm: km, coastm: 300, idle: 500, idleml: 100}, more)
const kept = [kd(S + 90000, 5, 1.0), kd(S + 50, 12, 3.0, {secs: 2000, moving: 1700}), kd(S - 40000, 20, 5)]
const live = {drive: {moved: 1, start: S + 200000, km: 2, secs: 300, moving: 250, used: .5, back: .05, from: 'counter', ekm: 2, gauge: 10, soc0: 60, soc1: 58}, odo: 1035, soc: 58}
let x = T.since('charge', ms, kept, live)
ok('charge: the open drive, the later one, and of the one at the stop the part after it', x.list.length === 3 && x.after === 90 && x.odo === 1000 && x.list[0].start === S + 200000 && x.list[2].start === S + 50, x.list.map(d => d.start - S))
near('... km of that one', x.list[2].km, 12 - 4, 1e-9); near('... its kWh', x.list[2].used, 3.0 - 1.0, 1e-9); near('... its time', x.list[2].moving, 1700 - 500, 1e-9)
ok('... no seconds with a known power for a part', x.list[2].ready === undefined)
let sum = T.sinceSum(x.list, {full: 3, base: .5})
near('together: km', sum.km, 2 + 5 + 8, 1e-9); near('together: from the battery (the one of the stop: 3.0 - 1.0 used, 0.3 - 0.2 won back)', F.net(sum), (.5 - .05) + (1.0 - .1) + (2.0 - .1), 1e-9)
near('together: hills', sum.climb, 100 + (100 - 10), 1e-9)
ok('the split is of the drives with a gauge: all three', sum.split && Math.abs(sum.split.km - 15) < 1e-9 && Math.abs(sum.split.all - F.net(sum)) < .001, sum.split)
near('climate: the gauge times what it means', sum.split.heat, 3 * (10 + 90 + 50) / 100, 1e-9)
const half = T.sinceSum([kd(S, 10, 2), kd(S, 10, 2, {gauge: undefined})], {full: 3, base: .5})
ok('a drive without a gauge is not in the split, only in the sum', half.km === 20 && half.split.km === 10, half.split)
ok('nothing learned about the climate: no split', T.sinceSum([kd(S, 10, 2)], undefined).split === undefined)
x = T.since('fuel', ms, kept, live)
ok('fuel: from its own mark, stop S+2000', x.list.length === 3 && x.when === S + 2000 + 3600 && x.after === 57)
ok('no mark of a kind: a refuelling is never guessed', T.since('fuel', ms.filter(m => m.kind === 'charge'), kept, live) === undefined)
ok('... a charge by the last rise between two drives', (() => { const r = T.since('charge', [], [kd(S + 100, 5, 1, {soc0: 90, soc1: 80}), kd(S, 5, 1, {soc0: 50, soc1: 46})], {}); return r && r.list.length === 1 && r.after === 90 && r.when === S + 100 })())
ok('... 2 % is none', T.since('charge', [], [kd(S + 100, 5, 1, {soc0: 48, soc1: 40}), kd(S, 5, 1, {soc0: 50, soc1: 46})], {}) === undefined)
ok('the drive that is under way counts from its first move only', T.since('charge', ms, [], {drive: {moved: 0, start: S + 200000, km: 0}}).list.length === 0)
const hy = T.sinceSum([kd(S, 10, 2, {enginesecs: 0, litres: 0}), kd(S, 20, 1, {enginesecs: 300, litres: .9, ekm: 8})])
near('a hybrid: the average only of the drives without the engine', hy.plain.per, 100 * (2 - .2) / 10, 1e-9); near('... electric share of all', F.electric(hy), 100 * 18 / 30, 1e-9)
ok('the cost since refuelling is the petrol alone', JSON.stringify(F.litreCost([kd(S, 10, 2, {litres: 1.5})], [{from: '2000-01-01', kwh: 1, litre: 8, lost: 10, money: 'lei'}])) === '{"lei":12}')
ok('a day with a drive without kWh says so in the month too', F.sum([F.sum([kd(S, 10, 2), kd(S, 1, 5, {broken: true})]), F.sum([kd(S, 10, 2)])]).nokwh === 1)
ok('... a broken drive is left out of the kWh and said', (() => { const s = T.sinceSum([kd(S, 10, 2), kd(S, 1, 5, {broken: true})], {full: 3, base: .5}); return s.nokwh === 1 && s.km === 11 && Math.abs(F.net(s) - 1.8) < 1e-9 && s.split.km === 10 })())
ok('the odometer says what is missing', T.missing({odo: 1000}, {km: 30}, {odo: 1043}) === '30 of 43 km' && T.missing({odo: 1000}, {km: 42}, {odo: 1043}) === '' && T.missing({odo: 1000}, {km: 0.2}, {odo: 1001}) === '' && T.missing({}, {km: 3}, {odo: 5}) === '', T.missing({odo: 1000}, {km: 30}, {odo: 1043}))

// the charges (3.0). The two real ones of the e-2008: 27 to 63 % over night (15 h 54 min parked) and 35 to 46 % (7 h 07 min); 1 % of its battery is 0.45 kWh; the drives around them are invented
const PCT = 0.45, night = at(29, 17), noon = at(29, 8), cm = (stop, parked, from, to) => mark('charge', stop, stop - 3000, {2: stop + parked, 4: from, 5: to})
const dr = (start, secs, soc0, soc1) => ({start, zone: 0, secs, km: 5, soc0, soc1})
const marked = T.marks(cm(night, 15 * 3600 + 54 * 60, 27, 63) + '\n' + cm(noon, 7 * 3600 + 7 * 60, 35, 46) + '\n' + mark('fuel', noon + 100, noon - 500))
let cl = T.chargeList(marked, [], [], PCT)
ok('the charges of the marks, the newest first, a refuelling is none', cl.length === 2 && cl[0].from === 27 && cl[0].to === 63 && cl[0].pct === 36 && cl[1].pct === 11 && cl[0].when === night && cl[0].parked === 57240, cl)
ok('... as written in the list', JSON.stringify(cl.map(T.chargeRow)) === JSON.stringify([['29 Dec', '27 \u2192 63 %', '+36 %', '\u2248 16.2 kWh', 'parked 15 h 54'], ['29 Dec', '35 \u2192 46 %', '+11 %', '\u2248 5.0 kWh', 'parked 7 h 07']]), cl.map(T.chargeRow))
ok('the size of the battery unknown: % only, no kWh, no speed', (() => { const r = T.chargeList(marked, [], [], undefined); return r[0].kwh === undefined && T.chargeRow(r[0])[3] === '' && T.chargeSums(r).kwh === undefined && T.chargeSums(r).pct === 47 })())
// at the cable, the screen awake
const wire = (start, secs, soc0, soc1) => ({start, secs, soc0, soc1, steps: []})
cl = T.chargeList(marked, [wire(night + 3600, 6 * 3600, 27, 63)], [], PCT)
ok('one charge in both files counts once, with its time and kW', cl.length === 2 && cl[0].secs === 6 * 3600 && Math.abs(cl[0].kw - 16.2 / 6) < 1e-9, cl)
ok('... as written', JSON.stringify(T.chargeRow(cl[0])) === JSON.stringify(['29 Dec', '27 \u2192 63 %', '+36 %', '\u2248 16.2 kWh', '6 h 00 \u00b7 \u2248 2.7 kW']), T.chargeRow(cl[0]))
cl = T.chargeList(marked, [wire(night + 3600, 3600, 27, 39)], [], PCT)
ok('half seen: still one charge, parked, and the speed of what was seen', cl.length === 2 && cl[0].secs === undefined && cl[0].part === 12 && cl[0].kw === undefined && T.chargeRow(cl[0])[4] === 'parked 15 h 54 \u00b7 \u2248 5.4 kW for 12 of 36 %', T.chargeRow(cl[0]))
ok('... 90 % of it is enough for the whole', T.chargeList(marked, [wire(night + 100, 3600, 27, 60)], [], PCT)[0].secs === 3600)
cl = T.chargeList(marked, [wire(night + 6 * 86400, 600, 80, 82)], [], PCT)
ok('a charge of 2 % without a mark counts by itself', cl.length === 3 && cl[0].pct === 2 && cl[0].secs === 600 && cl[0].parked === undefined && /^10 min . /.test(T.chargeRow(cl[0])[4]), cl)
ok('... a line that saw nothing come in is none', T.chargeList(marked, [wire(night + 6 * 86400, 600, 80, 80)], [], PCT).length === 2)
// before the first mark: from the drives
const rises = [dr(at(28, 20), 1800, 90, 70), dr(at(27, 9), 1800, 50, 40), dr(at(26, 9), 1800, 52, 50)]
cl = T.chargeList([], [], rises, PCT)
ok('no mark yet: the rises between drives, from stop to the next start', cl.length === 1 && cl[0].from === 40 && cl[0].to === 90 && cl[0].when === at(27, 9) + 1800 && cl[0].parked === at(28, 20) - at(27, 9) - 1800, cl)
ok('... 2 % is none', T.chargeList([], [], [dr(at(28, 20), 1800, 42, 35), dr(at(27, 9), 1800, 50, 40)], PCT).length === 0)
ok('... a drive after the first mark is not counted again', T.chargeList(marked, [], [dr(noon + 3600 * 40, 1800, 90, 60), dr(noon - 3600 * 5, 1800, 40, 27)], PCT).length === 2)
ok('... but before the first mark it is', T.chargeList(marked, [], [dr(noon - 3600, 1800, 46, 35), dr(noon - 3600 * 30, 1800, 80, 20)], PCT).length === 3)
// after the first mark: a charge that the recorder did not note is still found between the drives, unless the car stood only a moment
const miss = [dr(night + 3600 * 60, 1800, 80, 70), dr(night + 3600 * 50, 1800, 45, 40)]
cl = T.chargeList(marked, [], miss, PCT)
ok('a charge that no mark stands for, after the first mark', cl.length === 3 && cl[0].from === 40 && cl[0].to === 80 && cl[0].when === night + 3600 * 50 + 1800, cl)
ok('... not after a moment: the engine may have done that', T.chargeList(marked, [], [dr(night + 3600 * 50 + 2400, 1800, 80, 70), dr(night + 3600 * 50, 1800, 45, 40)], PCT).length === 2)
ok('... and a rise that a mark stands for is not counted again', T.chargeList(marked, [], [dr(night + 15 * 3600 + 54 * 60 - 60, 1800, 63, 55), dr(night - 3600, 1800, 40, 27)], PCT).length === 2)
const later = [dr(night + 3600 * 60, 1800, 80, 70), dr(night + 3600 * 50, 1800, 45, 40)]
x = T.since('charge', ms, later, {})
ok('since charge: a newer one that the recorder did not note', x && x.when === night + 3600 * 60 && x.after === 80 && x.list.length === 1, x)
// months and years
const nyc = Date.UTC(2026, 11, 31, 10) / 1000, jan = Date.UTC(2027, 0, 1, 8) / 1000
const many = T.chargeList(T.marks([cm(nyc - 86400 * 40, 3600, 20, 70), cm(nyc, 3600 * 5, 30, 50), cm(jan, 3600 * 3, 40, 80)].join('\n')), [], [], PCT)
ok('the months of a charge are those of its stop', JSON.stringify(many.map(c => T.monthOf_(c.when))) === JSON.stringify(['2027-01', '2026-12', '2026-11']), many.map(c => T.monthOf_(c.when)))
const sumsOf = k => T.chargeSums(many.filter(c => T.monthOf_(c.when).indexOf(k) === 0))
ok('... December', sumsOf('2026-12').n === 1 && sumsOf('2026-12').pct === 20 && Math.abs(sumsOf('2026-12').kwh - 9) < 1e-9)
ok('... the year 2026 does not hold the January of 2027', sumsOf('2026').n === 2 && sumsOf('2026').pct === 70)
ok('... an average speed only over the charges whose time is known', (() => { const r = T.chargeSums([{pct: 10, kwh: 4.5, secs: 3600, kw: 4.5}, {pct: 20, kwh: 9}]); return r.n === 2 && r.pct === 30 && Math.abs(r.kw - 4.5) < 1e-9 })())
ok('... no time known: no speed', T.chargeSums([{pct: 10, kwh: 4.5}]).kw === undefined)

console.log(checks + ' checks, ' + (bad ? bad + ' FAILED' : 'ALL PASSED')); process.exit(bad ? 1 : 0)
