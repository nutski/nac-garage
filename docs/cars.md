# Cars

[Back to the start page](../README.md) · who has confirmed what: [the table there](../README.md#confirmed-by-owners)

## Which camera mod?

Mod **08** of nac_unchained 2.2 is for a rear camera only (VisioPark 1, for example the e-2008) and, new, for a front and a rear one (VisioPark 2, for example the 508; only with the 10-inch screen). On two cameras it stretches the picture sideways (about 1.3 times, or 1.9 times with *Buttons: Bottom*), and its author says it has **not been tried in a car yet**. Mod **28** is the other choice for VisioPark 2 only. Never both: the installer refuses it, and the switches in the car too.

## Another car? 208, 308, 3008, 5008 …

The **508 PSE** has been a car of its own since 2.6, the **508 1.5 diesel** since 2.7: in the installer's window pick *Peugeot 508 PSE* or *Peugeot 508 1.5 diesel*, in commands write `508-pse` or `508-diesel`.

Since 2.3 the installer takes **any car with NAC Wave 4 and firmware 44.07.33.32 or 44.06.44.22**. You choose a name for your car and say once what drives it:

- Windows: `cd garage`, then `.\garage.cmd 3008 new petrol`
- macOS: `cd garage`, then `./garage.sh 3008 new petrol`

In the installer's window it is the button **Another car**.

`petrol`, `diesel`, `hybrid` or `electric`. This only makes a folder `3008` with its settings on your PC. After that, write `3008` instead of `508` in all [commands](commands.md). With the small 7-inch screen (800 × 480) put a 7 behind it: `new petrol 7`.

| Your car | Say | What you get |
|---|---|---|
| **Petrol or diesel:** 208, 2008, 308, 3008, 5008, 508 … | `new petrol`, `new diesel` | tank and range, l/100 km now and on average, litres an hour as a landscape, engine speed, coolant and oil temperature, engine starts, every drive with its cost |
| **Electric with 50 kWh and 100 kW:** e-208, DS 3 E-TENSE, Corsa-e, Mokka-e | `new electric`, then `like=e2008` in `e-208/garage.conf` | everything the e-2008 has. The e-208 has its own picture (*Car picture*, [step 6](commands.md#step-6-settings)) |
| **Plug-in hybrid with 225 hp:** 3008, DS 7, C5 Aircross, Grandland X | `new hybrid`, then `like=508` | everything the 508 has, except the massage tiles (`massage=on` brings them, if your seats have it). The 3008 Hybrid has its own picture (*Car picture*, [step 6](commands.md#step-6-settings)) |
| **Other hybrids and electric cars,** like the 3008 Hybrid4 | `new hybrid`, `new electric`; `rear=on` if a second motor drives the back wheels | battery, range, drives, won back, petrol. The power in % if the car doesn't send kW |

**Not every car in this list is confirmed yet, [tell us](../../../issues) how it went.** I checked the petrol and diesel pages on the PC with a real drive of the 508 on its petrol engine and, since 2.7, with one of a 508 1.5 diesel. Your car may send less; then you see "--". Begin with `.\garage.cmd 3008 try` (Windows) or `./garage.sh 3008 try` (macOS): it runs from the NAC's memory only, and a restart of the NAC takes all of it away.

If the installer says that your NAC's pages are not the ones it knows, it stops and changes nothing. Please tell me then.

Since 2.7 a petrol or diesel car also gets coasting, standing and *Let the turbo cool*. The page *Power* comes only if your car sends the engine's torque; the 508 diesel does, the 508 Hybrid does not.

**What it can't show:** particle filter, AdBlue, turbo pressure and gearbox temperature. The car doesn't send them to the head unit.

**Tell me how it went:** open an [issue](../../../issues) with your car and a photo. A recorded drive helps even more, because it shows which values your car really sends: **[how to record one](../car-info/README.md)** ([ZIP](../car-info/Garage-car-info.zip)).

## What the e-2008 showed

Garage 2.0 and the five mods worked in the car. A recorded drive (1.9 km at about 2 °C, mostly Eco) and a look through the pages gave this:

| Seen in the car | What came of it |
|---|---|
| The car sends **no battery power in kW** | since 2.1 Garage works out "≈ kW" from the car's own energy counter and its power gauge |
| The battery's % is only sent **when it changes**; the first one came almost 6 minutes after the start | since 2.1 Garage asks the head unit for the last known value, and shows it at the top of every page |
| **0.26 kWh won back** in that drive, 1.6 km of range as the car counts it | shown in kWh and in km |
| The Horizon screen was cut off at both sides | repaired in 2.1 |
| *Range* and *Consumers* showed little more than "--" | both laid out anew in 2.1 |

With 2.2 in the parked car, the head unit answered the question for the last known values, and it was 24 % busy with *Live* open (22 % with 2.0 and the page *Now*). The kW, the kWh and the range by road are worked out, and carry "≈".

## Good to know

- The 508 never sends the battery's power in kW. Garage calculates "≈ kW" from the car's own power gauge, for driving only, without heating. With the petrol engine on it stays in %.
- The e-2008 sends no kW either. Its kW, its split into motor, climate and the rest, the battery's temperature, the range by road and speed and the charging power are **calculated**. The first numbers behind them come from two drives and from published measurements; Garage corrects some of them with each drive.
- Your drives and papers stay on the NAC. Garage doesn't use the internet and sends nothing anywhere.
- The room for saved drives is 10 MB, enough for years. Over it the drives of the oldest month go, and *History* keeps the sums of that month. You can choose 5 or 20 MB, or no limit.
- The pages are in English, whatever language the NAC speaks.
