# Mod 29: the battery over Android Auto and CarPlay

The battery at the right of the screen while the phone fills it. Three ways to show it:

| Style | What you see |
|---|---|
| **Card** | battery %, range, outside temperature |
| **Battery** | the battery % only, small |
| **Panel** | the whole right side: battery %, range, kW now, this drive, kWh/100 km, outside temperature |

![Card](../pictures/corner-card.png)
![Battery only](../pictures/corner-small.png)
![Panel](../pictures/corner-panel.png)

*Drawn on the PC with invented values and lines in place of the map.*

> [!WARNING]
> **Not yet seen working in a car.** An earlier version showed nothing in an e-2008. The cause was found and repaired, and tried on the PC only. If you install it, please [say how it went](https://github.com/bogdancraciun67/nac-garage/issues/4).

A swipe down from the very top edge, on the right third of the screen, with one finger, shows it or takes it away. It stays as you left it, also after a restart.

## What it needs

- firmware **44.07.33.32**
- **mod 03** of nac_unchained ("Phone on the whole screen"): the mod draws in the place of the climate panel that 03 hides
- **Garage**, which reads the values: 2.4 or later for the card, **2.8 for the styles and the panel's values**
- a car with a battery you can see the % of. A value the car doesn't give shows as `--`, one that is worked out has `≈`

## Install

With the folder of nac_unchained still on the NAC. On your PC, in the top folder of this repository:

```
scp -r aa-corner\29_AA_Corner root@192.168.4.2:/var/temp/NAC_UNCHAINED/
ssh root@192.168.4.2
cd /var/temp/NAC_UNCHAINED
sh 29_AA_Corner/install.sh
```

Restart the NAC. Then choose the style in **Garage › Mods › Adjust** (*Mods* and *Adjust* are switched on under *Settings* in the installer) and restart once more.

**With mod 28** on the car: two restarts in a row with the volume knob switch mod 28 off, by its own rule. Then switch it on again in Garage › Mods.

## Taking it off

The switch in Garage › Mods, then restart. To remove it altogether: `sh /var/temp/NAC_UNCHAINED/29_AA_Corner/uninstall.sh`, then restart.

## What it changes

It adds one block of lines to the page of the right climate panel, and one small helper that reads where your finger is while the phone fills the screen. Your touches still go to the phone. The page is only touched if it is Peugeot's own apart from the blocks of mod 03 and this mod.

The source is in [src](src); `bash build.sh` compiles it with zig 0.14.1.
