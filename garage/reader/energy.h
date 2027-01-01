/*
 * energy.h - part of garaged: kW and kWh of the e-2008, which does not say the power of its battery. All of this is worked out, and the pages mark it so ("about").
 *
 * The car's own counter. The average on its statistics page (904, 0.1 kWh/100 km) and its wheel counter (20009, 0.1 m) both begin with the ignition. So
 *     average x way = what the battery has given since then,
 * with heating and lights in it, and without what was won back. That sum is the car's own. It says nothing during the first 350 m, and 50.0 means "at least".
 *
 * The needle. It shows the share of what the motor can give at this speed: 100 % are 50 kW and 200 % are 100 kW, and below 40 km/h as much less as the speed; below 0 one % is
 * 0.56 kW from 34 km/h on. Found on 28 December 2026 by laying it against the counter: 131 points of one drive of 1.9 km, mostly in Eco, 2 Wh off on average.
 *
 * Both together. The needle gives a power for every second, the counter keeps the sum right. Between two moments the counter has grown by
 *     motor x f - won back x g + everything that is always on x time + heating and climate, % of the car's gauge x time
 * and each piece of two minutes tells a little more about these factors (least squares; it begins with what that one drive has shown, and with how unsure that is). So the kW get
 * better with every drive, also for the drive modes that were not driven then. DATA/energy.txt keeps what was learned.
 *
 * So that Garage and the car's own energy page show the same number, a drive of this car is what that page takes for one: everything since the ignition came on. It ends when the
 * ignition comes on anew, or ten minutes after it went off, but not while the car stands with it on. When only the NAC was started anew, the drive goes on, and the odometer tells
 * how far the counters have run meanwhile.
 */
enum { PARTS = 6 };                                              /* the motor in Eco, in Normal, in Sport; won back; always on, kW; heating and climate, kW for 1 % of the gauge */
static const double FIRST[PARTS] = {1, 1, 1, 1, 0.40, 0.055}, LOOSE[PARTS] = {0.05, 0.2, 0.2, 0.1, 0.2, 0.025};           /* LOOSE: how unsure (one standard deviation) */
static const double LEAST[PARTS] = {0.6, 0.5, 0.5, 0.6, 0.1, 0.02}, HIGHEST[PARTS] = {1.6, 2, 2, 1.6, 2, 0.12};           /* nothing outside of this is believed */
#define PIECE 120                                                /* s */
#define FULL_KWH 46.0                                            /* what can be used of its 50 kWh */
#define PER_KM 0.16                                              /* kWh in one km of range won, as this car counts it (the same drive) */
static struct { double a[PARTS][PARTS], b[PARTS], x[PARTS], off[PARTS]; int n, changed; } fit;
static struct {                                                  /* since the ignition came on */
    int wheel, sure, average;                                    /* the wheel counter as it came, -1 = not seen; sure: 1 = the way is known from its first metre, -1 = still to be judged; the average, 0 = none for this ignition */
    double m, wh;                                                /* metres; Wh that the battery has given, by the best that is known */
    double m0, wh0;                                              /* both where the car's average began: 0, or where its owner has set it back */
    double down, kw;                                             /* now: kW won back, kW of the battery */
    double mark, secs, part[PARTS];                              /* the piece that is going on: what the counter said at its beginning (-1 = there is none), its length, Wh of each part with factor 1 */
    int looked, taken;                                           /* has this run looked in DATA/ignition.txt; taken: what the counters held when the drive began is in a saved drive already */
} en = {-1, 1, 0, 0, 0, 0, 0, 0, 0, -1, 0, {0}, 0, 0};

static double nac_up = -1;                                       /* tests: for how long the NAC has been running */
static double from_file(const char *name, double otherwise);
static int charging(void);
static int cable(void);
static int energy_car(void) { return kind == ELECTRIC && !strcmp(like, "e2008"); }
static int energy_on(void) { return energy_car() && !power_known() && (known(F_NEEDLE) || gauge() >= 0); }
static double counter(void) {                                    /* Wh since the ignition came on. -1: the car does not say it (yet) */
    double m = en.m - en.m0;
    return en.sure > 0 && en.average > 0 && en.average < 500 && m >= 350 ? en.wh0 + en.average * m / 1000 : -1;
}
static double energy_net(void) { return d.done + en.wh - d.from; }                        /* Wh of this drive */
static double energy_since(void) { return en.wh; }
static int plug_heard;                                           /* the car has sent an average: a number, or that there is none yet */
static int plugin(void);                                         /* plug.h: the 508 */
static void plug_step(double dt, double step);
static void plug_break(void);
static void plug_resume(void);

