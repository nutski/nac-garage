/*
 * since.h - part of garaged: noticing that the car was charged or fuelled, for the page "Since". Nothing is asked of the car: the battery % and the fuel gauge are
 * compared around a stop.
 *
 *   DATA/since.txt   the last levels of battery and tank, the odometer, and the sums of the open drive at the last stop: written together with the open drive
 *   DATA/marks.csv   one line for each charge and refuelling that was noticed
 *
 * Why not charges.csv (moments.h): at the cable the NAC mostly sleeps, and both charges of the e-2008 on 29 and 30 December 2026 went unseen that way. The level before
 * and after a stop is always there. It counts only when it comes from the car itself, never a level worked out while the car has not said one yet (early.h).
 */
enum { STOOD = 20, STEADY = 30, MOST_MARKS = 2000, DROPPED_MARKS = 500 };        /* s standing before it is a stop; s the tank reads the same before it counts */
#define CHARGE_PCT 3               /* of the battery: less is not a charge worth noting */
#define TANK_PCT 6                 /* of the tank: the gauge moves a few % on a slope */
#define LATE_KM 8.0                /* the car says its levels minutes after it starts: so far it may have driven meanwhile */
#define GAUGE_KM 2.0               /* the gauge of the tank may rise only after a while of driving: no "nothing filled" before this */
#define MARK_HEAD "# kind;time of the stop;time of the next start;odometer km;level before;level after;start of the open drive;its km;seconds;moving;used kWh;back kWh;litres;heating and climate, % of the gauge x hours;metres up;down;km with a known height;electric km;engine seconds;m rolled without fuel;seconds standing with the engine on;ml then;from the engine kWh\n"

struct snap { double when, odo, start, km, secs, moving, used, back, litres, gauge, climb, fall, highkm, ekm, engine_s, coast, idle, idleml, byengine; int soc, tank; };
static struct {
    struct snap last, stop;        /* the car as it was last seen; as the stop that is being compared began */
    int have, bat, tank, engine;   /* have: last is filled; bat, tank: the comparison is open; engine: it has run since the stop, the ignition not off since */
    int before, drove, off_was;    /* the battery % said before the engine ran (-1: none); driven away with the comparison still open */
    int inside;                    /* the present standstill has been taken as a stop already */
    double still, tank_t;          /* since when it stands (-1 = it moves); since when the tank reads the same */
    int tank_seen;
} sn = {.before = -1, .still = -1, .tank_seen = -1, .last = {.odo = -1, .soc = -1, .tank = -1}, .stop = {.odo = -1, .soc = -1, .tank = -1}};

static int since_soc(void) { return !fuel_only() && known(F_SOC) ? (int)val[F_SOC] : -1; }
static int since_tank(void) { return kind != ELECTRIC && known(F_FUEL) ? (int)val[F_FUEL] : -1; }

