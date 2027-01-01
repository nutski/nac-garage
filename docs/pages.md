# What Garage shows

[Back to the start page](../README.md)

## New in 3.0

| | |
|---|---|
| ![Since the last charge](../pictures/since-charge.png) **Since charge:** *Drives* › *Since*. Energy, driving, climate and the rest, distance, average speed, time, hills | ![Since the last refuelling](../pictures/since-refuelling.png) **Since refuelling:** litres, l/100 km, time, hills and cost. A hybrid has both |
| ![Charges](../pictures/charges.png) **Charges:** *Drives* › *Charges*. Each charge in % and kWh, how long it took, and the sums of a month or a year | ![Choose the pages](../pictures/choose-pages.png) **Settings › Pages:** every app and page on or off. A hidden page still records |

A charge or a refuelling is noticed from the level before and after a stop, so a very small one can go unnoticed. *Since* shows "Recorded: 43 of 95 km" in orange when Garage saw only part of the way. These pictures are drawn on the PC, with invented values.

In *Settings › Values* of the installer you can give your own car's weight; it is used for what a climb costs.

## Power, coasting and the turbo

For petrol and diesel cars, since 2.7. Drawn on the PC, with invented values.

| | |
|---|---|
| ![Power](../pictures/diesel-power.png) **Power:** a tab of *Live*. The engine's ≈ kW, torque, accelerator and engine speed, the last 90 seconds, and the highest of the drive. Only for a car that sends the torque | ![This drive](../pictures/diesel-this-drive.png) **This drive:** how far you rolled without fuel, and how long you stood with the engine on and what that burned |
| ![Let the turbo cool](../pictures/diesel-turbo.png) **Let the turbo cool:** after a hard run, when you stop, a minute is counted down at the top |  |

The kW are worked out from the torque and the engine speed the car sends, so they have a "≈". The hint comes after a lot of fuel in the last five minutes; it is a rule of thumb, not something the car measures. `turbo_hint=off` switches it off (in the installer: *Settings* › *Values*).

## Papers and reminders

The inspection (ITP), the insurance (RCA), vignettes by name and reminders of your own: a date, or "every 10 000 km". The tile says what comes next, in orange when it is due. When you open Garage and the car stands, it reminds you: a month before, then every week, and every day in the last week. After you renewed a paper, one tap fills in the new dates. **No paper numbers are asked or kept.**

| | |
|---|---|
| ![Papers](../pictures/papers.png) **Papers:** what runs out next | ![A reminder](../pictures/papers-reminder.png) **A reminder,** when Garage opens |
| ![A vignette](../pictures/papers-vignette.png) **A vignette:** its name, the first day and how long | ![Cold engine](../pictures/cold-engine.png) **Cold engine:** shown until the oil is warm, never in the electric drive modes |

Drawn on the PC, with invented values.

## Ten designs

Each one fills the whole screen. You choose on the page *Designs*, and one of them can open together with Garage. The full width needs mod 03 of nac_unchained; without it they stay between the climate bands. You can add [designs of your own](../garage/DESIGNS.md).

| | |
|---|---|
| ![Horizon](../pictures/design-horizon.jpg) **Horizon:** the drive as a landscape | ![GTI 1984](../pictures/design-gti.jpg) **GTI 1984:** black dash, red stripe, orange needles |
| ![Digital 80s](../pictures/design-digital.jpg) **Digital 80s:** glowing green segments | ![Chrome](../pictures/design-chrome.jpg) **Chrome:** cream dials and wood |
| ![Rally](../pictures/design-rally.jpg) **Rally:** a road book, a stage every five minutes | ![Oxia](../pictures/design-oxia.jpg) **Oxia:** a wireframe car with its energy flow |
| ![Orbit](../pictures/design-orbit.jpg) **Orbit:** the battery as a planet, the range as its rings | ![Claws](../pictures/design-claws.jpg) **Claws:** light on both sides |
| ![Night](../pictures/design-night.jpg) **Night:** almost nothing | ![Paper](../pictures/design-paper.jpg) **Paper:** a poster that your drive draws, minute by minute |

