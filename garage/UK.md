# UK display

On the car's screen: **Garage → Settings → Garage → Units**, while the car stands: **Car**, **Metric** or **UK**. It counts at once. Or select it in the desktop installer under **Settings → Values → Display units**, save settings and open Garage again; that is `units=car`, `metric` or `uk` in garage.conf. The choice on the screen counts until the installer sends another one than before. For the initial update install the matching reader, helper, pages and any designs together. An older reader has no mph splits.

- **Car** follows the km or miles setting in the car's own menu. Garage asks the NAC for it (known for firmware 44.07.33.32 and 44.06.44.22 only, not yet tried on a car) about a minute after the start and at most every two minutes while it is open; the start page then shows it. Until the car has said it, the installer's choice counts, and metric without one. A garage.conf from before still says `units=metric`: choose Car once.
- Miles and mph are display conversions. Recorded distances, speeds and thresholds remain metric. Sport interpolates 0–30, 0–60 and rolling 50–70 mph independently and keeps both sets of best times.
- Fuel economy uses 4.54609 litres per imperial gallon. Electric economy uses miles per kWh when consumption is available. Zero or negative consumption gives no reciprocal.
- In Garage Settings select GBP and enter pounds per litre and per kWh. Check your prices after changing currencies. Existing dated prices keep their currency. There is no foreign exchange conversion to GBP.
- Papers, factory consumption bar scales and service interval inputs remain explicitly metric. Installation and screen layout need testing on the car.

Run the JavaScript tests in tests/ with Node. Compile tests/uk_reader.c as described in the file. The car executable is an ARM hard-float static build of reader/garaged.c (Zig 0.14.1, -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s -std=gnu11 -O2).
