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
    puts("Sport splits passed");
}