These show an e-2008. The 508 has the same ten, with its petrol engine in orange.

## Break: five games

Something to do while the car charges. **Only while it stands:** as soon as it moves, or you select reverse, the game is gone. Without a speed from the car it doesn't open. No sound. Off until you switch it on.

| | |
|---|---|
| ![Break](../pictures/break.png) **Break** | ![Beat yourself](../pictures/game-yourself.jpg) **Beat yourself:** your own last drive once more, with less energy |
| ![Night run](../pictures/game-night.jpg) **Night run** | ![Duel](../pictures/game-duel.jpg) **Duel:** driver against passenger, or against the car |
| ![Do you know your car?](../pictures/game-quiz.jpg) **Do you know your car?** Ten questions about your own drives | ![Campfire](../pictures/game-fire.jpg) **Campfire:** just sit and look |

## The month in review, and hills

| | |
|---|---|
| ![Month in review](../pictures/month-in-review.png) **The month in review:** *Drives* › *History*, a tap on a month. The larger the dot, the longer the way | ![Month in review, 508](../pictures/month-in-review-508.png) **The same for the 508:** orange are the days with petrol |
| ![Hills](../pictures/hills.png) **Hills:** metres up and down, and what you would have used on the flat |  |

*Hills* asks the head unit's own position service for the height. Only heights are kept, never where you were. Off until you switch it on.

These pictures are drawn on the PC, with invented values.

## Petrol and diesel cars

The same pages and designs with the tank instead of the battery and litres instead of kWh. Drawn on the PC, with invented values.

| | |
|---|---|
| ![Last drives, petrol](../pictures/petrol-last-drives.png) **Last drives:** each with its litres | ![Live, petrol](../pictures/petrol-live.png) **Live:** litres an hour as a landscape, l/100 km now and on average |
| ![Engine](../pictures/petrol-engine.png) **Engine:** speed, coolant, oil, tank, starts | ![This drive, diesel](../pictures/diesel-drive.png) **This drive,** here a diesel |
| ![Regular drives](../pictures/petrol-regular.png) **Regular drives:** the last time against the usual one | ![History](../pictures/petrol-history.png) **History:** by day and month, with cost |
| ![GTI 1984, petrol](../pictures/petrol-gti.jpg) **GTI 1984** with a rev counter | ![Digital 80s, diesel](../pictures/diesel-digital.jpg) **Digital 80s,** a diesel that is still cold |
| ![Chrome, petrol](../pictures/petrol-chrome.jpg) **Chrome** | ![Rally, petrol](../pictures/petrol-rally.jpg) **Rally:** the litres of each stage |

## The electric car: e-2008

Garage 2.2, page by page; 2.3 and 2.4 have changed little here. These pictures are drawn on the PC from Garage's real pages, not photographed in the car. Most values are invented, so that the pages look like after some months. The drive of 24.9 km with 15.8 kWh/100 km is a real one of the e-2008. "≈" means calculated: the car doesn't send its battery power in kW, so Garage works it out.

![Horizon](../pictures/horizon.png)

**Horizon** on the highway.

### Start and Live

| | |
|---|---|
| ![Start page](../pictures/start-e2008.png) **Start page:** battery %, range, power and consumption before you open anything | ![Live](../pictures/live.png) **Live:** the drive as a landscape. Used above the line, won back below it, heating in orange. On the highway it says what 110 instead of 120 km/h gives you |
| ![Before charging](../pictures/live-charging.png) **Before charging:** what a fast charger could give at this % and this temperature, and the time to 80 % on three kinds of charger | ![At a fast charger](../pictures/live-fast-charger.png) **At a fast charger:** the charging power, worked out from the rising %, and the time until 80 % |
| ![Charging at home](../pictures/live-charging-home.png) **Charging at home:** the same at a wallbox | ![Horizon while charging](../pictures/horizon-charging.png) **Horizon while charging:** the charging curve over the whole screen |

### Range

