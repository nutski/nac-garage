/*
 * sport.h - part of garaged.c: times from standing, 80 to 120, a quarter and half a mile, and the force lengthwise.
 *
 * It works only while the page "Sport" is open (letter s in RUN/watch) and writes RUN/sport.json at most ten times a second.
 * Everything comes from one message of the car: speed in 0.01 km/h and the distance counter in 0.1 m. The moment between two
 * messages is worked out in a straight line. Nothing is estimated: what the car does not send is not in the file, the page
 * then shows "--". The best values stay in DATA/best.csv, written only when there is a better one, and never during a run.
 *
 * A run: the car stood for a second, then it moves (the start is worked back from the first two moving messages). It ends after
 * half a mile, at a standstill, 10 km/h below its highest speed, or when nothing came for a second. 80 to 120 also counts while
 * rolling: from the moment 80 is passed, unless the speed falls below 80 again.
 */
enum { T50, T100, T80120, MPH30, MPH60, MPH5070, QUARTER, HALF, TIMES };
static const char *const TIME[TIMES] = {"t50", "t100", "t80120", "mph30", "mph60", "mph5070", "q", "h"};
static const double METRES[TIMES] = {0, 0, 0, 0, 0, 0, 402.336, 804.672};
enum { S_WAIT, S_RUN, S_DONE };
#define BEST_HEAD "# what;seconds;km/h at the end of it;day\n"
#define GRAVITY 9.80665

struct times { double secs[TIMES], speed[TIMES]; };               /* -1: not there */
static struct {
    int state, broken, sure;       /* sure: the start is worked out */
    double t, v, m;                /* the last message: time (-1 = none), km/h, metres since the start (-1 = not known) */
    double stands;                 /* since when the car stands, -1 = it moves, or nobody knows */
    int counter;                   /* the distance counter while it stood, -1 = not seen */
    double start, from, t_first, v_first, top, still_counts;    /* from: the start cannot be earlier */
    double took, end_m;            /* the last real run: seconds (-1 = there was none), metres (-1 = not known) */
    double t80, t50mph;                    /* when 80 km/h was passed, -1 = not under way */
    struct times now, last, best;
    char day[TIMES][12];
    double past_t[12], past_v[12]; int past;                    /* the last messages, for the force */
    double g, highest, lowest;     /* highest: speeding up, lowest: braking, since the page was opened */
    int runs, better, fresh;       /* better: best values that are not on the flash yet; fresh: a message came since sport.json */
    long long stamp;               /* of best.csv */
} sp;

static void no_times(struct times *x) { for (int i = 0; i < TIMES; i++) x->secs[i] = x->speed[i] = -1; }

static void best_read(void) {
    char line[100], what[12], day[12];
    double secs, speed;
    FILE *f = fopen(path(data_dir, "best.csv"), "rb");
    no_times(&sp.best);
    sp.better = 0; sp.stamp = stamp_of(data_dir, "best.csv");
    while (f && fgets(line, sizeof line, f)) {
        if (sscanf(line, "%11[a-z0-9];%lf;%lf;%11[0-9-]", what, &secs, &speed, day) != 4 || secs <= 0) continue;
        for (int i = 0; i < TIMES; i++) if (!strcmp(what, TIME[i])) { sp.best.secs[i] = secs; sp.best.speed[i] = speed; strcpy(sp.day[i], day); }
    }
    if (f) fclose(f);
}
static void best_keep(void) {
    if (!sp.better || sp.state == S_RUN) return;
    len = 0;
    put("%s", BEST_HEAD);
    for (int i = 0; i < TIMES; i++) if (sp.best.secs[i] > 0) put("%s;%.2f;%.0f;%s\n", TIME[i], sp.best.secs[i], sp.best.speed[i], sp.day[i]);
    if (write_file(data_dir, "best.csv", out, len, 1)) data_ok = 0;
    sp.better = 0; sp.stamp = stamp_of(data_dir, "best.csv");
}
static void got(int what, double secs, double speed) {
    sp.now.secs[what] = secs; sp.now.speed[what] = speed;
    if (secs <= 0 || (sp.best.secs[what] > 0 && secs > sp.best.secs[what] - 0.005)) return;
    sp.best.secs[what] = secs; sp.best.speed[what] = speed; sp.better = 1;
    strftime(sp.day[what], sizeof sp.day[what], "%Y-%m-%d", here((time_t)wall()));
}

