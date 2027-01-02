# Garage 3.0.1

**An app of its own on the Peugeot NAC Wave 4 screen, in the car's own look.** It shows what the car knows but keeps to itself.

![The start page of Garage](pictures/start.png)

- **Energy or fuel, range, and every drive** with what it cost, the 12 V battery, temperatures and sprint times.
- **New in 3.0:** totals since the last charge or refuelling, a list of your charges, you choose which pages are shown, and your own car weight for the hills.
- **One window installs it all,** the mods too: nac_unchained 2.2 and our own 28 and 29. It can reach the car through the board or in your own Wi-Fi.
- **It sends nothing to the car.** No file of Peugeot's is changed, and it can be taken off completely.
- Free for your own car. No coding.

## Confirmed by owners

| Car | Confirmed |
|---|---|
| 508 Hybrid 225 | the author's car and a second owner |
| 508 PSE | by its owner, firmware 44.06.44.22 |
| 508 1.5 BlueHDi diesel | by its owner, all pages |
| 508 PureTech 225 petrol | by its owner, Garage and the nac_unchained mods from the installer |
| e-208, e-2008 | the author's e-2008 and other owners |

Confirmed with versions up to 2.9. Any other car with this screen is not confirmed yet, [tell us](../../issues). More about [other cars](docs/cars.md).

## What you need

