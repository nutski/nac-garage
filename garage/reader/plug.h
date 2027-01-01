/*
 * plug.h - part of garaged: the kWh of the 508 (plug-in hybrid) from the first metre on, not only with every bar of five minutes.
 *
 * Without the petrol engine. Like the e-2008, the 508 has an average on its statistics page (904, 0.1 kWh/100 km) that begins with the ignition, after 350 m, and goes on second by
 * second. Average x way = what the battery has given for good: heating is in it, and what was won back is taken off (recorded drive of 26 December 2026: 13.5 km, 27.2 on the car's
 * page; laid against the needle it falls while the car is slowed down). The bars said 24.1 for the same drive, because they end at 50. So the car's average counts, and Garage shows the same number.
 *
 * With the petrol engine. What the average does then has not been recorded yet (24 December 2026: 50 "or more" all the way), so from the moment the engine first runs it is not used until the
 * ignition comes on anew. From there on the kWh are worked out second by second, and each bar of the car, as soon as it is closed, takes the place of what was worked out for its time.
 *
 * Worked out: the needle (0.32 kW per % in Electric, 0.45 above 100 %; 0.65 else: reports/508 - kW from the needle.md), 0.18 kWh for each km of range won back, and what heating and all the
 * rest take, which this car does not say: it begins with a value by the temperature outside, and the average corrects it every two minutes.
 *
 * A car that never sends it (or 0 from the first second on, which is an empty byte) keeps the way of 2.1: the bars alone. While it is sent without a number, the bars correct as they do after the engine ran.
 */
#define PER_WON 0.18                                             /* kWh in one km of range won, 508 */
static struct {
    int petrol, vouched; double since;                           /* the engine has run since the ignition came on; what is there from before that is better than a bar; second of this drive at which it did */
    double tail[2], then[2];                                     /* Wh worked out since the last bar: net, won back; how many it was when the present one came */
    double rest; int rested;                                     /* kW of heating and all the rest; learned from the average already */
    double mark, secs, sum;                                      /* the two minutes that are going on: what the average said at their beginning (-1 = none), how long, Wh of needle and won back */
} plug = {0, 0, 0, {0, 0}, {0, 0}, 0, 0, -1, 0, 0};

static int plugin(void) { return kind == HYBRID && !strcmp(like, "508") && !power_known() && plug_heard; }
static double plug_up(void) {                                    /* kW of the motor by the needle, engine off */
    double pct = known(F_NEEDLE) ? needle() : 0;
    if (pct <= 0) return 0;
    if (seen[F_MODE] && val[F_MODE] == 7) return pct <= 100 ? 0.32 * pct : 32 + 0.45 * (pct - 100);
    return fmin(81, 0.65 * pct);
}
static void plug_break(void) { plug.petrol = plug.vouched = 0; plug.tail[0] = plug.tail[1] = plug.then[0] = plug.then[1] = 0; plug.mark = -1; }        /* the ignition has come on anew */
static void plug_petrol(void) { if (!plug.petrol) { plug.petrol = 1; plug.since = d.secs; plug.vouched = d.sure_km > 0; } }
static void plug_resume(void) { plug.petrol |= go.engine; plug.since = d.secs; plug.vouched = 1; }        /* after a restart of the NAC: a bar that began before it says less than what is there already */
static void plug_step(double dt, double step) {
    double v = speed(), h = dt / 3.6;
    if (silent || switched || charging() || cable()) { plug.mark = -1; return; }
    int engine = engine_runs();
    double down = known(F_WON) && (v > 0 || engine) ? 2 * PER_WON * (double)val[F_WON] : 0, up = engine ? 0 : plug_up();
    if (!plug.rested) plug.rest = known(F_TEMP) ? fmin(4, 0.4 + 0.09 * fmax(0, 20 - ((double)val[F_TEMP] * 0.5 - 40))) : 0.8;
    if (engine) plug_petrol();
    double wh = (up + (engine ? 0 : plug.rest) - down) * h;      /* with the engine on it also heats, and drives what else there is */
    en.wh += wh; plug.tail[0] += wh; plug.tail[1] += down * h;
    d.back_wh += down * h;             /* by slowing down, and what the engine puts in: the car's bars have both in one */
    d.part_km += step; d.counted = 1;
    double is = counted();
    if (plug.petrol) is = -1;
    else if (is < 0 && en.looked && en.average == 500 && en.m - en.m0 >= 350) { double least = en.wh0 + 0.5 * (en.m - en.m0); taken_from(least); en.wh = fmax(en.wh, least); }        /* 50 "or more" */
    if (is >= 0) { en.wh = is; d.sure_km = d.sure_done + d.part_km; }
    d.net = energy_net();
    d.average = is >= 0 && !d.done && !d.from && !en.m0 ? en.average : 0;
    if (is < 0) { plug.mark = -1; return; }
    if (plug.mark < 0) { plug.mark = is; plug.secs = plug.sum = 0; return; }
    plug.sum += (up - down) * h;
    if ((plug.secs += dt) < 120) return;
    double kw = (is - plug.mark - plug.sum) * 3.6 / plug.secs;
    if (kw > 0.1 && kw < 8) { plug.rest += (plug.rested ? 0.25 : 0.6) * (kw - plug.rest); plug.rested = 1; }
    plug.mark = -1;
}
static void plug_bar(double at, double period, double km, int used, int back) {        /* the newest bar has closed at this second of the drive */
    if (plugin() && (plug.petrol || !en.average) && (!plug.vouched || plug.since <= at - period + 20) && km >= 0.1 && known(used) && val[used] < USED_TOP) {        /* one that began before the engine ran, or at its top, says less than what is there already */
        double won = known(back) && val[back] < BACK_TOP ? km * 10 * (double)val[back] : plug.then[1];
        en.wh += km * 10 * (double)val[used] - won - plug.then[0];
        d.back_wh += won - plug.then[1];
        d.sure_done += km; d.sure_km += km;
        d.net = energy_net();
    }
    for (int i = 0; i < 2; i++) { plug.tail[i] -= plug.then[i]; plug.then[i] = 0; }
    plug_due = 0;
}
