/*
 * garaged - Garage's reader. It only reads; nothing is ever sent to the car.
 *
 * The NAC's driver keeps a copy of everything its second processor passes on, made for Peugeot's own tracing program.
 * garaged reads those copies from /dev/vuc_spy, keeps the values Garage knows (fields.h, no VIN and no phone data), works
 * out one drive at a time and leaves small text files for Garage's pages:
 *
 *   RUN/live.json    what moves: drive power, speed, the numbers of this drive     } only while a Garage page is open:
 *   RUN/car.json     every value it knows, raw                                     } the open page touches RUN/watch every
 *   RUN/drive.json   this drive, one column a minute                               } few seconds, nothing is written otherwise
 *   RUN/near.json    its last quarter of an hour, one value a second (near.h)      }
 *   RUN/corner       "SOC KM DEGREES CHARGING KW DRIVEKM PER100" once a second, only while RUN/corner.ask is touched: for the corner over Android Auto (mod 29). ~ worked out, - not known
 *   RUN/sport.json   speed, times, force: only while the page "Sport" is open, then instead of live.json (sport.h)
 *   RUN/height       read, not written: a line every two seconds from garage-height, a program of its own (climb.h)
 *   RUN/motion       "SECONDS stands|moves|unknown", once a second while a page is open: helper.sh only changes a mod while the car stands
 *   RUN/remind       only while it counts: switched off with less in the battery than the owner's limit, and no cable in (moments.h)
 *   RUN/reader.json  once a minute: still alive, how many messages, what it costs, lowest and highest 12 V, load of the NAC
 *   DATA/drives-YYYY-MM.csv   finished drives, one line each
 *   DATA/months.csv           one line per month, worked out from the month's drives
 *   DATA/removed.txt          the newest month whose drives went because of data_cap_mb (the sums stay); gone again with no limit
 *   DATA/current.bin          the drive that is not finished yet, in case the power goes (at most every 5 minutes); held1.bin ... held4.bin: ended ones that
 *                             wait for room. One that is damaged or of another version is set aside as *.old, never read and never deleted here
 *   DATA/charges.csv          one line for each time at the cable (moments.h)
 *   DATA/best.csv             the best times of the page "Sport"
 *   DATA/climate.txt          what the car's gauge for heating and climate means in kW (climate.h)
 *   DATA/battery.txt          battery level and range that were last known together (early.h)
 *   DATA/energy.txt           what the e-2008's needle and gauge mean in kW, as far as it was learned (energy.h)
 *   DATA/cell.txt             about how warm its battery was the last time (cell.h)
 *
 * The first letter in RUN/watch says what the open page needs: l live.json, c also car.json, d also drive.json, b both of them, s sport.json,
 * x the page was closed just now. With "record=off" in DATA/settings.txt no drives are kept, and while no page is open the
 * device is closed: then nothing is read at all.
 *
 * Which drive is it? After a start the NAC's clock first shows the time of its last run, the right one comes later. So the car's own clock
 * (message 276, once a second) says how long the car stood, and a drive gets its date when it ends.
 *
 * garaged [-d DEVICE] [-r RUN-FOLDER] [-D DATA-FOLDER] [-c CONFIG] [-a PROGRAM THAT ASKS]
 * garaged --replay messages.txt | --raw copies.bin   a log instead of the car (tests): ends with the log. With -e EPOCH the
 *         clock comes from the log, with -k 1 it stops as if the power went: the drive stays open. With -s 1 the page "Sport" is open.
 *         With -h FILE the heights beside it.
 *         With -w 1 it waits for the car's clock, as in the car, and with -u SECONDS the NAC has run for so long. "-e 4000000000 --replay /dev/null" only closes the open drive (garage.sh).
 *
 * Not every car fills in every value. The 508 always sends 0 as its battery's power (24 December 2026): that value only counts when it
 * was something else for a good part of the drive. What is there instead: the needle of the cluster in %, the range won per hour, and the
 * car's own bars, one every five minutes (or as set on its page), from which the kWh of a drive come then. The e-2008 leaves it at 0 too; its kW and
 * kWh are worked out from the needle and from the car's own average (energy.h).
 *
 * Sums as in tools/nac-probe-kit/pc/drive.py (tested there and here with simulated drives, and with the first recorded drive of the 508).
 */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#ifndef _WIN32
#include <sys/file.h>
#include <sys/resource.h>
#include <sys/time.h>
#endif
#include "fields.h"

enum { COLUMNS = 600, TRACK = 2200, BARS = 6, MODES = 16, KEPT = 288 };      /* KEPT: the car's own bars of one drive, 24 hours of them */
#define VERSION 10
#define DATE 1735689600.0   /* 1 January 2025: a clock before that was never set */
#define CLOSE 4e9           /* -e with this: no clock at all, only close the open drive */
#define WARM 70             /* degrees: below this the engine counts as cold */
#define SETTLE 10.0         /* s: the parts of a new bar (used, won back, petrol) come in three messages, on the 508 within a second: so long they are waited for */
#define FUEL_JUMP 100       /* steps of the injection counter at once that are not believed before the next message */
#define ALIVE 5.0           /* s in which the battery's power is neither 0 nor at its end, before it is believed; and it must be so for a 20th of the way's time */
#define USED_TOP 50         /* kWh/100 km: the car's own bars end here, a higher value is not shown. Standing gives this too */
#define BACK_TOP 20
#define USED_BEFORE 1       /* "used" in the car's own bars is meant before recovery: otherwise the 508's battery would have to hold 12 to 18 kWh, and it holds 11.8.
                               One drive, 24 December 2026. 0 = after recovery. The bars themselves are kept as they came, so nothing is lost if this changes */

/* ---- settings ---- */
static const char *device = "/dev/vuc_spy", *run_dir = "/tmp/garage", *data_dir = "/opt/garage/data", *config = "/opt/garage/garage.conf";
enum { UNKNOWN, PETROL, HYBRID, ELECTRIC, DIESEL };
static const char *const KIND[] = {"unknown", "petrol", "hybrid", "electric", "diesel"};
static char car[24], said[12];     /* car= and powertrain= of garage.conf */
static char like[24];              /* like=508 or like=e2008: a car with the same battery and motor, so what was found out about that one counts here too. After powertrain(): the car itself, if it is one of these two; empty = none */
static int kind = UNKNOWN;         /* what drives this car; only powertrain() decides it */
static int rear_conf = 0;          /* rear=on: a second motor at the back */
static int sign_set = 0;           /* power_plus=using (1), charging (-1), auto (0) */
static double stand_min = 10;      /* a drive ends after standing this long */
static int cap_mb = 10;            /* data_cap_mb=: what the saved drives may take on the NAC, 0 = no limit */
static int record = 1;             /* DATA/settings.txt: keep the drives */
static int keeping = 1;            /* ... this one too */
static int data_ok = 1;            /* 0: no room or no folder, nothing is kept */
static int holding;                                              /* how many ended drives wait until there is room for their line */

/* ---- the values as they came ---- */
static unsigned long long val[FIELDS];
static unsigned char seen[FIELDS];
static unsigned char anew[FIELDS];                               /* heard since since.h last emptied it */
static short first_of[0x800];      /* message -> first field, or -1 */

static int known(int f) { return seen[f] && val[f] != FIELD[f].none1 && val[f] != FIELD[f].none2; }
static double num(int f, double otherwise) { return known(f) ? (double)val[f] : otherwise; }

/* ---- one drive ---- */
struct column { float e[2], g[2], ml, m, on, gauge, up, down, high; };          /* Wh by raw sign, of it with the engine charging; ml, metres, s; % x s: heating, needle above and below 0; high: metres above the start of the drive, plus FLAT (climb.h) */
struct bar { float km; short used, back, petrol, min; };        /* one of the car's own: kWh/100 km used and won back, petrol in 0.1 l/100 km, -1 = not known; its length in minutes */
struct drive {
    int size, version;             /* must stay first: a saved drive of another version is not taken over */
    unsigned sum;                  /* of the saved bytes: a damaged one neither */
    double wall, pause;            /* clock when saved, seconds the NAC was off in between; the drive's start is worked out back from the end */
    int car_min, share;            /* the car's own clock when saved, in minutes; electric % as the car counts. -1 = not known */
    double secs, moving, km;
    double e[2][4];                /* kWh by raw sign: engine off and moving / engine on and slowing / engine on / standing */
    double kw_s, edge_s, pull;     /* time with a known power, time at the end of its range, evidence for the sign */
    int kw_max, kw_min;
    double kw_alive;               /* s in which it was neither 0 nor at its end: see kw_real() */
    int needle_ok; double needle_max, needle_min;                /* % of drive power while the car moved */
    double won[2], gen_s;          /* km of range won back, as the car counts them: by slowing down, by the engine; s in which the engine did that */
    double wheel_km, wheel_at, odo_at;                           /* km by the wheel counter; the km by speed up to there; how many there were when the odometer was first seen */
    double engine_s, engine_km, engine_moving, cold_s, ml;
    int starts, stopped_cold, engine_was, top;                  /* top: warmest coolant of the present engine run, -99 = none */
    double odo0, odo1, soc0, soc1, temp_sum, temp_n;
    double mode_s[MODES], mode_km[MODES];
    double gauge_s, gauge_t;       /* heating and climate: % x seconds, and for how many seconds the % was known */
    double bar_km, bar_used, bar_back, shift_t, km_bar;         /* the car's own bars, counted by the way driven */
    int bars, odd, shift_ok, kept, full[2];                      /* full: bars at the top of their scale, used and won back: that sum is "at least" then */
    double net, done, from;                                      /* the e-2008's energy in Wh (energy.h): of this drive, of its earlier ignitions, how much it already was since the ignition when the drive began */
    double back_wh, high, low;                                   /* won back; highest and lowest kW */
    double way, way0, wh0;                                       /* ... where the car's counters stood when this was saved: metres since the ignition (0 = not known), and where its average began */
    int average, off;                                            /* its average, 0.1 kWh/100 km, if that is for this whole drive, else 0; the ignition was off when this was saved */
    double part_km, sure_done, sure_km;                          /* km since the ignition came on; km that the car's counter vouches for */
    int counted;                                                 /* the 508: net and back_wh are filled in (plug.h) */
    double ign_km; int ign_engine;                               /* the 508: how many km there were when the ignition came on; saved: the engine has run since then */
    double climb, fall, rise, high_km;                           /* metres up, down, and end above start; km for which that is known (climb.h) */
    float coast_m, idle_s, idle_ml, top_nm, top_kw;              /* engine.h */
    struct bar bar[KEPT];          /* every bar that closed during this drive, oldest first, also while the car stood */
    double col_s;                  /* length of a column, doubles when the row is full */
    int cols, moved;
    struct column col[COLUMNS];    /* must stay last: only the used ones are saved */
};
static struct drive d;
static struct { int on; double m, m0, wh0, wh, done, from, part, sure, odo, ign_km; int engine; } go;             /* energy.h: the counters of a drive that goes on after a restart of the NAC */
static int renewed;                                              /* ... and the ignition of the e-2008 has come on anew: for its own energy page that is a new drive, so it is one here too */
static float track[TRACK];         /* km every 10 s, to look back for the bars; not saved */
static double last_t = -1, v_was, still_since = -1, live_t = -1;
static double acc, acc_v, acc_t = -1;                             /* km/h a second, over at least half a second */
static double pending_t = -1, pending_km;
static double paused = -1;         /* since when the ignition is off */
static int switched;               /* the ignition is off */
static int seen_petrol, petrol_was, petrol_odd = -1, learned;    /* learned: sign of earlier drives. petrol_odd: a big step of the injection counter, not taken yet */
static int wheel_was = -1;                                      /* the wheel counter at the last step, -1 = not seen */
static double ml_t[64], ml_v[64]; static int ml_n;              /* petrol of the last seconds, for "petrol now" */

