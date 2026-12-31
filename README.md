# Garage 2.9

**An app of its own on the Peugeot NAC Wave 4 screen, in the car's own look.** It shows what the car knows but keeps to itself: energy or fuel used, range, every drive and what it cost, the 12 V battery, temperatures, sprint times. It also switches and adjusts your [nac_unchained](https://github.com/Omelnyk55/nac_unchained) mods from the driver's seat.

- **[Optional UK display](garage/UK.md)**. On the car's screen choose Settings → Garage → Units, or in the installer Settings → Values → Display units: *Car* follows the car's own km or miles setting, *UK* is always miles, mph, imperial MPG, mi/kWh and 0–60 mph timing. Select £ separately and enter your UK prices.
- Made for the **508 Hybrid**, the **508 PSE**, the **508 1.5 diesel** and the **e-2008**. Since 2.3 also for **petrol, diesel and other hybrid or electric cars** with the same head unit.
- **New in 2.9: the installer also installs the mods.** A page *Mods* in the window puts [nac_unchained](https://github.com/Omelnyk55/nac_unchained) 2.1 and our mods 28 and 29 on the car, [step 3](#step-3-the-mods). Updating Garage from a freshly downloaded folder now works while Garage is switched on. The tile can be reached on cars whose *Vehicle Apps* tab was hidden (seen on a 508 diesel).
- **Since 2.8: the battery over Android Auto and CarPlay**, as a card, small, or as a panel over the right side. It is [mod 29](aa-corner/README.md), a mod of its own beside Garage; you choose the style in *Mods › Adjust*.
- **Also in 2.8: choose which car is shown.** 508 SW or Fastback Hybrid, 508 PSE Fastback or SW, 3008 or 5008 Hybrid, e-2008 or e-208, in the installer under *Settings* › *Car picture*.
- **Since 2.7: the 508 1.5 diesel.** It is in the installer's list of cars. A page *Power* with the engine's torque and ≈ kW, how far you rolled without fuel and how long you stood with the engine on, and a hint to let the turbo cool ([see them](#power-coasting-and-the-turbo)).
- **Since 2.6: papers with reminders, and the 508 PSE as a car of its own.** A tile *Papers* for the inspection, the insurance, vignettes and reminders of your own, by date or by distance ([see them](#papers-and-reminders)). The installer has a step *Settings*, the PSE gets its own picture with the rear motor, and a blue *Cold engine* shows while the petrol engine is cold.
- **Since 2.4: an installer with buttons.** One window that goes with you step by step, [see it here](#step-5-garage).
- **Ten designs** for the whole screen, from a 1984 GTI to a road book, and **five games** for while you charge.
- One more tile under **Applications › Vehicle Apps**. No coding.
- It sends nothing to the car. It reads the messages that the head unit receives anyway, and after a start it asks the head unit once for the last values it knows, such as the battery's %.
- No file of Peugeot's is changed. Garage's pages are laid over the originals only while the NAC runs, and it can be taken off completely.

![The start page of Garage](pictures/start.png)

> [!WARNING]
> Only for **NAC Wave 4 with firmware 44.07.33.32 or 44.06.44.22** (44.06.44.22 from 2.5; the owner of a 508 PSE has run 2.5 on it). On any other firmware the installer stops and changes nothing.
> It has run in a **508 Hybrid**, an **e-2008** and, by its owner, a **508 PSE**. In [any other car](#another-car-208-308-3008-5008-) you are the first to try it.
> You need root access to your head unit. You do this at your own risk, there is no warranty. This project has nothing to do with Peugeot or Stellantis.

## Tested on

| Car | In the car | On the PC only |
|---|---|---|
| **508 Hybrid** (2020, 10-inch screen, VisioPark 2) | since 27 December 2026: Garage **1.8**, nac_unchained `243e08b` 01, 03, 05, 06 and 09, mod 28 | 1.9 to 2.5 |
| **e-2008** (2021, VisioPark 1) | since 30 December 2026: Garage **2.4** with Break and Hills on, before it 2.2 since 29 December and 2.0 since 28 December; nac_unchained 2.0 with 01, 03, 05, 06 and 08 | 2.5 |
| **508 PSE** (another owner's car, firmware 44.06.44.22) | 30 December 2026: Garage **2.5**, reported working by its owner. Only the rear motor was missing in the picture; 2.6 adds it | – |
| **508 1.5 diesel** (another owner's car) | – | 2.7, with a recorded drive of such a car |
| **Any other car** | no | 2.3 and later, petrol and diesel with a recorded drive of the 508 on its petrol engine |

**2.9 is the newest.** The versions in the table above are installed like this: `.\garage.cmd e2008 install 2.4` for the e-2008, `.\garage.cmd 508-pse install 2.5` for the 508 PSE, `.\garage.cmd 508 install 1.8` for the 508. For the 508's exact mods take nac_unchained at commit `243e08b` ([ZIP](https://github.com/Omelnyk55/nac_unchained/archive/243e08b.zip)).

### What the e-2008 showed

Garage 2.0 and the five mods worked in the car. A recorded drive (1.9 km at about 2 °C, mostly Eco) and a look through the pages gave this:

| Seen in the car | What came of it |
|---|---|
| The car sends **no battery power in kW** | since 2.1 Garage works out "≈ kW" from the car's own energy counter and its power gauge |
| The battery's % is only sent **when it changes**; the first one came almost 6 minutes after the start | since 2.1 Garage asks the head unit for the last known value, and shows it at the top of every page |
| **0.26 kWh won back** in that drive, 1.6 km of range as the car counts it | shown in kWh and in km |
| The Horizon screen was cut off at both sides | repaired in 2.1 |
| *Range* and *Consumers* showed little more than "--" | both laid out anew in 2.1 |

With 2.2 in the parked car, the head unit answered the question for the last known values, and it was 24 % busy with *Live* open (22 % with 2.0 and the page *Now*). The kW, the kWh and the range by road still have to prove themselves on a drive.

## Versions

| Version | Date | What is new | In a car |
|---|---|---|---|
| **2.9** | 31 December 2026 | the installer also installs the mods, updating from a new folder repaired, choose the car picture | – |
| **2.8** | 31 December 2026 | three styles for the battery over Android Auto and CarPlay, mod 29 published. Two small faults repaired: copying drives to the PC, and energy counted after the car slept | – |
| **2.7** | 30 December 2026 | the 508 1.5 diesel: a page *Power*, coasting and standing, *Let the turbo cool*. In *Live* the note at the top no longer runs into the drive mode | – |
| **2.6** | 30 December 2026 | *Papers* with reminders, the 508 PSE with its rear motor, *Settings* in the installer, *Cold engine*, a limit for saved drives | – |
| **2.5** | 30 December 2026 | firmware 44.06.44.22 opened, an About page | 508 PSE, by its owner |
| **2.4** | 30 December 2026 | an installer with buttons, five games for while the car stands, the month in review, hills (metres up and down), the Navi key of nac_unchained 2.1 | e-2008, tested by the owner |
| **2.3** | 29 December 2026 | the installer takes any car with this NAC, pages for petrol and diesel cars, nine more designs | not yet |
| **2.2** | 29 December 2026 | what speed costs ("110 instead of 120 km/h: ≈ 14 km more"), the battery over the months, your regular drives, the 508's kWh during the whole drive | e-2008, parked so far |
| **2.1** | 29 December 2026 | page *Live*, battery % on every page, kW and kWh for the e-2008, range on each kind of road, how fast it could charge, Horizon over the whole width | as part of 2.2 |
| **2.0** | 28 December 2026 | *Designs* with the full-screen Horizon, charging curve and time to 80 %, range at your own pace, winter and summer, days without petrol, "Plug me in" | e-2008 |
| **1.9** | 28 December 2026 | moves the cluster map of nac_unchained 2.0. First version on GitHub | no |
| **1.8** | 27 December 2026 | switches and adjusts mod 28, says when a mod has switched itself off | 508 |

1.8, 2.0, 2.2, 2.3, 2.4, 2.5, 2.6 and 2.7 are kept in [garage/versions](garage/versions), so `back` and, for example, `install 2.2` work. 1.9 is in this repository's [history](../../commits/main).

## Another car? 208, 308, 3008, 5008 …

The **508 PSE** has been a car of its own since 2.6, the **508 1.5 diesel** since 2.7: in the installer's window pick *Peugeot 508 PSE* or *Peugeot 508 1.5 diesel*, in commands write `508-pse` or `508-diesel`.

**The car's screen says it by itself.** When the installer's window opens on the car's Wi-Fi, it finds the car and asks you whether that is right. **Find my car** does it again, in commands it is `.\garage.cmd auto`. It reads the name that the NAC itself has for the car (like `Peugeot R83 PHEV Perfo` for the 508 PSE; the NAC makes it from its coding, zone 2108, not from the VIN), then chooses the car or makes its folder, with the number of its own pictures. It only reads. It knows the 508, 208, 2008, 3008 and 5008 with NAC Wave 4, and some cars of Citroën, DS and Opel. If the name is missing or not in the list, it says so and you choose yourself. For petrol and diesel the name is the same, so there you choose too. Which battery and motor a hybrid or electric car has it does not say either: `like=` stays yours to write. `try` and `install` compare the name with the car you have chosen and ask first if it says another one (with `--yes` they stop); they also choose the car's own pictures. Whether the front seats have massage and whether a hybrid has an electric motor at the rear too is not in the name. The NAC keeps that part of its coding in a store that is no file; `.\garage.cmd 508 coding` asks for it there and notes the answer in `garage.conf` (new, tried with a stand-in for that store, **not yet in a car**). Or say it yourself with `massage=on` and `rear=on`, or under *Settings* in the installer: your own word always counts first. If Garage is on the car already, `settings` sends it. An earlier Garage took the maker's own values for the coding and could note "no massage" that way; `auto`, `try` and `install` clear that. **Checked with the files of one car, a 508 PSE with 44.06.44.22:** please check that it names the right one.

Since 2.3 the installer takes **any car with NAC Wave 4 and firmware 44.07.33.32 or 44.06.44.22**. You choose a name for your car and say once what drives it:

```
cd garage
.\garage.cmd 3008 new petrol
```

In the installer's window it is the button **Another car**.

`petrol`, `diesel`, `hybrid` or `electric`. This only makes a folder `3008` with its settings on your PC. After that, write `3008` instead of `508` in all commands on this page. With the small 7-inch screen (800 × 480) put a 7 behind it: `new petrol 7`.

| Your car | Say | What you get |
|---|---|---|
| **Petrol or diesel:** 208, 2008, 308, 3008, 5008, 508 … | `new petrol`, `new diesel` | tank and range, l/100 km now and on average, litres an hour as a landscape, engine speed, coolant and oil temperature, engine starts, every drive with its cost |
| **Electric with 50 kWh and 100 kW:** e-208, DS 3 E-TENSE, Corsa-e, Mokka-e | `new electric`, then `like=e2008` in `e-208\garage.conf` | everything the e-2008 has. The e-208 has its own picture (*Car picture*, step 6) |
| **Plug-in hybrid with 225 hp:** 3008, DS 7, C5 Aircross, Grandland X | `new hybrid`, then `like=508` | everything the 508 has, except the massage tiles (with `massage=on`). The 3008 Hybrid has its own picture (*Car picture*, step 6) |
| **Other hybrids and electric cars,** like the 3008 Hybrid4 | `new hybrid`, `new electric`. A second motor at the back: `rear=on` | battery, range, drives, won back, petrol. The power in % if the car doesn't send kW |

**No such car has run it yet, so you would be the first.** I checked the petrol and diesel pages on the PC with a real drive of the 508 on its petrol engine and, since 2.7, with one of a 508 1.5 diesel. Your car may send less; then you see "--". Begin with `.\garage.cmd 3008 try`: it runs from the NAC's memory only, and a restart of the NAC takes all of it away.

If the installer says that your NAC's pages are not the ones it knows, it stops and changes nothing. Please tell me then.

Since 2.7 a petrol or diesel car also gets coasting, standing and *Let the turbo cool*. The page *Power* comes only if your car sends the engine's torque; the 508 diesel does, the 508 Hybrid does not.

**What it can't show:** particle filter, AdBlue, turbo pressure and gearbox temperature. The car doesn't send them to the head unit.

**Tell me how it went:** open an [issue](../../issues) with your car and a photo. A recorded drive helps even more, because it shows which values your car really sends: **[how to record one](car-info/README.md)** ([ZIP](car-info/Garage-car-info.zip)).

## What it shows

### Power, coasting and the turbo

For petrol and diesel cars, new in 2.7. Drawn on the PC, with invented values.

| | |
|---|---|
| ![Power](pictures/diesel-power.png) **Power:** a tab of *Live*. The engine's ≈ kW, torque, accelerator and engine speed, the last 90 seconds, and the highest of the drive. Only for a car that sends the torque | ![This drive](pictures/diesel-this-drive.png) **This drive:** how far you rolled without fuel, and how long you stood with the engine on and what that burned |
| ![Let the turbo cool](pictures/diesel-turbo.png) **Let the turbo cool:** after a hard run, when you stop, a minute is counted down at the top |  |

The kW are worked out from the torque and the engine speed the car sends, so they have a "≈". The hint comes after a lot of fuel in the last five minutes; it is a rule of thumb, not something the car measures. `turbo_hint=off` switches it off (in the installer: *Settings* › *Values*).

### Papers and reminders

The inspection (ITP), the insurance (RCA), vignettes by name and reminders of your own: a date, or "every 10 000 km". The tile says what comes next, in orange when it is due. When you open Garage and the car stands, it reminds you: a month before, then every week, and every day in the last week. After you renewed a paper, one tap fills in the new dates. **No paper numbers are asked or kept.**

| | |
|---|---|
| ![Papers](pictures/papers.png) **Papers:** what runs out next | ![A reminder](pictures/papers-reminder.png) **A reminder,** when Garage opens |
| ![A vignette](pictures/papers-vignette.png) **A vignette:** its name, the first day and how long | ![Cold engine](pictures/cold-engine.png) **Cold engine:** shown until the oil is warm, never in the electric drive modes |

Drawn on the PC, with invented values.

### Ten designs

Each one fills the whole screen. You choose on the page *Designs*, and one of them can open together with Garage. The full width needs mod 03 of nac_unchained; without it they stay between the climate bands. You can add [designs of your own](garage/DESIGNS.md).

| | |
|---|---|
| ![Horizon](pictures/design-horizon.jpg) **Horizon:** the drive as a landscape | ![GTI 1984](pictures/design-gti.jpg) **GTI 1984:** black dash, red stripe, orange needles |
| ![Digital 80s](pictures/design-digital.jpg) **Digital 80s:** glowing green segments | ![Chrome](pictures/design-chrome.jpg) **Chrome:** cream dials and wood |
| ![Rally](pictures/design-rally.jpg) **Rally:** a road book, a stage every five minutes | ![Oxia](pictures/design-oxia.jpg) **Oxia:** a wireframe car with its energy flow |
| ![Orbit](pictures/design-orbit.jpg) **Orbit:** the battery as a planet, the range as its rings | ![Claws](pictures/design-claws.jpg) **Claws:** light on both sides |
| ![Night](pictures/design-night.jpg) **Night:** almost nothing | ![Paper](pictures/design-paper.jpg) **Paper:** a poster that your drive draws, minute by minute |

These show an e-2008. The 508 has the same ten, with its petrol engine in orange.

### Break: five games

Something to do while the car charges. **Only while it stands:** as soon as it moves, or you select reverse, the game is gone. Without a speed from the car it doesn't open. No sound. Off until you switch it on.

| | |
|---|---|
| ![Break](pictures/break.png) **Break** | ![Beat yourself](pictures/game-yourself.jpg) **Beat yourself:** your own last drive once more, with less energy |
| ![Night run](pictures/game-night.jpg) **Night run** | ![Duel](pictures/game-duel.jpg) **Duel:** driver against passenger, or against the car |
| ![Do you know your car?](pictures/game-quiz.jpg) **Do you know your car?** Ten questions about your own drives | ![Campfire](pictures/game-fire.jpg) **Campfire:** just sit and look |

### The month in review, and hills

| | |
|---|---|
| ![Month in review](pictures/month-in-review.png) **The month in review:** *Drives* › *History*, a tap on a month. The larger the dot, the longer the way | ![Month in review, 508](pictures/month-in-review-508.png) **The same for the 508:** orange are the days with petrol |
| ![Hills](pictures/hills.png) **Hills:** metres up and down, and what you would have used on the flat |  |

*Hills* asks the head unit's own position service for the height. **I don't know yet whether a real car answers.** Only heights are kept, never where you were. Off until you switch it on.

These pictures are drawn on the PC, with invented values.

### Petrol and diesel cars

The same pages and designs with the tank instead of the battery and litres instead of kWh. Drawn on the PC, with invented values: no such car has run Garage yet.

| | |
|---|---|
| ![Last drives, petrol](pictures/petrol-last-drives.png) **Last drives:** each with its litres | ![Live, petrol](pictures/petrol-live.png) **Live:** litres an hour as a landscape, l/100 km now and on average |
| ![Engine](pictures/petrol-engine.png) **Engine:** speed, coolant, oil, tank, starts | ![This drive, diesel](pictures/diesel-drive.png) **This drive,** here a diesel |
| ![Regular drives](pictures/petrol-regular.png) **Regular drives:** the last time against the usual one | ![History](pictures/petrol-history.png) **History:** by day and month, with cost |
| ![GTI 1984, petrol](pictures/petrol-gti.jpg) **GTI 1984** with a rev counter | ![Digital 80s, diesel](pictures/diesel-digital.jpg) **Digital 80s,** a diesel that is still cold |
| ![Chrome, petrol](pictures/petrol-chrome.jpg) **Chrome** | ![Rally, petrol](pictures/petrol-rally.jpg) **Rally:** the litres of each stage |

### The electric car: e-2008

Garage 2.2, page by page; 2.3 and 2.4 have changed little here. These pictures are drawn on the PC from Garage's real pages, not photographed in the car. Most values are invented, so that the pages look like after some months. The drive of 24.9 km with 15.8 kWh/100 km is a real one of the e-2008. "≈" means calculated: the car doesn't send its battery power in kW, so Garage works it out.

![Horizon](pictures/horizon.png)

**Horizon** on the highway.

#### Start and Live

| | |
|---|---|
| ![Start page](pictures/start-e2008.png) **Start page:** battery %, range, power and consumption before you open anything | ![Live](pictures/live.png) **Live:** the drive as a landscape. Used above the line, won back below it, heating in orange. On the highway it says what 110 instead of 120 km/h gives you |
| ![Before charging](pictures/live-charging.png) **Before charging:** what a fast charger could give at this % and this temperature, and the time to 80 % on three kinds of charger | ![At a fast charger](pictures/live-fast-charger.png) **At a fast charger:** the charging power, worked out from the rising %, and the time until 80 % |
| ![Charging at home](pictures/live-charging-home.png) **Charging at home:** the same at a wallbox | ![Horizon while charging](pictures/horizon-charging.png) **Horizon while charging:** the charging curve over the whole screen |

#### Range

| | |
|---|---|
| ![By road, now](pictures/range-by-road.png) **By road, now:** city, B roads and highway, with the climate on and off | ![By road, full battery](pictures/range-full-battery.png) **By road, full battery:** the same with 100 % |
| ![By season](pictures/range-by-season.png) **By season:** a full battery from −10 to 30 °C | ![What speed costs](pictures/range-by-speed.png) **What speed costs:** the range at each speed, and the minutes for 100 km |

#### Battery and consumers

| | |
|---|---|
| ![Battery](pictures/battery-e2008.png) **Battery:** charge, range and what the last minutes took | ![Battery over the months](pictures/battery-months.png) **Battery over the months:** how many kWh a full battery really gives |
| ![Consumers](pictures/consumers.png) **Consumers:** motor, heating and climate, everything else |  |

#### Drives

| | |
|---|---|
| ![Now](pictures/now-e2008.png) **Now:** used or won back, with the highest and lowest value, and the drive minute by minute | ![This drive](pictures/this-drive-e2008.png) **This drive:** consumption, what took it, energy won back, cost |
| ![Last drives](pictures/last-drives-e2008.png) **Last drives:** every drive is kept on the NAC, without a phone or laptop | ![Regular drives](pictures/regular-drives.png) **Regular drives:** finds the ways you drive again and again, and compares the last time with the usual |
| ![History](pictures/history-e2008.png) **History:** by day and by month, with cost |  |

#### Settings

| | |
|---|---|
| ![Prices](pictures/prices-e2008.png) **Prices:** what a kWh costs, and what is lost while charging | ![Garage](pictures/settings-e2008.png) **Garage:** the reminder to plug in, what Garage opens with, recording on or off |

### New for the 508 since 2.0

![Live, 508](pictures/live-508.png)

**Live (508):** the drive as a landscape for the hybrid, with the days without petrol. The battery over the months and the regular drives are there too.

### The other pages

These pictures are from versions 1.7 and 1.8; since then the battery's % at the top and a few tabs have been added. The pages are the real ones, drawn by the car's original software in an emulated head unit on a PC. The live values are recordings from the 508. The older drives, the prices and the sprint times are examples, so that the lists aren't empty.

#### Drives

| | |
|---|---|
| ![Now](pictures/now.png) **Now:** what is being used, live, with the highest and lowest value. Below it the whole drive, minute by minute | ![Winning back](pictures/now-winning-back.png) **Foot off the pedal:** the bar turns green, energy flows back into the battery |
| ![Petrol engine](pictures/now-petrol.png) **Petrol engine on:** the car's own percentage, and the petrol. No kW that the car doesn't tell | ![This drive](pictures/this-drive.png) **This drive:** energy, share won back, electric km, petrol, cost |
| ![Last drives](pictures/last-drives.png) **Last drives:** every drive is kept on the NAC, without a phone or laptop | ![History](pictures/history-year.png) **History:** by month and by year |

#### My car, 12 V and Sport

| | |
|---|---|
| ![Overview](pictures/overview.png) **Overview:** each value at the part it belongs to | ![Battery](pictures/battery.png) **Battery:** charge, range, drive mode, eSave |
| ![12 V battery](pictures/12v-battery.png) **12 V battery:** with its lowest and highest value since the start | ![Sport](pictures/sport.png) **Sport:** 0–50, 0–100, 80–120, ¼ and ½ mile. The clock starts by itself. Only for closed roads |

The **Massage** tiles open the car's own massage page of that seat with one tap (cars with massage seats). They ask the NAC for it directly, so i-Cockpit Amplify is not needed. That way is not yet tried in a car. If only one front seat has massage, only its tile is there: `.\garage.cmd 508 massage` or `coding` asks the car once which it is, and the next `install`, `try` or `settings` sends it. As long as that is not known, both are there. *Front seat massage* in the settings (`massage=`) still switches them on or off altogether.

"≈" means calculated, "≥" means that the car's own scale ended there, and "--" means that the car doesn't send this value.

#### Mods and settings

| | |
|---|---|
| ![Mods](pictures/mods.png) **Mods:** a switch for each mod. After the restart Garage asks "Keep this change?". Without a yes, everything is as before from the next start on | ![Map height](pictures/map-height.png) **Adjust:** the phone's map in the cluster sits too low? One slider moves it up |
| ![Mod 28](pictures/adjust-28.png) **Adjust, mod 28:** the wide camera of the 508 | ![Settings](pictures/settings.png) **Settings:** prices, currency, recording on or off |

## What belongs together

Garage works alone, but then the page *Mods* has nothing to switch: it lists every mod as "Not installed". For all of it you need these parts, **in this order**:

| | Part | What it is for | From |
|---|---|---|---|
| 1 | **open-my-nac** | root access and SSH. Everything else needs it | [ludwig-v/open-my-nac](https://github.com/ludwig-v/open-my-nac) |
| 2 | **nac_unchained** | the mods that Garage switches and adjusts: full-screen Android Auto and CarPlay, the phone's map in the cluster, themes and more | [Omelnyk55/nac_unchained](https://github.com/Omelnyk55/nac_unchained) |
| 3 | **mod 28, VP2 Camera** | the camera on the whole screen for cars with **VisioPark 2** (front **and** rear camera), like the 508. Its picture comes from better_camera | [vp2-camera](vp2-camera/README.md) in this repository, and [smeukinou/AugmentedNacWave4](https://github.com/smeukinou/AugmentedNacWave4) |
| 4 | **Garage** | this app | [garage](garage) in this repository |

**Which camera mod?** Only a rear camera (VisioPark 1, for example the e-2008): mod **08** of nac_unchained. Front and rear camera (VisioPark 2, for example the 508): mod **28**. Never both. Each installer refuses the wrong car, 08 since release 2.0 of nac_unchained.

nac_unchained's author warns against mixing mods of different authors, and is right. Mod 28 is **not** part of nac_unchained. If it makes trouble, write [here](../../issues), not to Omelnyk55 or smeukinou.

## Installation

### Before you start

- A Windows PC with [Python 3](https://www.python.org/downloads/). Windows brings `ssh` and `scp` itself.
- An ESP32-S3 board and a USB **data** cable, for step 1.
- Check the firmware on the NAC's system information page: it must say **44.07.33.32** or **44.06.44.22** (the second one from 2.5).
- Park outdoors, select P, put the parking brake on, switch to READY. Unplug the phone from the NAC.
- **Do one step per day** and drive a little in between. If something goes wrong, you know what it was.

To restart the NAC, hold the volume knob for 15 to 20 seconds, until the screen goes dark. Then touch nothing for two minutes.

### Step 1: root access

Follow the instructions of [open-my-nac](https://github.com/ludwig-v/open-my-nac). After that the PC joins the board's Wi-Fi, and this gives you a prompt:

```
ssh root@192.168.4.2
```

The board's status page (`http://192.168.4.1`) shows the address of the NAC. If it is another one, use that, and tell Garage's commands about it: `$env:NAC_ADDRESS = "192.168.4.3"`.

**From now on your NAC is an open Linux computer.** Keep it off public Wi-Fi, and unplug the board and restart the NAC after each session.

### Step 2: a backup

Download this repository (**Code › Download ZIP**) and unpack it. In PowerShell, in its folder:

```
.\tools\nac-probe-kit\probe.cmd 508 backup
```

For the e-2008 write `e2008` instead of `508`, here and in all commands below. For [any other car](#another-car-208-308-3008-5008-) its own name, after `new`. This only reads. Garage recognises your NAC by this backup and refuses to work without one that is newer than 14 days. **It holds passwords and the identity of your car: never post it.**

### Step 3: the mods

**With the window** (*Garage Installer*, button **Mods** at the left):

1. With the internet on, before the laptop goes to the car's Wi-Fi: **Download the mods**. It fetches nac_unchained 2.1 from its author, always the same files, and the camera files of mod 28 from theirs. None of them is part of this repository.
2. Connected, with a backup from step 2: **Look at the car**, tick what you want, **Install the ticked mods**. Nothing changes without your *Yes*.
3. Restart the screen. **Mods already on the car** are shown with a tick. More of the same version can simply be added. To install them again, or over an older version: **Remove the old mods**, restart, **Look at the car**, **Install the ticked mods** (your ticks are kept). Versions are never mixed.

Rear camera: **08** only with one rear camera (VisioPark 1), **28** only with a front and a rear camera (VisioPark 2), never both. **04** is old and deprecated: take **06**. **28:** press the **Car** key twice to see the camera on the screen. Read [the warning about 28](vp2-camera/README.md) first.

Mods that were installed by hand have to be removed first in the same way. Their settings are kept only if they are of this version.

**Or by hand:** follow the [instructions of nac_unchained](https://github.com/Omelnyk55/nac_unchained#installation) and choose the mods you want. In our 508 run 01, 03, 05, 06 and 09. Restart, and try them.

Leave the folder `/var/temp/NAC_UNCHAINED` on the NAC: step 4 needs it.

### Step 4: mod 28, only with VisioPark 2

Only firmware **44.07.33.32** or **44.06.44.22**. The second one was tried on the PC only, in no car yet: [what is different there](vp2-camera/README.md#firmware).

> [!WARNING]
> **This changes the picture you reverse with.** The main picture is stretched sideways to fill the screen (about 1.9 times as wide, the same height), so widths and sideways distances look different from before. Try it first in an empty place. It can crash or freeze and leave you without a picture: use your mirrors and look around, never rely on the camera alone. With *Whole screen* off (`fullscreen=0`) the picture keeps Peugeot's size.

**Restarting with the volume knob counts.** Two restarts in a row with the knob, while the mod is on, switch it off, also when nothing was wrong: that is the way out of a frozen camera. A count stands until the NAC has started once in another way, and I don't know how soon it does that by itself. So after changing settings twice it may well be off: switch it off and on in Garage › Mods, or run `install.sh` again.

1. Complete the mod on the PC. The script fetches better_camera from its author's repository and checks every file:
   ```
   python vp2-camera\get_better_camera.py
   ```
2. Copy it beside the other mods:
   ```
   scp -r vp2-camera\28_VP2_Camera root@192.168.4.2:/var/temp/NAC_UNCHAINED/
   ```
3. Show the camera once (reverse gear, foot on the brake), so that the installer sees which camera the car has. Then:
   ```
   ssh root@192.168.4.2
   cd /var/temp/NAC_UNCHAINED
   sh 28_VP2_Camera/install.sh
   ```
4. Restart the NAC. Pressing the **Car** key twice opens the front camera.

If the installer says `not as built: libs/...` or `pages-44.06.44.22/...`, step 1 was skipped, or done with an older version of this folder. More about it: [vp2-camera/README.md](vp2-camera/README.md).

### Step 5: Garage

**With buttons.** Double-click **`Garage Installer.cmd`** in the folder `garage`. It connects, finds out which car it is (or lets you choose), makes the backup of step 2 if there is no fresh one, installs, tells you when to restart, and asks at the end whether to keep it.

![The installer, from choosing the car to the finished installation](pictures/garage-installer.gif)

*The real window, recorded against a simulated head unit on a PC. The waiting is cut short: in the car the backup and the installation take a few minutes each.*

- If Python is missing, it offers to install it.
- Nothing is changed without your "Yes".
- **Settings** switches on Papers, Designs, Break, Hills, Sport and the rest (step 6). **More** has your drives, the way back and taking it off.

**With commands,** the same thing:

```
cd garage
.\garage.cmd 508 status
.\garage.cmd 508 install
.\garage.cmd 508 rescue on
```

`install` takes 2.8. For an earlier version, add its number (see [Tested on](#tested-on)).

Restart the NAC. This is a **trial start**: look at **Applications › Vehicle Apps › Garage** and leave the NAC on for at least two minutes. If you like it:

```
.\garage.cmd 508 on
```

Without this `on`, the next start is without Garage again.

### Step 6: Settings

In the installer's window it is a step of its own, **Settings**, and you can open it at any time. Its pages:

- **What Garage shows:** Sport, Settings, Papers, Mods, Adjust, Designs, Break and Hills. A new car starts with *Settings* and *Papers* on.
- **Values:** the price of a kWh and a litre, after how long a drive ends, the room for saved drives, when the engine counts as cold, where the tile is, the screen, massage.
- **Car picture,** for hybrid and electric cars with the 10-inch screen: the car drawn in *My car* › *Overview*. Leave it on *Automatic* unless the wrong one is shown. These are Peugeot's own pictures, already on the screen: 508 SW Hybrid, 508 Fastback Hybrid, 3008 Hybrid, 5008 Hybrid, 508 PSE Fastback and SW, e-2008, e-208. With commands: `picture=29` in `garage.conf`, the numbers are listed there. Petrol and diesel cars have no such picture.

For what a climb costs Garage needs the car's weight. For the hybrids and electric cars that it knows by their name it fills it in, about; your own number counts first: `mass_kg=1940` in `garage.conf`, with you in it.

Then **Send to the car**. With commands instead: in the folder you unpacked there is a file `508\garage.conf` (`install` has made it). Open it and change what you want:

```
sport=on
settings=on
papers=on
switches=on
adjust=on
designs=on
break=on
height=on
```

`switches` is for the switches on the page *Mods*, `adjust` for the page *Adjust*, `designs` for the ten designs, `break` for the games, `height` for the hills. Then send the file:

```
.\garage.cmd 508 settings
```

Open Garage again. That's all.

### Mod 29: the battery over Android Auto (if you want it)

The folder `aa-corner` holds it, with its own [instructions](aa-corner/README.md). Install it after Garage: it needs mod 03 and Garage, and only firmware 44.07.33.32. To choose its style in *Mods › Adjust*, *Mods* and *Adjust* have to be switched on (step 6). **It has not been seen working in a car yet.**

## If something goes wrong

| If … | then … |
|---|---|
| the screen stays black | hold the volume knob until the NAC restarts. After two bad starts in a row the recovery switches Garage off, after three all mods too. This needs `rescue on` from step 5 |
| one of the car's programs crashes while Garage is on | Garage's pages disappear at once. The second time in a row Garage stays off |
| a mod you have changed does harm | the start after the next one is without the change, by itself |
| you want back what the recovery switched off | `.\garage.cmd 508 rescue undo` |
| mod 28 crashes | it switches itself off, and the camera is Peugeot's own again |
| mod 28 is off after two restarts with the volume knob | that is its rule, also when nothing was wrong. Switch it off and on in *Garage › Mods*, or run `install.sh` again |

![A test on the PC: mod 28 was made to crash and has switched itself off](pictures/mods-28.png)

*A test on the PC: mod 28 was made to crash, switched itself off and says why.*

What no software on the NAC can help with is a NAC that doesn't start at all. For that case you need the factory firmware on a USB stick. Think about how you would get one before you begin.

## Commands

In the folder `garage`. `try`, `install`, `back` and `uninstall` say what they will do and ask first.

| Command | What it does |
|---|---|
| `.\garage.cmd auto` | asks the connected NAC which car it is in and writes that car's `garage.conf` on the PC. Only reads on the NAC |
| `.\garage.cmd 3008 new petrol` | makes the folder and the settings for a car that Garage does not know, on the PC only |
| `.\garage.cmd 508 status` | what is there and how it is doing. Reads only |
| `.\garage.cmd 508 try` | shows Garage from the NAC's memory. Gone after a restart |
| `.\garage.cmd 508 install` | keeps it on the NAC. The next start is a trial start |
| `.\garage.cmd 508 on` / `off` | for good / without Garage from now on |
| `.\garage.cmd 508 settings` | sends `508\garage.conf` |
| `.\garage.cmd 508 design` | the designs on this PC and on the NAC. `design add NAME` or `design remove NAME` changes them |
| `.\garage.cmd 508 data` | copies your drives and papers to `508\garage-data` |
| `.\garage.cmd 508 coding` | asks the NAC once how the car is coded: some 420 settings of the equipment, such as massage and a motor at the rear, and saves the list in `508\garage-data\coding`: a text to read, in groups such as climate, hybrid and parking as the firmware sorts them, and the same for programs. What Garage knows the meaning of it shows at once; the rest has Peugeot's own short names and bare numbers. The program for it can only read, runs in the NAC's memory and is taken away again. The VIN, serial numbers and keys are not asked for. Not yet tried in a car |
| `.\garage.cmd 508 massage` | says which front seats have massage, by the car's coding, and keeps it on this PC for the massage tiles. `massage driver` or `massage passenger` is a test while parked: it opens the car's own massage screen of that seat directly, so also in a car without i-Cockpit Amplify. It starts no massage and leaves nothing on the NAC. Not yet tried in a car |
| `.\garage.cmd 508 snapshot` | asks the NAC once for everything the car has told it (565 signals; for firmware 44.07.33.32 and 44.06.44.22) and saves the list in `508\garage-data\snapshots`. Nothing is installed or set. The VIN is left out, the mileage is not. Not yet tried in a car |
| `.\garage.cmd 508 data back` | puts those that are only on the PC on the NAC again |
| `.\garage.cmd 508 back` | the version before this one again, with all drives |
| `.\garage.cmd 508 rescue` | what the recovery has counted. `rescue on`, `watch` or `off` sets it |

## Taking it off again

- **Garage:** `.\garage.cmd 508 uninstall`, with `all` behind it also the kept drives. Then restart the NAC.
- **Mod 28:** on the NAC `sh /var/temp/NAC_UNCHAINED/28_VP2_Camera/uninstall.sh`, then restart.
- **Mod 29:** on the NAC `sh /var/temp/NAC_UNCHAINED/29_AA_Corner/uninstall.sh`, then restart.
- **The other mods:** `uninstall-all.sh` of nac_unchained.

## Good to know

- The 508 never sends the battery's power in kW. Garage calculates "≈ kW" from the car's own power gauge, for driving only, without heating. With the petrol engine on it stays in %.
- The e-2008 sends no kW either. Its kW, its split into motor, climate and the rest, the battery's temperature, the range by road and speed and the charging power are **calculated**. The first numbers behind them come from two drives and from published measurements; Garage corrects some of them with each drive.
- Your drives and papers stay on the NAC. Garage doesn't use the internet and sends nothing anywhere.
- The room for saved drives is 10 MB, enough for years. Over it the drives of the oldest month go, and *History* keeps the sums of that month. You can choose 5 or 20 MB, or no limit.
- The pages are in English, whatever language the NAC speaks.
- [Mod 29](aa-corner/README.md), the battery over Android Auto and CarPlay, is mine and new here. It has not been seen working in a car yet.
- After a new release of nac_unchained, Garage lists mods it doesn't know yet, but doesn't change them.

## Found a problem?

Open an [issue](../../issues) with your car, the firmware, the output of `.\garage.cmd 508 status` and a photo of the screen. Please no backups, no VIN and no logs you haven't read yourself.

## For developers

| Folder | What is in it |
|---|---|
| `garage/car` | what goes onto the NAC: pages (QML), the designs, the reader and its three helpers, start scripts, the recovery |
| `garage/reader` | source of the reader and its helpers (C). `garage/tools/build.sh` compiles it with zig |
| `garage/design/shared` | the shared parts of the designs; `garage/tools/make_designs.py` copies them into each one |
| `garage/tools` | `window.py`, the installer's window; `garage.py`, which is behind it and behind `garage.cmd`, `which_car.py`, the cars by the NAC's coding, and `make_pages.py`, which adds the tile to a copy of your NAC's own page |
| `garage/versions` | the earlier versions, for `back` and, for example, `install 2.4` |
| `garage/tests` | tests without a car: `node pages_test.js`, `node trips_test.js`, `node games_test.js`, `node dates_test.js`, `python -X utf8 window_test.py`, `python -X utf8 laptop_test.py`, `python -X utf8 laptop_run_test.py`, `bash units_test.sh`, `bash camera_test.sh` (Linux or WSL), `python3 look_test.py` and `python3 seat_test.py` (Linux or WSL), `bash rescue_test.sh`. `window_test.py` and the last two need Git for Windows |
| `vp2-camera` | mod 28 |
| `aa-corner` | mod 29 |

There is no file of Peugeot's in this repository. Your PC makes the changed page from your own NAC's files, and only if their checksums are those of firmware 44.07.33.32; on 44.06.44.22 (from 2.5) by the places in them, and only lines are added.

## Credits

This app stands on the work of others:

- **[open-my-nac](https://github.com/ludwig-v/open-my-nac)** by ludwig-v, after the first work of [jcmfernandes](https://github.com/jcmfernandes/psa-nac-usbserial-overflow): root access, without which there would be none of this. Also his [firmware research](https://github.com/ludwig-v/psa-nac-firmware-reverse-engineering).
- **[nac_unchained](https://github.com/Omelnyk55/nac_unchained)** by Omelnyk55: the mods that Garage switches and adjusts, and the framework that mod 28 plugs into.
- **[AugmentedNacWave4](https://github.com/smeukinou/AugmentedNacWave4)** by smeukinou: better_camera, which draws the picture of mod 28.
- **[nachmi](https://github.com/RWL-Dittrich/nachmi)** by RWL-Dittrich: showed that own native pages are possible on this NAC.
- **[psa-nac-toolbox](https://github.com/morcibacsi/psa-nac-toolbox)** by morcibacsi: how to read the car's messages on the NAC and open its own screens.
- **[PSA-RE](https://github.com/prototux/PSA-RE)** by prototux and others (Apache 2.0): the meaning of several of these messages.
- **[psa_NAC-emulator](https://github.com/mxtpasontop/psa_NAC-emulator)** by mxtpasontop: the emulated NAC in which Garage was tested up to 2.0 and the older pictures were made.
- The 508 owners in [this thread](https://github.com/Omelnyk55/nac_unchained/issues/28), for the height of the map in the cluster.

No code of these projects is in this repository. If you like Garage, give them a star too.

**Who made it:** Garage is [bogdancraciun67](https://github.com/bogdancraciun67)'s project: the ideas, the decisions, the two cars, and all the testing and checking in them. The code was written with [Claude Code](https://claude.com/claude-code) as a tool.

## Support

Garage is free. If it makes your drive better and you would like to say thanks, you can buy me a coffee: **[☕ revolut.me/bogdanp4w](https://revolut.me/bogdanp4w)**. It is optional and gives no extra features or rights. The projects it builds on (nac_unchained, AugmentedNacWave4, open-my-nac) have their own pages, and nothing goes to them from here.

## Licence

[PolyForm Noncommercial 1.0.0](LICENSE), the same as nac_unchained: free for your own car, study and hobby, not for sale.

The licence doesn't cover the projects above, which have their own, or anything of Peugeot's. The pictures show Garage inside the car's own interface; that interface and the drawing of the car belong to their owners.