static void sport_open(double t) {                               /* the page was opened */
    int runs = sp.runs;
    struct times now = sp.now;
    memset(&sp, 0, sizeof sp);
    sp.t = sp.stands = sp.t50mph = sp.t80 = sp.m = sp.took = sp.end_m = -1; sp.counter = -1;
    sp.runs = runs; sp.now = now;                                  /* the last results of this start of the NAC are still there */
    if (!runs) no_times(&sp.now);
    sp.last = sp.now;
    best_read();
    if (known(F_SPEED)) {
        sp.t = t; sp.v = speed();
        if (sp.v == 0) { sp.stands = t; if (seen[F_METRES]) sp.counter = (int)val[F_METRES]; }
    }
}
static void run_ends(double t, int broken) {
    sp.state = S_DONE;
    if (sp.top < 20) { sp.now = sp.last; return; }                  /* only rolled on a little: the run before it is the interesting one */
    sp.broken = broken; sp.took = t - sp.start; sp.end_m = sp.m; sp.runs++;
}
static void sport_closed(double t) {
    if (sp.state == S_RUN) run_ends(t, 1);
    best_keep();
}

static double between(double x0, double x1, double x, double t0, double t1) { return x1 == x0 ? t1 : t0 + (x - x0) / (x1 - x0) * (t1 - t0); }

static void force(double t, double v) {                          /* speed change over the last 0.2 s or a little more, while the car moves */
    double before = sp.g;
    sp.g = 0;
    if (v == 0) { sp.past = 0; return; }                         /* the first and the last km/h are not measured well by any car */
    for (int k = sp.past - 1; k >= 0; k--) {
        double dt = t - sp.past_t[k];
        if (dt < 0.195) continue;
        if (dt <= 0.6) sp.g = (v - sp.past_v[k]) / dt / 3.6 / GRAVITY;
        break;
    }
    if (fabs(sp.g) > 1.5) sp.g = 0;                                /* no road car does that: a gap in the messages */
    if (fmin(sp.g, before) > sp.highest) sp.highest = fmin(sp.g, before);      /* twice in a row: one odd message is no peak */
    if (fmax(sp.g, before) < sp.lowest) sp.lowest = fmax(sp.g, before);
    if (sp.past && t - sp.past_t[sp.past - 1] < 0.04) return;     /* twelve of them must reach back over 0.2 s */
    if (sp.past == 12) { memmove(sp.past_t, sp.past_t + 1, 11 * sizeof *sp.past_t); memmove(sp.past_v, sp.past_v + 1, 11 * sizeof *sp.past_v); sp.past = 11; }
    sp.past_t[sp.past] = t; sp.past_v[sp.past++] = v;
}