/* ---- small helpers ---- */
static char out[65536];
static int len;
static void put(const char *form, ...) {
    va_list a;
    va_start(a, form);
    int n = vsnprintf(out + len, sizeof out - len, form, a);
    va_end(a);
    if (n > 0) len += n < (int)sizeof out - len ? n : (int)sizeof out - len - 1;
}
static const char *path(const char *dir, const char *name) {
    static char p[4][400]; static int k;
    k = (k + 1) % 4;
    snprintf(p[k], sizeof p[k], "%s/%s", dir, name);
    return p[k];
}
static int replace(const char *from, const char *to) {
#ifdef _WIN32
    remove(to);
#endif
    return rename(from, to);
}
/* A page never sees half a file: written beside it, then moved over it. */
static int write_file(const char *dir, const char *name, const void *data, int size, int flash) {
    char temp[420];
    snprintf(temp, sizeof temp, "%s/%s.new", dir, name);
    int f = open(temp, O_WRONLY | O_CREAT | O_TRUNC
#ifdef _WIN32
                 | O_BINARY
#endif
                 , 0644);
    if (f < 0) return -1;
    int ok = write(f, data, size) == size;
#ifndef _WIN32
    if (flash) ok = fsync(f) == 0 && ok;
#endif
    if (close(f) || !ok) { remove(temp); return -1; }
    return replace(temp, path(dir, name));
}
static long long stamp_of(const char *dir, const char *name) {   /* when a file was written, 0 = there is none */
    struct stat st;
    if (stat(path(dir, name), &st)) return 0;
#ifdef _WIN32
    return (long long)st.st_mtime;
#else
    return (long long)st.st_mtim.tv_sec * 1000 + st.st_mtim.tv_nsec / 1000000;
#endif
}
static double wall_fixed = -1;                                  /* --replay: the clock comes from the log */
static double silent;                                           /* for how many seconds the car has said nothing: it sleeps, the drive does not get longer */
static double wall(void) { return wall_fixed >= 0 ? wall_fixed + last_t : (double)time(NULL) - silent; }
static int epoch_closes(void) { return wall_fixed >= CLOSE; }
static int car_min = -1;                                        /* the car's own clock (message 276, once a second), in minutes; -1 = not heard yet */
static void car_clock(const unsigned char *b) {
    int y = 2000 + (b[0] & 127), m = b[1] & 15, day = b[2] & 63, h = b[3] & 31, min = b[4] & 63;
    if (m < 1 || m > 12 || day < 1 || day > 31 || h > 23 || min > 59) return;
    if (m < 3) { y--; m += 12; }
    car_min = ((365 * y + y / 4 - y / 100 + y / 400 + (153 * m - 457) / 5 + day) * 24 + h) * 60 + min;
}

/* ---- which sign means "the battery gives" ---- */
static double raw_sum(int s) { return d.e[s][0] + d.e[s][1] + d.e[s][2] + d.e[s][3]; }
static int sign_evidence(void) {   /* 1: plus = using, -1: plus = charging, 0: no evidence in this drive */
    double drop = d.soc0 >= 0 ? d.soc0 - d.soc1 : 0, net = raw_sum(0) - raw_sum(1);
    if (fabs(drop) >= 3 && fabs(net) > 0.05) return (net > 0) == (drop > 0) ? 1 : -1;
    if (fabs(d.pull) > 400) return d.pull > 0 ? 1 : -1;
    return 0;
}
static int using_sign(void) {      /* index into e[]: 0 = raw plus is the using side */
    int s = sign_set ? sign_set : sign_evidence();
    if (!s) s = learned ? learned : 1;
    return s > 0 ? 0 : 1;
}

/* ---- the columns ---- */
static struct column *column(void);
static void burnt(int steps) {                                   /* of the injection counter, 0.08 ml each */
    double ml = steps * 0.08;
    d.ml += ml; column()->ml += (float)ml;
}
/* A diesel 508 sent damaged messages (30 December 2026): the counter jumped about 10 ml and went back with the next, which added 9 % to its litres. A real counter
   only goes forward, and not 8 ml from one message to the next: such a step waits for the next one. Does that go on from the jump, it was real; does it go on from
   before, the jump was a damaged message. */
static void petrol_counter(int now) {
    if (!seen_petrol) { seen_petrol = 1; petrol_was = now; petrol_odd = -1; return; }
    if (petrol_odd >= 0 && ((now - petrol_was) & 255) > FUEL_JUMP && ((now - petrol_odd) & 255) < 128) {
        burnt((petrol_odd - petrol_was) & 255); petrol_was = petrol_odd;
    }
    petrol_odd = -1;
    if (((now - petrol_was) & 255) > FUEL_JUMP) { petrol_odd = now; return; }
    burnt((now - petrol_was) & 255); petrol_was = now;
}
static struct column *column(void) {
    int k = (int)(d.secs / d.col_s);
    while (k >= COLUMNS) {                                       /* full: put two and two together */
        for (int i = 0; i < COLUMNS / 2; i++) {
            struct column a = d.col[2 * i], b = d.col[2 * i + 1];
            for (int s = 0; s < 2; s++) { a.e[s] += b.e[s]; a.g[s] += b.g[s]; }
            a.ml += b.ml; a.m += b.m; a.on += b.on; a.gauge += b.gauge; a.up += b.up; a.down += b.down; if (b.high > 0) a.high = b.high;
            d.col[i] = a;
        }
        memset(d.col + COLUMNS / 2, 0, sizeof(struct column) * (COLUMNS / 2));
        d.col_s *= 2; d.cols = COLUMNS / 2;
        k = (int)(d.secs / d.col_s);
    }
    if (k >= d.cols) d.cols = k + 1;
    return d.col + k;
}

static void stretch_new(void);
static void climb_new(void);
static void since_save(void);                                    /* since.h */
static double energy_since(void);
static void new_drive(void) {
    stretch_new(); climb_new();
    memset(&d, 0, sizeof d);
    d.size = sizeof d; d.version = VERSION;
    d.odo0 = d.odo1 = d.soc0 = -1; d.top = -99; d.col_s = 60; d.shift_t = -1; d.car_min = d.share = -1;
    if (known(F_SHARE)) d.share = (int)val[F_SHARE];
    if (known(F_SOC)) d.soc0 = d.soc1 = (double)val[F_SOC];
    if (known(F_ODO)) d.odo0 = d.odo1 = (double)val[F_ODO];
    memset(track, 0, sizeof track);
    pending_t = -1; still_since = -1; ml_n = 0;
    wheel_was = seen[F_METRES] ? (int)val[F_METRES] : -1;
    keeping = record;
    go.on = 0;
    d.from = energy_since();
}

/* ---- the car's own bars (Energy > Statistics): one every 5 minutes, or 10, 30, 60 as set there, in whole kWh/100 km ---- */
static double bar_seconds(void) {
    static const int s[4] = {300, 600, 1800, 3600};
    return seen[F_BAR_LEN] && val[F_BAR_LEN] < 4 ? s[val[F_BAR_LEN]] : 300;
}
static double km_then(double secs) {                             /* km at an earlier moment of this drive */
    if (secs <= 0) return 0;
    double k = secs / 10;
    int i = (int)k;
    if (i + 1 >= TRACK || secs >= d.secs) return d.km;
    double a = track[i], b = (i + 1) * 10 <= d.secs ? track[i + 1] : d.km;
    return a + (b - a) * (k - i);
}
static void plug_bar(double at, double period, double km, int used, int back);
static void one_bar(double km, int used, int back, int petrol) {
    if (!d.kept && km < 0.01) return;                            /* the list begins where the car began to move */
    if (d.kept < KEPT) {
        struct bar b = {(float)km, (short)num(used, -1), (short)num(back, -1), (short)num(petrol, -1), (short)(bar_seconds() / 60)};
        d.bar[d.kept++] = b;
    }
    if (km <= 0 || !known(used)) return;
    d.bar_km += km;
    d.bar_used += km * (double)val[used] / 100;
    if (known(back)) d.bar_back += km * (double)val[back] / 100;
    if (km >= 0.01) { d.full[0] += val[used] >= USED_TOP; d.full[1] += known(back) && val[back] >= BACK_TOP; }
    d.bars++;
}
static void close_bar(double at, double km_at) {                 /* at: seconds of this drive */
    double period = bar_seconds();
    static const int used[BARS] = {F_USED1, F_USED2, F_USED3, F_USED4, F_USED5, F_USED6};
    static const int back[BARS] = {F_BACK1, F_BACK2, F_BACK3, F_BACK4, F_BACK5, F_BACK6};
    static const int petrol[BARS] = {F_DRUNK1, F_DRUNK2, F_DRUNK3, F_DRUNK4, F_DRUNK5, F_DRUNK6};
    if (!d.bars) {                                               /* the first one seen: older bars may belong to this drive too */
        for (int k = 5; k > 0; k--) if (at > k * period) one_bar(km_then(at - k * period) - km_then(at - (k + 1) * period), used[k], back[k], petrol[k]);
        d.km_bar = km_then(at - period);
    }
    plug_bar(at, period, km_at - fmax(d.km_bar, d.ign_km), used[0], back[0]);          /* what was driven before the ignition came on is counted already */
    one_bar(km_at - d.km_bar, used[0], back[0], petrol[0]);
    if (!d.bars) d.bars = 1;
    d.shift_t = at; d.shift_ok = 1; d.km_bar = km_at;
}

/* The same rule as in the pages (car/qml/Car.js, tests/powertrain.csv). Unknown: everything is counted, so that nothing is lost, and
   the pages show nothing that depends on it. */
