# Mod 28: VP2 Camera

The camera on the whole 1920 × 720 screen, sharper, for cars with **VisioPark 2** (front and rear camera) and firmware **44.07.33.32**. Pressing the **Car** key twice opens the front camera.

> [!WARNING]
> **This changes the picture you reverse with.** The main picture is stretched sideways to fill the screen (about 1.9 times as wide, the same height), so widths and sideways distances look different from before. Try it first in an empty place. It can crash or freeze and leave you without a picture: use your mirrors and look around, never rely on the camera alone. With *Whole screen* off (`fullscreen=0`) the picture keeps Peugeot's size.

The picture is the work of smeukinou: [better_camera](https://github.com/smeukinou/AugmentedNacWave4/tree/main/better_camera). This folder makes it a mod that installs, switches and removes like those of [nac_unchained](https://github.com/Omelnyk55/nac_unchained), and that switches itself off when something goes wrong. It is not part of nac_unchained.

It runs in our 508 Hybrid since 27 December 2026, beside mods 01, 03, 05, 06 and 09 of nac_unchained at commit `243e08b`, the last state before release 2.0. Beside release 2.0 it was tested on the PC, with 01, 03, 05, 06 and 10, but in no car yet.

## Firmware

It takes **44.07.33.32** and **44.06.44.22**, and tells them by the checksums of the six programs it works with. A mix of the two, or any other firmware, is refused, and the camera stays Peugeot's own.

**44.06.44.22 was tried on the PC only, in no car yet.** better_camera's author calls the support for it experimental. The three libraries are the same for both; the page `DRIVE_0158` is not, because the one for 44.07.33.32 needs a button that 44.06.44.22 doesn't have. Two functions the library for the *Car* key asks for are missing there too. It looks first and goes on without them, but pressing the key twice may just open the normal page.

## Installation

better_camera has no licence, so its files are not in this repository. `get_better_camera.py` fetches them from the author, always the same version (since 31 December 2026 the one of 29 December, for both firmwares), and compares every file with its checksum.

On your PC, in the folder `vp2-camera`:

```
python get_better_camera.py
scp -r 28_VP2_Camera root@192.168.4.2:/var/temp/NAC_UNCHAINED/
```

Then on the NAC, after you have shown the camera once (reverse gear, foot on the brake):

```
cd /var/temp/NAC_UNCHAINED
sh 28_VP2_Camera/install.sh
```

Restart the NAC. If the installer says `not as built: libs/...` or `pages-44.06.44.22/...`, the download step above was skipped, or done with an older version of this folder: run it again. The installer changes nothing and says why if the car has VisioPark 1, if mod 08 or better_camera's own installation is there, or if a file isn't the one it knows.

## Settings

In Garage under *Mods › Adjust*, or in the line `WORDS="..."` of `/opt/nac-unchained/features/28-vp2-camera/config`. The file explains every word. They count from the next restart. With a wrong word the camera stays Peugeot's own.

**Restarting with the volume knob counts.** Two restarts in a row with the knob, while the mod is on, switch it off, also when nothing was wrong: that is the way out of a frozen camera. A count stands until the NAC has started once in another way, and I don't know how soon it does that by itself. So after changing settings twice it may well be off: switch it off and on in Garage › Mods, or run `install.sh` again.

## When it switches itself off

- after 2 crashes in one run of the NAC,
- after one crash in each of 2 starts in a row,
- after 3 starts in a row that were not good,
- after **2 restarts in a row with the volume knob**. That is the way out of a frozen camera without a PC. It also counts if both starts were fine.

Then the camera is Peugeot's own. This says why:

```
sh /opt/nac-unchained/features/28-vp2-camera/feature-apply.sh --status
```

For a new try, switch it off and on in Garage, or run `install.sh` again.

## Taking it off

```
sh /var/temp/NAC_UNCHAINED/28_VP2_Camera/uninstall.sh
```

Restart the NAC. `check-clean.sh` then shows whether anything is left. No file of Peugeot's was changed.
