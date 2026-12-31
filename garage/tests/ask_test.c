// The values asked at the start, on each firmware. From garage: cc tests/ask_test.c -lm -o /tmp/ask_test && /tmp/ask_test
#ifdef __APPLE__
#include <sys/stat.h>
#define st_mtim st_mtimespec
#endif
#define main garage_main
#include "../reader/garaged.c"
#undef main
#include <assert.h>

static int field(int number) { int k = 0; while (k < FIELDS && FIELD[k].number != number) k++; assert(k < FIELDS); return k; }

static int in_table(const char *nac, int own_07) {          /* the number of this firmware for a number of 44.07.33.32, from tools/signals.csv */
    char line[300];
    FILE *f = fopen("tools/signals.csv", "r");
    assert(f);
    while (fgets(line, sizeof line, f)) {
        int a, b;
        if (sscanf(line, "%d;%d;", &a, &b) == 2 && a == own_07) { fclose(f); return !strcmp(nac, "44.07.33.32") ? a : b; }
    }
    fclose(f);
    return -1;
}

int main(void) {
    static char dir[] = "/tmp/ask_test.XXXXXX", file[200];
    assert(mkdtemp(dir));
    run_dir = dir;
    memset(first_of, 0xff, sizeof first_of);
    for (int f = FIELDS - 1; f >= 0; f--) first_of[FIELD[f].can] = (short)f;

    for (int i = 0; i < ASKS; i++) {
        assert(in_table("44.06.44.22", ASK[i]) == ASK_4406[i]);
        assert(in_table("44.07.33.32", ASK[i]) == ASK[i]);
    }

    snprintf(file, sizeof file, "%s", path(dir, "os-release"));
    FILE *f = fopen(file, "w");
    fputs("NAME=\"NAC\"\nBUILD_ID=\"NAC_SOC_SYS_44.06.44.22_NAC#1-230821\"\n", f);
    fclose(f);
    release = file;
    assert(numbers() == ASK_4406);

    /* 791, 792: Trip 2 on 44.06. 806 and 807 are its boot and driver's door and must not become Trip 2 any more. */
    f = fopen(path(dir, "asked"), "w");
    fputs("791 47 0\n792 3178 0\n806 1 0\n807 1 0\n", f);
    fclose(f);
    asked();
    assert(seen[field(806)] && val[field(806)] == 47);
    assert(seen[field(807)] && val[field(807)] == 3178);
    assert(answers == 2);

    /* what the reader asks for: the NAC's own numbers */
    static char script[200], out[200], text[400];
    snprintf(out, sizeof out, "%s", path(dir, "words"));
    snprintf(script, sizeof script, "%s", path(dir, "asker"));
    f = fopen(script, "w");
    fprintf(f, "#!/bin/sh\necho \"$@\" > %s\n", out);
    fclose(f);
    chmod(script, 0755);
    asker = script;
    memset(seen, 0, sizeof seen);
    kind = HYBRID;
    ask_second(100, 1);                                     /* starts the wait */
    ask_second(106, 1);
    for (int i = 0; i < 50 && !(f = fopen(out, "r")); i++) usleep(100000);
    assert(f && fgets(text, sizeof text, f));
    fclose(f);
    assert(strstr(text, " 729 340 823 791 792 794 795 618 619 620\n"));
    puts("Asked values passed");
    return 0;
}