static void sport_message(double t) {                            /* a message with the speed came */
    int counter = seen[F_METRES] ? (int)val[F_METRES] : -1;
    if (!known(F_SPEED)) { if (sp.state == S_RUN) run_ends(t, 1); sp.t = sp.stands = sp.t50mph = sp.t80 = -1; sp.past = 0; return; }
    double v = speed(), dt = sp.t < 0 ? 99 : t - sp.t, m = -1;
    if (dt < 0) dt = 99;
    force(t, v);
    if (sp.state == S_RUN && dt > 1) run_ends(sp.t, 1);
    if (sp.state == S_RUN && sp.counter >= 0 && counter >= 0) {
        m = ((counter - sp.counter) & 65535) * 0.1;
        if (m > sp.m + 0.05 || sp.still_counts < 0) sp.still_counts = t;
        else if (v > 10 && t - sp.still_counts > 1) sp.counter = -1, m = -1;      /* it moves, but the counter does not */
    }
    /* Independent imperial splits. Input speeds and stored trap speeds stay in km/h. */
    const double mph = 1.609344;
    if (v < 50 * mph || dt > 1) sp.t50mph = -1;
    if (dt <= 1 && sp.v < 50 * mph && v >= 50 * mph) sp.t50mph = between(sp.v, v, 50 * mph, sp.t, t);
    if (sp.t50mph >= 0 && sp.v < 70 * mph && v >= 70 * mph) {
        got(MPH5070, between(sp.v, v, 70 * mph, sp.t, t) - sp.t50mph, 70 * mph);
        sp.t50mph = -1;
    }
    /* 80 to 120, also while rolling */
    if (v < 80 || dt > 1) sp.t80 = -1;
    if (dt <= 1 && sp.v < 80 && v >= 80) sp.t80 = between(sp.v, v, 80, sp.t, t);
    if (sp.t80 >= 0 && sp.v < 120 && v >= 120) { got(T80120, between(sp.v, v, 120, sp.t, t) - sp.t80, 120); sp.t80 = -1; }
    if (v == 0) {
        if (sp.state == S_RUN) { sp.m = m; run_ends(t, 0); m = -1; }
        if (sp.stands < 0) sp.stands = t;
        sp.counter = counter;
    } else if (sp.stands >= 0) {                                  /* it moves off */
        int ready = t - sp.stands >= 1 && v < 15;                 /* faster in the first message: the real start was missed */
        sp.stands = -1;
        if (ready) {
            sp.last = sp.now; no_times(&sp.now);
            sp.state = S_RUN; sp.sure = 0;
            sp.from = sp.t - 0.3 > t - 1 ? sp.t - 0.3 : t - 1;     /* a sensor may still say 0 while the car creeps */
            sp.start = sp.t_first = t; sp.v_first = sp.top = v;
            sp.still_counts = -1;
            m = sp.counter >= 0 && counter >= 0 ? ((counter - sp.counter) & 65535) * 0.1 : -1;
        } else sp.state = S_WAIT;
    } else if (sp.state == S_RUN) {
        if (!sp.sure && t - sp.t_first >= 0.095) {                 /* the start, worked back in a straight line */
            sp.sure = 1;
            if (v > sp.v_first && t - sp.t_first <= 0.5) sp.start = sp.t_first - sp.v_first * (t - sp.t_first) / (v - sp.v_first);
            if (sp.start < sp.from) sp.start = sp.from;
        }
        if (v > sp.top) sp.top = v;
        if (sp.v < 50 && v >= 50 && sp.now.secs[T50] < 0) got(T50, between(sp.v, v, 50, sp.t, t) - sp.start, 50);
        if (sp.v < 100 && v >= 100 && sp.now.secs[T100] < 0) got(T100, between(sp.v, v, 100, sp.t, t) - sp.start, 100);
        for (int i = MPH30; i <= MPH60; i++) {
            double target = (i == MPH30 ? 30 : 60) * mph;
            if (sp.v < target && v >= target && sp.now.secs[i] < 0)
                got(i, between(sp.v, v, target, sp.t, t) - sp.start, target);
        }
        for (int i = QUARTER; i <= HALF; i++)
            if (sp.m >= 0 && m >= METRES[i] && sp.now.secs[i] < 0) {
                double at = between(sp.m, m, METRES[i], sp.t, t);
                got(i, at - sp.start, between(sp.t, t, at, sp.v, v));
            }
        sp.m = m;
        if (sp.now.secs[HALF] > 0 || v < sp.top - 10) run_ends(t, 0);
    }
    sp.t = t; sp.v = v; sp.m = m; sp.fresh = 1;
}
static void sport_second(double t, int on_line) {                /* once a second while the page is open */
    if (sp.state == S_RUN && t - sp.t > 1.5) run_ends(sp.t, 1);
    if (!on_line) sp.stands = -1;                                /* the car sleeps: not ready for a start */
    else if (sp.stands < 0 && sp.state != S_RUN && known(F_SPEED) && speed() == 0) { sp.stands = t; sp.counter = seen[F_METRES] ? (int)val[F_METRES] : -1; }
    if (!sp.better && stamp_of(data_dir, "best.csv") != sp.stamp) best_read();      /* deleted on the page */
    best_keep();
}

static void sport_times(const char *name, const struct times *x, int with_day) {
    put(",\"%s\":{", name);
    for (int i = 0, n = 0; i < TIMES; i++) {
        if (x->secs[i] <= 0) continue;
        put("%s\"%s\":[%.2f", n++ ? "," : "", TIME[i], x->secs[i]);
        if (i >= QUARTER) put(",%.0f", x->speed[i]);
        if (with_day) put(",\"%s\"", sp.day[i]);
        put("]");
    }
    put("}");
}
static void sport_file(double t, int on_line) {
    int ready = sp.stands >= 0 && t - sp.stands >= 1;
    double g = t - sp.t > 0.5 ? 0 : sp.g;                          /* nothing new: the speed did not change */
    len = 0;
    put("{\"t\":%.2f,\"on\":%d,\"state\":\"%s\"", t, on_line, sp.state == S_RUN ? "run" : ready ? "ready" : sp.state == S_DONE ? "done" : "wait");
    if (known(F_SPEED)) put(",\"speed\":%.1f,\"g\":%.2f,\"gmax\":%.2f,\"gmin\":%.2f", speed(), g, sp.highest, sp.lowest < 0 ? -sp.lowest : 0);
    if (sp.state == S_RUN) put(",\"secs\":%.2f", t > sp.start ? t - sp.start : 0);
    else if (sp.state == S_DONE && sp.took >= 0) put(",\"secs\":%.2f", sp.took);
    if ((sp.state == S_RUN ? sp.m : sp.end_m) >= 0) put(",\"m\":%.1f", sp.state == S_RUN ? sp.m : sp.end_m);
    if (sp.state == S_DONE && sp.broken) put(",\"broken\":1");
    put(",\"runs\":%d", sp.runs);
    cold_put();
    sport_times("run", &sp.now, 0);
    sport_times("best", &sp.best, 1);
    put("}\n");
    write_file(run_dir, "sport.json", out, len, 0);
    sp.fresh = 0;
}