static int model_kind(const char *name) { return !strcmp(name, "508") || !strcmp(name, "508-pse") ? HYBRID : !strcmp(name, "e2008") ? ELECTRIC : !strcmp(name, "508-diesel") ? DIESEL : UNKNOWN; }
static int powertrain(void) {
    int by_name = model_kind(car), k = UNKNOWN;
    if (*said) for (int i = PETROL; i <= DIESEL; i++) if (!strcmp(said, KIND[i])) k = i;
    if (!*said) k = by_name;
    if (by_name != UNKNOWN && by_name != k) k = UNKNOWN;         /* two answers that do not fit: none */
    if (by_name != UNKNOWN) snprintf(like, sizeof like, "%s", car);
    if (k == UNKNOWN || model_kind(like) != k) *like = 0;        /* another kind of drive is not like it */
    return k;
}
static int fuel_only(void) { return kind == PETROL || kind == DIESEL; }                       /* no drive battery */
static int of_battery(int f) {                                   /* messages of the drive battery. A car without one may send them all the same, with nothing in them */
    static const int those[] = {F_KW, F_NEEDLE, F_SHARE, F_CHARGE, F_AUX, F_PLUG, F_WON, F_LEFT, F_RANGE, F_AVERAGE, F_SOC, F_MOTOR, F_MOTOR2,
                                F_USED1, F_USED2, F_USED3, F_USED4, F_USED5, F_USED6, F_BACK1, F_BACK2, F_BACK3, F_BACK4, F_BACK5, F_BACK6};
    for (size_t i = 0; i < sizeof those / sizeof *those; i++) if (f == those[i]) return 1;
    return 0;
}
static double gauge(void);
static void energy_step(struct column *c, double dt, double step);
static void energy_break(void);
static int energy_car(void);
static int energy_on(void);
static void energy_resume(void);
static void stretch(double t, double dt, double v);
static void plug_now(void);
static int plug_due;                                             /* the five minutes are over: plug_now() has been called, the bar itself comes in a moment */
/* ---- time passes, with the values as they were ---- */
static int engine_runs(void) {
    if (kind == ELECTRIC) return 0;
    if (known(F_RPM) || !known(F_RPM2)) { if (seen[F_RPM]) return num(F_RPM, 0) * 0.125 > 400; }          /* which of the two a car fills in differs */
    if (seen[F_RPM2]) return num(F_RPM2, 0) * 0.125 > 400;
    return seen[F_ENGINE] && (val[F_ENGINE] == 1 || val[F_ENGINE] == 2);
}
static double speed(void) { return num(F_SPEED, 0) * 0.01; }
static int kw_real(void) { return d.kw_alive >= ALIVE && d.kw_alive >= 0.05 * d.moving; }     /* in this drive. One odd value is no power, and a value that stays at 0 is not filled in */
static int power_known(void) { return known(F_KW) && (learned || kw_real()); }
static double needle(void) { return known(F_NEEDLE) ? (double)val[F_NEEDLE] * 0.5 - 50 : -99; }   /* % of drive power, below 0 the car is slowed down; -99 = not known */
/* A second motor at the back (508 PSE, or rear=on): 3E1 says both, field 818 the rear one and 819 the front one (only the front one can be a generator; on the 508, which has no rear one, 818 is
   always 0). Without one, the first is taken when the second is not sent, as before. */
static int rear_motor(void) { return kind == HYBRID && (!strcmp(car, "508-pse") || rear_conf); }
static int motor(void) { return seen[F_MOTOR2] ? (int)val[F_MOTOR2] : seen[F_MOTOR] && !rear_motor() ? (int)val[F_MOTOR] : -1; }      /* 0 off, 1 driving, 2 slowing the car, 3 generator */
static int motor2(void) { return rear_motor() && seen[F_MOTOR] && val[F_MOTOR] <= 2 ? (int)val[F_MOTOR] : -1; }
static int drives(void) { return motor() == 1 || motor2() == 1; }
static int won_by(void) { return engine_runs() && !(needle() > -99 && needle() < 0); }          /* range won now: 0 by slowing down, 1 by the engine (tried out with eSave at 10 km/h) */
static double best_km(void) { return d.wheel_km + d.km - d.wheel_at; }
static void wheel_step(void) {                                   /* the wheel counter is exact to 0.1 m, but starts at 0 again with the ignition, and wraps: only where it fits the speed */
    double step = d.km - d.wheel_at;
    if (wheel_was >= 0 && step < 0.25) return;
    double by_wheel = wheel_was < 0 ? -1 : (((int)val[F_METRES] - wheel_was) & 65535) / 10000.0;
    d.wheel_km += fabs(by_wheel - step) <= 0.01 + 0.1 * step ? by_wheel : step;
    wheel_was = (int)val[F_METRES]; d.wheel_at = d.km;
}
static void odometer(double x) {                                  /* in 0.1 km. A step back, or one of more than 20 km, is no way driven: it counts from there on */
    if (d.odo0 < 0 || x < d.odo1 || x > d.odo1 + 200) { d.odo0 = x; d.odo_at = best_km(); }
    d.odo1 = x;
}
static int slowing(double t) { return (acc < -0.3 && t - acc_t < 2) || (seen[F_MOTOR] && val[F_MOTOR] == 2) || (seen[F_MOTOR2] && val[F_MOTOR2] == 2); }

static void advance(double t) {
    if (last_t < 0) last_t = t;
    if (t < last_t && last_t - t < 30) return;                   /* a message out of its order: this time is counted already */
    double dt = t - last_t;
    last_t = t;
    if (dt < 0) dt = 0;
    if (dt > 30) {                                               /* a longer gap: the car slept, or the log stood still. No part of the drive, but its start stays where it was */
        if (d.moved) d.pause += dt - 30;
        dt = 30;
    }
    double v = speed(), step = v * dt / 3600;
    int on = engine_runs(), kw = known(F_KW) ? (int)val[F_KW] - 50 : 0;
    double coolant = num(F_COOLANT, -1) - 40;
    struct column *c = column();
    d.km += step; d.secs += dt;
    c->m += (float)(step * 1000);
    if (v > 0) d.moving += dt;
    if (on) {
        d.engine_s += dt; d.engine_km += step; c->on += (float)dt;
        if (v > 0) d.engine_moving += dt;
        if (known(F_COOLANT)) {
            if (coolant < WARM) d.cold_s += dt;
            if (coolant > d.top) d.top = (int)coolant;
        }
        if (!d.engine_was) d.starts++;
    } else {
        if (d.top > -99 && d.top < WARM) d.stopped_cold++;
        d.top = -99;
    }
    d.engine_was = on;
    if (kw && abs(kw) < 50 && (v > 0 || kind == ELECTRIC)) d.kw_alive += dt;                  /* +-50 proves nothing: a byte nobody filled in reads as -50 */
    energy_step(c, dt, step);
    double pct = needle();
    if (pct > -99) {
        if (pct > 0) c->up += (float)(pct * dt); else c->down -= (float)(pct * dt);
        if (v > 0) {
            if (!d.needle_ok || pct > d.needle_max) d.needle_max = pct;
            if (!d.needle_ok || pct < d.needle_min) d.needle_min = pct;
            d.needle_ok = 1;
        }
    }
    if (known(F_WON) && val[F_WON] && (v > 0 || on)) { d.won[won_by()] += val[F_WON] * 2 * dt / 3600; if (won_by()) d.gen_s += dt; }
    if (known(F_KW)) {                                           /* whether it counts is decided at the end: results() */
        int s = kw < 0;
        double kwh = abs(kw) * dt / 3600;
        int class = on ? (slowing(t) ? 1 : 2) : v > 0 || v_was > 0 ? 0 : 3;
        d.e[s][class] += kwh;
        c->e[s] += (float)(kwh * 1000);
        if (class == 2) c->g[s] += (float)(kwh * 1000);
        d.kw_s += dt;
        if (abs(kw) >= 50) d.edge_s += dt;
        if (!on) d.pull += kw * (v - v_was);                     /* speeding up takes energy: tells what plus means */
        if (class != 3) { if (kw > d.kw_max) d.kw_max = kw; if (kw < d.kw_min) d.kw_min = kw; }
    }
    stretch(t, dt, v);
    if (gauge() >= 0) { d.gauge_s += gauge() * dt; d.gauge_t += dt; c->gauge += (float)(gauge() * dt); }
    if (v > 0 || known(F_SPEED)) v_was = v;
    if (seen[F_MODE] && val[F_MODE] < MODES) { d.mode_s[val[F_MODE]] += dt; d.mode_km[val[F_MODE]] += step; }
    for (int i = (int)(d.secs / 10); i > 0 && i < TRACK && track[i] == 0; i--) track[i] = (float)d.km;         /* track[0] stays 0 */
    if (pending_t >= 0 && d.secs - pending_t >= SETTLE) { close_bar(pending_t, pending_km); pending_t = -1; }
    double period = bar_seconds();
    if (d.shift_ok && !plug_due && d.secs - d.shift_t >= period) { plug_now(); plug_due = 1; }
    if (pending_t < 0 && d.shift_ok && d.secs - d.shift_t >= period + SETTLE && v > 0) close_bar(d.shift_t + period, km_then(d.shift_t + period));   /* a new bar that equals the others */
}

/* ---- a message came ---- */
static void changed_bars(const unsigned long long *old, const unsigned char *had) {
    static const int rows[2][BARS] = {{F_USED1, F_USED2, F_USED3, F_USED4, F_USED5, F_USED6}, {F_BACK1, F_BACK2, F_BACK3, F_BACK4, F_BACK5, F_BACK6}};
    int any = 0, moved = 0;
    for (int r = 0; r < 2; r++) {
        int whole = 1, change = 0, shift = 1;
        for (int k = 0; k < BARS; k++) {
            int f = rows[r][k];
            if (!had[f]) whole = 0;                              /* a first sight is no change */
            if (val[f] != old[f]) change = 1;
            if (k < 5 && val[rows[r][k + 1]] != old[f]) shift = 0;
        }
        if (whole && change) { any = 1; moved |= shift; }
    }
    if (moved && pending_t < 0 && (!d.shift_ok || d.secs - d.shift_t > bar_seconds() / 2)) { pending_t = d.secs; pending_km = d.km; plug_now(); }        /* sooner than that it is a late part of the last one */
    else if (any && !moved && pending_t < 0) d.odd++;
}

static unsigned long copies, kept, lost, bad;
static int fresh;                                                /* something changed since live.json was written */
static double volt_low = 99, volt_high;                          /* the 12 V side since this program started */

static struct tm *here(time_t t) {                               /* the time on the NAC's clock. The NAC can change its zone while this program runs, but the C library only reads
                                                                    the zone's file again when the file has another name: so two names of it in turn */
#ifndef _WIN32
    static int turn = -1;
    if (turn < 0) turn = getenv("TZ") ? 2 : 0;                   /* 2: the zone was given from outside, for a test */
    if (turn < 2) setenv("TZ", (turn = !turn) ? ":/etc/localtime" : "/etc/localtime", 1);
#endif
    return localtime(&t);
}
#include "engine.h"
#include "cold.h"
#include "sport.h"
#include "early.h"
#include "climate.h"
#include "energy.h"
#include "plug.h"
static void plug_now(void) { plug.then[0] = plug.tail[0]; plug.then[1] = plug.tail[1]; }
#include "moments.h"
#include "cell.h"
#include "climb.h"
static double petrol_now(double t);
#include "near.h"
static int sporting;                                             /* the page "Sport" is open */

