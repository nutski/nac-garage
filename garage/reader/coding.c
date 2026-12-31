/*
 * garage-coding - how this car is coded, setting by setting, out of the NAC's "secure" store. For "garage.cmd CAR coding" only: the laptop sends it into the NAC's memory,
 * runs it once and takes it away again. It is never installed.
 *
 *   garage-coding ID...      ->  one line each: ID and the value as hex bytes; ID - when nothing is stored; ID long when it has more than 2 bytes; ID ? when the store refuses
 *
 * ID: the last four digits of the number that the NAC's own table (resource-table-cfg.itz) has for a setting.
 * The store is no file. A service of the NAC (ssw_pers_pccl_secured_svc) keeps it and is asked over message queues, as its own library does it (libssw_persistence_secured.so.1.0.1,
 * the same code in 44.06.44.22 and 44.07.33.32): lock, "read" on one queue, answer on another, unlock.
 * This program CANNOT change the store: it knows only the question "read" (3), and never opens the queues for writing and deleting (.._update) and for control (.._ctrl).
 * A setting of the equipment has one or two bytes. Longer ones may be the VIN, a serial number or a key: their contents are wiped and never said.
 */
#include <errno.h>
#include <fcntl.h>
#include <mqueue.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/prctl.h>
#include <time.h>
#include <unistd.h>

enum { READ = 3, NOTHING_STORED = -7, MOST = 2, SECONDS = 15 };       /* the NAC's library waits 15 seconds for an answer, too */
struct question { uint32_t what, number; uint16_t id, none; uint32_t unused, size; };
struct answer { uint32_t what, number; int32_t result; uint32_t size; };

static mqd_t lock = -1, ask = -1, hear = -1;
static char *box;
static long room;

static long long ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000LL + t.tv_nsec / 1000000; }

/* 1: ours while we ask. Every program of the NAC takes this lock for its question; the system gives it back if we end */
static int locked(void) {
    for (long long end = ms() + SECONDS * 1000; ms() < end; usleep(10000)) {
        if (!flock(lock, LOCK_EX | LOCK_NB)) return 1;
        if (errno != EWOULDBLOCK && errno != EINTR) return 0;
    }
    return 0;
}

/* asks one setting, with the lock -> 1: a holds the answer, box what follows it. 0: no answer */
static int asked(uint16_t id, uint32_t number, struct answer *a) {
    struct question q = { READ, number, id, 0, 0, 0 };
    while (mq_receive(hear, box, room, NULL) >= 0) {}             /* one that somebody did not wait for; the library does the same */
    if (mq_send(ask, (char *)&q, sizeof q, 0)) return 0;
    for (long long end = ms() + SECONDS * 1000, left; (left = end - ms()) > 0; ) {
        struct pollfd p = { hear, POLLIN, 0 };
        if (poll(&p, 1, (int)left) < 0 && errno != EINTR) return 0;
        long n = mq_receive(hear, box, room, NULL);
        if (n < (long)sizeof *a) continue;
        memcpy(a, box, sizeof *a);
        if (a->what == READ && a->number == number && a->size == (uint32_t)n - sizeof *a) return 1;
    }
    return 0;
}

int main(int argc, char **argv) {
    prctl(PR_SET_PDEATHSIG, SIGTERM);
    signal(SIGPIPE, SIG_DFL);                                   /* the laptop is gone: then so is this */
    signal(SIGALRM, SIG_DFL);
    alarm(90);
    if (argc < 2) { fprintf(stderr, "garage-coding ID...\n"); return 2; }
    for (int i = 1; i < argc; i++)
        if (strlen(argv[i]) != 4 || strspn(argv[i], "0123456789abcdef") != 4) { fprintf(stderr, "garage-coding: not an ID: %s\n", argv[i]); return 2; }
    struct mq_attr how;
    lock = mq_open("/ssw_pccl_secured_sync_obj", O_RDONLY);
    ask = mq_open("/ssw_pccl_secured_read", O_WRONLY | O_NONBLOCK);
    hear = mq_open("/ssw_pccl_secured_reply", O_RDONLY | O_NONBLOCK);
    if (lock < 0 || ask < 0 || hear < 0) { fprintf(stderr, "garage-coding: the store is not there: %s\n", strerror(errno)); return 3; }
    if (mq_getattr(hear, &how) || how.mq_msgsize < (long)sizeof(struct answer) || how.mq_msgsize > 1 << 20 || !(box = malloc(room = how.mq_msgsize))) return 3;
    sigset_t all, before;
    sigfillset(&all);
    uint32_t number = (uint32_t)getpid() << 12;
    for (int i = 1; i < argc; i++) {
        struct answer a = { 0 };
        unsigned char value[MOST] = { 0 };
        int good = 0;
        sigprocmask(SIG_BLOCK, &all, &before);                  /* nobody ends us between the question and its answer: the next program would find it */
        if (locked()) {
            good = asked((uint16_t)strtoul(argv[i], NULL, 16), ++number, &a);
            flock(lock, LOCK_UN);
        }
        if (good && a.result > 0 && a.result <= MOST && a.size == (uint32_t)a.result) memcpy(value, box + sizeof a, a.size);
        memset(box, 0, room);
        sigprocmask(SIG_SETMASK, &before, NULL);
        if (!good) { fflush(stdout); fprintf(stderr, "garage-coding: no answer to %s\n", argv[i]); return 1; }
        if (a.result == NOTHING_STORED || !a.result) printf("%s -\n", argv[i]);
        else if (a.result < 0) printf("%s ?\n", argv[i]);
        else if (a.result > MOST) printf("%s long\n", argv[i]);
        else if (a.size != (uint32_t)a.result) printf("%s ?\n", argv[i]);
        else { printf("%s ", argv[i]); for (int k = 0; k < a.result; k++) printf("%02x", value[k]); printf("\n"); }
        usleep(5000);                                           /* the NAC has other things to do as well */
    }
    printf("end %d\n", argc - 1);
    return 0;
}