static void fit_solve(void) {                                    /* the factors, and how sure they are: the inverse of a small matrix, by Gauss and Jordan */
    double m[PARTS][2 * PARTS];
    for (int i = 0; i < PARTS; i++) for (int j = 0; j < 2 * PARTS; j++) m[i][j] = j < PARTS ? fit.a[i][j] + (i == j) / (LOOSE[i] * LOOSE[i]) : i == j - PARTS;
    for (int i = 0; i < PARTS; i++) {                            /* symmetric and positive: no row has to change its place */
        double p = m[i][i];
        for (int j = 0; j < 2 * PARTS; j++) m[i][j] /= p;
        for (int r = 0; r < PARTS; r++) if (r != i) { double f = m[r][i]; for (int j = 0; j < 2 * PARTS; j++) m[r][j] -= f * m[i][j]; }
    }
    for (int i = 0; i < PARTS; i++) {
        double x = 0;
        for (int j = 0; j < PARTS; j++) x += m[i][PARTS + j] * (fit.b[j] + FIRST[j] / (LOOSE[j] * LOOSE[j]));
        fit.x[i] = fmin(HIGHEST[i], fmax(LEAST[i], x));
        fit.off[i] = sqrt(m[i][PARTS + i]);
    }
}
static void learn(double wh) {                                   /* what the counter has grown by during this piece */
    double all = 0, is = 0, km = en.m / 1000;
    for (int i = 0; i < PARTS; i++) { is += fit.x[i] * en.part[i]; all += fabs(fit.x[i] * en.part[i]); }
    if (all < 20 || fabs(wh - is) > 0.6 * all + 60) return;      /* nothing happened, or something else did */
    double off = 2 * pow(0.29 * km, 2) + pow(0.04 * all, 2) + 9; /* one step of the average is as many Wh as the way has km; the needle is no exact instrument either */
    for (int i = 0; i < PARTS; i++) {
        fit.b[i] = 0.998 * fit.b[i] + en.part[i] * wh / off;     /* newer pieces count a little more */
        for (int j = 0; j < PARTS; j++) fit.a[i][j] = 0.998 * fit.a[i][j] + en.part[i] * en.part[j] / off;
    }
    fit.n++; fit.changed = 1;
    fit_solve();
}
/* A drive was saved while the ignition stayed on (another version was installed, recording was switched off): what the car's counters held then is in that line already.
 * DATA/ignition.txt keeps how far they were: the odometer (0.1 km), the metres since the ignition, where the car's average began (metres and Wh), and when. If the recorder
 * that starts within half an hour finds the counters gone on from there, the drive that begins here starts at what they say at that moment, not at 0. And they can be
 * believed again. Later than that the ignition has very likely been off: the wheel counter wraps every 6.5 km, and its place alone says too little then. */