static void message(double t, int id, const unsigned char *data, int size) {
    if (id == 0x276 && size >= 5) car_clock(data);
    if (id < 0 || id >= 0x800 || first_of[id] < 0 || size < 1 || size > 8) return;
    unsigned long long whole = 0, old[FIELDS];
    unsigned char had[FIELDS];
    for (int i = 0; i < size; i++) whole = whole << 8 | data[i];
    kept++;
    advance(t);
    memcpy(old, val, sizeof old); memcpy(had, seen, sizeof had);
    for (int f = first_of[id]; f < FIELDS && FIELD[f].can == id; f++) {
        int right = 8 * size - FIELD[f].start - FIELD[f].bits;
        if (right < 0) continue;                                 /* this message is too short for it */
        unsigned long long x = whole >> right & ((1ULL << FIELD[f].bits) - 1);
        if (fuel_only() && of_battery(f)) continue;
        anew[f] = 1;                                             /* since.h: heard from the car, also the same value again */
        if (seen[f] && x == val[f]) continue;
        val[f] = x; seen[f] = 1; fresh = 1;
        if (f == F_SPEED && (acc_t < 0 || t - acc_t >= 0.5)) {   /* sent only when it changes: the time between is known */
            acc = acc_t < 0 || t - acc_t > 5 ? 0 : (speed() - acc_v) / (t - acc_t);
            acc_v = speed(); acc_t = t;
        }
        if (f == F_METRES) { wheel_step(); energy_wheel((int)x); }
        if (f == F_AVERAGE) energy_average((int)x);
        if (f == F_ODO && known(f)) { energy_resume(); odometer((double)x); }
        if (f == F_SOC && known(f)) level((double)x);
        if (f == F_AUX && x <= 100 && x != NO_VALUE) gauge_moves = 1;
        if (f == F_SHARE) d.share = known(f) ? (int)x : -1;
        if (f == F_TEMP && known(f)) { d.temp_sum += (double)x * 0.5 - 40; d.temp_n++; }
        if (f == F_VOLT && known(f)) {
            double volt = (double)x * 0.05 + 7;
            if (volt < volt_low) volt_low = volt;
            if (volt > volt_high) volt_high = volt;
        }
        if (f == F_PETROL && kind != ELECTRIC) {
            petrol_counter((int)x);
            if (ml_n == 64) { memmove(ml_t, ml_t + 1, 63 * sizeof *ml_t); memmove(ml_v, ml_v + 1, 63 * sizeof *ml_v); ml_n = 63; }
            ml_t[ml_n] = t; ml_v[ml_n++] = d.ml;
        }
    }
    if (had[F_BAR_LEN] && old[F_BAR_LEN] != val[F_BAR_LEN]) { d.shift_ok = 0; pending_t = -1; }      /* another bar length: count anew */
    else if (id == FIELD[F_USED1].can || id == FIELD[F_BACK1].can) changed_bars(old, had);
    if (id == FIELD[F_TORQUE].can) torque_message();
    if (sporting && id == FIELD[F_SPEED].can) sport_message(t);
}

/* one copy of the driver: 1 = from the car side, link, 0, 0, time in ms (4 bytes, lowest first), aa aa, number, length, content, check byte
   content: 02 03|04 <4 bytes time> <id> <size> <data>   or   02 01 <id> <size> <data> */
static int replaying;
static void ticks(double t);
static void copy(const unsigned char *b, int n) {
    double t = (b[4] | b[5] << 8 | b[6] << 16 | (unsigned)b[7] << 24) / 1000.0;
    copies++;
    live_t = t;
    if (replaying) ticks(t);
    if (b[0] != 1 || n < 18 || b[12] != 2) return;
    int p = b[13] == 3 || b[13] == 4 ? 18 : b[13] == 1 ? 14 : 0;
    if (!p || n < p + 4) return;
    int size = b[p + 2];
    if (size > 8 || n < p + 4 + size) { bad++; return; }
    message(t, b[p] << 8 | b[p + 1], b + p + 3, size);
}
static void feed(const unsigned char *p, int n) {                /* the device gives one copy at a time, a test pipe may join them */
    static unsigned char buf[4096]; static int have;
    while (n > 0) {
        int k = n < (int)sizeof buf - have ? n : (int)sizeof buf - have;
        memcpy(buf + have, p, k); have += k; p += k; n -= k;
        int at = 0;
        while (have - at >= 13) {
            const unsigned char *b = buf + at;
            if (b[2] || b[3] || b[8] != 0xaa || b[9] != 0xaa) { at++; lost++; continue; }
            int size = b[11] + 5 > 150 ? 158 : b[11] + 13;       /* the driver cuts a copy at 150 bytes */
            if (have - at < size) break;
            copy(b, size);
            at += size;
        }
        memmove(buf, buf + at, have - at); have -= at;
    }
}

