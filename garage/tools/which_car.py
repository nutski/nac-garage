"""which_car.py - which car is this NAC coded for? Read out of the NAC's own settings, by "garage.cmd auto" and by "Find my car" in the window.

The NAC does not go by the VIN. Peugeot's diagnostic tool writes three numbers into it, in zone 2108, and the NAC keeps them in its settings:
brand (byte 3), carline (byte 7) and what drives the car (byte 1). From these three the NAC's own library libSystemConfiguration.so (scGetCarline)
makes the project name of the car: row = carline * 3 + (0 with an engine only, 1 electric, 2 hybrid) in the table of the brand. CARS below is that table
of firmware 44.07.33.32, only the cars whose project name is known for certain; vans, older cars and cars for China are not in it. It fits the three
cars that Garage knew before: 508 Hybrid (29), 508 PSE (34) and e-2008 (24); the number of the pictures is one higher.

The settings are SQLite files (*.itz) below /Data/mnt-wt: table LocalDB, ResourceID "/node/ERG_...", Data. They are only copied and read here on the PC.
Where the NAC keeps these three was worked out from its programs, and has not been seen on a car yet. So: not found, not clear, or a car that is not in
the list -> nothing is guessed, and the owner says it, as before.
"""
import io
import sqlite3
import tarfile
import tempfile
from pathlib import Path

KEYS = {'brand': 'ERG_OVIP_DME_BTEL_DAT_DG_BRAND_CFG_000', 'carline': 'ERG_OVIP_E3W_BTEL_DAT_DG_CARLINE_002', 'energy': 'ERG_OVIP_D32_BTEL_TYPE_ENERGIE_000'}
SEATS = 'ERG_OVIP_EBQ_BTEL_MASSAGING_SEAT_CFG_000'                 # massage in the front seats, 0 or 1 (zone 212D, byte 1, mask 20). Its name says so; which program reads it was not found
REAR = 'ERG_OVIP_BTEL_DAT_DG_HY_MELAR_000_1'                          # an electric motor at the back, 0 or 1 (zone 2134, byte 1, mask 02). The firmware's own list says "Presence of rear electric engine"
EXTRA = {'massage': SEATS, 'rear': REAR}
BRANDS = ('Peugeot', 'Citro\u00ebn', 'DS', 'Toyota', 'Opel', 'Vauxhall', 'Holden', 'Fiat')
KIND = {0: 'petrol', 1: 'petrol', 2: 'petrol', 3: 'diesel', 4: 'hybrid', 5: 'petrol', 7: 'electric'}       # 1 and 2 also burn gas, 5 alcohol. 6 (diesel hybrid) and 8 (hydrogen): Garage has no such drive
ENGINE = ('petrol', 'diesel')
CARS = {('Peugeot', 6): ('3008', ENGINE), ('Peugeot', 7): ('5008', ENGINE), ('Peugeot', 20): ('508', ENGINE), ('Peugeot', 21): ('508 SW', ENGINE), ('Peugeot', 22): ('208', ENGINE),
        ('Peugeot', 23): ('2008', ENGINE), ('Peugeot', 24): ('e-2008', ('electric',)), ('Peugeot', 25): ('e-208', ('electric',)), ('Peugeot', 26): ('3008', ('hybrid',)), ('Peugeot', 27): ('5008', ('hybrid',)),
        ('Peugeot', 28): ('508 SW', ('hybrid',)), ('Peugeot', 29): ('508', ('hybrid',)), ('Peugeot', 30): ('3008', ENGINE), ('Peugeot', 31): ('5008', ENGINE), ('Peugeot', 32): ('3008', ('hybrid',)),
        ('Peugeot', 33): ('5008', ('hybrid',)), ('Peugeot', 34): ('508 PSE', ('hybrid',)), ('Peugeot', 35): ('508 PSE SW', ('hybrid',)),
        ('Citro\u00ebn', 18): ('C5 Aircross', (*ENGINE, 'hybrid')), ('Citro\u00ebn', 19): ('C4', ENGINE), ('Citro\u00ebn', 20): ('e-C4', ('electric',)), ('Citro\u00ebn', 21): ('C5 Aircross', (*ENGINE, 'hybrid')),
        ('DS', 2): ('DS 7', ENGINE), ('DS', 5): ('DS 3', ENGINE), ('DS', 6): ('DS 9', ENGINE), ('DS', 9): ('DS 3', ('electric',)), ('DS', 10): ('DS 7', ('hybrid',)), ('DS', 11): ('DS 9', ('hybrid',)), ('DS', 12): ('DS 9', ('hybrid',)),
        ('Opel', 1): ('Grandland X', (*ENGINE, 'hybrid')), ('Opel', 6): ('Corsa', ENGINE), ('Opel', 7): ('Corsa', ('electric',)), ('Opel', 8): ('Mokka', ENGINE), ('Opel', 9): ('Mokka', ('electric',)),
        ('Opel', 16): ('Grandland', (*ENGINE, 'hybrid')), ('Opel', 17): ('Grandland GSe', ('hybrid',))}
