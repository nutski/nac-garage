/*
 * garage-seat - opens the car's own massage screen of a front seat. The massage tiles start it (car/run/helper.sh), once for each tap.
 * "garage.cmd CAR massage SEAT" sends it into the NAC's memory, runs it once and takes it away again: a test that needs no Garage on the car.
 *
 *   garage-seat [-b SOCKET] driver|passenger
 *   0: the NAC has passed it on to the program with the massage screens   1: it has not   2: not a seat   3: the NAC's screen manager is not there   4: the line broke
 *
 * Why not by way of i-Cockpit Amplify, as the tiles did it before: a car without Amplify (a 508 PSE) never shows Amplify's page, but it has the same massage screens. The buttons of the
 * seats have an event each (INFO_PUSH_MASSAGING_DRIVER, _PASSENGER), and the NAC's screen manager takes such an event from any program that is registered with it: that is how the
 * NAC's own pages open each other. The program with the massage screens still looks itself whether the seat is coded and has said a valid program, and stays away if not.
 *
 * IN THIS ORDER, as the NAC's own programs do it: allocateBroker, sltStartSession, the event, sltStopSession, deallocateBroker. Without the first one the screen manager would keep
 * us under the name that means "everybody", and take away everybody's buttons when we leave. If this program is ended in between, the screen manager sees that our connection is
 * gone and does the last two itself. It starts no program and starts no massage.
 *
 * Read in libHMIMasterLib.so, libHmiCommon.so, libHmiAfwkService.so and libPpsHMILib.so; the same in 44.06.44.22 and 44.07.33.32.
 */
#include "line.h"

#define BUS "org.freedesktop.DBus"
#define SCREENS "org.ovip.uifwk"
#define BROKER SCREENS ".clientbroker"
enum { SHORT_PRESS = 5, FROM_A_PROGRAM = 0x10000, SECONDS = 3 };
static const struct seat { const char *name; int button, screen; } seats[] = { {"driver", 42, 47}, {"passenger", 43, 48} };     /* the event of the button, and the command that comes of it */
static struct line hall = {-1, 0, 0, {0}};

static size_t put_us(unsigned char *b, const char *us) {        /* who we are, in the shape the screen manager wants: a value of any kind, in it a structure, in it a text */
    memcpy(b, "\3(s)\0\0\0\0", 8);
    return put_text(b, 8, us);
}
static int tell_screens(const char *what, const char *kinds, const unsigned char *b, size_t n) { return call(hall.f, SCREENS, "/Public/Broker", BROKER, what, QUIET | NOBODY, kinds, b, n); }

static int runs(void) {                                         /* 1 the screen manager is there, 0 not, -1 the line is dead */
    unsigned char b[80];
    struct message m;
    int is = call(hall.f, BUS, "/org/freedesktop/DBus", BUS, "NameHasOwner", 0, "s", b, put_text(b, 0, SCREENS)) ? answer(&hall, &m) : -1;
    return is < 1 ? is : !strcmp(m.kinds, "b") && number(&m.body) == 1;
}
static int any(struct words *w, char *kinds) {                  /* goes into a value of any kind: 1, and w stands before what is in it */
    size_t n = w->i < w->n ? w->at[w->i] : 0;
    if (w->bad || !n || n > 15 || w->i + n + 2 > w->n || w->at[w->i + n + 1]) return 0;
    memcpy(kinds, w->at + w->i + 1, n + 1);
    w->i += n + 2;
    if (*kinds == '(') w->i = (w->i + 7) & ~(size_t)7;
    return 1;
}
static int passed_on(const struct message *m, int screen) {     /* "sgnInputCmdReceived": to whom, the command, more about it */
    struct words w = m->body;
    char kinds[16];
    if (m->kind != ANNOUNCEMENT || strcmp(m->who, BROKER) || strcmp(m->what, "sgnInputCmdReceived") || strcmp(m->kinds, "vvv")) return 0;
    if (!any(&w, kinds) || strcmp(kinds, "(s)")) return 0;
    text(&w);
    if (!any(&w, kinds) || *kinds != '(' || !strchr("iu", kinds[strspn(kinds, "(")])) return 0;              /* the command comes first, on its own or in a structure of its own */
    return number(&w) == (uint32_t)screen && !w.bad;
}
static int heard(int screen) {                                  /* 1 the NAC has passed the command on, 0 not within SECONDS, -1 the line is dead */
    struct message m;
    patience(hall.f, 1);
    for (double end = now() + SECONDS; now() < end; ) {
        memmove(hall.room, hall.room + hall.used, hall.have - hall.used);
        hall.have -= hall.used; hall.used = 0;
        size_t all = one_message(hall.room, hall.have, sizeof hall.room, &m);
        if (all == NO_MESSAGE || all > sizeof hall.room) return -1;
        if (all) {
            hall.used = all;
            if (passed_on(&m, screen)) return 1;
            continue;
        }
        long n = (long)hear(hall.f, hall.room + hall.have, sizeof hall.room - hall.have);
        if (!n) return -1;
#ifndef _WIN32
        if (n < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR) return -1;
#endif
        if (n > 0) hall.have += (size_t)n;
    }
    return 0;
}