/* ---- the results ---- */
struct result { double km, fit, used, back, engine, plug, litres, ekm, etime; int power, about, max, min; };          /* about: the kWh are worked out: 1 energy.h, 2 plug.h, which has no kW */
static struct result results(void) {
    struct result r;
    double best = best_km(), odo = d.odo1 > d.odo0 ? d.odo_at + (d.odo1 - d.odo0) * 0.1 : best;          /* one that stands still says nothing */
    int u = using_sign(), b = 1 - u;
    memset(&r, 0, sizeof r);
    r.km = fabs(odo - best) > 0.1001 ? odo : best;               /* the odometer has steps of 0.1 km: it has the last word when more than that is missing */
    r.fit = d.km > 0 ? r.km / d.km : 1;
    r.power = kw_real() && d.kw_s >= 60;
    if (r.power) { r.used = raw_sum(u); r.back = d.e[b][0] + d.e[b][1]; r.engine = d.e[b][2]; r.plug = d.e[b][3]; }
    else if (energy_on() || d.high > 0) { r.about = 1; r.back = d.back_wh / 1000; r.used = fmax(0, (d.average ? d.average * r.km : d.net) / 1000 + r.back); }
    else if (d.counted) { r.about = 2; r.back = d.back_wh / 1000; r.used = fmax(0, (d.average ? d.average * r.km : d.net) / 1000 + r.back); }
    else { r.used = (d.bar_used + (USED_BEFORE ? 0 : d.bar_back)) * r.fit; r.back = d.bar_back * r.fit; }             /* what the engine put in is not known in kWh then */
    r.max = u ? -d.kw_min : d.kw_max; r.min = u ? -d.kw_max : d.kw_min;
    if (r.about == 1) { r.max = (int)lround(d.high); r.min = (int)lround(d.low); }
    r.litres = d.ml / 1000;
    r.ekm = (d.km - d.engine_km) * r.fit;
    r.etime = d.moving > 0 ? 1 - d.engine_moving / d.moving : -1;
    return r;
}
static double petrol_now(double t) {                             /* litres an hour over the last seconds, -1 = not known */
    int k = ml_n - 1;
    double end = ml_n && t - ml_t[k] < 2.5 ? ml_t[k] : t;       /* from one step of the counter to another: what comes after the last one is not there yet */
    if (kind == ELECTRIC || !seen_petrol) return -1;
    if (!engine_runs()) return 0;
    while (k > 0 && t - ml_t[k] < 5) k--;
    if (ml_n > 1 && t - ml_t[ml_n - 1] > 5 && speed() > 5) return 0;                       /* it rolls: the engine turns, but gets nothing */
    if (ml_n < 2 || end - ml_t[k] < 0.9 || t - ml_t[k] > 20) return -1;
    return (d.ml - ml_v[k]) / (end - ml_t[k]) * 3.6;
}
static void live(double t, int on_line) {
    struct result r = results();
    int u = using_sign(), kw = power_known() ? ((int)val[F_KW] - 50) * (u ? -1 : 1) : 0;
    double v = speed(), petrol = petrol_now(t), pct = needle();
    int charged = known(F_WON) && val[F_WON] && (v > 0 || engine_runs());
    len = 0;
    put("{\"t\":%.1f,\"on\":%d,\"record\":%d,\"powertrain\":\"%s\"", t, on_line, record, KIND[kind]);
    /* 0 nothing, 1 using, 2 won back, 3 charged by the engine, 4 charging while it stands (cable) */
    if (power_known()) put(",\"kw\":%d,\"edge\":%d,\"flow\":%d", kw, abs(kw) >= 50,
                         !kw ? 0 : kw > 0 ? 1 : engine_runs() ? (slowing(t) ? 2 : 3) : v > 0 ? 2 : 4);
    else if (energy_on()) {                                      /* worked out: energy.h. 0 at a cable: nothing to say */
        double is = charging() ? -cable_kw() : en.kw;
        if (is || !(charging() || cable())) put(",\"kw\":%.1f,\"about\":1", is);
        if (en.down > 0) put(",\"wins\":%.1f", en.down);            /* kW won back, before what heating and all the rest take of it */
        put(",\"flow\":%d", charging() ? 4 : is > 0 ? 1 : is < 0 && v > 0 ? 2 : 0);
    } else if (pct > -99) put(",\"flow\":%d", pct < 0 && v > 0 ? 2 : charged && won_by() ? 3 : drives() ? 1 : 0);
    if (pct > -99) put(",\"needle\":%.1f", pct);                  /* % of drive power, as the cluster shows it */
    if (motor() >= 0) put(",\"motor\":%d", motor());
    if (motor2() >= 0) put(",\"motor2\":%d", motor2());
    if (known(F_WON)) put(",\"rate\":%d", charged ? 2 * (int)val[F_WON] : 0);             /* km of range won per hour */
    if (power_known() && v > 5) put(",\"per100\":%.0f", kw * 100 / v);
    else if (energy_on() && en.kw && v > 5) put(",\"per100\":%.0f", en.kw * 100 / v);
    if (known(F_SPEED)) put(",\"speed\":%.0f", v);
    if (known(F_RANGE) && !fuel_only()) put(",\"range\":%d", (int)val[F_RANGE]);        /* beside the % in every page's header */
    if (known(F_SOC)) put(",\"soc\":%d", (int)val[F_SOC]);
    else if (level_about() > 0) put(",\"socabout\":%d", level_about());
    if (kind != ELECTRIC && known(F_FUEL)) put(",\"tank\":%d", (int)val[F_FUEL]);              /* %, for the page "Since" */
    if (kind != ELECTRIC) put(",\"engine\":%d", engine_runs());
    if (petrol >= 0) put(",\"lh\":%.1f", petrol);
    if (petrol >= 0 && v > 5) put(",\"l100\":%.1f", petrol * 100 / v);
    if (seen[F_MODE]) put(",\"mode\":%d", (int)val[F_MODE]);
    put(",\"barmin\":%.0f", bar_seconds() / 60);                  /* the car's own bars: one in so many minutes */
    if (known(F_TEMP)) put(",\"temp\":%.1f", val[F_TEMP] * 0.5 - 40);
    cold_put();
    if (torque_seen) {                                           /* the page "Power" (engine.h) */
        int runs = engine_runs() && torque_there();
        put(",\"nm\":%.0f,\"ekw\":%.1f,\"rpm\":%.0f", runs ? torque_nm() : 0, runs ? engine_kw() : 0, engine_rpm());
        if (known(F_PEDAL)) put(",\"pedal\":%.0f", val[F_PEDAL] * 0.5);
    }
    if (known(F_ODO)) put(",\"odo\":%d", (int)(val[F_ODO] / 10));   /* km, whole: for the reminders of the page Papers (car/qml/Dates.js) */
    if (seen[F_CHARGE]) put(",\"charging\":%d", val[F_CHARGE] == 1);
    if (seen[F_IGNITION] || seen[F_PHASE]) put(",\"off\":%d", switched);
    if (seen[F_PLUG]) put(",\"plug\":%d", (int)val[F_PLUG]);        /* the cluster's cable lamp: 0 off, 1 on, 2 flashing */
    if (reminding) put(",\"remind\":%d", limit);
    stretch_live();
    climb_live(t);
    charge_live(t);
    if (gauge() >= 0) put(",\"gauge\":%.0f", gauge());            /* heating and climate, % of the car's own gauge */
    if (cell.on) put(",\"cell\":%.1f", cell.temp);               /* the battery's temperature, worked out (cell.h) */
    if (cl.ok) put(",\"climate\":{\"full\":%.2f,\"off\":%.0f,\"base\":%.2f,\"baseoff\":%.1f,\"steps\":%d}", 100 * cl.scale, cl.off, cl.base, cl.base_off, cl.steps);
    else if (energy_on())                                        /* from the first moment on; "off" says how rough it still is */
        put(",\"climate\":{\"full\":%.2f,\"off\":%.0f,\"base\":%.2f,\"baseoff\":%.1f,\"pieces\":%d}", 100 * fit.x[5], 200 * fit.off[5] / fit.x[5], fit.x[4], 2 * fit.off[4], fit.n);
    else if (kind == ELECTRIC) put(",\"climate\":{\"steps\":%d}", cl.steps);
    if (kw_real() || r.about == 1) put(",\"max\":%d,\"min\":%d", r.max, r.min);
    if (d.needle_ok) put(",\"nmax\":%.0f,\"nmin\":%.0f", d.needle_max, d.needle_min);
    put(",\"drive\":{\"moved\":%d,\"km\":%.2f,\"secs\":%.0f,\"moving\":%.0f", d.moved, r.km, d.secs, d.moving);
    if (d.secs > 0) put(",\"start\":%.0f", wall() - d.secs - d.pause);                                    /* as its line will say it (started()) */
    if (r.power) put(",\"used\":%.3f,\"back\":%.3f,\"byengine\":%.3f,\"from\":\"power\"", r.used, r.back, r.engine);
    else if (r.about) {
        put(",\"used\":%.3f,\"back\":%.3f,\"from\":\"counter\",\"sure\":%.2f", r.used, r.back, d.sure_km);
        if (d.moved && en.average > 0 && !renewed && (r.about == 1 || (en.m - en.m0 >= 350 && !plug.petrol && !d.done && !d.from && !en.m0))) put(",\"avg\":%.1f", en.average / 10.0);             /* kWh/100 km, the very number of the car's own energy page. 50: or more */
    }
    else if (d.bar_km > 0) put(",\"used\":%.3f,\"back\":%.3f,\"from\":\"bars\",\"barkm\":%.2f,\"full\":[%d,%d]", r.used, r.back, d.bar_km * r.fit, d.full[0], d.full[1]);
    if (r.power && d.bars) put(",\"barused\":%.3f,\"barback\":%.3f,\"barkm\":%.1f", d.bar_used * r.fit, d.bar_back * r.fit, d.bar_km * r.fit);
    if (kind != ELECTRIC && seen_petrol) put(",\"litres\":%.3f", r.litres);
    if (kind != ELECTRIC) put(",\"ekm\":%.2f,\"starts\":%d,\"cold\":%d,\"enginesecs\":%.0f", r.ekm, d.starts, d.stopped_cold, d.engine_s);
    if (kind != ELECTRIC && r.etime >= 0) put(",\"etime\":%.0f", 100 * r.etime);
    if (known(F_WON) || d.won[0] + d.won[1] > 0) put(",\"won\":%.2f,\"wonengine\":%.2f,\"gensecs\":%.0f", d.won[0], d.won[1], d.gen_s);
    if (known(F_SHARE)) put(",\"share\":%d", (int)val[F_SHARE]);
    if (d.soc0 >= 0) put(",\"soc0\":%.0f,\"soc1\":%.0f", d.soc0, d.soc1);
    if (fuel_only() && seen_petrol) put(",\"coastm\":%.0f,\"idle\":%.0f,\"idleml\":%.0f", d.coast_m, d.idle_s, d.idle_ml);
    if (torque_seen && d.top_kw > 0) put(",\"topkw\":%.0f,\"topnm\":%.0f", d.top_kw, d.top_nm);      /* none in a drive whose engine never pulled */
    climb_drive();
    if (d.gauge_t >= 1) put(",\"gauge\":%.3f,\"ready\":%.0f", d.gauge_s / 3600, d.kw_s);      /* % x hours; seconds with a known power */
    put(data_ok && !holding ? "}}\n" : "},\"data\":0}\n");                    /* 0: something could not be kept */
    write_file(run_dir, "live.json", out, len, 0);
}
static void all_values(double t) {
    len = 0;
    put("{\"t\":%.1f,\"v\":{", t);
    for (int f = 0, n = 0; f < FIELDS; f++) if (seen[f]) put("%s\"%d\":%llu", n++ ? "," : "", FIELD[f].number, val[f]);
    put("}");
    if (level_about() > 0) put(",\"socabout\":%d", level_about());
    put("}\n");
    write_file(run_dir, "car.json", out, len, 0);
}
static void corner_file(void) {                                  /* the same values as the pages show, for mod 29 */
    char soc[12] = "-", range[12] = "-", degrees[12] = "-", kw[14] = "-", km[14] = "-", per100[14] = "-", line[96];
    struct result r = results();
    if (known(F_SOC)) sprintf(soc, "%d", (int)val[F_SOC]);
    else if (level_about() > 0) sprintf(soc, "~%d", level_about());
    if (known(F_RANGE) && !fuel_only()) sprintf(range, "%d", (int)val[F_RANGE]);
    if (known(F_TEMP)) sprintf(degrees, "%.1f", (int)val[F_TEMP] * 0.5 - 40);
    if (power_known()) sprintf(kw, "%d", ((int)val[F_KW] - 50) * (using_sign() ? -1 : 1));
    else if (energy_on()) { double is = charging() ? -cable_kw() : en.kw; if (is || !(charging() || cable())) sprintf(kw, "~%.0f", is); }
    if (d.moved) snprintf(km, sizeof km, "%.1f", r.km);
    if (r.about && d.moved && en.average > 0 && !renewed && (r.about == 1 || (en.m - en.m0 >= 350 && !plug.petrol && !d.done && !d.from && !en.m0)))
        snprintf(per100, sizeof per100, "%.1f", en.average / 10.0);             /* the car's own number only, as on the pages */
    write_file(run_dir, "corner", line, snprintf(line, sizeof line, "%s %s %s %d %s %s %s\n", soc, range, degrees, charging(), kw, km, per100), 0);
}
static void row(const char *name, int what, const char *open, const char *close) {      /* one value of all columns */
    int u = using_sign(), b = 1 - u;
    put("%s%s", name, open);
    for (int i = 0; i < d.cols; i++) {
        const struct column *c = d.col + i;
        double x = what == 0 ? c->e[u] : what == 1 ? c->e[b] - c->g[b] : what == 2 ? c->g[b] : what == 3 ? c->ml : what == 4 ? c->m : what == 5 ? 100 * c->on / d.col_s :
                   what == 6 ? fmin(100, c->gauge / d.col_s) : what == 7 ? c->up / d.col_s : c->down / d.col_s;          /* the needle: % on average */
        put(i ? ",%.0f" : "%.0f", x > 0 ? x : 0);
    }
    put("%s", close);
}
static void bar_list(const char *form, const char *between) {    /* the car's own bars: used, won back, petrol, metres, minutes; empty = not known */
    for (int i = 0; i < d.kept; i++) {
        const struct bar *b = d.bar + i;
        char used[8] = "", back[8] = "", petrol[8] = "";
        const char *none = *form == '[' ? "null" : "";
        if (b->used >= 0) sprintf(used, "%d", b->used);
        if (b->back >= 0) sprintf(back, "%d", b->back);
        if (b->petrol >= 0) sprintf(petrol, "%d", b->petrol);
        put("%s", i ? between : "");
        put(form, *used ? used : none, *back ? back : none, *petrol ? petrol : none, b->km * 1000, b->min);
    }
}
static void columns_file(void) {
    static const char *name[9] = {",\"used\":", ",\"back\":", ",\"byengine\":", ",\"ml\":", ",\"m\":", ",\"engine\":", ",\"gauge\":", ",\"up\":", ",\"down\":"};
    len = 0;
    put("{\"secs\":%.0f,\"column\":%.0f", d.secs, d.col_s);
    for (int k = 0; k < 9; k++) if (k < 3 ? power_known() || kw_real() || energy_on() : k < 6 || (k == 6 ? d.gauge_t >= 1 : d.needle_ok)) row(name[k], k, "[", "]");      /* no kW, no Wh */
    if (climbed()) climb_row(",\"high\":[", "null", "]");
    put(",\"bars\":["); bar_list("[%s,%s,%s,%.0f,%d]", ","); put("]}\n");
    write_file(run_dir, "drive.json", out, len, 0);
}

