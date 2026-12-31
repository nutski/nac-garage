/*
 * early.h - part of garaged: the battery's level right after the start, and a few other values that the car only sends when they change.
 *
 * On the e-2008 the first battery level came almost six minutes after the start of a recording (28 December 2026). Two ways help over that time:
 *
 *   1. garage-ask (ask.c) asks the NAC's sensor service, which has listened since the NAC started, for the last value of each. garaged starts it five
 *      seconds after the first messages, only for what has not come by itself, and takes its answer out of RUN/asked. What the car says later counts more.
 *   2. Until then, or if there is no answer: the level and the range that were last known together (DATA/battery.txt). As soon as the range of now is
 *      known the level is worked out from it, so a charge in between shows. The pages get it as "socabout" and mark it so; nothing else is worked out from it.
 *      The 508 has a few km only, in steps of 2: below 6 km they say too little about its level, and then there is none until the car says it.
 *
 * For what it has not heard yet the service has an answer of its own (its own program, tried on the PC on 29 December 2026): 0 or "none" for all of these, and that
 * falls away below. Not asked are the tyres: there it says "OK, and watched", and neither car has ever sent a word about them.
 *
 * "ask=off" in garage.conf leaves the first way out.
 *
 * The service knows the signals by numbers, and those are others in each firmware. ASK and FIELD use the numbers of 44.07.33.32; the NAC is
 * asked with its own (tools/signals.csv), and on a firmware that is not in that list it is not asked at all.
 */
static const short ASK[] = {744, 346, 838, 806, 807, 809, 810, 631, 632, 633};       /* battery, range, drive mode, trips, service */
enum { ASKS = (int)(sizeof ASK / sizeof *ASK), RUNS = 6 };       /* RUNS: the service opens a new door each time, so only that often until the next start of the NAC */
static const short ASK_4406[] = {729, 340, 823, 791, 792, 794, 795, 618, 619, 620};     /* the same signals on 44.06.44.22, in the same order */
_Static_assert(sizeof ASK_4406 == sizeof ASK, "one number of 44.06.44.22 for each of ASK");
static const char *release = "/etc/os-release";
static const short *numbers(void) {                              /* the NAC's own numbers for ASK; NULL: a firmware they are not known for */
    static const short *found;
    static int looked;
    if (looked) return found;
    char line[200];
    FILE *f = fopen(release, "rb");
    while (f && fgets(line, sizeof line, f)) {
        if (strncmp(line, "BUILD_ID=", 9)) continue;
        if (strstr(line, "NAC_SOC_SYS_44.07.33.32_")) found = ASK;
        else if (strstr(line, "NAC_SOC_SYS_44.06.44.22_")) found = ASK_4406;
    }
    if (f) fclose(f);
    looked = 1;
    return found;
}
static int may_ask = 1, asks, answers;                           /* answers: values that came this way */
static struct { int level, range; } last;                        /* %, and the range as the car sends it. 0 = not known */

static void level(double x) { if (d.soc0 < 0) d.soc0 = x; d.soc1 = x; }
static void asked(void) {
    int number;
    unsigned long long x;
    const short *own = numbers();
    FILE *f = own ? fopen(path(run_dir, "asked"), "rb") : NULL;
    if (!f) return;
    while (fscanf(f, "%d %llu %*d", &number, &x) == 2) {
        int k = 0;
        int at = 0;
        while (at < ASKS && own[at] != number) at++;
        if (at == ASKS) continue;
        number = ASK[at];                                        /* back to the numbers of FIELD */
        while (k < FIELDS && FIELD[k].number != number) k++;
        if (k == FIELDS || seen[k] || !x || x >> FIELD[k].bits || x == FIELD[k].none1 || x == FIELD[k].none2) continue;
        val[k] = x; seen[k] = 1; fresh = 1; answers++;
        if (k == F_SOC) level((double)x);
    }
    fclose(f);
    remove(path(run_dir, "asked"));
}
static int level_about(void) {                                   /* -1: the car has said it, or nothing is known */
    if (known(F_SOC) || last.level < 1 || fuel_only()) return -1;
    double x = last.level;
    if (kind == HYBRID && known(F_RANGE) && (int)val[F_RANGE] != last.range && (val[F_RANGE] < 3 || last.range < 3)) return -1;
    if (last.range > 0 && known(F_RANGE)) x = x * (double)val[F_RANGE] / last.range;
    return x < 1 ? 1 : x > 100 ? 100 : (int)(x + 0.5);
}
static void early_save(void) {                                   /* with the open drive: at most every five minutes, and when the ignition goes off */
    char line[60];
    int range = known(F_RANGE) ? (int)val[F_RANGE] : 0;
    if (!known(F_SOC) || ((int)val[F_SOC] == last.level && range == last.range)) return;
    last.level = (int)val[F_SOC]; last.range = range;
    write_file(data_dir, "battery.txt", line, sprintf(line, "level=%d\nrange=%d\n", last.level, last.range), 1);
}
static void early_load(void) {
    char line[60];
    FILE *f = fopen(path(data_dir, "battery.txt"), "rb");
    while (f && fgets(line, sizeof line, f)) { sscanf(line, "level=%d", &last.level); sscanf(line, "range=%d", &last.range); }
    if (f) fclose(f);
    if (last.level < 0 || last.level > 100) last.level = 0;
}
#ifndef _WIN32
static const char *asker = "/opt/garage/bin/garage-ask";
static double ask_at = -1;                                       /* -1: the car has said nothing yet since the device was opened */
static int ask_first = 1;
static void ask_second(double mono, int on_line) {
    char number[ASKS][8], file[400], *with[ASKS + 6];
    int n = 0, battery = !fuel_only() && !known(F_SOC);
    const short *own = numbers();
    if (!on_line || !may_ask || !own || asks >= RUNS) return;
    if (ask_at < 0) ask_at = mono + 5;
    if (mono < ask_at || (!ask_first && !battery)) return;       /* after the first time only the battery is worth it */
    snprintf(file, sizeof file, "%s", path(run_dir, "asked"));
    with[n++] = (char *)asker; with[n++] = "-t"; with[n++] = battery ? "60" : "1"; with[n++] = "-o"; with[n++] = file;
    int before = n;
    for (int i = 0; i < ASKS; i++) {
        int k = 0;
        while (k < FIELDS && FIELD[k].number != ASK[i]) k++;
        if (k == FIELDS || seen[k] || (fuel_only() && (k == F_SOC || k == F_RANGE))) continue;
        snprintf(number[i], sizeof number[i], "%d", own[i]);
        with[n++] = number[i];
    }
    with[n] = NULL;
    ask_at = mono + (90 << asks);                                /* the next time after 1.5, 3, 6, 12, 24 minutes */
    ask_first = 0;
    if (n == before) return;
    asks++;
    if (!fork()) { execv(asker, with); _exit(127); }             /* garage-ask ends by itself; nobody waits for it */
}
#endif