int main(int argc, char **argv) {
    const char *bus = "/run/dbus/system_bus_socket", *rule = "type='signal',interface='" BROKER "',member='sgnInputCmdReceived'";
    const struct seat *seat = NULL;
    unsigned char b[400];
    char us[40], address[100];
    struct message m;
    if (argc > 2 && !strcmp(argv[1], "-b")) { bus = argv[2]; argv += 2; argc -= 2; }
    for (int i = 0; i < 2 && argc == 2; i++) if (!strcmp(argv[1], seats[i].name)) seat = seats + i;
    if (!seat) { fprintf(stderr, "garage-seat driver|passenger\n"); return 2; }
#ifndef _WIN32
    prctl(PR_SET_PDEATHSIG, SIGTERM);
    signal(SIGPIPE, SIG_IGN);
    signal(SIGALRM, SIG_DFL);
    alarm(40);                                                  /* whatever happens: then it is over */
#endif
    hall.f = dial(bus);
    if (hall.f < 0 || !welcome(hall.f) || !hello(hall.f) || answer(&hall, &m) != 1) { fprintf(stderr, "garage-seat: no way to the NAC's programs\n"); return 3; }
    snprintf(address, sizeof address, "%s", text(&m.body));
    int is = m.body.bad || !*address ? -1 : runs();
    if (is < 1) { fprintf(stderr, "garage-seat: the screen manager is not there\n"); return is ? 4 : 3; }
    if (!call(hall.f, BUS, "/org/freedesktop/DBus", BUS, "AddMatch", 0, "s", b, put_text(b, 0, rule)) || answer(&hall, &m) != 1) return 4;
    snprintf(us, sizeof us, "garage-%ld-0", (long)getpid());    /* name, number of the program, number of the connection: the NAC's own way */
    size_t n = put_us(b, us);
    int good = tell_screens("allocateBroker", "v", b, n);
    size_t k = put_number(b, put_text(b, put_text(b, n, "garage"), address), 0);       /* 0: not one of the NAC's inner programs */
    good = good && tell_screens("sltStartSession", "vssb", b, k);
    k = put_number(b, n, (uint32_t)(FROM_A_PROGRAM | seat->button << 8 | SHORT_PRESS));
    good = good && tell_screens("sltForceInputNotification", "vi", b, k);
    is = good ? heard(seat->screen) : -1;
    patience(hall.f, 10);
    good = is >= 0 && tell_screens("sltStopSession", "v", b, n) && tell_screens("deallocateBroker", "v", b, n) && runs() >= 0;      /* an answer to the last: the ones before it have gone out */
    hang(&hall);
    if (!good) { fprintf(stderr, "garage-seat: the line broke\n"); return 4; }
    printf("%s\n", is ? "passed on" : "nobody took it");
    return !is;
}