#define NOTE_S 1800
static void ignition_note(double odo, double way, double way0, double wh0, int off, double when) {
    char line[100];
    if (off || way < 350 || odo < 0 || !(energy_car() || d.counted)) return;       /* d.counted: the 508's, also when this run has heard nothing of the car */
    write_file(data_dir, "ignition.txt", line, snprintf(line, sizeof line, "%.0f %.0f %.0f %.1f %.0f\n", odo, way, way0, wh0, when), 1);
}
static void taken_look(void) {                                   /* once in a run; with a note also the car's wheel counter and odometer are needed, so it is looked again until both are there */
    double odo = 0, way = 0, way0 = 0, wh0 = 0, when = 0;
    if (en.looked || !(energy_car() || plugin())) return;
    FILE *f = fopen(path(data_dir, "ignition.txt"), "rb");
    int n = f ? fscanf(f, "%lf %lf %lf %lf %lf", &odo, &way, &way0, &wh0, &when) : 0;
    if (f) fclose(f);
    if (n != 5 || way < 350 || odo < 0 || way0 < 0 || way0 > way || fabs(wall() - when) > NOTE_S) { en.looked = 1; return; }       /* no note, a damaged one, or an old one */
    if (en.wheel < 0 || !known(F_ODO)) { if (d.secs > 10) en.looked = 1; return; }       /* a car without an odometer: not to be judged */
    en.looked = 1;
    double there = way + ((double)val[F_ODO] - odo) * 100, m = en.wheel / 10.0;
    m += 6553.6 * fmax(0, round((there - m) / 6553.6));
    en.taken = there >= way - 100 && fabs(m - there) <= 300;     /* not so if the ignition was off in between: the counters began at 0 again */
    if (en.taken) { en.m = m; en.m0 = way0; en.wh0 = wh0; en.sure = 1; }       /* the way since the ignition is known again, also right after the NAC started */
}
static void taken_from(double is) {                              /* the counters speak for the first time: the drive begins at what they held then, and keeps what it has counted itself */
    if (!en.taken) return;
    d.from = is - (en.wh - d.from);
    en.taken = 0;
}
static double counted(void) {                                    /* counter(), once it is known from where this drive's share of it begins */
    taken_look();
    double is = counter();
    if (!en.looked) return -1;
    if (is >= 0) taken_from(is);
    return is;
}
static void energy_break(void) {                                 /* the ignition has come on anew: its counters begin at 0. The drive ends (second() in garaged.c); if it cannot be kept, it goes on with this */
    d.done = d.moved ? energy_net() : 0;                         /* not a drive yet: it begins with this ignition */
    d.from = en.m = en.m0 = en.wh = en.wh0 = 0;
    d.sure_done = d.sure_km; d.part_km = 0; d.ign_km = d.km;
    plug_break();
    en.mark = -1; en.average = 0;                                /* d.average stays: the line of this drive is made with it */
    en.looked = 1; en.taken = 0;                                 /* nothing of a new ignition has been saved yet */
}
static int energy_unmoved(void) {                                /* not a metre since the ignition came on: its counters are at 0 and tell nothing when it comes on anew. 1: begun again here too */
    if (!(energy_car() || plugin()) || en.m >= 5) return 0;
    energy_break();
    return 1;
}
static void energy_resume(void) {                                /* the drive goes on after a restart of the NAC: how far the car's counters are by now. The wheel counter wraps, the odometer (0.1 km) does not */
    if (!go.on) { taken_look(); return; }
    if (en.wheel < 0 || !known(F_ODO)) return;
    double there = go.m + ((double)val[F_ODO] - go.odo) * 100, m = en.wheel / 10.0;
    m += 6553.6 * fmax(0, round((there - m) / 6553.6));
    go.on = 0; en.looked = 1;
    if (fabs(m - there) > 300 || m < go.m - 1) { renewed = energy_car(); return; }          /* the ignition was off in between after all: for the 508 a short stop */
    d.done = go.done; d.from = go.from; d.sure_done = go.sure; d.part_km = go.part + (m - go.m) / 1000; d.ign_km = go.ign_km;
    plug_resume();
    en.wh += go.wh; en.m = m; en.m0 = go.m0; en.wh0 = go.wh0; en.sure = 1; en.mark = -1;
}
static void energy_average(int is) {                             /* the average came: 511 = none, for the first 350 m or because it was set back */
    if (is) plug_heard = 1;
    if (is <= 500) en.average = is;                              /* 500: or more */
    else if (is == 511 && en.average) { en.average = 0; en.m0 = en.m; en.wh0 = en.wh; en.mark = -1; }
}
static void energy_wheel(int is) {                               /* the wheel counter came: it wraps after 6.5 km, and begins at 0 with the ignition */
    int step = en.wheel < 0 ? 0 : (is - en.wheel) & 65535;
    if (en.wheel < 0) {
        en.m = is / 10.0;
        if (en.sure < 0) en.sure = en.m <= 30 * (nac_up >= 0 ? nac_up : from_file("/proc/uptime", 0));         /* the NAC was started on the way: it may have wrapped already */
    } else if (step <= 3000 && (is > en.wheel || speed() > 0)) en.m += step / 10.0;        /* 300 m: more is no step between two messages */
    else { energy_break(); en.m = is / 10.0; en.sure = is <= 3000; renewed = en.sure && energy_on(); if (!renewed) d.average = 0; }         /* a jump to somewhere else is a hole in what was heard: the drive goes on, by the needle alone */
    en.wheel = is;
    energy_resume();
}
static void energy_step(struct column *c, double dt, double step) {        /* dt seconds passed with the values as they were */
    if (plugin()) { plug_step(dt, step); return; }
    double pct = known(F_NEEDLE) ? needle() : 0, v = speed(), h = dt / 3.6, one[PARTS] = {0};         /* h: from kW to Wh */
    int mode = !seen[F_MODE] || val[F_MODE] == 3 ? 0 : val[F_MODE] == 1 ? 2 : 1, u = using_sign();
    en.down = en.kw = 0;
    if (renewed) { en.mark = -1; return; }                       /* these seconds belong to the next drive */
    if (!energy_on() || silent || switched || charging() || cable()) { en.mark = -1; return; }         /* at a cable the battery gives nothing */
    if (pct > 0) one[mode] = 0.50 * pct * fmin(1, v / 40); else one[3] = 0.56 * pct * fmin(1, v / 34);
    one[4] = 1; one[5] = fmax(0, gauge());
    for (int i = 0; i < PARTS; i++) en.kw += fit.x[i] * one[i];
    en.down = -fit.x[3] * one[3];
    en.wh += en.kw * h; d.back_wh += en.down * h;
    c->e[u] += (float)((en.kw + en.down) * h); c->e[1 - u] += (float)(en.down * h);
    if (v > 0) { d.high = fmax(d.high, en.kw); d.low = fmin(d.low, en.kw); }
    d.part_km += step;
    double is = counted();
    if (is >= 0) { en.wh = is; d.sure_km = d.sure_done + d.part_km; }
    d.net = energy_net();
    d.average = is >= 0 && !d.done && !d.from && !en.m0 ? en.average : 0;
    if (is < 0) { en.mark = -1; return; }
    if (en.mark < 0) { en.mark = is; en.secs = 0; memset(en.part, 0, sizeof en.part); return; }
    for (int i = 0; i < PARTS; i++) en.part[i] += one[i] * h;
    if ((en.secs += dt) < PIECE) return;
    learn(is - en.mark);
    en.mark = -1;
}