OWN = {('508', 'hybrid'): '508', ('508 SW', 'hybrid'): '508', ('508 PSE', 'hybrid'): '508-pse', ('508 PSE SW', 'hybrid'): '508-pse', ('508', 'diesel'): '508-diesel', ('508 SW', 'diesel'): '508-diesel',
       ('e-2008', 'electric'): 'e2008', ('e-208', 'electric'): 'e-208', ('e-C4', 'electric'): 'e-c4'}        # the names that Garage has for them; any other car: model-kind
# kg with one person in it: the empty weight that car databases give and 75 kg for the driver, about (December 2026). A number: every one of that kind; two: (motor in front only, motor at the back too), None: not known.
# Trim and equipment change it by some 50 kg. The 508 Hybrid and the e-2008 are not here: theirs is in car/qml/Car.js, as that of the 508 PSE if the coding is not read
WEIGHT = {('508 PSE', 'hybrid'): 1940, ('508 PSE SW', 'hybrid'): 1965, ('3008', 'hybrid'): (1835, 1910), ('e-208', 'electric'): 1530, ('C5 Aircross', 'hybrid'): 1845, ('DS 7', 'hybrid'): (1810, 1900), ('DS 9', 'hybrid'): (1915, 1985),
          ('DS 3', 'electric'): 1600, ('Corsa', 'electric'): 1530, ('Mokka', 'electric'): 1600, ('Grandland X', 'hybrid'): (None, 1865), ('Grandland', 'hybrid'): (None, 1865), ('Grandland GSe', 'hybrid'): 1875}
# on the NAC: the address of its Wi-Fi (it tells one NAC from another), and only those settings files that name the carline or one of EXTRA. 78: there is none
ASK = f'''cd /Data/mnt-wt/ || exit 78; f=$(find . -name '*.itz' | while read -r x; do ! grep -q -e {KEYS['carline']} -e {SEATS} -e {REAR} "$x" 2>/dev/null || echo "$x"; done); [ -n "$f" ] || exit 78; [ ! -e wifi/node/mac.txt ] || f="wifi/node/mac.txt $f"; tar -cf - $f'''


def values_in(db):
    """{'brand': {numbers}, ...} of one settings file. Never raises: a file that cannot be read says nothing"""
    found = {k: set() for k in (*KEYS, *EXTRA)}
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        f = Path(folder)/'settings.db'
        f.write_bytes(db)
        try:
            c = sqlite3.connect(f)
            try:
                for name, key in (*KEYS.items(), *EXTRA.items()):
                    for (value,) in c.execute('SELECT Data FROM LocalDB WHERE ResourceID IN (?, ?)', (f'/node/{key}', key)):
                        if isinstance(value, bytes) and len(value) == 1:
                            found[name].add(value[0])
            finally:
                c.close()
        except sqlite3.Error:
            return {k: set() for k in found}
    return found


def coded(tar):
    """(the three numbers or None, the bytes of mac.txt or b'') out of what ASK has sent. None: one of them is missing, or two files do not say the same.
    With them 'massage' and 'rear': 'on', 'off' or '' (not said clearly)"""
    said, mark = {k: set() for k in (*KEYS, *EXTRA)}, b''
    try:
        with tarfile.open(fileobj=io.BytesIO(tar)) as t:
            for m in t:
                if not m.isfile():
                    continue
                if m.name.endswith('wifi/node/mac.txt'):
                    mark = t.extractfile(m).read()
                elif m.name.endswith('.itz'):
                    for k, v in values_in(t.extractfile(m).read()).items():
                        said[k] |= v
    except (tarfile.TarError, OSError):
        return None, mark
    more = {x: {(0,): 'off', (1,): 'on'}.get(tuple(said.pop(x)), '') for x in EXTRA}
    return ({**{k: v.pop() for k, v in said.items()}, **more} if all(len(v) == 1 for v in said.values()) else None), mark


def car_of(numbers):
    """{'model', 'kind', 'name', 'brand', 'pictures'}: model and name are '' for a car that is not in the list, kind is '' for a drive that Garage does not have"""
    brand = BRANDS[numbers['brand']] if numbers['brand'] < len(BRANDS) else ''
    kind, line = KIND.get(numbers['energy'], ''), numbers['carline']
    model, kinds = CARS.get(('Opel' if brand == 'Vauxhall' else brand, line), ('', ()))
    if kind not in kinds:                                        # carline and drive do not fit together: not this car
        model = ''
    name = OWN.get((model, kind)) or (f'{model.lower().replace(" ", "-")}-{kind}' if model else '')
    pictures = (15 if 11 <= line <= 14 else line+1) if brand == 'Peugeot' and line <= 35 else 0                 # the folder carline_N of the Peugeot pages; the other brands have pages of their own
    return {'model': model, 'kind': kind, 'name': name, 'brand': brand, 'pictures': pictures}


def weight(numbers):
    """kg with one person in it, about, or None. A car that comes with one motor or two only has one if the coding says which it is"""
    found = car_of(numbers)
    kg = WEIGHT.get((found['model'], found['kind']))
    return {'off': kg[0], 'on': kg[1]}.get(numbers.get('rear')) if isinstance(kg, tuple) else kg
