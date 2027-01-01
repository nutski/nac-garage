/*
 * garage-keys - prints what the NAC's programs say to each other on their message bus for a few seconds, to find out what a button makes the NAC say.
 * NAC Companion sends it into the NAC's memory, runs it and takes it away again. It only listens: it registers with no program and sends nothing but what the bus needs for that.
 *
 *   garage-keys [-b SOCKET] SECONDS        (1 to 30)
 *   0: done   2: not a number of seconds   3: no way to the bus   4: the line broke
 *
 * Announcements and requests from one program to another, as far as the bus lets it hear them; if it does not, the announcements alone.
 * Each one is two lines, the way dbus-monitor writes them as far as the app reads them: "signal ... interface=I; member=M" and its values.
 */
#include "line.h"

enum { MOST = 200000, LONGEST = 400 };                           /* all that is printed, and the values of one announcement */
static struct line hall = {-1, 0, 0, {0}};
static char out[LONGEST];
static size_t at;

static void add(const char *s) { while (*s && at < sizeof out - 1) { char c = *s++; out[at++] = (unsigned char)c < 32 ? ' ' : c; } }
static void add_number(long long n) { char t[32]; snprintf(t, sizeof t, "%lld", n); add(t); }
static const char *past(const char *k) {                        /* behind the one complete kind that begins at k */
    if (*k == 'a') return past(k + 1);
    if (*k != '(' && *k != '{') return *k ? k + 1 : k;
    int open = 0;
    do { if (*k == '(' || *k == '{') open++; else if (*k == ')' || *k == '}') open--; k++; } while (*k && open);
    return k;
}
static int boundary(char k) { return strchr("xtd({", k) ? 8 : strchr("nq", k) ? 2 : strchr("ygv", k) ? 1 : 4; }
static void align(struct words *w, int to) { w->i = (w->i + (size_t)to - 1) & ~(size_t)(to - 1); }
static unsigned long long raw(struct words *w, int size) {
    unsigned long long x = 0;
    align(w, size);
    if (w->bad || w->i + (size_t)size > w->n) { w->bad = 1; return 0; }
    for (int i = 0; i < size; i++) x |= (unsigned long long)w->at[w->i + i] << (8 * i);
    w->i += (size_t)size;
    return x;
}
static void value(struct words *w, const char *k, int deep) {   /* the value of the kind at k */
    if (w->bad || deep > 12 || at >= sizeof out - 1) return;
    switch (*k) {
    case 'y': add_number((long long)raw(w, 1)); break;
    case 'b': add(raw(w, 4) ? "true" : "false"); break;
    case 'n': add_number((short)raw(w, 2)); break;
    case 'q': add_number((long long)raw(w, 2)); break;
    case 'i': add_number((int)raw(w, 4)); break;
    case 'u': case 'h': add_number((long long)raw(w, 4)); break;
    case 'x': case 't': add_number((long long)raw(w, 8)); break;
    case 'd': { unsigned long long x = raw(w, 8); double d; char t[32]; memcpy(&d, &x, 8); snprintf(t, sizeof t, "%g", d); add(t); } break;
    case 's': case 'o': add("\""); add(text(w)); add("\""); break;
    case 'g': case 'v': {
        size_t n = w->i < w->n ? w->at[w->i] : 0;
        if (w->i + n + 2 > w->n || w->at[w->i + n + 1]) { w->bad = 1; return; }
        const char *kinds = (const char *)w->at + w->i + 1;
        w->i += n + 2;
        if (*k == 'g') add(kinds); else value(w, kinds, deep + 1);
    } break;
    case 'a': {
        uint32_t bytes = number(w);
        align(w, boundary(k[1]));
        size_t end = w->i + bytes;
        if (w->bad || end > w->n) { w->bad = 1; return; }
        add("[");
        for (int i = 0; w->i < end && !w->bad; i++) {
            if (i == 16 || at >= sizeof out - 1) { add(" ..."); w->i = end; break; }
            if (i) add(" ");
            value(w, k + 1, deep + 1);
        }
        add("]");
    } break;
    case '(': case '{':
        align(w, 8);
        add("(");
        for (const char *p = k + 1; *p && *p != ')' && *p != '}' && !w->bad; p = past(p)) {
            if (p != k + 1) add(" ");
            value(w, p, deep + 1);
        }
        add(")");
        break;
    default: w->bad = 1;
    }
}
static size_t show(const struct message *m) {                   /* -> the characters printed */
    struct words w = m->body;
    at = 0;
    for (const char *k = m->kinds; *k && !w.bad; k = past(k)) { if (at) add(" "); value(&w, k, 0); }
    out[at] = 0;
    int n = printf("signal interface=%s; member=%s\n   %s\n", m->who, m->what, out);
    return n > 0 ? (size_t)n : 0;
}

int main(int argc, char **argv) {
    const char *bus = "/run/dbus/system_bus_socket", *all_of_it = "eavesdrop='true'", *announced = "type='signal'";
    unsigned char b[100];
    struct message m;
    int is;
    if (argc > 2 && !strcmp(argv[1], "-b")) { bus = argv[2]; argv += 2; argc -= 2; }
    int seconds = argc == 2 ? atoi(argv[1]) : 0;
    if (seconds < 1 || seconds > 30) { fprintf(stderr, "garage-keys SECONDS\n"); return 2; }
    prctl(PR_SET_PDEATHSIG, SIGTERM);
    signal(SIGPIPE, SIG_IGN);
    signal(SIGALRM, SIG_DFL);
    alarm((unsigned)seconds + 25);                              /* whatever happens: then it is over */
    hall.f = dial(bus);
    is = hall.f >= 0 && welcome(hall.f) && hello(hall.f) && answer(&hall, &m) == 1 ? 0 : -1;
    for (int i = 0; i < 2 && !is; i++)                          /* 0 from answer(): this rule is refused, try the narrower one */
        is = call(hall.f, "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "AddMatch", 0, "s", b, put_text(b, 0, i ? announced : all_of_it)) ? answer(&hall, &m) : -1;
    if (is != 1) {
        fprintf(stderr, "garage-keys: no way to the NAC's programs\n");
        return 3;
    }
    patience(hall.f, 1);
    size_t printed = 0, skip = 0;                               /* skip: what is left of a message too long to be kept */
    for (double end = now() + seconds; now() < end && printed < MOST; ) {
        memmove(hall.room, hall.room + hall.used, hall.have - hall.used);
        hall.have -= hall.used; hall.used = 0;
        if (skip) {
            size_t n = skip < hall.have ? skip : hall.have;
            hall.used = n; skip -= n;
            if (n) continue;
        } else {
            size_t all = one_message(hall.room, hall.have, sizeof hall.room, &m);
            if (all == NO_MESSAGE) return 4;
            if (all > sizeof hall.room) { skip = all; continue; }
            if (all) {
                hall.used = all;
                if (m.kind == ANNOUNCEMENT || m.kind == CALL) printed += show(&m);
                continue;
            }
        }
        long n = (long)hear(hall.f, hall.room + hall.have, sizeof hall.room - hall.have);
        if (!n) return 4;
        if (n < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR) return 4;
        if (n > 0) hall.have += (size_t)n;
    }
    hang(&hall);
    return 0;
}