static void energy_save(void) {
    if (!fit.changed) return;
    len = 0;
    put("# what energy.h has learned, from %d pieces of two minutes:", fit.n);
    for (int i = 0; i < PARTS; i++) put(" %.3f+-%.3f", fit.x[i], fit.off[i]);
    put("\n%d\n", fit.n);
    for (int i = 0; i < PARTS; i++) { for (int j = 0; j < PARTS; j++) put("%.9g ", fit.a[i][j]); put("%.9g\n", fit.b[i]); }
    if (!write_file(data_dir, "energy.txt", out, len, 1)) fit.changed = 0;
}
static void energy_load(void) {
    char head[400];
    double x[PARTS * (PARTS + 1)];
    int n = 0, k = 0;
    FILE *f = fopen(path(data_dir, "energy.txt"), "rb");
    if (f && fgets(head, sizeof head, f) && fscanf(f, "%d", &n) == 1) while (k < PARTS * (PARTS + 1) && fscanf(f, "%lf", x + k) == 1) k++;
    if (f) fclose(f);
    memset(&fit, 0, sizeof fit);
    int good = k == PARTS * (PARTS + 1) && n > 0;
    for (int i = 0; i < PARTS && good; i++) {
        for (int j = 0; j < PARTS; j++) { fit.a[i][j] = x[i * (PARTS + 1) + j]; good = good && isfinite(fit.a[i][j]) && fabs(fit.a[i][j] - x[j * (PARTS + 1) + i]) <= 1e-6 * (1 + fabs(fit.a[i][j])); }
        fit.b[i] = x[i * (PARTS + 1) + PARTS];
        good = good && fit.a[i][i] >= 0 && isfinite(fit.b[i]);
    }
    if (!good) { memset(fit.a, 0, sizeof fit.a); memset(fit.b, 0, sizeof fit.b); n = 0; }      /* damaged: from the beginning */
    fit.n = n;
    fit_solve();
    for (int i = 0; i < PARTS; i++) if (!isfinite(fit.x[i]) || !isfinite(fit.off[i])) { memset(&fit, 0, sizeof fit); fit_solve(); break; }
}
