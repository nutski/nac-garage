/* corner.c - the helper of mod 29 (the corner over Android Auto and CarPlay). It
 *   - looks whether the phone fills the screen (mod 03's flag and the last line of its log), because only then there is a corner,
 *   - reads the touch screen meanwhile, beside everybody else and without taking anything away: a finger that comes down from the upper edge at the right
 *     shows the corner or takes it away; one that pushes it up takes it away too,
 *   - asks Garage's recorder for battery, range and outside temperature while the corner is there, and hands them to the page in the right climate band:
 *       T/nacu29      "0", or "1;SOC;KM;TEMP;CHARGING;KW;DRIVEKM;PER100": "1;71;148;8.5;0;~12;11.6;18.4". What is not known is empty, what is worked out has "~" before it.
 * It never writes anywhere else but into T and the file that keeps "shown or not" over a restart. While no phone is on the screen it wakes once a second, for one look.
 *
 *   nacu29-corner [-t TMP] [-i TOUCH-DEVICE] [-k KEPT-FILE] [-a]     -a: always there, without the swipe
 *   nacu29-corner -w [-i DEVICE]                                    only says what it sees of the fingers, for 30 seconds: to try it in the car
 * -DPC_TEST: "--play FILE" plays touches and files out of a list instead (tests/corner_test.py). */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#ifndef _WIN32
#include <poll.h>
#include <signal.h>
#include <sys/ioctl.h>
#endif

enum { SLOTS = 10, WIDE = 1920, TALL = 720,
       EDGE = 50,                                                /* the finger comes from the upper edge: it is first seen this close to it */
       LEFT = 1280,                                              /* ... in the right third */
       WAY = 150,                                                /* and goes down at least so far */
       PANEL_X = 1600, PANEL_Y = 190, UP = 70 };                 /* where the corner is, and how far it has to be pushed up */
static const double QUICK = 1.2;                                 /* seconds a swipe takes at most */

static char tmp_dir[200] = "/tmp", device[200] = "/dev/input/handwriting0", kept[300] = "";
static int always, shown = 1, watching;
static int max_x = 799, max_y = 799;                             /* the range of the touch screen's numbers; asked from the device */

/* ---- the fingers ---- */
static struct finger { int down, x, y, fresh; double x0, y0, t0; int done; } finger[SLOTS];
static int slot, others;                                         /* others: more than one finger since the first one came down: no swipe */
static double blind = -100;                                      /* until then nobody knows which fingers are down */

static double across(int v) { return (double)v * (WIDE - 1) / (max_x > 0 ? max_x : 1); }
static double down(int v) { return (double)v * (TALL - 1) / (max_y > 0 ? max_y : 1); }

static int frame(double t) {                                     /* everything about this moment is known: 1 = the corner is asked for or sent away */
    int n = 0, act = 0;
    for (int i = 0; i < SLOTS; i++) n += finger[i].down;
    if (n > 1 || t < blind) others = 1;
    for (int i = 0; i < SLOTS; i++) {
        struct finger *f = &finger[i];
        if (!f->down) continue;
        double x = across(f->x), y = down(f->y);
        if (f->fresh) { f->fresh = 0; f->x0 = x; f->y0 = y; f->t0 = t; f->done = 0; if (watching) printf("%.2f finger %d at %.0f, %.0f\n", t, i, x, y); continue; }
        if (f->done || others || t - f->t0 > QUICK) continue;
        double dx = x - f->x0, dy = y - f->y0;
        if (dx < 0) dx = -dx;
        if ((f->y0 <= EDGE && f->x0 >= LEFT && dy >= WAY && dx <= dy * 0.7) || (shown && f->x0 >= PANEL_X && f->y0 <= PANEL_Y && dy <= -UP && dx <= -dy * 0.7)) { f->done = 1; act = 1; }
    }
    if (!n) others = 0;
    return act;
}
static int event(double t, int type, int code, int value) {
    if (type == 3) {                                             /* EV_ABS */
        if (code == 0x2f) { slot = value; return 0; }
        if (slot < 0 || slot >= SLOTS) return 0;
        struct finger *f = &finger[slot];
        if (code == 0x39) { if (value < 0) f->down = 0; else if (!f->down) f->down = f->fresh = 1; }
        else if (code == 0x35) f->x = value;
        else if (code == 0x36) f->y = value;
    } else if (type == 0 && code == 0) return frame(t);
    else if (type == 0 && code == 3) { memset(finger, 0, sizeof finger); others = 1; blind = t + 3; }       /* SYN_DROPPED: something was missed, and a finger may still be down */
    return 0;
}
static void no_fingers(void) { memset(finger, 0, sizeof finger); slot = 0; others = 0; }

