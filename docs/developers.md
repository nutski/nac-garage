# For developers

[Back to the start page](../README.md)

| Folder | What is in it |
|---|---|
| `garage/car` | what goes onto the NAC: pages (QML), the designs, the reader and its three helpers, start scripts, the recovery |
| `garage/reader` | source of the reader and its helpers (C). `garage/tools/build.sh` compiles it with zig |
| `garage/design/shared` | the shared parts of the designs; `garage/tools/make_designs.py` copies them into each one |
| `garage/tools` | `window.py`, the installer's window; `garage.py`, which is behind it and behind `garage.cmd` and `garage.sh`, and `make_pages.py`, which adds the tile to a copy of your NAC's own page |
| `garage/versions` | the earlier versions, for `back` and, for example, `install 2.4` |
| `garage/tests` | tests without a car: `bash mac_backup_test.sh` and `python3 mac_wifi_test.py` (macOS), `node pages_test.js`, `node trips_test.js`, `node games_test.js`, `node dates_test.js`, `python -X utf8 window_test.py`, `python -X utf8 laptop_test.py`, `python -X utf8 laptop_run_test.py`, `bash rescue_test.sh`. `window_test.py` and the last two need Git for Windows |
| `vp2-camera` | mod 28 |
| `aa-corner` | mod 29 |

There is no file of Peugeot's in this repository. Your PC makes the changed page from your own NAC's files, and only if their checksums are those of firmware 44.07.33.32; on 44.06.44.22 (from 2.5) by the places in them, and only lines are added.