/* ---- keeping it ---- */
static int undecided;                                            /* an open drive of the last run is on the flash: does it go on? Counts the seconds until that is clear */
static unsigned sum_of(const void *p, size_t n) {                /* FNV-1a */
    const unsigned char *b = p;
    unsigned h = 2166136261u;
    while (n--) h = (h ^ *b++) * 16777619u;
    return h;
}
static int save(void) {                                          /* the open drive, whole or not at all */
    size_t n = (size_t)((char *)(d.col + d.cols) - (char *)&d);
    d.sum = 0; d.sum = sum_of(&d, n);
    int ok = !write_file(data_dir, "current.bin", &d, (int)n, 1);
    data_ok = ok;
    return ok;
}
static void save_current(void) {
    if (record) { climate_save(); early_save(); energy_save(); cell_save(); }
    if (!d.moved || !keeping || undecided) return;
    d.wall = wall(); d.car_min = car_min;
    d.way = en.sure > 0 ? en.m : 0; d.way0 = en.m0; d.wh0 = en.wh0; d.off = switched; d.ign_engine = plug.petrol;
    save();
    since_save();                                                /* beside the open drive: it is what the car was like at this stop */
}
#define MONTH_HEAD "# month;drives;km;used kWh;recovered kWh;kWh from the engine;litres;electric km;seconds;km that the kWh are for;the car's own bars at the top of their scale: used;recovered;km of drives whose kWh are worked out\n"
#define DRIVE_HEAD "# start;seconds;moving;km;used kWh;recovered kWh;kWh from the engine;litres;engine seconds;electric km;starts;cold starts;battery % at start;at end;outside;max kW;min kW;electric % as the car counts;bar km;bars used;bars recovered;modes (mode:seconds/km);column seconds;used Wh;recovered Wh;from the engine Wh;petrol ml;heating and climate, % of the gauge x hours;the same %;highest drive power %;lowest;range won by slowing down km;by the engine km;seconds of it;the car's own bars (used/recovered in kWh per 100 km/petrol in 0.1 l per 100 km/metres/minutes);drive power above 0 %;below 0 %;metres;the NAC's clock then, minutes from UTC;of the bars that the kWh come from, at the top of their scale (then it is at least so much): used;recovered;the kWh are worked out (energy.h), so many km of them vouched for by the car's own counter;highest kW, about;lowest;metres up;metres down;end above start;km for which the height is known;height above the start in each column\n"
static const char *started(char *month, char *name) {            /* the drive's start: as text "SECONDS;", its month, and the month's file */
    static char text[24];
    time_t start = (time_t)(d.wall - d.secs - d.pause);
    struct tm *tm = here(start);
    sprintf(text, "%.0f;", (double)start);
    sprintf(month, "%04d-%02d", (tm->tm_year + 1900) % 10000, (tm->tm_mon + 1) % 100);
    sprintf(name, "drives-%s.csv", month);
    return text;
}
struct month { int drives, there; long end; double x[14]; };     /* there: the drive that was asked for is in it; end: of the last whole line; x: sums of a line's first ten numbers, of the km that its kWh are for, of the bars at the top, and of the km with kWh that are worked out */
static int read_month(const char *name, const char *start, struct month *m) {         /* 0: the file cannot be read */
    char cell[24];
    int n = 0, k = 0, good = 1, same = 0;                        /* k: which field of the line this is */
    double x[14] = {0};
    long at = 0;
    memset(m, 0, sizeof *m);
    FILE *f = fopen(path(data_dir, name), "rb");
    if (!f) return errno == ENOENT;                              /* the first drive of the month */
    for (int c; (c = getc(f)) != EOF; ) {
        at++;
        if (c != ';' && c != '\n') { if (n < (int)sizeof cell - 1) cell[n++] = (char)c; continue; }
        cell[n] = 0;
        char *q = cell;
        double is = strtod(cell, &q);
        if (k < 10) { x[k] = is; if (q == cell || *q) good = 0; }
        if (!k) same = c == ';' && !strncmp(cell, start, n) && !strcmp(start + n, ";");
        if (k == 15 && n) x[10] = x[3];                          /* a highest power in kW: the kWh come from it, for the whole way */
        if (k == 18 && !x[10]) x[10] = is;                       /* else from the car's bars, for as far as they went */
        if (k == 39 || k == 40) x[k - 28] = is;
        if (k == 41 && n) x[10] = x[13] = x[3];                  /* worked out, for the whole way */
        k++; n = 0;
        if (c == ';') continue;
        m->end = at;
        if (k > 10 && good) {                                    /* else the head, or no drive */
            m->drives++; m->there |= same;
            for (int i = 0; i < 14; i++) m->x[i] += x[i];
        }
        memset(x, 0, sizeof x); k = same = 0; good = 1;
    }
    int ok = !ferror(f);
    fclose(f);
    return ok;
}
static int append(const char *name, long end) {                  /* what is in out[], behind the last whole line; all of it or nothing */
    int f = open(path(data_dir, name), O_RDWR | O_CREAT
#ifdef _WIN32
                 | O_BINARY
#endif
                 , 0644);
    if (f < 0) return 0;
    int ok = lseek(f, 0, SEEK_END) == end || !ftruncate(f, end);    /* the rest of a line that was cut off by a power cut goes */
    ok = ok && lseek(f, end, SEEK_SET) == end && write(f, out, len) == len;
#ifndef _WIN32
    ok = ok && !fsync(f);                                        /* the open drive goes only after this is really there */
#endif
    if (!ok && ftruncate(f, end)) perror(name);                  /* no half line stays */
    return !close(f) && ok;
}
static int zone_at(time_t t) {                                   /* minutes from UTC. The NAC knows no rule for summer time: its zone is a fixed number of hours (GMT-2), another one in summer */
    struct tm utc = *gmtime(&t), own = *localtime(&t);           /* in the zone that started() has just read */
    int days = own.tm_year != utc.tm_year ? own.tm_year - utc.tm_year : own.tm_yday - utc.tm_yday;        /* -1, 0 or 1 */
    return (days * 24 + own.tm_hour - utc.tm_hour) * 60 + own.tm_min - utc.tm_min;
}
static void drive_line(const char *start) {
    struct result r = results();
    put("%s%.0f;%.0f;%.2f;%.3f;%.3f;%.3f;%.3f;%.0f;%.2f;%d;%d;", start, d.secs, d.moving, r.km, r.used, r.back, r.engine, r.litres,
        d.engine_s, r.ekm, d.starts, d.stopped_cold);            /* the first ten are always numbers (read_month). Format.js knows when a 0 means "not known" */
    if (d.soc0 >= 0) put("%.0f;%.0f;", d.soc0, d.soc1); else put(";;");
    if (d.temp_n) put("%.1f", d.temp_sum / d.temp_n);
    if (r.power) put(";%d;%d;", r.max, r.min); else put(";;;");
    if (d.share >= 0) put("%d", d.share);
    put(";%.2f;%.3f;%.3f;", d.bar_km * r.fit, d.bar_used * r.fit, d.bar_back * r.fit);
    for (int m = 0, n = 0; m < MODES; m++) if (d.mode_s[m] >= 1) put("%s%d:%.0f/%.1f", n++ ? "," : "", m, d.mode_s[m], d.mode_km[m] * r.fit);
    put(";%.0f", d.col_s);
    for (int k = 0; k < 4; k++) if (k == 3 || r.power || (r.about == 1 && k < 2)) row(";", k, "", ""); else put(";");             /* no kW, no Wh */
    if (d.gauge_t >= 1) { put(";%.3f", d.gauge_s / 3600); row(";", 6, "", ""); } else put(";;");
    if (d.needle_ok) put(";%.0f;%.0f", d.needle_max, d.needle_min); else put(";;");
    if (d.won[0] + d.won[1] > 0) put(";%.2f;%.2f;%.0f;", d.won[0], d.won[1], d.gen_s); else put(";;;;");
    bar_list("%s/%s/%s/%.0f/%d", ",");
    if (d.needle_ok) { row(";", 7, "", ""); row(";", 8, "", ""); } else put(";;");
    row(";", 4, "", "");
    put(";%d;%d;%d", zone_at((time_t)atof(start)), r.power || r.about ? 0 : d.full[0], r.power || r.about ? 0 : d.full[1]);
    if (r.about == 1) put(";%.2f;%d;%d", d.sure_km, r.max, r.min); else if (r.about) put(";%.2f;;", d.sure_km); else put(";;;");
    if (climbed()) { put(";%.0f;%.0f;%.0f;%.2f", d.climb, d.fall, d.rise, d.high_km); climb_row(";", "", ""); } else put(";;;;;");
    if (fuel_only() && seen_petrol) put(";%.0f;%.0f;%.0f", d.coast_m, d.idle_s, d.idle_ml);      /* engine.h: after the height, so the lines of other cars are as before */
    put("\n");
}
/* The saved drives have a limit (data_cap_mb). It is looked at when a drive ends: over it, whole months go, the oldest first, and only months older
   than that of the drive just written. months.csv keeps their sums. removed.txt tells "garage.cmd CAR data back" not to bring them again. */
static int month_file(const char *name) {                        /* drives-YYYY-MM.csv */
    int y, m, n = 0;
    return strlen(name) == 18 && sscanf(name, "drives-20%2d-%2d.csv%n", &y, &m, &n) == 2 && n == 18;
}
static void keep_room(const char *just) {
    while (cap_mb > 0) {
        DIR *dir = opendir(data_dir);
        if (!dir) return;
        double size = 0;
        char oldest[20] = "", upto[12];
        for (struct dirent *e; (e = readdir(dir)); ) {
            struct stat st;
            if (!month_file(e->d_name) || stat(path(data_dir, e->d_name), &st)) continue;
            size += st.st_size;
            if (strcmp(e->d_name, just) < 0 && (!*oldest || strcmp(e->d_name, oldest) < 0)) snprintf(oldest, sizeof oldest, "%.18s", e->d_name);
        }
        closedir(dir);
        if (size <= cap_mb * 1048576.0 || !*oldest || remove(path(data_dir, oldest))) return;
        write_file(data_dir, "removed.txt", upto, snprintf(upto, sizeof upto, "%.7s\n", oldest + 7), 1);
        fprintf(stderr, "garaged: %s is gone, the saved drives were over data_cap_mb=%d\n", oldest, cap_mb);
    }
}
static int keep_drive(void) {                                    /* one line in the month's file, read again; then the month's sum. 0: it could not be written */
    char month[16], name[40], line[400];
    const char *start = started(month, name);
    struct month m;
    for (int written = 0; ; written = 1) {
        if (!read_month(name, start, &m)) return 0;
        if (m.there) break;                                      /* also after a power cut between the line and the end of the open drive */
        len = 0;
        if (!m.end) put("%s", DRIVE_HEAD);
        drive_line(start);
        if (written || !append(name, m.end)) return 0;
    }
    int found = 0;
    char sums[240];
    snprintf(sums, sizeof sums, "%s;%d;%.2f;%.3f;%.3f;%.3f;%.3f;%.2f;%.0f;%.2f;%.0f;%.0f;%.2f\n", month, m.drives, m.x[3], m.x[4], m.x[5], m.x[6], m.x[7], m.x[9], m.x[1],
             m.x[10], m.x[11], m.x[12], m.x[13]);
    len = 0;
    put("%s", MONTH_HEAD);
    FILE *f = fopen(path(data_dir, "months.csv"), "rb");
    while (f && fgets(line, sizeof line, f)) {
        if (line[0] == '#') continue;
        if (strncmp(line, month, 7)) put("%s", line);
        else if (!found++) put("%s", sums);
    }
    if (f) fclose(f);
    if (!found) put("%s", sums);
    data_ok = !write_file(data_dir, "months.csv", out, len, 1);  /* if not: the next drive of this month brings it right */
    if (data_ok) keep_room(name);                                /* no drive goes while the sums cannot be written */
    return 1;
}
static int finish(double end) {                                  /* the drive is over: one line, then a clean sheet. 0: it stays open, no room or no date yet */
    static struct drive was;
    if (keeping && d.moved && results().km >= 0.3) {
        if (end < DATE) return 0;
        if (pending_t >= 0) { close_bar(pending_t, pending_km); pending_t = -1; }
        was = d;
        double way = d.way, way0 = d.way0, wh0 = d.wh0, odo = d.odo1;       /* as the drive was saved last: a run that only closes it has heard nothing of the car */
        int off = d.off;
        if (d.top > -99 && d.top < WARM) d.stopped_cold++;       /* the engine still ran, and was cold */
        d.top = -99;
        d.wall = end;
        if (!save() || !keep_drive()) { d = was; data_ok = 0; return 0; }          /* first the open drive as it ends: cut off from here on, the next start finds the same start for it */
        if (en.wheel >= 0) { way = d.way; way0 = d.way0; wh0 = d.wh0; off = d.off; odo = d.odo1; }
        ignition_note(odo, way, way0, wh0, off, end);
        int s = sign_evidence();
        if (s && s != learned && results().km >= 3) {
            learned = s;
            write_file(data_dir, "sign.txt", s > 0 ? "using\n" : "charging\n", s > 0 ? 6 : 9, 1);
        }
    }
    remove(path(data_dir, "current.bin"));
    new_drive();
    return 1;
}
static void aside(const char *name) {                            /* not for this program: kept under another name, so that it is not looked at again */
    char old[40];
    snprintf(old, sizeof old, "%s.old", name);
    if (replace(path(data_dir, name), path(data_dir, old))) remove(path(data_dir, name));
}
static int read_open(const char *name) {                         /* a drive in one piece from the flash into d: 1 it is there, 0 no file, -1 not whole, damaged or of another version */
    size_t head = (size_t)((char *)d.col - (char *)&d);
    FILE *f = fopen(path(data_dir, name), "rb");
    if (!f) return 0;
    new_drive();
    size_t n = fread(&d, 1, sizeof d, f);
    fclose(f);
    if (n >= head && d.size == (int)sizeof d && d.version == VERSION && d.cols >= 0 && d.cols <= COLUMNS && n == head + d.cols * sizeof(struct column)) {
        unsigned is = d.sum;
        d.sum = 0;
        if (sum_of(&d, n) == is) return 1;
    }
    new_drive();
    aside(name);
    return -1;
}
/* A drive is over, but its line could not be written (no room). It waits in memory and, if that much can be written, in held1.bin ... held4.bin,
   so that the next drive does not go into it. */
