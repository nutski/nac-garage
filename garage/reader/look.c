/*
 * garage-look - what the NAC's sensor service has heard from the car, signal by signal. For "garage.cmd CAR snapshot" only: the laptop sends it into the NAC's memory,
 * runs it once and takes it away again. It is never installed.
 *
 *   garage-look [-b SOCKET] NUMBER|FROM-TO...      ->  one line each: NUMBER VALUE STATE; NUMBER - when nothing was heard; NUMBER ? when the service does not know it
 *
 * It asks with the same three questions as garage-ask (ask.c, from which it takes them) and like that sets nothing. One line of its own, one number at a time.
 * Other than garage-ask it also says zeros and "all ones".
 */
#define main garage_ask
#include "ask.c"
#undef main

int main(int argc, char **argv) {
    int said = 0;
#ifndef _WIN32
    prctl(PR_SET_PDEATHSIG, SIGTERM);
    signal(SIGPIPE, SIG_DFL);                                   /* the laptop is gone: then so is this */
    signal(SIGALRM, SIG_DFL);
    alarm(90);
#endif
    int i = 1;
    if (argc > 2 && !strcmp(argv[1], "-b")) { bus = argv[2]; i = 3; }
    if (i >= argc) { fprintf(stderr, "garage-look NUMBER|FROM-TO...\n"); return 2; }
    if (own_line() != 1) { fprintf(stderr, "garage-look: the sensor service does not answer\n"); return 1; }
    for (; i < argc; i++) {
        int from = atoi(argv[i]), to = strchr(argv[i], '-') ? atoi(strchr(argv[i], '-') + 1) : from;
        for (int n = from; n >= 0 && n <= to; n++) {
            unsigned long long value = 0;
            int state = -9999, is = signal_of(n, &value, &state);
            if (is == -2) { fprintf(stderr, "garage-look: the line broke off at %d\n", n); return 1; }
            if (is == -1) printf("%d ?\n", n);
            else if (state == -9999) printf("%d -\n", n);
            else printf("%d %llu %d\n", n, value, state);
            said++;
            usleep(5000);                                       /* the NAC has other things to do as well */
        }
    }
    hang(&own); hang(&hall);
    printf("end %d\n", said);
    return 0;
}