/* ---- the files ---- */
static const char *in_tmp(const char *name) { static char at[4][300]; static int k; k = (k + 1) % 4; snprintf(at[k], sizeof at[k], "%s/%s", tmp_dir, name); return at[k]; }
static int read_file(const char *name, char *to, int room, long from_end) {
    FILE *f = fopen(name, "rb");
    to[0] = 0;
    if (!f) return -1;
    if (from_end > 0 && (fseek(f, 0, SEEK_END) || fseek(f, ftell(f) > from_end ? -from_end : -ftell(f), SEEK_END))) rewind(f);
    int n = (int)fread(to, 1, (size_t)room - 1, f);
    fclose(f);
    to[n < 0 ? 0 : n] = 0;
    return n;
}
static int write_file(const char *name, const char *text, int flash) {              /* whole or not at all: the page never sees half of it */
    char part[320];
    snprintf(part, sizeof part, "%s.new", name);
    int f = open(part, O_WRONLY | O_CREAT | O_TRUNC, 0644), n = (int)strlen(text);
    if (f < 0) return -1;
    int ok = write(f, text, (unsigned)n) == n;
#ifndef _WIN32
    if (flash) ok = fsync(f) == 0 && ok;
#endif
    if (close(f) || !ok) { remove(part); return -1; }
#ifdef _WIN32
    remove(name);
#endif
    return rename(part, name);
}

/* Does the phone fill the screen? The flag alone is not enough: Garage (Horizon, Live, the games) and the camera of mod 08 set it to 1 too.
 * The last line " state N (why)" of mod 03's log is what its watcher itself wants, and names the screen: INTERNET_0033 Android Auto, INTERNET_0008 and _6003 CarPlay. */