#define HELD 4
static struct drive held[HELD];
static int waits[HELD];
static const char *held_name(int i) { static char name[16]; snprintf(name, sizeof name, "held%d.bin", i + 1); return name; }
static int hold(double end) {
    int i = 0;
    while (i < HELD && waits[i]) i++;
    if (i == HELD || end < DATE || !keeping || !d.moved) return 0;          /* the drive stays open, the next one goes on with it: nothing is lost, but it is one line */
    d.wall = end;
    save();                                                      /* no room for that either: then what was saved last, at most five minutes older */
    if (stamp_of(data_dir, "current.bin") && replace(path(data_dir, "current.bin"), path(data_dir, held_name(i)))) return 0;
    held[i] = d; waits[i] = 1; holding++;
    new_drive();
    return 1;
}
static void held_again(void) {                                   /* only while no drive is open: finish() needs its place */
    static struct drive now;
    if (!holding || d.moved || undecided) return;
    now = d;
    double still = still_since;
    for (int i = 0, ok = 1; i < HELD && ok; i++) {
        if (!waits[i]) continue;
        d = held[i]; keeping = 1;
        ok = finish(d.wall);
        if (ok) { remove(path(data_dir, held_name(i))); waits[i] = 0; holding--; }      /* a power cut before this: the next start finds its line and does not write it twice */
        else if (stamp_of(data_dir, "current.bin") && replace(path(data_dir, "current.bin"), path(data_dir, held_name(i)))) remove(path(data_dir, "current.bin"));
    }
    d = now; d.shift_ok = 0; keeping = record; still_since = still;
}
static void take_up(void) {                                      /* after a restart: go on with the drive, or close it */
    char month[16], name[40];
    struct month m;
    undecided = 0;
    if (read_open("current.bin") < 1) return;
    for (int i = 0; i < HELD; i++) if (waits[i] && held[i].wall == d.wall && held[i].secs == d.secs) {       /* the power went while a waiting drive was tried again: it is the same one */
        remove(path(data_dir, "current.bin")); new_drive();
        return;
    }
    double now = wall_fixed >= CLOSE ? (double)time(NULL) : wall();
    double by_nac = wall() - d.wall, away = car_min >= 0 && d.car_min >= 0 ? (car_min - d.car_min) * 60.0 : by_nac;
    if (fabs(by_nac - away) <= 60) away = by_nac;                /* the car's clock only has minutes. If they agree: to the second */
    if (d.wall < DATE && now >= DATE) d.wall = wall_fixed < CLOSE && car_min >= 0 && away > 0 ? now - away : now;       /* the NAC did not know the date then */
    d.shift_ok = 0;                                              /* the way back in time (track) is gone */
    double done = d.done, from = d.from, part = d.part_km, sure = d.sure_done;
    d.done = d.net; d.from = 0; d.sure_done = d.sure_km; d.part_km = 0;            /* as if the ignition had been off in between; energy_resume() knows better in a moment */
    keeping = 1;
    if (away < 0 || away > stand_min * 60 || !record || (energy_car() && d.off) || (read_month(name, started(month, name), &m) && m.there)) { if (!finish(d.wall)) hold(d.wall); return; }
    d.average = 0;                                               /* it goes on: energy_step() has it again when it fits the whole of it */
    d.pause += away;                                             /* the same drive */
    if (known(F_SOC)) d.soc1 = (double)val[F_SOC];
    if ((energy_car() || (d.counted && !d.off)) && d.way > 0 && d.odo1 >= 0) { go.on = 1; go.m = d.way; go.m0 = d.way0; go.wh0 = d.wh0; go.wh = d.net - done + from; go.done = done; go.from = from; go.part = part; go.sure = sure; go.odo = d.odo1; go.ign_km = d.ign_km; go.engine = d.ign_engine; }
    d.ign_km = d.km;                                             /* energy_resume() knows better in a moment */
    if (known(F_ODO)) { energy_resume(); odometer((double)val[F_ODO]); }
}

#include "since.h"          /* after results() */

/* ---- once a second ---- */
static int watched(double mono, char *what) {                    /* an open page touches RUN/watch every few seconds */
    static long long stamp = -1; static double until;            /* -1: not looked yet; an old file from before counts for nothing */
    long long s = stamp_of(run_dir, "watch");
    if (s && (s != stamp || mono < until)) {
        FILE *f = fopen(path(run_dir, "watch"), "rb");
        if (f) { int c = fgetc(f); if (c != EOF) *what = (char)c; fclose(f); }
    }
    if (s && stamp >= 0 && s != stamp) until = mono + 12;
    if (*what == 'x') until = 0;                                 /* the page said goodbye */
    stamp = s;
    return mono < until;
}
static int cornered(double mono) {                               /* the corner over Android Auto touches RUN/corner.ask every three seconds while it is there */
    static long long stamp = -1; static double until;
    long long s = stamp_of(run_dir, "corner.ask");
    if (s && stamp >= 0 && s != stamp) until = mono + 12;
    stamp = s;
    return mono < until;
}
static void second(double t) {                                   /* what the drive itself needs; the same with a log and in the car */
    static double saved = -1, again = -1;
    asked();
    if (undecided && (car_min >= 0 || ++undecided > 10)) take_up();      /* its clock comes once a second; without it the NAC's own has to do */
    if (speed() > 3) d.moved = went = 1;
    if (speed() > 0 || still_since < 0) still_since = t;
    int off = (seen[F_IGNITION] && val[F_IGNITION] == 0) || (seen[F_PHASE] && (val[F_PHASE] == 0 || val[F_PHASE] == 2));
    switched = off;
    if (!off) {
        if (paused >= 0 && !undecided && !d.moved && energy_unmoved()) new_drive();      /* parked and heated, off, and on again */
        paused = -1; remind(0);
    }
    else if (paused < 0) { switched_off(); paused = t; d.shift_ok = 0; save_current(); remove(path(data_dir, "ignition.txt")); }          /* whether the car counts its five minutes on is not known: the next bar is only one that is seen */
    if (renewed && !undecided) { renewed = 0; if (finish(wall()) || hold(wall())) still_since = t; else d.average = 0; }      /* could not be kept: then it goes on as one */
    int own = energy_on() && !off && !silent;                    /* the e-2008 with its ignition on: its own average goes on while it stands, and so does the drive */
    if (own) still_since = t;                                    /* the ten minutes begin when it goes off */
    if (d.moved && !own && t - still_since > stand_min * 60 && !finish(wall()) && !hold(wall())) still_since = t;       /* could not be kept: again after the same time */
    else if (!d.moved && !own && !(plugin() && !off && !silent) && d.secs > stand_min * 60) { energy_unmoved(); new_drive(); }       /* parked with the ignition on: not a drive. For the e-2008 it is: its own average counts the heating before the first metre too */
    if (saved < 0 || saved > t) saved = t;
    if (d.moved && !off && t - saved >= 300) { save_current(); saved = t; }
    if (holding && (again < 0 || again > t || t - again >= 60)) { again = t; held_again(); }
    if (reminding && (cable() || charging())) remind(0);
    charge_second(t);
    if (!undecided) since_second(t);
    climate_second(t);
    cell_second();
    near_second();
    climb_second(t);
    engine_second();
    cold_second();
}

static void settings(void) {
    char line[200];
    FILE *f = fopen(config, "rb");
    car[0] = said[0] = like[0] = 0; may_ask = 1; rear_conf = 0; cold_limit = 60; turbo_on = 1; cap_mb = 10;
    while (f && fgets(line, sizeof line, f)) {
        char *e = strchr(line, '=');
        if (line[0] == '#' || !e) continue;
        *e++ = 0;
        for (size_t n = strlen(e); n && strchr(" \t\r\n", e[n - 1]); ) e[--n] = 0;      /* a blank behind it does not count */
        if (!strcmp(line, "car")) snprintf(car, sizeof car, "%.23s", e);
        if (!strcmp(line, "like")) snprintf(like, sizeof like, "%.23s", e);
        if (!strcmp(line, "rear")) rear_conf = !strcmp(e, "on");
        if (!strcmp(line, "cold_oil")) cold_limit = atoi(e);
        if (!strcmp(line, "turbo_hint")) turbo_on = strcmp(e, "off") != 0;
        if (!strcmp(line, "data_cap_mb")) cap_mb = atoi(e);
        if (!strcmp(line, "powertrain")) snprintf(said, sizeof said, "%.11s", e);
        if (!strcmp(line, "power_plus")) sign_set = !strcmp(e, "using") ? 1 : !strcmp(e, "charging") ? -1 : 0;
        if (!strcmp(line, "ask")) may_ask = strcmp(e, "off") != 0;
        if (!strcmp(line, "stand_minutes") && atof(e) >= 1) stand_min = atof(e);
    }
    if (f) fclose(f);
    if (!cap_mb) remove(path(data_dir, "removed.txt"));         /* no limit any more: the old months may come back */
    kind = powertrain();
    f = fopen(path(data_dir, "sign.txt"), "rb");
    if (f) { if (fgets(line, sizeof line, f)) learned = !strncmp(line, "using", 5) ? 1 : !strncmp(line, "charging", 8) ? -1 : 0; fclose(f); }
    f = fopen(path(data_dir, "settings.txt"), "rb");              /* from the page "Settings" */
    record = 1; limit = 35;
    while (f && fgets(line, sizeof line, f)) {
        if (!strncmp(line, "record=off", 10)) record = 0;
        if (!strncmp(line, "plug=", 5)) { limit = atoi(line + 5); if (limit < 0 || limit > 99) limit = 35; }
    }
    if (f) fclose(f);
}
static void changed_settings(void) {                             /* once a second */
    static long long stamp = -1;
    long long now = stamp_of(data_dir, "settings.txt");
    int was = record;
    if (now == stamp) return;
    stamp = now;
    settings();
    if (was && !record) { if (undecided) take_up(); else if (!finish(wall()) && !hold(wall())) save_current(); }       /* what was driven so far is kept, then nothing any more */
    if (!was && record) new_drive();                             /* a drive begins here */
}

