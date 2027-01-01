/* made by tools/make_fields.py from the probe kit's lists - do not edit */
struct field { unsigned short number, can; unsigned char start, bits; unsigned none1, none2; };
enum { FIELDS = 128 };
static const struct field FIELD[FIELDS] = {
    {473, 0x036, 26, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Day or night */
    {480, 0x036, 37, 3, 0xFFFFFFFF, 0xFFFFFFFF},    /* Car power phase */
    {481, 0x036, 44, 3, 0xFFFFFFFF, 0xFFFFFFFF},    /* Hybrid drive mode */
    {366, 0x0B6, 0, 16, 0xFFFF, 0xFFFF},    /* Engine speed, second source */
    {367, 0x0B6, 48, 8, 0xFFFFFFFF, 0xFFFFFFFF},    /* Petrol counter (counts up, wraps) */
    {368, 0x0B6, 16, 16, 0xFFFF, 0xFFFF},    /* Speed */
    {20009, 0x0B6, 32, 16, 0xFFFFFFFF, 0xFFFFFFFF},    /* Distance counter (wraps at 6553.5 m) */
    {399, 0x0E6, 40, 8, 0xFF, 0xFF},    /* 12 V voltage (brake unit) */
    {463, 0x0E8, 32, 9, 0x1FF, 0x1FF},    /* Powertrain torque */
    {20003, 0x0E8, 0, 9, 0x1FF, 0x1FF},    /* Power of engine and motor together */
    {20004, 0x0E8, 9, 7, 0x65, 0x7F},    /* Power of engine and motor together, share */
    {402, 0x0F6, 5, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Generator state */
    {403, 0x0F6, 8, 8, 0xFF, 0xFF},    /* Coolant temperature */
    {404, 0x0F6, 16, 24, 0xFFFFFF, 0xFFFFFF},    /* Odometer */
    {405, 0x0F6, 48, 8, 0xFF, 0xFF},    /* Outside temperature */
    {409, 0x0F6, 6, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Petrol engine or drive system state */
    {410, 0x0F6, 3, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Ignition */
    {759, 0x120, 4, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Alert journal access */
    {439, 0x128, 8, 4, 0xFFFFFFFF, 0xFFFFFFFF},    /* Gear shown */
    {444, 0x128, 30, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Parking brake */
    {447, 0x128, 40, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Low range or low fuel warning */
    {20017, 0x128, 39, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Sport suspension lamp */
    {20024, 0x128, 61, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* READY lamp */
    {709, 0x160, 5, 11, 0x7FF, 0x7FF},    /* Delayed charge, start time */
    {710, 0x160, 3, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* e-Save reserve chosen */
    {711, 0x160, 0, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Charge programming available */
    {486, 0x161, 16, 8, 0xFF, 0xFF},    /* Oil temperature */
    {487, 0x161, 24, 8, 0xFF, 0xFF},    /* Fuel level */
    {488, 0x161, 48, 8, 0xFF, 0xFF},    /* Oil level */
    {461, 0x168, 22, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* 12 V battery fault */
    {20029, 0x19C, 32, 31, 0xFFFFFFFF, 0xFFFFFFFF},    /* Eco coaching: advice bits (0 = no advice) */
    {20028, 0x1DC, 36, 4, 0xFFFFFFFF, 0xFFFFFFFF},    /* Eco coaching: score of this drive */
    {660, 0x1E1, 0, 5, 0xFFFFFFFF, 0xFFFFFFFF},    /* Tyre front left */
    {661, 0x1E1, 8, 5, 0xFFFFFFFF, 0xFFFFFFFF},    /* Tyre front right */
    {662, 0x1E1, 16, 5, 0xFFFFFFFF, 0xFFFFFFFF},    /* Tyre rear left */
    {663, 0x1E1, 24, 5, 0xFFFFFFFF, 0xFFFFFFFF},    /* Tyre rear right */
    {664, 0x1E1, 29, 3, 0xFFFFFFFF, 0xFFFFFFFF},    /* Tyre monitoring, overall (7 = values valid) */
    {20000, 0x1E7, 24, 7, 0x7F, 0x7F},    /* Battery power now */
    {20001, 0x1E7, 31, 9, 0x1FF, 0x1FE},    /* Drive power now (the needle CHARGE, ECO, POWER) */
    {20015, 0x1E7, 50, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Cable lamp in the cluster */
    {718, 0x1E8, 2, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Preconditioning type */
    {752, 0x221, 0, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Consumption valid flag */
    {753, 0x221, 1, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Range valid flag */
    {754, 0x221, 8, 16, 0xFFFF, 0xFFFF},    /* Instant consumption */
    {755, 0x221, 24, 16, 0xFFFF, 0xFFFF},    /* Range on fuel (508: petrol) */
    {623, 0x227, 18, 2, 0x3, 0x3},    /* Fuel, as the car names it */
    {630, 0x227, 47, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* e-Save on or off */
    {821, 0x236, 40, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Boot */
    {822, 0x236, 41, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Driver door */
    {20030, 0x25C, 0, 28, 0xFFFFFFFF, 0xFFFFFFFF},    /* Eco coaching: the seven daily scores together (0 = none) */
    {806, 0x261, 0, 8, 0xFF, 0xFF},    /* Trip 2 average speed */
    {807, 0x261, 8, 16, 0xFFFF, 0xFFFF},    /* Trip 2 distance */
    {808, 0x261, 24, 16, 0xFFFF, 0xFFFF},    /* Trip 2 consumption */
    {825, 0x268, 16, 4, 0xFFFFFFFF, 0xFFFFFFFF},    /* Massage passenger: program */
    {826, 0x268, 20, 4, 0xFFFFFFFF, 0xFFFFFFFF},    /* Massage driver: program */
    {827, 0x268, 24, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Massage passenger: strength */
    {828, 0x268, 26, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Massage driver: strength */
    {831, 0x268, 30, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Dynamic mode now */
    {832, 0x268, 32, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* May the screen change the drive mode? */
    {835, 0x268, 48, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Massage passenger: state */
    {836, 0x268, 50, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Massage driver: state */
    {837, 0x268, 52, 4, 0xFFFFFFFF, 0xFFFFFFFF},    /* Mode selector fitted */
    {838, 0x268, 56, 4, 0xFFFFFFFF, 0xFFFFFFFF},    /* Drive mode now */
    {809, 0x2A1, 0, 8, 0xFF, 0xFF},    /* Trip 1 average speed */
    {810, 0x2A1, 8, 16, 0xFFFF, 0xFFFF},    /* Trip 1 distance */
    {811, 0x2A1, 24, 16, 0xFFFF, 0xFFFF},    /* Trip 1 consumption */
    {20025, 0x2D7, 11, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* The cluster offers: G-metre */
    {20026, 0x2D7, 21, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* The cluster offers: eco coaching */
    {20027, 0x2D7, 10, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* The cluster offers: power */
    {20016, 0x2E1, 14, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Suspension now */
    {346, 0x31A, 0, 9, 0xFFFF, 0x1FF},    /* Electric range */
    {20002, 0x31A, 34, 9, 0x1FF, 0x1FF},    /* Instant electric use, as the car counts it */
    {20006, 0x31A, 9, 7, 0x7F, 0x7F},    /* Share of the drive in electric mode, as the car counts it */
    {20007, 0x31A, 16, 9, 0x1FF, 0x1FF},    /* Trip 1 average electric use */
    {20008, 0x31A, 25, 9, 0x1FF, 0x1FF},    /* Trip 2 average electric use */
    {20011, 0x31A, 43, 7, 0x7F, 0x7F},    /* Charging: time left */
    {20013, 0x31A, 61, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Charging: at once or delayed */
    {20014, 0x31A, 50, 11, 0x7FF, 0x7FF},    /* Charging: planned start */
    {906, 0x320, 5, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Length of one bar */
    {907, 0x320, 24, 5, 0x1F, 0x1F},    /* Energy recovered, 15 to 20 min ago */
    {908, 0x320, 32, 5, 0x1F, 0x1F},    /* Energy recovered, 20 to 25 min ago */
    {909, 0x320, 40, 5, 0x1F, 0x1F},    /* Energy recovered, 25 to 30 min ago */
    {910, 0x320, 8, 5, 0x1F, 0x1F},    /* Energy recovered, 5 to 10 min ago */
    {911, 0x320, 0, 5, 0x1F, 0x1F},    /* Energy recovered, last 5 minutes */
    {912, 0x320, 16, 5, 0x1F, 0x1F},    /* Energy recovered, 10 to 15 min ago */
    {653, 0x350, 56, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Climate energy-saver mode (not e-Save) */
    {654, 0x350, 57, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Seat heating, right */
    {655, 0x350, 59, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Seat heating, left */
    {898, 0x39A, 0, 6, 0x3F, 0x3F},    /* Consumption, last 5 minutes */
    {899, 0x39A, 6, 6, 0x3F, 0x3F},    /* Consumption, 5 to 10 min ago */
    {900, 0x39A, 12, 6, 0x3F, 0x3F},    /* Consumption, 10 to 15 min ago */
    {901, 0x39A, 18, 6, 0x3F, 0x3F},    /* Consumption, 15 to 20 min ago */
    {902, 0x39A, 24, 6, 0x3F, 0x3F},    /* Consumption, 20 to 25 min ago */
    {903, 0x39A, 30, 6, 0x3F, 0x3F},    /* Consumption, 25 to 30 min ago */
    {904, 0x39A, 45, 9, 0x1FF, 0x1FF},    /* Average electric use, statistics page */
    {905, 0x39A, 36, 9, 0x1FF, 0x1FF},    /* Average petrol use, statistics page */
    {20012, 0x39A, 56, 8, 0xFF, 0xFF},    /* Range won per hour (at the cable, also while slowing down) */
    {897, 0x3A3, 35, 4, 0xFFFFFFFF, 0xFFFFFFFF},    /* Hybrid modes this car has */
    {20018, 0x3A3, 39, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* This car has the mode: Electric */
    {20019, 0x3A3, 42, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* This car has the mode: 4WD */
    {20020, 0x3A3, 43, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* This car has the mode: Sport */
    {20021, 0x3A3, 44, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* This car has the mode: Comfort */
    {20022, 0x3A3, 45, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* This car has the mode: Eco */
    {20023, 0x3A3, 47, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* This car has the mode: Normal */
    {744, 0x3E0, 0, 8, 0xFF, 0xFF},    /* Traction battery level */
    {745, 0x3E0, 8, 8, 0xFF, 0xFF},    /* Petrol use, bar 1 */
    {746, 0x3E0, 16, 8, 0xFF, 0xFF},    /* Petrol use, bar 2 */
    {747, 0x3E0, 24, 8, 0xFF, 0xFF},    /* Petrol use, bar 3 */
    {748, 0x3E0, 32, 8, 0xFF, 0xFF},    /* Petrol use, bar 4 */
    {749, 0x3E0, 40, 8, 0xFF, 0xFF},    /* Petrol use, bar 5 */
    {750, 0x3E0, 48, 8, 0xFF, 0xFF},    /* Petrol use, bar 6 */
    {751, 0x3E0, 56, 8, 0xFF, 0xFF},    /* Share of time in ECO */
    {812, 0x3E1, 0, 2, 0x3, 0x3},    /* Stop and Start time, hours */
    {813, 0x3E1, 2, 6, 0x3F, 0x3F},    /* Stop and Start time, minutes */
    {814, 0x3E1, 8, 6, 0x3F, 0x3F},    /* Stop and Start time, seconds */
    {815, 0x3E1, 24, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Stop and Start availability */
    {816, 0x3E1, 27, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Electric mode asked */
    {817, 0x3E1, 28, 2, 0x3, 0x3},    /* Petrol engine state */
    {818, 0x3E1, 30, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Electric motor state (first) */
    {819, 0x3E1, 34, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Electric motor state (second) */
    {20005, 0x3E1, 36, 7, 0x3F, 0x7F},    /* Power for heating, cooling and lights */
    {20010, 0x3E1, 32, 2, 0xFFFFFFFF, 0xFFFFFFFF},    /* Battery: charging or giving */
    {631, 0x3E7, 4, 1, 0xFFFFFFFF, 0xFFFFFFFF},    /* Service: due or overdue */
    {632, 0x3E7, 12, 12, 0xFFF, 0xFFF},    /* Service in (days) */
    {633, 0x3E7, 24, 16, 0xFFFF, 0xFFFF},    /* Service in (distance) */
    {370, 0x3F0, 0, 16, 0xFFFF, 0xFFFF},    /* Engine speed */
    {371, 0x3F0, 16, 8, 0xFF, 0xFF},    /* Torque */
    {372, 0x3F0, 24, 8, 0xFF, 0xFF},    /* Accelerator pedal */
};
enum { F_SPEED = 5, F_RPM = 125, F_RPM2 = 3, F_ENGINE = 117, F_MOTOR = 118, F_MOTOR2 = 119, F_PETROL = 4, F_COOLANT = 12, F_OIL = 26, F_ODO = 13, F_SOC = 104, F_TEMP = 14, F_TORQUE = 126, F_PEDAL = 127, F_MODE = 62, F_IGNITION = 16, F_PHASE = 1, F_VOLT = 7, F_BAR_LEN = 78, F_USED1 = 88, F_USED2 = 89, F_USED3 = 90, F_USED4 = 91, F_USED5 = 92, F_USED6 = 93, F_BACK1 = 83, F_BACK2 = 82, F_BACK3 = 84, F_BACK4 = 79, F_BACK5 = 80, F_BACK6 = 81, F_DRUNK1 = 105, F_DRUNK2 = 106, F_DRUNK3 = 107, F_DRUNK4 = 108, F_DRUNK5 = 109, F_DRUNK6 = 110, F_FUEL = 27, F_KW = 37, F_SHARE = 72, F_CHARGE = 121, F_METRES = 6, F_AUX = 120, F_NEEDLE = 38, F_PLUG = 39, F_READY = 22, F_GEAR = 18, F_WON = 96, F_LEFT = 75, F_RANGE = 70, F_AVERAGE = 94 };