static int phone(void) {
    char text[1700], flag[8];
    struct stat st;
    if (read_file(in_tmp("nacu-projection"), flag, sizeof flag, 0) < 1 || flag[0] != '1') return 0;
    if (!stat(in_tmp("nacu08-cam-panels"), &st)) return 0;
    char *last = 0;
    for (int k = 0; k < 2 && !last; k++) {                       /* begun anew a moment ago, and no state in it yet: then the one before */
        if (read_file(in_tmp(k ? "nacu-projection.log.1" : "nacu-projection.log"), text, sizeof text, 1600) < 1) continue;
        for (char *p = text; (p = strstr(p, " state ")); p += 7) if (p[7] >= '0' && p[7] <= '2' && p[8] == ' ' && p[9] == '(') last = p;
    }
    if (!last || last[7] != '1') return 0;
    char *end = strchr(last, '\n');
    if (end) *end = 0;
    if (strstr(last, "state kept")) return 1;                    /* mod 03's watcher was started anew in the middle of it */
    return strstr(last, "INTERNET_") && !strstr(last, "DRIVE_");
}
enum { ABOUT = 1, MINUS = 2, POINT = 4 };                       /* what may stand in a value beside its digits: "~" before, "-" before, a point */
static int number(const char *w, char *to, int may) {            /* only what is a number gets to the page */
    int n = 0, digits = 0;
    const char *p = w;
    if (*p == '~' && (may & ABOUT)) to[n++] = *p++;
    if (*p == '-' && (may & MINUS)) to[n++] = *p++;
    for (; *p && n < 7; p++) { if ((*p < '0' || *p > '9') && !((may & POINT) && *p == '.')) { to[0] = 0; return 0; } digits += *p != '.'; to[n++] = *p; }
    to[n] = 0;
    return *p == 0 && digits;
}
static double asked = -100;
static void values(double t, char *out, int room) {              /* Garage's recorder writes T/garage/corner once a second as long as T/garage/corner.ask is touched */
    static const int may[7] = {ABOUT, 0, MINUS | POINT, 0, ABOUT | MINUS, POINT, POINT};       /* level, km, temperature, charging; kW, km of this drive, kWh/100 km (Garage 2.8) */
    char text[96], w[7][20] = {"", "", "", "", "", "", ""}, is[7][12] = {"", "", "", "", "", "", ""};
    struct stat st;
    if (t - asked >= 3) { write_file(in_tmp("garage/corner.ask"), "1\n", 0); asked = t; }
    if (!stat(in_tmp("garage/corner"), &st) &&
#ifndef PC_TEST
        time(NULL) - st.st_mtime < 15 && st.st_mtime - time(NULL) < 15 &&           /* an old one: the recorder does not run */
#endif
        read_file(in_tmp("garage/corner"), text, sizeof text, 0) > 0 && sscanf(text, "%19s %19s %19s %19s %19s %19s %19s", w[0], w[1], w[2], w[3], w[4], w[5], w[6]) >= 4)
        for (int i = 0; i < 7; i++) if (!number(w[i], is[i], may[i])) is[i][0] = 0;
    snprintf(out, (size_t)room, "1;%s;%s;%s;%s;%s;%s;%s\n", is[0], is[1], is[2], is[3], is[4], is[5], is[6]);
}
static char told[96] = "?";
static void tell_page(const char *text) {
    if (!strcmp(text, told)) return;
    if (!write_file(in_tmp("nacu29"), text, 0)) snprintf(told, sizeof told, "%s", text);
#ifdef PC_TEST
    printf("%s", text);
#endif
}
static int turn(void) {                                          /* there or away, as you left it: also after the next start of the car */
    shown = !shown;
    if (*kept) write_file(kept, shown ? "1\n" : "0\n", 1);
    return shown;
}
static int look(double t) {                                      /* a few times a second while the phone is there, else once: 1 = the phone is there */
    char line[96];
    int there = phone();
    if (!there || !(shown || always)) tell_page("0\n");
    else { values(t, line, sizeof line); tell_page(line); }
    return there;
}