- A car with **NAC Wave 4 and firmware 44.07.33.32 or 44.06.44.22** (see the screen's system information page). On any other firmware the installer stops and changes nothing.
- Root access to the screen, with [open-my-nac](https://github.com/ludwig-v/open-my-nac). The first time it needs an ESP32-S3 board and a USB **data** cable.
- Windows or macOS with [Python 3.10 or later](https://www.python.org/downloads/).

> [!WARNING]
> You need root access to your head unit. You do this at your own risk, there is no warranty. This project has nothing to do with Peugeot or Stellantis.

## Install in five steps

Park outdoors, select P, parking brake on, switch to READY. Unplug the phone. Do one step a day and drive a little in between. **To restart the screen,** hold the volume knob for 15 to 20 seconds, until it goes dark, then touch nothing for two minutes.

1. **Root access.** Follow [open-my-nac](https://github.com/ludwig-v/open-my-nac). From then on your screen is an open Linux computer: keep it off public Wi-Fi.
2. **Download this repository** (**Code › Download ZIP**), unpack it, and double-click **`Garage Installer.cmd`** (Windows) or **`Garage Installer.command`** (macOS) in the folder `garage`. Choose your car.
3. **Connect the laptop to the car,** in one of two ways:
   - **With the board:** the board in the car's USB port, the laptop on the Wi-Fi it opens.
   - **Same Wi-Fi:** the car and the laptop both in your own Wi-Fi with a password. Never a public one, because a rooted screen lets everything in that network in. Afterwards delete that network in the car. While the car is in your Wi-Fi, wireless Android Auto (mod 02) does not work. The first time ever the board is still needed.
4. **Back up, choose, install.** The window makes the backup first (it holds passwords and your car's identity: **never post it**). Then, if you like, *Mods* (at the left) and *Settings*. Then *Install*.
5. **Restart the screen.** This is a trial start: look at **Applications › Vehicle Apps › Garage** and leave the car on for at least two minutes. If all is well, press **Keep it**. Without that, the next start is without Garage again.

![The installer, from choosing the car to the finished installation](pictures/garage-installer.gif)

*The real window, recorded against a simulated head unit on a PC. The waiting is cut short: in the car the backup and the installation take a few minutes each.*

Nothing is changed without your "Yes". The same with [commands](docs/commands.md).

## What it shows

| App | What you see |
|---|---|
| **My car** | an overview on the drawing of your car, battery or engine, range, what uses energy |
| **Live** | the drive as a landscape, l/100 km or kWh now, how fast it could charge, engine power |
| **Drives** | now, this drive, **since the last charge or refuelling**, **your charges**, last drives, regular drives, history by day and month |
| **12 V & alerts** | the 12 V battery, alerts, service |
| **Papers** | inspection, insurance, vignettes and reminders of your own |
| **Designs** | ten full-screen designs, from a 1984 GTI to a road book |
| **Sport** | 0–100 and other sprint times |
| **Break** | five games for while the car stands |
| **Mods** | switch and adjust the mods from the driver's seat |
| **Settings** | prices, recording, which pages are shown |

Each car shows only what it sends. "≈" means worked out, "--" means the car doesn't send it right now. More pages and pictures: **[docs/pages.md](docs/pages.md)**.

| | |
|---|---|
| ![Since the last charge](pictures/since-charge.png) **Since the last charge** | ![Charges](pictures/charges.png) **Charges** |
| ![Horizon](pictures/design-horizon.jpg) **Horizon,** one of the ten designs | ![Papers](pictures/papers.png) **Papers** |

The pictures are drawn on a PC from Garage's real pages, mostly with invented values.

## The mods

Garage works without any mod. The installer can put these on too, from its page *Mods*; *Download the mods* fetches them from their authors first, so do that with the internet on.

| Mod | What it does | For |
|---|---|---|
| [nac_unchained](https://github.com/Omelnyk55/nac_unchained) **2.2** by Omelnyk55 | full-screen Android Auto and CarPlay, the phone's map in the cluster, themes, the Navi key and music, and more | every car |
| **08** camera (part of nac_unchained) | the camera over the whole width of the screen | a rear camera only (VisioPark 1). New in 2.2 for front and rear too (VisioPark 2, 10-inch screen): **not tried in a car yet**, says its author |
| **28** camera (ours) | the other choice for VisioPark 2, running in a 508: press the **Car** key twice for the front camera | front and rear camera, firmware 44.07.33.32 |
| **29** battery corner (ours) | the battery over Android Auto and CarPlay, as a card, small, or a panel. Not confirmed yet, [tell us](../../issues) | firmware 44.07.33.32, with mod 03 and Garage |

**Only one camera mod:** 08 *or* 28, never both; the installer keeps you from it. **04** is old, take **06**. nac_unchained's author warns against mixing mods of different authors, and is right: 28 and 29 are not part of nac_unchained. If they make trouble, write [here](../../issues), not to Omelnyk55 or smeukinou.

> [!WARNING]
> **A camera mod changes the picture you reverse with.** 28, and 08 on a car with two cameras, stretch the main picture sideways (the same height): 28 about 1.9 times, 08 about 1.3 times, or 1.9 times with *Buttons: Bottom*. So widths and sideways distances look different. Try it first in an empty place. A mod can crash or freeze and leave you without a picture: use your mirrors and look around, never rely on the camera alone. Read [vp2-camera](vp2-camera/README.md) before you take 28.

Mod 08 of nac_unchained 2.2 has its buttons at the left and more contrast than before. For the old look: *Mods › Adjust* (switch *Mods* and *Adjust* on in *Settings* first), buttons *Bottom*, contrast 0, then restart. Mod 29 has its [own instructions](aa-corner/README.md).

## If something goes wrong

| If … | then … |
|---|---|
| the screen stays black | hold the volume knob until it restarts. After two bad starts in a row Garage is switched off, after three all mods too (this needs the recovery: `.\garage.cmd 508 rescue on` (Windows) or `./garage.sh 508 rescue on` (macOS)) |
| a program of the car crashes while Garage is on | Garage's pages disappear at once; the second time in a row Garage stays off |
| a mod you changed does harm | the start after the next one is without the change, by itself |
| a camera mod crashes | it switches itself off, and the camera is Peugeot's own again |

More in [docs/commands.md](docs/commands.md#if-something-goes-wrong). What no software on the screen can help with is a screen that does not start at all: for that you need the factory firmware on a USB stick. Think about how you would get one before you begin.

**Taking it off:** in the window, *More*; or `.\garage.cmd 508 uninstall` (Windows) or `./garage.sh 508 uninstall` (macOS) in the folder `garage`, then restart. The mods: see [docs/commands.md](docs/commands.md#taking-it-off-again).

**Found a problem?** Open an [issue](../../issues) with your car, the firmware, the output of `.\garage.cmd 508 status` (Windows) or `./garage.sh 508 status` (macOS) and a photo of the screen. No backups, no VIN, no logs you haven't read yourself.

## More

- [What every page shows](docs/pages.md)
- [Commands, and doing it by hand](docs/commands.md)
- [Versions](docs/versions.md)
- [Cars](docs/cars.md): another car, what the e-2008 showed, things to know
- [For developers](docs/developers.md)

## Credits

This app stands on the work of others:

- **[open-my-nac](https://github.com/ludwig-v/open-my-nac)** by ludwig-v, after the first work of [jcmfernandes](https://github.com/jcmfernandes/psa-nac-usbserial-overflow): root access, without which there would be none of this. Also his [firmware research](https://github.com/ludwig-v/psa-nac-firmware-reverse-engineering).
- **[nac_unchained](https://github.com/Omelnyk55/nac_unchained)** by Omelnyk55: the mods that Garage switches and adjusts, and the framework that mod 28 plugs into.
- **[AugmentedNacWave4](https://github.com/smeukinou/AugmentedNacWave4)** by smeukinou: better_camera, which draws the picture of mod 28.
- **[nachmi](https://github.com/RWL-Dittrich/nachmi)** by RWL-Dittrich: showed that own native pages are possible on this NAC.
- **[psa-nac-toolbox](https://github.com/morcibacsi/psa-nac-toolbox)** by morcibacsi: how to read the car's messages on the NAC and open its own screens.
- **[PSA-RE](https://github.com/prototux/PSA-RE)** by prototux and others (Apache 2.0): the meaning of several of these messages.
- **[psa_NAC-emulator](https://github.com/mxtpasontop/psa_NAC-emulator)** by mxtpasontop: the emulated NAC in which Garage was tested up to 2.0 and the older pictures were made.
- **[nutski](https://github.com/nutski/nac-garage)**, whose fork gave the idea of your own car weight for the hills (written anew here).
- The 508 owners in [this thread](https://github.com/Omelnyk55/nac_unchained/issues/28), for the height of the map in the cluster.

No code of these projects is in this repository. If you like Garage, give them a star too.

**Who made it:** Garage is [bogdancraciun67](https://github.com/bogdancraciun67)'s project: the ideas, the decisions, the two cars, and all the testing and checking in them. The code was written with [Claude Code](https://claude.com/claude-code) as a tool.

## Support

Garage is free. If it makes your drive better and you would like to say thanks, you can buy me a coffee: **[☕ revolut.me/bogdanp4w](https://revolut.me/bogdanp4w)**. It is optional and gives no extra features or rights. The projects it builds on (nac_unchained, AugmentedNacWave4, open-my-nac) have their own pages, and nothing goes to them from here.

## Licence

[PolyForm Noncommercial 1.0.0](LICENSE), the same as nac_unchained: free for your own car, study and hobby, not for sale.

The licence doesn't cover the projects above, which have their own, or anything of Peugeot's. The pictures show Garage inside the car's own interface; that interface and the drawing of the car belong to their owners.