static void since_now(struct snap *s) {                          /* what is open now; levels that are not said stay as they were */
    struct result r = results();
    int soc = since_soc(), tank = since_tank();
    s->when = wall();
    if (known(F_ODO)) s->odo = (double)val[F_ODO] / 10;
    if (soc >= 0) s->soc = soc;
    if (tank >= 0) s->tank = tank;
    s->start = d.secs > 0 ? wall() - d.secs - d.pause : 0;
    s->km = r.km; s->secs = d.secs; s->moving = d.moving; s->used = r.used; s->back = r.back; s->litres = r.litres; s->gauge = d.gauge_s / 3600;
    s->climb = d.climb; s->fall = d.fall; s->highkm = d.high_km; s->ekm = r.ekm; s->engine_s = d.engine_s;
    s->coast = d.coast_m; s->idle = d.idle_s; s->idleml = d.idle_ml;                  /* engine.h: petrol and diesel only */
    s->byengine = r.engine;
}
static void since_put(const struct snap *s) {                    /* the fields behind the level, the same in both files */
    put("%.0f;%.2f;%.0f;%.0f;%.3f;%.3f;%.3f;%.3f;%.0f;%.0f;%.2f;%.2f;%.0f;%.0f;%.0f;%.0f;%.3f", s->start, s->km, s->secs, s->moving, s->used, s->back, s->litres, s->gauge, s->climb, s->fall, s->highkm, s->ekm, s->engine_s,
        s->coast, s->idle, s->idleml, s->byengine);
}
static void since_save(void) {                                   /* with the open drive: no writing of its own */
    struct snap now = sn.stop;
    const struct snap *s = sn.bat || sn.tank ? &sn.stop : &sn.last;
    if (!record || (!sn.have && !sn.bat && !sn.tank)) return;
    if ((sn.bat || sn.tank) && sn.drove) { now = sn.last; now.soc = sn.stop.soc; now.tank = sn.stop.tank; s = &now; }   /* driven on: the levels are those of that stop still, the rest is as the car was last */
    len = 0;
    put("%.0f;%.1f;%d;%d;", s->when, s->odo, s->soc, s->tank);
    since_put(s);
    put("\n");
    write_file(data_dir, "since.txt", out, len, 1);
}
static void since_load(void) {                                   /* as the NAC starts: the levels of the last stop, to be compared with the first ones the car says */
    char line[400];
    struct snap s = {.odo = -1, .soc = -1, .tank = -1};
    FILE *f = fopen(path(data_dir, "since.txt"), "rb");
    if (!f) return;
    int n = fgets(line, sizeof line, f) && strchr(line, '\n') ? sscanf(line, "%lf;%lf;%d;%d;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf;%lf", &s.when, &s.odo, &s.soc, &s.tank,
                                                             &s.start, &s.km, &s.secs, &s.moving, &s.used, &s.back, &s.litres, &s.gauge, &s.climb, &s.fall, &s.highkm, &s.ekm, &s.engine_s, &s.coast, &s.idle, &s.idleml, &s.byengine) : 0;
    fclose(f);
    if (n != 21 || s.when < DATE || s.soc < -1 || s.soc > 100 || s.tank < -1 || s.tank > 100) return;      /* damaged: from the beginning */
    sn.last = sn.stop = s; sn.have = 1;
    sn.bat = s.soc >= 0 && !fuel_only();
    sn.tank = s.tank >= 0 && kind != ELECTRIC;
    sn.inside = 0; sn.engine = 0; sn.before = -1; sn.drove = 0;
}
static int mark_there(const char *kind_, double when) {          /* a power cut between the two files must not note a stop twice */
    char want[40], line[400];
    int found = 0;
    snprintf(want, sizeof want, "%s;%.0f;", kind_, when);
    FILE *f = fopen(path(data_dir, "marks.csv"), "rb");
    if (!f) return 0;
    while (fgets(line, sizeof line, f)) if (!strncmp(line, want, strlen(want))) found = 1;
    fclose(f);
    return found;
}
/* Over MOST_MARKS lines the oldest DROPPED_MARKS go. The file is written anew in one piece, or not at all: then nothing is added either. 1: there is room */
static int marks_room(void) {
    int lines = 0, c;
    FILE *f = fopen(path(data_dir, "marks.csv"), "rb");
    if (!f) return 1;
    while ((c = fgetc(f)) != EOF) lines += c == '\n';
    long size = ftell(f);
    if (lines <= MOST_MARKS || size <= 0) { fclose(f); return 1; }
    char *all = malloc(size + 1), *made = all ? malloc(size + sizeof MARK_HEAD) : 0;
    int ok = made && !fseek(f, 0, SEEK_SET) && (long)fread(all, 1, size, f) == size;
    fclose(f);
    if (ok) {
        all[size] = 0;
        char *p = all;
        int skip = lines - (MOST_MARKS - DROPPED_MARKS);         /* the header is one of them */
        while (skip-- > 0 && (p = strchr(p, '\n'))) p++;
        ok = p != NULL;
        if (ok) {
            size_t head = sizeof MARK_HEAD - 1, rest = strlen(p);
            memcpy(made, MARK_HEAD, head);
            memcpy(made + head, p, rest);
            ok = !write_file(data_dir, "marks.csv", made, (int)(head + rest), 1);
        }
    }
    free(made); free(all);
    return ok;
}
static void mark(const char *kind_, int before, int after) {
    const struct snap *s = &sn.stop;
    if (!record || epoch_closes() || s->when < DATE || mark_there(kind_, s->when) || !marks_room()) return;
    long end = lines_end("marks.csv");
    len = 0;
    if (!end) put("%s", MARK_HEAD);                              /* it has a "%" of its own */
    put("%s;%.0f;%.0f;%.1f;%d;%d;", kind_, s->when, wall(), s->odo, before, after);
    since_put(s);
    put("\n");
    append("marks.csv", end);                                    /* the whole line or nothing */
}
static void since_second(double t) {
    int soc = since_soc(), tank = since_tank();
    double v = speed();
    if (tank != sn.tank_seen) { sn.tank_seen = tank; sn.tank_t = t; }
    if (v == 0) { if (sn.still < 0) sn.still = t; } else { sn.still = -1; sn.inside = 0; }
    if (switched && !sn.off_was && sn.drove && (sn.bat || sn.tank)) {     /* parked anew, and no word of the levels on the way: they are as they were. A new stop */
        sn.bat = sn.tank = sn.drove = sn.inside = 0;           /* (sn.last is the car as it came to a halt) */
    }
    int woke = !switched && sn.off_was;                          /* in that second the engine speed may still be that of before */
    if (switched) sn.engine = 0;                                 /* what the engine did before counts for this stop no more */
    else if (sn.off_was) anew[F_SOC] = anew[F_FUEL] = 0;         /* what is heard from here on is of after */
    sn.off_was = switched;
    int stood = sn.still >= 0 && t - sn.still >= STOOD, open = sn.bat || sn.tank;
    if (open && !switched && !woke && engine_runs()) sn.engine = 1;
    if (!stood && (!open || !switched)) { since_now(&sn.last); sn.have = 1; }
    else if (!open && !sn.inside && sn.have) {                   /* a stop begins: what the car was like as it came to a halt */
        sn.stop = sn.last; sn.stop.when = wall() - (t - sn.still);
        sn.bat = sn.stop.soc >= 0 && !fuel_only(); sn.tank = sn.stop.tank >= 0 && kind != ELECTRIC;
        sn.inside = 1; sn.engine = 0; sn.before = -1; sn.drove = 0; anew[F_SOC] = anew[F_FUEL] = 0;
    }
    if (sn.bat && !sn.engine && soc >= 0 && (anew[F_SOC] || soc > sn.stop.soc)) sn.before = soc;       /* the engine of a hybrid charges too: what it was before it ran */
    if (v <= 3 || !(sn.bat || sn.tank) || wall() < DATE) return; /* compared as the car drives off: a charge while the NAC is awake gives one mark. Not while the clock is not set */
    sn.drove = 1;
    if (sn.bat && soc >= 0) {                                    /* the car says its level only when it changes: "no charge" only once it has said it again */
        int now = sn.engine ? sn.before : soc;
        if (now - sn.stop.soc >= CHARGE_PCT) { mark("charge", sn.stop.soc, now); sn.bat = 0; }
        else if (anew[F_SOC]) sn.bat = 0;
    }
    if (sn.tank && tank >= 0 && t - sn.tank_t >= STEADY) {
        if (tank - sn.stop.tank >= TANK_PCT) { mark("fuel", sn.stop.tank, tank); sn.tank = 0; }
        else if (anew[F_FUEL] && !(known(F_ODO) && sn.stop.odo >= 0 && (double)val[F_ODO] / 10 - sn.stop.odo < GAUGE_KM)) sn.tank = 0;
    }
    if (known(F_ODO) && sn.stop.odo >= 0 && (double)val[F_ODO] / 10 - sn.stop.odo > LATE_KM) {        /* too far to say what was filled where */
        if (sn.bat) sn.last.soc = -1;                            /* ... and the level of before must not be taken for that of a later stop */
        if (sn.tank) sn.last.tank = -1;
        sn.bat = sn.tank = 0;
    }
}