#ifdef PC_TEST
static int play(const char *file) {                              /* "TIME e TYPE CODE VALUE", "TIME w FILE TEXT", "TIME x FILE"; in between it looks four times a second */
    char line[400], name[100], text[300];
    double t, at = 0;
    int a, b, c;
    FILE *f = fopen(file, "r");
    if (!f) return 1;
    while (fgets(line, sizeof line, f)) {
        if (sscanf(line, "%lf", &t) != 1) continue;
        for (; at + 0.25 <= t; at += 0.25) { printf("@%.2f ", at); look(at); printf("\n"); }
        if (sscanf(line, "%*f e %d %d %d", &a, &b, &c) == 3) { if (event(t, a, b, c) && phone()) { printf("@%.2f TURN ", t); turn(); look(t); printf("\n"); } }
        else if (sscanf(line, "%*f w %99s %299[^\n]", name, text) == 2) { FILE *g = fopen(in_tmp(name), "wb"); if (g) { fprintf(g, "%s\n", text); fclose(g); } }
        else if (sscanf(line, "%*f x %99s", name) == 1) remove(in_tmp(name));
    }
    fclose(f);
    printf("@%.2f ", at); look(at); printf("\n");
    return 0;
}
#else
struct input { long sec, usec; unsigned short type, code; int value; };
struct range { int value, min, max, fuzz, flat, res; };
static volatile sig_atomic_t stop;
static void on_signal(int s) { stop = 1; }
static double now(void) { struct timespec x; clock_gettime(CLOCK_MONOTONIC, &x); return (double)x.tv_sec + (double)x.tv_nsec / 1e9; }
static int open_touch(void) {
    struct range r;
    int f = open(device, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (f < 0) return -1;
    no_fingers();
    if (!ioctl(f, 0x80184575, &r) && r.max > 0) max_x = r.max;   /* EVIOCGABS(ABS_MT_POSITION_X) */
    if (!ioctl(f, 0x80184576, &r) && r.max > 0) max_y = r.max;
    return f;
}
static int touches(int f, double t) {                            /* -1: the device is gone; else how often the corner was turned */
    struct input e[32];
    int turned = 0;
    for (;;) {
        int n = (int)read(f, e, sizeof e);
        if (n <= 0) return n < 0 && (errno == EAGAIN || errno == EINTR) ? turned : -1;
        for (int i = 0; i < n / (int)sizeof e[0]; i++) turned += event(t, e[i].type, e[i].code, e[i].value);
    }
}
static int run(void) {
    int f = -1, there = 0, said = 0;
    double next = 0, tried = -100;
    struct sigaction a;
    memset(&a, 0, sizeof a); a.sa_handler = on_signal;
    sigaction(SIGTERM, &a, 0); sigaction(SIGINT, &a, 0); signal(SIGPIPE, SIG_IGN);
    while (!stop) {
        double t = now();
        if (t >= next) {
            there = look(t);
            next = t + (there ? 0.25 : 1);
            if (there && !always && f < 0 && t - tried > 5) {
                tried = t;
                if ((f = open_touch()) < 0 && !said) { said = 1; fprintf(stderr, "nacu29-corner: %s: %s. No swipe; the corner stays as it was\n", device, strerror(errno)); }
            }
            if (!there && f >= 0) { close(f); f = -1; tried = -100; }              /* nobody else's touches are looked at */
        }
        struct pollfd p = {f, POLLIN, 0};
        int wait = (int)((next - now()) * 1000);
        if (poll(&p, f >= 0 ? 1 : 0, wait < 1 ? 1 : wait) > 0) {
            int n = touches(f, now());
            if (n < 0) { close(f); f = -1; }
            else if (n % 2) { turn(); next = 0; }
        }
    }
    write_file(in_tmp("nacu29"), "0\n", 0);
    return 0;
}
static int watch(void) {
    int f = open_touch(), turned = 0;
    if (f < 0) { printf("%s: %s\n", device, strerror(errno)); return 1; }
    printf("%s: numbers up to %d and %d. 30 seconds: please swipe from the upper edge at the right\n", device, max_x, max_y); fflush(stdout);
    for (double end = now() + 30; now() < end; ) {
        struct pollfd p = {f, POLLIN, 0};
        if (poll(&p, 1, 500) <= 0) continue;
        int n = touches(f, now());
        if (n < 0) { printf("the device is gone\n"); return 1; }
        if (n) { printf("A SWIPE\n"); turned += n; }
        fflush(stdout);
    }
    printf("%d swipes\n", turned);
    return 0;
}
#endif

int main(int argc, char **argv) {
    char text[8];
    const char *list = 0;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "-a")) always = 1;
        else if (!strcmp(argv[i], "-w")) watching = 1;
        else if (i + 1 < argc && !strcmp(argv[i], "-t")) snprintf(tmp_dir, sizeof tmp_dir, "%s", argv[++i]);
        else if (i + 1 < argc && !strcmp(argv[i], "-i")) snprintf(device, sizeof device, "%s", argv[++i]);
        else if (i + 1 < argc && !strcmp(argv[i], "-k")) snprintf(kept, sizeof kept, "%s", argv[++i]);
        else if (i + 1 < argc && !strcmp(argv[i], "--play")) list = argv[++i];
        else { fprintf(stderr, "nacu29-corner: what is %s?\n", argv[i]); return 2; }
    }
    if (*kept && read_file(kept, text, sizeof text, 0) > 0 && text[0] == '0') shown = 0;
#ifdef PC_TEST
    return list ? play(list) : 2;
#else
    (void)list;
    return watching ? watch() : run();
#endif
}
