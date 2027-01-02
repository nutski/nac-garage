# Commands, and doing it by hand

[Back to the start page](../README.md). The installer's window does all of this with buttons; this page is for who likes to see each step.

## What belongs together

Garage works alone, but then the page *Mods* has nothing to switch. For all of it you need these parts, **in this order**:

| | Part | What it is for | From |
|---|---|---|---|
| 1 | **open-my-nac** | root access and SSH. Everything else needs it | [ludwig-v/open-my-nac](https://github.com/ludwig-v/open-my-nac) |
| 2 | **nac_unchained** | the mods that Garage switches and adjusts: full-screen Android Auto and CarPlay, the phone's map in the cluster, themes and more | [Omelnyk55/nac_unchained](https://github.com/Omelnyk55/nac_unchained) |
| 3 | **mod 28, VP2 Camera** | the other camera mod for cars with **VisioPark 2** (front **and** rear camera), like the 508. Its picture comes from better_camera | [vp2-camera](../vp2-camera/README.md) in this repository, and [smeukinou/AugmentedNacWave4](https://github.com/smeukinou/AugmentedNacWave4) |
| 4 | **Garage** | this app | [garage](../garage) in this repository |

Which camera mod: [docs/cars.md](cars.md#which-camera-mod). nac_unchained's author warns against mixing mods of different authors, and is right. Mod 28 is **not** part of nac_unchained. If it makes trouble, write [here](../../../issues), not to Omelnyk55 or smeukinou.

## Before you start

- Windows or macOS with [Python 3.10 or later](https://www.python.org/downloads/).
- An ESP32-S3 board and a USB **data** cable, for step 1.
- Check the firmware on the NAC's system information page: it must say **44.07.33.32** or **44.06.44.22** (the second one from 2.5).
- Park outdoors, select P, put the parking brake on, switch to READY. Unplug the phone from the NAC.
- **Do one step per day** and drive a little in between. If something goes wrong, you know what it was.

To restart the NAC, hold the volume knob for 15 to 20 seconds, until the screen goes dark. Then touch nothing for two minutes.

## Step 1: root access

Follow the instructions of [open-my-nac](https://github.com/ludwig-v/open-my-nac). After that the PC joins the board's Wi-Fi, and this gives you a prompt:

```
ssh root@192.168.4.2
```

The board's status page (`http://192.168.4.1`) shows the address of the NAC. If it is another one, set it in PowerShell (`$env:NAC_ADDRESS = "192.168.4.3"`) or macOS Terminal (`export NAC_ADDRESS=192.168.4.3`). The same when the car and the PC are in your own Wi-Fi instead: give the car's address in that network (only your own Wi-Fi with a password, never a public one).

**From now on your NAC is an open Linux computer.** Keep it off public Wi-Fi, and unplug the board and restart the NAC after each session.

## Step 2: a backup

Download this repository (**Code › Download ZIP**) and unpack it. From the unpacked folder:

- Windows: `.\tools\nac-probe-kit\probe.cmd 508 backup`
- macOS: `./tools/nac-probe-kit/probe.sh 508 backup`

For the e-2008 write `e2008` instead of `508`, here and in all commands below. For [any other car](cars.md#another-car-208-308-3008-5008-) its own name, after `new`. This only reads. Garage recognises your NAC by this backup and refuses to work without one that is newer than 14 days. **It holds passwords and the identity of your car: never post it.**

## Step 3: the mods

For command-line help, run `.\mods.cmd` (Windows) or `./mods.sh` (macOS) from `tools/nac-mods`.

**With the window** (*Garage Installer*, button **Mods** at the left):

1. With the internet on, before the laptop goes to the car's Wi-Fi: **Download the mods**. It fetches nac_unchained 2.2 from its author, always the same files, and the camera files of mod 28 from theirs. None of them is part of this repository.
2. Connected, with a backup from step 2: **Look at the car**, tick what you want and choose a camera mod (or none), **Install the ticked mods**. Nothing changes without your *Yes*.
3. Restart the screen. **Mods already on the car** are shown with a tick. More of the same version can simply be added. To install them again, or over an older version: **Remove the old mods**, restart, **Look at the car**, **Install the ticked mods** (your ticks are kept). Versions are never mixed.

Rear camera: **08** with one rear camera (VisioPark 1) or with a front and a rear one (VisioPark 2, not tried in a car yet), **28** only with a front and a rear camera. Never both. **04** is old and deprecated: take **06**. **28:** press the **Car** key twice to see the camera on the screen. Read [the warning about 28](../vp2-camera/README.md) first.

Mods that were installed by hand have to be removed first in the same way. Their settings are kept only if they are of this version.

**Or by hand:** follow the [instructions of nac_unchained](https://github.com/Omelnyk55/nac_unchained#installation) and choose the mods you want. In our 508 run 01, 03, 05, 06 and 09. Restart, and try them.

Leave the folder `/var/temp/NAC_UNCHAINED` on the NAC: step 4 needs it.

## Step 4: mod 28, only with VisioPark 2

Only firmware **44.07.33.32**.

> [!WARNING]
> **This changes the picture you reverse with.** The main picture is stretched sideways to fill the screen (about 1.9 times as wide, the same height), so widths and sideways distances look different from before. Try it first in an empty place. It can crash or freeze and leave you without a picture: use your mirrors and look around, never rely on the camera alone. With *Whole screen* off (`fullscreen=0`) the picture keeps Peugeot's size.

**Restarting with the volume knob counts.** Two restarts in a row with the knob, while the mod is on, switch it off, also when nothing was wrong: that is the way out of a frozen camera. A count stands until the NAC has started once in another way, and I don't know how soon it does that by itself. So after changing settings twice it may well be off: switch it off and on in Garage › Mods, or run `install.sh` again.

1. Complete the mod on the PC (on macOS, use `python3` instead of `python`). The script fetches better_camera from its author's repository and checks every file:
   ```
   python vp2-camera/get_better_camera.py
   ```
2. Copy it beside the other mods:
   ```
   scp -r vp2-camera/28_VP2_Camera root@192.168.4.2:/var/temp/NAC_UNCHAINED/
   ```
3. Show the camera once (reverse gear, foot on the brake), so that the installer sees which camera the car has. Then:
   ```
   ssh root@192.168.4.2
   cd /var/temp/NAC_UNCHAINED
   sh 28_VP2_Camera/install.sh
   ```
4. Restart the NAC. Pressing the **Car** key twice opens the front camera.

If the installer says `not as built: libs/...`, step 1 was skipped. More about it: [vp2-camera/README.md](../vp2-camera/README.md).

## Step 5: Garage

**With commands** in Windows PowerShell:

```
cd garage
.\garage.cmd 508 status
.\garage.cmd 508 install
.\garage.cmd 508 rescue on
```

Or in macOS Terminal:

```bash
cd garage
./garage.sh 508 status
./garage.sh 508 install
./garage.sh 508 rescue on
```

`install` takes 3.0. For an earlier version, add its number (see [Versions](versions.md)).

Restart the NAC. This is a **trial start**: look at **Applications › Vehicle Apps › Garage** and leave the NAC on for at least two minutes. If you like it:

- Windows: `.\garage.cmd 508 on`
- macOS: `./garage.sh 508 on`

Without this `on`, the next start is without Garage again.

## Step 6: Settings

In the installer's window it is a step of its own, **Settings**, and you can open it at any time. Its pages:

- **What Garage shows:** Sport, Papers, Mods, Adjust, Designs, Break and Hills. A new car starts with *Papers* on; *Settings* and *About* are always there. In the car, *Settings › Pages* hides or shows each app and page.
- **Values:** the price of a kWh and a litre, after how long a drive ends, the room for saved drives, when the engine counts as cold, where the tile is, the screen, massage.
- **Car picture,** for hybrid and electric cars with the 10-inch screen: the car drawn in *My car* › *Overview*. Leave it on *Automatic* unless the wrong one is shown. These are Peugeot's own pictures, already on the screen: 508 SW Hybrid, 508 Fastback Hybrid, 3008 Hybrid, 5008 Hybrid, 508 PSE Fastback and SW, e-2008, e-208. With commands: `picture=29` in `garage.conf`, the numbers are listed there. Petrol and diesel cars have no such picture.

Then **Send to the car**. With commands instead: in the folder you unpacked there is a file `508/garage.conf` (`install` has made it). Open it and change what you want:

```
sport=on
papers=on
switches=on
adjust=on
designs=on
break=on
height=on
```

`switches` is for the switches on the page *Mods*, `adjust` for the page *Adjust*, `designs` for the ten designs, `break` for the games, `height` for the hills. Then send the file:

- Windows: `.\garage.cmd 508 settings`
- macOS: `./garage.sh 508 settings`

Open Garage again. That's all.

## Mod 29: the battery over Android Auto

The folder `aa-corner` holds it, with its own [instructions](../aa-corner/README.md). Install it after Garage: it needs mod 03 and Garage, and only firmware 44.07.33.32. To choose its style in *Mods › Adjust*, *Mods* and *Adjust* have to be switched on (step 6).

## If something goes wrong

| If … | then … |
|---|---|
| the screen stays black | hold the volume knob until the NAC restarts. After two bad starts in a row the recovery switches Garage off, after three all mods too. This needs `rescue on` from step 5 |
| one of the car's programs crashes while Garage is on | Garage's pages disappear at once. The second time in a row Garage stays off |
| a mod you have changed does harm | the start after the next one is without the change, by itself |
| you want back what the recovery switched off | `.\garage.cmd 508 rescue undo` (Windows) or `./garage.sh 508 rescue undo` (macOS) |
| mod 28 crashes | it switches itself off, and the camera is Peugeot's own again |
| mod 28 is off after two restarts with the volume knob | that is its rule, also when nothing was wrong. Switch it off and on in *Garage › Mods*, or run `install.sh` again |

![A test on the PC: mod 28 was made to crash and has switched itself off](../pictures/mods-28.png)

*A test on the PC: mod 28 was made to crash, switched itself off and says why.*

What no software on the NAC can help with is a NAC that doesn't start at all. For that case you need the factory firmware on a USB stick. Think about how you would get one before you begin.

## Commands

In the folder `garage`. `try`, `install`, `back` and `uninstall` say what they will do and ask first.

| Windows | macOS | What it does |
|---|---|---|
| `.\garage.cmd 3008 new petrol` | `./garage.sh 3008 new petrol` | makes the folder and the settings for a car that Garage does not know, on the PC only |
| `.\garage.cmd 508 status` | `./garage.sh 508 status` | what is there and how it is doing. Reads only |
| `.\garage.cmd 508 try` | `./garage.sh 508 try` | shows Garage from the NAC's memory. Gone after a restart |
| `.\garage.cmd 508 install` | `./garage.sh 508 install` | keeps it on the NAC. The next start is a trial start |
| `.\garage.cmd 508 on` / `off` | `./garage.sh 508 on` / `off` | for good / without Garage from now on |
| `.\garage.cmd 508 settings` | `./garage.sh 508 settings` | sends `508/garage.conf` |
| `.\garage.cmd 508 design` | `./garage.sh 508 design` | the designs on this PC and on the NAC. `design add NAME` or `design remove NAME` changes them |
| `.\garage.cmd 508 data` | `./garage.sh 508 data` | copies your drives and papers to `508/garage-data` |
| `.\garage.cmd 508 data back` | `./garage.sh 508 data back` | puts those that are only on the PC on the NAC again |
| `.\garage.cmd 508 back` | `./garage.sh 508 back` | the version before this one again, with all drives |
| `.\garage.cmd 508 rescue` | `./garage.sh 508 rescue` | what the recovery has counted. `rescue on`, `watch` or `off` sets it |

## Taking it off again

- **Garage:** `.\garage.cmd 508 uninstall` (Windows) or `./garage.sh 508 uninstall` (macOS), with `all` behind it also the kept drives. Then restart the NAC.
- **Mod 28:** on the NAC `sh /var/temp/NAC_UNCHAINED/28_VP2_Camera/uninstall.sh`, then restart.
- **Mod 29:** on the NAC `sh /var/temp/NAC_UNCHAINED/29_AA_Corner/uninstall.sh`, then restart.
- **The other mods:** `uninstall-all.sh` of nac_unchained.