| | |
|---|---|
| ![By road, now](../pictures/range-by-road.png) **By road, now:** city, B roads and highway, with the climate on and off | ![By road, full battery](../pictures/range-full-battery.png) **By road, full battery:** the same with 100 % |
| ![By season](../pictures/range-by-season.png) **By season:** a full battery from −10 to 30 °C | ![What speed costs](../pictures/range-by-speed.png) **What speed costs:** the range at each speed, and the minutes for 100 km |

### Battery and consumers

| | |
|---|---|
| ![Battery](../pictures/battery-e2008.png) **Battery:** charge, range and what the last minutes took | ![Battery over the months](../pictures/battery-months.png) **Battery over the months:** how many kWh a full battery really gives |
| ![Consumers](../pictures/consumers.png) **Consumers:** motor, heating and climate, everything else |  |

### Drives

| | |
|---|---|
| ![Now](../pictures/now-e2008.png) **Now:** used or won back, with the highest and lowest value, and the drive minute by minute | ![This drive](../pictures/this-drive-e2008.png) **This drive:** consumption, what took it, energy won back, cost |
| ![Last drives](../pictures/last-drives-e2008.png) **Last drives:** every drive is kept on the NAC, without a phone or laptop | ![Regular drives](../pictures/regular-drives.png) **Regular drives:** finds the ways you drive again and again, and compares the last time with the usual |
| ![History](../pictures/history-e2008.png) **History:** by day and by month, with cost |  |

### Settings

| | |
|---|---|
| ![Prices](../pictures/prices-e2008.png) **Prices:** what a kWh costs, and what is lost while charging | ![Garage](../pictures/settings-e2008.png) **Garage:** the reminder to plug in, what Garage opens with, recording on or off |

## New for the 508 since 2.0

![Live, 508](../pictures/live-508.png)

**Live (508):** the drive as a landscape for the hybrid, with the days without petrol. The battery over the months and the regular drives are there too.

## The other pages

These pictures are from versions 1.7 and 1.8; since then the battery's % at the top and a few tabs have been added. The pages are the real ones, drawn by the car's original software in an emulated head unit on a PC. The live values are recordings from the 508. The older drives, the prices and the sprint times are examples, so that the lists aren't empty.

### Drives

| | |
|---|---|
| ![Now](../pictures/now.png) **Now:** what is being used, live, with the highest and lowest value. Below it the whole drive, minute by minute | ![Winning back](../pictures/now-winning-back.png) **Foot off the pedal:** the bar turns green, energy flows back into the battery |
| ![Petrol engine](../pictures/now-petrol.png) **Petrol engine on:** the car's own percentage, and the petrol. No kW that the car doesn't tell | ![This drive](../pictures/this-drive.png) **This drive:** energy, share won back, electric km, petrol, cost |
| ![Last drives](../pictures/last-drives.png) **Last drives:** every drive is kept on the NAC, without a phone or laptop | ![History](../pictures/history-year.png) **History:** by month and by year |

### My car, 12 V and Sport

| | |
|---|---|
| ![Overview](../pictures/overview.png) **Overview:** each value at the part it belongs to | ![Battery](../pictures/battery.png) **Battery:** charge, range, drive mode, eSave |
| ![12 V battery](../pictures/12v-battery.png) **12 V battery:** with its lowest and highest value since the start | ![Sport](../pictures/sport.png) **Sport:** 0–50, 0–100, 80–120, ¼ and ½ mile. The clock starts by itself. Only for closed roads |

The two **Massage** tiles open the car's own massage page of that seat with one tap (508).

"≈" means calculated, "≥" means that the car's own scale ended there, and "--" means that the car doesn't send this value.

### Mods and settings

| | |
|---|---|
| ![Mods](../pictures/mods.png) **Mods:** a switch for each mod. After the restart Garage asks "Keep this change?". Without a yes, everything is as before from the next start on | ![Map height](../pictures/map-height.png) **Adjust:** the phone's map in the cluster sits too low? One slider moves it up |
| ![Mod 28](../pictures/adjust-28.png) **Adjust, mod 28:** the wide camera of the 508 | ![Settings](../pictures/settings.png) **Settings:** prices, currency, recording on or off |
