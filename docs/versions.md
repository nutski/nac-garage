# Versions

[Back to the start page](../README.md)

| Version | Date | What is new |
|---|---|---|
| **3.0.1** | January 2027 | the range in the header follows the battery %; the Wi-Fi search covers larger networks, and you can type the car's address. Already on 3.0: press *Install again* |
| **3.0** | January 2027 | totals since the last charge or refuelling, a list of charges, choose the pages, your car's own weight, nac_unchained 2.2, the installer can use your own Wi-Fi |
| **2.9** | 31 December 2026 | the installer also installs the mods, updating from a new folder repaired, choose the car picture |
| **2.8** | 31 December 2026 | three styles for the battery over Android Auto and CarPlay, mod 29 published. Two small faults repaired: copying drives to the PC, and energy counted after the car slept |
| **2.7** | 30 December 2026 | the 508 1.5 diesel: a page *Power*, coasting and standing, *Let the turbo cool*. In *Live* the note at the top no longer runs into the drive mode |
| **2.6** | 30 December 2026 | *Papers* with reminders, the 508 PSE with its rear motor, *Settings* in the installer, *Cold engine*, a limit for saved drives |
| **2.5** | 30 December 2026 | firmware 44.06.44.22 opened, an About page |
| **2.4** | 30 December 2026 | an installer with buttons, five games for while the car stands, the month in review, hills (metres up and down), the Navi key of nac_unchained 2.1 |
| **2.3** | 29 December 2026 | the installer takes any car with this NAC, pages for petrol and diesel cars, nine more designs |
| **2.2** | 29 December 2026 | what speed costs ("110 instead of 120 km/h: ≈ 14 km more"), the battery over the months, your regular drives, the 508's kWh during the whole drive |
| **2.1** | 29 December 2026 | page *Live*, battery % on every page, kW and kWh for the e-2008, range on each kind of road, how fast it could charge, Horizon over the whole width |
| **2.0** | 28 December 2026 | *Designs* with the full-screen Horizon, charging curve and time to 80 %, range at your own pace, winter and summer, days without petrol, "Plug me in" |
| **1.9** | 28 December 2026 | moves the cluster map of nac_unchained 2.0. First version on GitHub |
| **1.8** | 27 December 2026 | switches and adjusts mod 28, says when a mod has switched itself off |

## Installing an earlier version

`1.8`, `2.0` and `2.2` to `2.9` are kept in [garage/versions](../garage/versions), so `back` and, for example, `install 2.9` work. 1.9 is in this repository's [history](../../../commits/main).

To install Garage 2.9, run the command for your car from the `garage` folder.

| Car | Windows (PowerShell) | macOS (Terminal) |
|---|---|---|
| e-2008 | `.\garage.cmd e2008 install 2.9` | `./garage.sh e2008 install 2.9` |
| 508 | `.\garage.cmd 508 install 2.9` | `./garage.sh 508 install 2.9` |

For the old nac_unchained `243e08b` take its [ZIP](https://github.com/Omelnyk55/nac_unchained/archive/243e08b.zip).

## Since 2.4, in words

- **Since 2.9: the installer also installs the mods.** A page *Mods* in the window puts [nac_unchained](https://github.com/Omelnyk55/nac_unchained) 2.1 (from 3.0: 2.2) and our mods 28 and 29 on the car, [step 3](commands.md#step-3-the-mods). Updating Garage from a freshly downloaded folder now works while Garage is switched on. The tile can be reached on cars whose *Vehicle Apps* tab was hidden (seen on a 508 diesel).
- **Since 2.8: the battery over Android Auto and CarPlay**, as a card, small, or as a panel over the right side. It is [mod 29](../aa-corner/README.md), a mod of its own beside Garage; you choose the style in *Mods › Adjust*.
- **Also in 2.8: choose which car is shown.** 508 SW or Fastback Hybrid, 508 PSE Fastback or SW, 3008 or 5008 Hybrid, e-2008 or e-208, in the installer under *Settings* › *Car picture*.
- **Since 2.7: the 508 1.5 diesel.** It is in the installer's list of cars. A page *Power* with the engine's torque and ≈ kW, how far you rolled without fuel and how long you stood with the engine on, and a hint to let the turbo cool ([see them](pages.md#power-coasting-and-the-turbo)).
- **Since 2.6: papers with reminders, and the 508 PSE as a car of its own.** A tile *Papers* for the inspection, the insurance, vignettes and reminders of your own, by date or by distance ([see them](pages.md#papers-and-reminders)). The installer has a step *Settings*, the PSE gets its own picture with the rear motor, and a blue *Cold engine* shows while the petrol engine is cold.
- **Since 2.4: an installer with buttons.** One window that goes with you step by step, [see it here](../README.md#install-in-five-steps).
