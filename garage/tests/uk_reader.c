#ifdef __APPLE__
#define st_mtim st_mtimespec
#endif
// Compile from garage with cc tests/uk_reader.c -lm -o /tmp/uk_reader
#define main garage_main
#include "../reader/garaged.c"
#undef main
#include <assert.h>
int main(void) {
    new_drive();
    strcpy(car, "508-pse");
    assert(pse_live_only(F_SOC) && pse_live_only(F_RANGE));
    last.level = 80;
    last.range = 10;
    seen[F_RANGE] = 1;
    val[F_RANGE] = 7;
    assert(level_about() == -1);
    for (int f = FIELDS - 1; f >= 0; f--) first_of[FIELD[f].can] = (short)f;
    unsigned char bad[] = {31,128,0,0,0,0,0,0}, good[] = {3,228,0,0,0,0,0,0};
    message(0, 0x31a, bad, 8);
    assert(!known(F_RANGE));
    message(1, 0x31a, good, 8);
    assert(known(F_RANGE) && val[F_RANGE] == 7);
    strcpy(car, "508");
    message(2, 0x31a, bad, 8);
    assert(known(F_RANGE) && val[F_RANGE] == 63);
    sp.t = sp.stands = sp.t80 = sp.t50mph = -1;
    no_times(&sp.now);
    no_times(&sp.best);
    seen[F_SPEED] = 1;
    for (int i = -40; i <= 250; i++) {
        val[F_SPEED] = i > 0 ? 50*i : 0;
        sport_message(10 + i * 0.05);
        if (i == 194) assert(sp.now.secs[MPH60] > 0 && sp.now.secs[T100] < 0);
    }
    assert(fabs(sp.now.secs[MPH60] - 9.656064) < 0.001);
    assert(fabs(sp.now.secs[MPH30] - 4.828032) < 0.001);
    assert(fabs(sp.now.secs[MPH5070] - 3.218688) < 0.001);
    assert(fabs(sp.now.secs[T100] - 10) < 0.001);
    puts("PSE range and Sport splits passed");
}
