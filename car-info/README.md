# Help to bring Garage to other cars

Garage is confirmed in a few cars ([the table](../README.md#confirmed-by-owners)). For any other petrol, diesel, hybrid or electric car with this screen, one recorded drive shows which values its NAC really receives ([what you can expect](../docs/cars.md#another-car-208-308-3008-5008-)).

**You need:** NAC Wave 4 with firmware **44.07.33.32**, root access with [open-my-nac](https://github.com/ludwig-v/open-my-nac) and its board, and a Windows laptop. Record before you install Garage, or after `garage.cmd NAME off`.

**Everything in one download:** [Garage-car-info.zip](Garage-car-info.zip), with the script, the [tutorial as PDF](Garage-car-info.pdf) and the [commands to copy](commands.txt).

The script has only been tested on a simulated NAC so far. It only reads. Nothing is sent to the car, and the recording lies in the NAC's memory until its next restart.

1. Put `car-info.sh` into a folder. Open that folder in the Explorer, type `cmd` in the address bar and press Enter. (Not PowerShell.)
2. Engine on, laptop on the board's Wi-Fi. Start the recording:

   ```bat
   ssh root@192.168.4.2 "mkdir -p /tmp/car-info && cd /tmp/car-info && cat > new && mv new car-info.sh && sh car-info.sh start" < car-info.sh
   ```

   It must say **RECORDING**. Now you can close the laptop.
3. Drive for 20 to 30 minutes: start with a cold engine if you can, some town, some faster road, a few stops with Stop & Start. Change the drive mode once if your car has them.
4. Park and leave the ignition **on**. Fetch the recording **before you lock the car**:

   ```bat
   ssh root@192.168.4.2 "sh /tmp/car-info/car-info.sh fetch" > my-car.txt
   ```

   The last line of `my-car.txt` must be `===== end`.
5. [Open an issue](https://github.com/bogdancraciun67/nac-garage/issues/new) with these facts, and attach `my-car.txt` if you don't mind that everyone can see it:
   - model, year, engine (for example 1.5 BlueHDi 130), manual or automatic
   - screen size, and only a rear camera or front and rear
   - from the cluster, after the drive: fuel level or range, average consumption, coolant or oil temperature if it shows them

**What is in the file:** speed, engine, fuel, temperatures, trip and service values, **the mileage, date and time**, and which buttons for parking or settings were touched. No VIN, no phone data, no position. Issues are public. If you don't want to show your mileage, open the issue without the file and say so, and we'll find a private way.