static double from_file(const char *name, double otherwise) {     /* the first number in a small system file */
    double x = otherwise;
    FILE *f = fopen(name, "rb");
    if (f) { if (fscanf(f, "%lf", &x) != 1) x = otherwise; fclose(f); }
    return x;
}
static void status(double mono, double up, int on_line) {         /* once a minute, also when no page is open */
    double cpu = 0, load = from_file("/proc/loadavg", -1), degrees = from_file("/sys/class/thermal/thermal_zone0/temp", -99);
    long kb = 0;
#ifndef _WIN32
    struct rusage u;
    getrusage(RUSAGE_SELF, &u);
    cpu = u.ru_utime.tv_sec + u.ru_stime.tv_sec + (u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6;
    kb = u.ru_maxrss;
#endif
    len = 0;
    put("{\"t\":%.0f,\"up\":%.0f,\"copies\":%lu,\"kept\":%lu,\"lost\":%lu,\"bad\":%lu,\"cpu\":%.2f,\"kb\":%ld,\"online\":%d,\"data\":%d,\"record\":%d",
        mono, up, copies, kept, lost, bad, cpu, kb, on_line, data_ok && !holding, record);
    put(",\"asks\":%d,\"answers\":%d", asks, answers);
    if (volt_high > 0) put(",\"vlow\":%.2f,\"vhigh\":%.2f", volt_low, volt_high);
    if (load >= 0) put(",\"load\":%.2f", load);
    if (degrees > -99) put(",\"nac_c\":%.0f", degrees > 1000 ? degrees / 1000 : degrees);
    put("}\n");
    write_file(run_dir, "reader.json", out, len, 0);
}

static void motion(double mono, int on_line, int heard) {        /* for helper.sh: does the car stand? heard: it has said anything since the device was opened */
    const char *how = !known(F_SPEED) ? (on_line || !heard ? "unknown" : "stands") : speed() == 0 ? "stands" : on_line ? "moves" : "unknown";
    char line[40];
    int n = snprintf(line, sizeof line, "%.0f %s\n", floor(from_file("/proc/uptime", mono)), how);
    write_file(run_dir, "motion", line, n, 0);
}

static void ticks(double t) {                                    /* a log has no clock of its own: every full second up to t */
    static double tick = -1;
    if (tick < 0) tick = t;
    while (t - tick >= 1) { tick += 1; if (t - tick < 30) advance(tick); second(tick); if (sporting) sport_second(tick, 1); }
}
static int replay(const char *file, int raw, int cut) {
    static unsigned char block[1000];
    char line[200], hex[40];
    double t;
    unsigned id;
    FILE *f = fopen(file, "rb");
    if (!f) { perror(file); return 1; }
    replaying = 1;
    for (size_t n; raw && (n = fread(block, 1, sizeof block, f)) > 0; ) feed(block, (int)n);
    while (!raw && fgets(line, sizeof line, f)) {                /* the probe kit's log: "<seconds> <id> <data in hex>" */
        unsigned char data[8]; int n = 0;
        if (line[0] == '#' || sscanf(line, "%lf %x %39s", &t, &id, hex) != 3) continue;
        for (; n < 8 && strlen(hex) >= 2 * (size_t)n + 2 && sscanf(hex + 2 * n, "%2hhx", data + n) == 1; n++) ;
        ticks(t);
        message(t, (int)id, data, n);
    }
    fclose(f);
    live(last_t, 1); all_values(last_t); columns_file(); near_file(); corner_file();      /* as an open page would have seen it at the end */
    status(last_t, last_t, 1);
    motion(last_t, 1, 1);
    if (sporting) { sport_file(last_t, 1); sport_closed(last_t); }
    printf("%lu copies, %lu messages kept, %lu bytes skipped, %lu bad\n", copies, kept, lost, bad);
    if (epoch_closes()) { held_again(); return 0; }                                /* take_up() has closed it; if there was no room, it stays as it is */
    charge_end();
    save_current();
    if (!cut) finish(wall());
    return 0;
}

#ifndef _WIN32
static volatile sig_atomic_t stop;
static void on_signal(int s) { if (s != SIGALRM) stop = 1; }
static double monotonic(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }

static int open_device(void) {
    int f;
    do f = open(device, O_RDONLY | O_CLOEXEC); while (f < 0 && errno == EINTR && !stop);
    return f;
}
static void forget(void) {                                       /* the device was closed: what the car said is old when it is opened again */
    memset(seen, 0, sizeof seen);
    last_t = acc_t = paused = -1; acc = v_was = 0; seen_petrol = 0; volt_low = 99; volt_high = 0; gauge_moves = 0; car_min = wheel_was = -1; switched = went = 0; remind(0); memset(&ch, 0, sizeof ch);
    ask_at = -1; ask_first = 1;
    memset(&en, 0, sizeof en); en.wheel = en.mark = -1;          /* its way since the ignition is not known: the next one is sure again */
    new_drive();
}
static int run(void) {
    unsigned char b[4096];
    char what = 'l';
    int errors = 0, quiet = 0, open_page = 0, dev = -1, code = 0;
    double next = 0, wrote = 0, wrote_car = 0, wrote_drive = 0, alive = -60, offset = 0, copy_at = -1000, began = monotonic();
    int lock = open(path(run_dir, "garaged.lock"), O_RDWR | O_CREAT | O_CLOEXEC, 0644);
    if (lock < 0 || flock(lock, LOCK_EX | LOCK_NB)) { fprintf(stderr, "garaged: runs already, or no folder %s\n", run_dir); return 1; }
    struct sigaction a; memset(&a, 0, sizeof a);
    a.sa_handler = on_signal;                                    /* no SA_RESTART: a waiting read() comes back once a second */
    sigaction(SIGALRM, &a, 0); sigaction(SIGTERM, &a, 0); sigaction(SIGINT, &a, 0);
    signal(SIGPIPE, SIG_IGN); signal(SIGCHLD, SIG_IGN);
    remove(path(run_dir, "asked"));                              /* one from before counts for nothing */
    en.sure = -1;
    struct itimerval every = {{1, 0}, {1, 0}};
    setitimer(ITIMER_REAL, &every, 0);
    if (record && (dev = open_device()) < 0) { fprintf(stderr, "garaged: %s: %s\n", device, strerror(errno)); return 2; }
    while (!stop) {
        int n = -1;
        if (dev >= 0) n = (int)read(dev, b, sizeof b);
        else { pause(); errno = EINTR; }                         /* nothing to record and no page open: only the clock wakes it */
        double mono = monotonic();
        if (n > 0) {
            errors = 0;
            feed(b, n);
            offset = live_t - mono; copy_at = mono;
        } else if (n == 0 || (errno != EINTR && errno != EAGAIN)) {
            if (++errors > 30) { fprintf(stderr, "garaged: nothing to read any more\n"); code = 3; break; }      /* its start unit tries again */
            sleep(1);
        }
        int on_line = mono - copy_at < 5;                        /* the car sends something ten times a second while it is awake */
        silent = on_line || copy_at < 0 ? 0 : mono - copy_at;
        if (mono >= next) {
            next = mono + 1;
            changed_settings();
            if (on_line) { advance(mono + offset > last_t ? mono + offset : last_t); quiet = 0; }
            else if (!quiet) { save_current(); quiet = 1; }      /* the car went to sleep */
            if (copy_at > 0) second(mono + offset);
            ask_second(mono, on_line);
            int now = watched(mono, &what);
            if (now && !open_page) wrote = wrote_car = wrote_drive = 0;
            open_page = now;
            int corner = cornered(mono);
            if (!record && !open_page && !corner && dev >= 0) { close(dev); dev = -1; forget(); copy_at = -1000; on_line = 0; }
            if ((record || open_page || corner) && dev < 0) { dev = open_device(); errors = 0; }
            if (open_page) motion(mono, on_line, copy_at > 0);
            if (corner) corner_file();
            if (sporting != (open_page && what == 's')) {
                sporting = !sporting;
                if (sporting) sport_open(mono + offset); else sport_closed(mono + offset);
            }
            if (sporting) sport_second(mono + offset, on_line);
            if (mono - alive >= 60) {
                alive = mono;
                status(mono, mono - began, on_line);
            }
        }
        if (open_page) {
            double t = mono + offset;
            if (sporting) {
                if (((sp.fresh || sp.state == S_RUN) && mono - wrote >= 0.095) || mono - wrote >= 1) { sport_file(t, on_line); wrote = mono; }
            } else if ((fresh && mono - wrote >= 0.25) || mono - wrote >= 1) { live(t, on_line); wrote = mono; fresh = 0; }
            if ((what == 'c' || what == 'b') && mono - wrote_car >= 1) { all_values(t); wrote_car = mono; }
            if ((what == 'd' || what == 'b') && mono - wrote_drive >= 3) { if (what == 'b') near_file(); columns_file(); wrote_drive = mono; }
        }
    }
    if (sporting) sport_closed(live_t);
    charge_end();
    remind(0);
    save_current();                                              /* closed or continued after the next start */
    return code;
}
#endif

int main(int argc, char **argv) {
    const char *log = NULL;
    double epoch = -1;
    int raw = 0, cut = 0, wait_clock = 0;
    for (int i = 1; i + 1 < argc; i += 2) {
        const char *what = argv[i], *is = argv[i + 1];
        if (!strcmp(what, "-d")) device = is;
        else if (!strcmp(what, "-r")) run_dir = is;
        else if (!strcmp(what, "-D")) data_dir = is;
        else if (!strcmp(what, "-c")) config = is;
#ifndef _WIN32
        else if (!strcmp(what, "-a")) asker = is;
        else if (!strcmp(what, "-o")) release = is;
#endif
        else if (!strcmp(what, "-e")) epoch = atof(is);
        else if (!strcmp(what, "-k")) cut = atoi(is);
        else if (!strcmp(what, "-s")) sporting = atoi(is);
        else if (!strcmp(what, "-h")) heights = fopen(is, "rb");
        else if (!strcmp(what, "-w")) wait_clock = atoi(is);
        else if (!strcmp(what, "-u")) { nac_up = atof(is); en.sure = -1; }
        else if (!strcmp(what, "--replay")) log = is;
        else if (!strcmp(what, "--raw")) { log = is; raw = 1; }
        else { fprintf(stderr, "garaged: what is %s?\n", what); return 2; }
    }
    memset(first_of, 0xff, sizeof first_of);
    for (int f = FIELDS - 1; f >= 0; f--) first_of[FIELD[f].can] = (short)f;
    settings();
    climate_load(); early_load(); energy_load(); cell_load(); since_load();
    if (log && epoch >= 0) wall_fixed = epoch;
    for (int i = 0; i < HELD; i++) if (read_open(held_name(i)) > 0) { held[i] = d; waits[i] = 1; holding++; }
    new_drive();
    if (!record || (log && !wait_clock)) take_up();
    else undecided = stamp_of(data_dir, "current.bin") != 0;
    if (sporting) sport_open(0);
    if (log) return replay(log, raw, cut);
#ifdef _WIN32
    return 2;
#else
    return run();
#endif
}
