# UK display

On the car's screen: **Garage → Settings → Garage → Units → UK**, while the car stands. It counts at once. Or select **Settings → Values → Display units → UK** in the desktop installer, save settings and open Garage again; that is `units=uk` in garage.conf, `units=metric` reverts it. The choice on the screen counts until the installer sends another one than before. For the initial update install the matching reader, helper, pages and any designs together. An older reader has no mph splits.

- Miles and mph are display conversions. Recorded distances, speeds and thresholds remain metric. Sport interpolates 0–30, 0–60 and rolling 50–70 mph independently and keeps both sets of best times.
- Fuel economy uses 4.54609 litres per imperial gallon. Electric economy uses miles per kWh when consumption is available. Zero or negative consumption gives no reciprocal.
- In Garage Settings select GBP and enter pounds per litre and per kWh. Check your prices after changing currencies. Existing dated prices keep their currency. There is no foreign exchange conversion to GBP.
- Papers, factory consumption bar scales and service interval inputs remain explicitly metric. Installation and screen layout need testing on the car.

Run the JavaScript tests in tests/ with Node. Compile tests/uk_reader.c as described in the file. The car executable is an ARM hard-float static build of reader/garaged.c (Zig 0.14.1, -target arm-linux-musleabihf -mcpu=cortex_a9 -static -s -std=gnu11 -O2).
