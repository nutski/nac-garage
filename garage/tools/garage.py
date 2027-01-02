"""garage.cmd CAR COMMAND  - brings Garage from this PC to the car's NAC, over the board's Wi-Fi.
garage.cmd auto         - asks the connected NAC which car it is coded for, and writes that car's garage.conf on this PC (changes nothing on the NAC)

  status            what is there, and how it is doing                      (changes nothing)
  data              copies the kept drives to this PC                       (changes nothing)
  data back         puts drives that are only on this PC on the NAC again; what is on the NAC stays
  snapshot          asks for everything that the car has told the NAC, once, and keeps the list on this PC      (changes nothing)
  coding            asks once how the car is coded (massage, motor at the rear, ...) and keeps the list on this PC     (changes nothing on the NAC)
  massage           says which front seats have massage, by the coding, for the massage tiles     (changes nothing on the NAC)
  massage driver | passenger     a test: opens the car's own massage screen of that seat, also without i-Cockpit Amplify. Only while parked; it starts no massage and keeps nothing
  try               tile and pages out of the NAC's memory: gone after a restart of the NAC
  try-end           ends that at once
  install           keeps Garage in /opt/garage; the next start of the NAC is a trial start, the one after that is without it
  back              the version that was on this NAC before (garage\\versions), with all kept drives; switched on if this one is
  on                for good, after a trial start that went well
  once | off        one more trial start | without Garage from now on
  settings          sends CAR\\garage.conf (which parts are on, 10-minute rule)
  design            the designs for the whole screen: which are on this PC (garage\\car\\designs), which on the NAC      (changes nothing)
  design add NAME | remove NAME     puts one on the NAC, or takes it away; without a restart
  uninstall [all]   takes everything away again; "all" also deletes the kept drives
  rescue            what the recovery counted. It comes with "install" and only watches, until somebody says "on"
  rescue on | watch | off | reset | test N      on: Garage off after 2 failed starts of the NAC in a row, all mods too after 3
  rescue undo       switches on again what the recovery has switched off, also when Garage is no longer there

CAR is 508 (508 Hybrid), e2008 or a name of your own for any other car, like 3008 or 208-diesel. Tell it once what drives that car:
  .\\garage.cmd 3008 new petrol         petrol, diesel, hybrid or electric; with a small screen (7 inches) also 7 behind it
This makes the folder 3008 with garage.conf on this PC and touches no car. "garage.cmd auto" does it by itself for a car it can recognise. "try" and "install" take a kept version too: .\\garage.cmd 508 try 1.0
Nothing of Peugeot's is changed: the two pages with the additions are made here from the NAC's own files and only laid over them while
the NAC runs. The NAC must be the one of the backup (its unique number is compared first).
"""
import datetime
import hashlib
import importlib.util
import io
import json
import math
import os
import re
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
APP = HERE.parent
WS = Path(os.environ.get('GARAGE_TEST_WS', APP.parent))        # where the folders 508 and e2008 are
VERSIONS = APP/'versions'                                       # kept older versions, complete: VERSION, make_pages.py, car
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))
import designs                                                  # noqa: E402
import which_car                                                # noqa: E402

UI = '/mnt/mmc_ovip/media/datastore/ui/HMIApplications'
FOLDERS = ('bin', 'icons', 'qml', 'run', 'units')
SCRIPT = '/opt/garage/run/garage.sh'
RESCUE = '/opt/garage-rescue/rescue.sh'
HERE_I_AM = 'garage-connected'
NAC = os.environ.get('NAC_ADDRESS') or '192.168.4.2'             # the board gives the addresses. Each car's key is kept under its own name, the 508's under .2
FRESH = 14                                                      # days a backup counts as fresh
DRIVE = {'508': 'hybrid', '508-pse': 'hybrid', '508-diesel': 'diesel', 'e2008': 'electric'}                  # what drives them, as in car/qml/Car.js. Any other car says it itself, in its garage.conf
OWN = ('508', 'e2008')                                           # the two cars Garage was made in: versions before 2.3 know only them, and their seats are known
NAMES = {'508': '508 Hybrid', '508-pse': '508 PSE', '508-diesel': '508 Diesel', 'e2008': 'e-2008'}
KINDS = ('petrol', 'diesel', 'hybrid', 'electric')
NAME = r'[a-z0-9][a-z0-9-]{0,22}'                               # of a car: a folder on this PC, and a word of garage.conf (24 bytes in reader/garaged.c)
SISTER = {'electric': ('e2008', '50 kWh battery and 100 kW motor, like the e-208 up to 2023'), 'hybrid': ('508', 'plug-in hybrid with 225 hp and front-wheel drive')}
AUTO = 'auto'                                                   # in place of a car: the NAC says which one it is
CLI = './garage.sh' if sys.platform == 'darwin' else r'.\garage.cmd'
LOOK = CLI+' {car} status'                               # mods.py uses this file too and says its own command


def stop(text):
    print(f'\n{text}')
    raise SystemExit(1)


def ssh(car, command, data=b''):
    """Runs a command on the NAC. Returns (exit code, its output)."""
    fake = os.environ.get('GARAGE_TEST_SSH')
    if fake:
        line = [sys.executable, '-X', 'utf8', fake]
    else:
        own = Path(os.environ.get('SystemRoot', r'C:\Windows'))/'System32/OpenSSH/ssh.exe'
        line = [str(own) if own.exists() else 'ssh']
    known = None
    if car == AUTO:                                              # nobody knows yet which car it is, so its key cannot be compared: it is not kept either. The first command with the car's name compares it
        known = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        line += ['-o', f'UserKnownHostsFile="{(Path(known.name)/"known").as_posix()}"']
    elif (WS/car/'.ssh_nac').exists():                        # a key of its own, if the NAC asks for one
        line += ['-i', str(WS/car/'.ssh_nac')]
    for o in ('ConnectTimeout=15', 'ServerAliveInterval=15', 'ServerAliveCountMax=8', 'StrictHostKeyChecking=accept-new', 'HostKeyAlias='+('192.168.4.2' if car == '508' else 'nac-'+car)):
        line += ['-o', o]
    if os.environ.get('GARAGE_WINDOW') and not fake:             # nobody can type into the window's connection: say no at once instead of waiting for a password
        line += ['-o', 'BatchMode=yes']
    done = subprocess.run(line+[f'root@{NAC}', f'echo {HERE_I_AM}; '+command], input=data, stdout=subprocess.PIPE)
    if known:
        known.cleanup()
    there, out = done.stdout[:len(HERE_I_AM)+1] == HERE_I_AM.encode()+b'\n', done.stdout[len(HERE_I_AM)+1:]
    if done.returncode == 255 and there and car == AUTO:
        stop('THE CONNECTION BROKE OFF. Nothing was changed. Please try again.')
    if done.returncode == 255 and there:
        stop('THE CONNECTION BROKE OFF in the middle. What was begun is finished by the NAC itself. Wait a minute, connect the laptop to\n'
             f'the car again and look: {LOOK.format(car=car)}      (a restart of the NAC is always allowed)')
    if not there:
        stop('NO CONNECTION. Nothing was changed on the car. Check that the laptop is on the OPEN-MY-NAC Wi-Fi with the board in the\n'
             "NAC's USB port, or in the same Wi-Fi as the car; that the NAC is on and that no other window is connected to it.")
    return done.returncode, out


# ---- which NAC is it, and is there a way back ----
PROBE = APP.parent/'tools/nac-probe-kit'/('probe.sh' if sys.platform == 'darwin' else 'probe.cmd')
NO_BACKUP = f'There is no backup of the {{car}} on this PC yet. It comes first: {PROBE} {{car}} backup'


def backups(car):
    return sorted((WS/car/'backup').glob('*.tar'), key=lambda f: f.stat().st_mtime, reverse=True)


# How a NAC is recognised: by the address of its own Wi-Fi. It was written once, when the unit was new, and every backup has it.
# Not by /etc/machine-id: the NAC makes a new one at every start.
MARK = 'Data/mnt-wt/wifi/node/mac.txt'


def identity(car):
    """The checksum of the NAC's mark, out of the newest backup that has it."""
    for f in backups(car):
        try:
            with tarfile.open(f) as tar:
                mark = tar.extractfile(MARK).read()
        except (KeyError, tarfile.TarError, OSError):
            continue
        if re.match(rb'([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}', mark) and mark.strip(b'0:\0\r\n '):      # only zeros would be no address: another NAC could say the same
            return hashlib.md5(mark).hexdigest()
    stop(NO_BACKUP.format(car=car))


def fresh_backup(car):
    if not backups(car):
        stop(NO_BACKUP.format(car=car))
    age = (datetime.datetime.now()-datetime.datetime.fromtimestamp(backups(car)[0].stat().st_mtime)).days
    if age > FRESH:
        stop(f'The newest backup of the {car} is {age} days old. First make a new one: {PROBE} {car} backup')


def right_nac(car):
    return f'[ "$(cat /{MARK} 2>/dev/null | md5sum | cut -c1-32)" = {identity(car)} ] || exit 71; '


def told(car, code, out):
    """Prints the NAC's answer; stops if it was the wrong NAC, or if another command is at work there."""
    if code == 71:
        stop(f'THIS IS NOT THE NAC OF THE {car.upper()}: the address of its Wi-Fi is not the one in your backup. Nothing was done.')
    text = out.decode('utf-8', 'replace').strip()
    if code == 77:
        name, secs = (text.split()+['a command', '?'])[:2] if text else ('a command', '?')
        stop(f'Another command is still running on the NAC: {name}, for {secs} seconds. Please wait until it is done. Nothing was done.')
    if text:
        print('\nThe NAC says:\n  '+text.replace('\n', '\n  '))
    return code


def note(car, text):
    with open(WS/car/'garage-log.txt', 'a', encoding='utf-8') as f:
        f.write(f"{datetime.datetime.now():%Y-%m-%d %H:%M} {text}\n")


def ask(text):
    print(f'\n{text}')
    if '--yes' in sys.argv:
        return
    try:
        answer = input('Type yes to go on: ')
    except EOFError:                                             # no keyboard behind it
        answer = ''
        print()
    if answer.strip().lower() != 'yes':
        stop('Nothing was done.')


# ---- what is sent ----
def newer(text, car):
    """A garage.conf from before massage_coded or rear_coded: its "off" was the template's word, not the owner's, and the 508 and the e-2008 did not go by the line massage= at all -> auto"""
    for name in which_car.EXTRA:
        if not re.search(rf'(?m)^{name}_coded=', text):
            text = re.sub(rf'(?m)^{name}=.*$' if name == 'massage' and car in OWN else rf'(?m)^{name}=off\s*$', f'{name}=auto', text).rstrip('\n')+f'\n{name}_coded=\n'
    return text


def settings_file(car, kind=None):
    """CAR/garage.conf; made from the template the first time, and lines that a newer version needs are added. kind: what drives a car that Garage does not know by its name"""
    kind = kind or {'508-pse': 'hybrid', '508-diesel': 'diesel'}.get(car)          # an older Garage does not know these names: it needs the drive said, too (the way back)
    f, template = WS/car/'garage.conf', (APP/'car/garage.conf').read_text(encoding='utf-8').replace('\ncar=508\n', f'\ncar={car}\n'+(f'powertrain={kind}\n' if kind else ''))
    if not f.exists():
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_bytes(template.encode())
    if (now := newer(f.read_text(encoding='utf-8'), car)) != f.read_text(encoding='utf-8'):
        f.write_bytes(now.encode())
    have, said, more = {x.split('=')[0] for x in f.read_text(encoding='utf-8').splitlines() if x[:1] != '#'}, [], []
    for x in template.splitlines():
        said = said+[x] if x[:1] == '#' else said
        if x[:1] != '#' and '=' in x:
            more += [*said, x] if x.split('=')[0] not in have else []
            said = []
    if car in ('508-pse', '508-diesel') and not re.search(r'(?m)^powertrain=', f.read_text(encoding='utf-8')):
        f.write_bytes(re.sub(r'(?m)^(car=.*)$', r'\1\npowertrain='+DRIVE[car], f.read_text(encoding='utf-8'), count=1).encode())
    if any(x != x.rstrip() for x in f.read_text(encoding='utf-8').splitlines()):              # a blank behind on or off: not every reader of this file on the NAC overlooks it
        f.write_bytes(('\n'.join(x.rstrip() for x in f.read_text(encoding='utf-8').splitlines())+'\n').encode())
    if more:
        f.write_bytes((f.read_text(encoding='utf-8').rstrip('\n')+'\n'+'\n'.join(more)+'\n').encode())
    # pages and reader take from these two lines what drives the car (car/qml/Car.js): never send those of another car
    said = dict(x.strip().split('=', 1) for x in f.read_text(encoding='utf-8').splitlines() if '=' in x and x[:1] != '#')
    if car not in DRIVE:
        if said.get('car') != car or said.get('powertrain') not in KINDS:
            stop(f"{f} does not fit the {car}: it says car={said.get('car', '')} and powertrain={said.get('powertrain', '')}.\n"
                 f"It has to say car={car} and one of powertrain={', '.join(KINDS)}. Nothing was changed on the car.")
    elif said.get('car') != car or (said.get('powertrain') or DRIVE[car]) != DRIVE[car]:
        stop(f"{f} does not fit the {car}: it says car={said.get('car', '')}"+(f" and powertrain={said['powertrain']}" if said.get('powertrain') else '')+f'.\n'
             f'It has to say car={car}, without a line powertrain=. Nothing was changed on the car.')
    return f


def setting(car, name):
    return dict(x.strip().split('=', 1) for x in settings_file(car).read_text(encoding='utf-8').splitlines() if '=' in x and x[:1] != '#').get(name, '')


def version_folder(name=None):
    """(folder with car/, its page maker). Without a name: the present version."""
    base = APP if name is None else VERSIONS/name
    if not (base/'VERSION').exists():
        stop(f"There is no version {name} on this PC. Kept versions: {', '.join(sorted(f.name for f in VERSIONS.iterdir() if f.is_dir() and re.fullmatch(r'[0-9.]+', f.name))) or 'none'}")
    maker = importlib.util.spec_from_file_location('pages_'+(name or 'now').replace('.', '_'), base/('make_pages.py' if name else 'tools/make_pages.py'))
    module = importlib.util.module_from_spec(maker)
    maker.loader.exec_module(module)
    return base, module


def seats(car, make_pages):
    """Massage in the front seats: then the second page goes there too. The same rule as in car/qml/Car.js. Versions before 2.3 do not ask: there it is the 508."""
    if 'massage' not in make_pages.pages_of.__code__.co_varnames:
        return {}
    said = setting(car, 'massage')
    return {'massage': (said if said in ('on', 'off') else setting(car, 'massage_coded') or ('on' if car == '508' else 'off')) == 'on'}


def may_rear(car):
    """a hybrid whose name does not say it: only there rear= counts"""
    return car not in DRIVE and setting(car, 'powertrain') == 'hybrid'


def conf_to_send(car):
    """The car's garage.conf as it goes to the NAC. The reader there only knows rear=on or off, so auto is answered here. like= is the owner's word for a motor in front only"""
    rear = 'on' if may_rear(car) and not setting(car, 'like') and setting(car, 'rear_coded') == 'on' else 'off'
    return re.sub(rb'(?m)^rear=auto$', b'rear='+rear.encode(), settings_file(car).read_bytes().replace(b'\r\n', b'\n'))


def set_equipment(car, said):
    """what the NAC's coding says about the seats, the weight and the rear motor -> the car's garage.conf. Not said: what is there stays"""
    kept = kept_coding(car)                                      # from "garage.cmd CAR coding", if it was ever asked
    numbers, said = said, {**kept, **{k: v for k, v in said.items() if v != ''}}
    if said.get('called'):                                       # known by its name: that says nothing about the equipment. An "off" is from a Garage that took the maker's 0 for the coding
        for name in which_car.EXTRA:
            if not said.get(name) and setting(car, name+'_coded') == 'off':
                set_line(settings_file(car), name+'_coded', '')
    set_seats(car, said.get('massage'), said.get('seats'))
    set_weight(car, said if numbers else {})                     # without the three numbers nobody knows the weight
    set_rear(car, said.get('rear'))


def set_rear(car, coded):
    """an electric motor at the rear, of a hybrid whose name does not say it"""
    if coded and coded != setting(car, 'rear_coded') and may_rear(car):
        set_line(settings_file(car), 'rear_coded', coded)
        own, like = setting(car, 'rear'), setting(car, 'like')
        print(f"\nElectric motor at the rear: {'yes' if coded == 'on' else 'no'}, says the coding."+(f' Your own rear={own} counts.' if own in ('on', 'off') else f' Your own like={like} counts: with it the motor is in front only.' if like and coded == 'on' else
              f' Garage goes by it. Is that wrong? Then write rear={"off" if coded == "on" else "on"} in {WS/car/"garage.conf"}.'))


def set_seats(car, coded, which=''):
    """massage in the front seats, and in which of them: driver, passenger or both. Not said: what is there stays"""
    if coded and coded != setting(car, 'massage_coded'):
        set_line(settings_file(car), 'massage_coded', coded)
        own = setting(car, 'massage')
        print(f"\nMassage in the front seats: {'yes' if coded == 'on' else 'no'}, says the coding."+(f' Your own massage={own} counts.' if own in ('on', 'off') else
              f' The massage tiles go by it. Is that wrong? Then write massage={"off" if coded == "on" else "on"} in {WS/car/"garage.conf"}.'))

    if coded == 'on' and which and which != setting(car, 'massage_seats'):
        set_line(settings_file(car), 'massage_seats', which)
        print(f"Which front seats: {'driver and passenger' if which == 'both' else 'only the '+which}, says the coding.")


def set_weight(car, said):
    """what a car of this kind weighs, about. Not if the owner has gone on with a car that the coding does not name"""
    found = which_car.car_of(said) if said else {}
    kg = which_car.weight(said) if said else None
    if kg and found['kind'] == (DRIVE.get(car) or setting(car, 'powertrain')) and (car not in DRIVE or found['name'] == car) and str(kg) != setting(car, 'mass_coded'):
        set_line(settings_file(car), 'mass_coded', kg)
        own = setting(car, 'mass_kg')
        print(f"\nWeight with one person: about {kg} kg, as a {found['brand']} {found['model']}."+(f' Your own mass_kg={own} counts.' if re.fullmatch('[1-3][0-9]{3}', own) else
              f' What a climb costs goes by it. Do you know it better? Then write mass_kg= in {WS/car/"garage.conf"}.'))


ANCHOR_FIRMWARE = '44.06.44.22'                                 # opened on 30 December 2026 for a 508 PSE: its pages are found by their anchors, not by checksum


def firmware_of(car):
    """The firmware the NAC says it has ('' if it says nothing)."""
    code, out = ssh(car, right_nac(car)+"sed -n 's/^BUILD_ID=//p' /etc/os-release")
    told(car, code, b'')
    return re.sub(r'[^0-9.]', '', (out.decode('utf-8', 'replace').split('NAC_SOC_SYS_')+[''])[1].split('_')[0])


def stock_pages(car, make_pages):
    """The NAC's own two pages: from this PC if they were fetched before, else from the NAC. Returns ({file name: bytes}, by_anchor)."""
    kept, need, old, anchor = WS/car/'stock-pages', [], {}, False
    for md5, place, *_ in make_pages.pages_of(car, **seats(car, make_pages)):
        f = kept/place.rsplit('/', 1)[1]
        g = kept/ANCHOR_FIRMWARE/f.name
        if f.exists() and hashlib.md5(f.read_bytes()).hexdigest() == md5:
            old[f.name] = f.read_bytes()
        elif g.exists() and b'GARAGE' not in g.read_bytes() and hasattr(make_pages, 'PAGES') and 'by_anchor' in make_pages.make.__code__.co_varnames:
            old[f.name], anchor = g.read_bytes(), True
        else:
            need.append((md5, place, f))
    if need:
        print(f"Fetching {'the stock page' if len(need) == 1 else 'the two stock pages'} from the NAC of the {car}...")
        ui = os.environ.get('GARAGE_TEST_UI', UI)
        places = ' '.join(p for _, p, _ in need)

        def fetched(command):
            code, out = ssh(car, right_nac(car)+command)
            told(car, code, b'')
            try:
                with tarfile.open(fileobj=io.BytesIO(out)) as tar:
                    return {m.name.lstrip('./'): tar.extractfile(m).read() for m in tar if m.isfile()}
            except tarfile.TarError:
                stop('The NAC did not send its pages. Nothing was changed.')

        def others():
            return [f for md5, place, f in need if hashlib.md5(got.get(place, b'')).hexdigest() != md5]
        got = fetched(f'cd {ui} && tar -cf - {places}')
        if others():          # a Garage that is switched on has its own pages laid over them. An update from a new folder on this PC has no copy: read them from underneath
            got = fetched(f'U=/tmp/garage-under.$$; mkdir $U || exit 70; trap "cd /; umount $U 2>/dev/null || umount -l $U 2>/dev/null; rmdir $U 2>/dev/null" EXIT; '
                          f'mount -o bind {ui} $U && cd $U && tar -cf - {places}')
        odd = others()
        by_anchor = bool(odd) and 'by_anchor' in make_pages.make.__code__.co_varnames and firmware_of(car) == ANCHOR_FIRMWARE
        for md5, place, f in need:
            if hashlib.md5(got.get(place, b'')).hexdigest() != md5:
                if not by_anchor or not got.get(place):
                    stop(f'{f.name} on this NAC is not the stock page of firmware 44.07.33.32 (another mod, or\n'
                         f'another version), and the NAC does not say it has firmware {ANCHOR_FIRMWARE}. Nothing was changed.')
                if b'GARAGE' in got[place]:
                    stop(f'{f.name} on this NAC has Garage lines in it already (or another mod). Nothing was changed.')
                f = kept/ANCHOR_FIRMWARE/f.name
                anchor = True
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_bytes(got[place])
            old[f.name] = got[place]
        if anchor:
            print(f'Firmware {ANCHOR_FIRMWARE}: its pages are not known by checksum. Garage looks for its places in them and only adds lines.')
    return old, anchor


def knows(car, name):
    """an old version, and a car that it does not know yet"""
    if name and car not in OWN and [int(x) for x in name.split('.') if x.isdigit()] < [2, 3]:
        stop(f'Garage {name} is from before 2.3, and those versions only know the 508 Hybrid and the e-2008. Nothing was done.')


def package(car, name=None):
    """Everything that goes to the NAC, as a tar archive with a list of checksums in it."""
    files = {}
    knows(car, name)
    base, make_pages = version_folder(name)
    for folder in FOLDERS:
        for f in sorted((base/'car'/folder).iterdir()):
            if f.name == '.DS_Store' or f.name.startswith('._'):
                continue
            data = f.read_bytes()
            if folder in ('qml', 'run', 'units'):
                data = data.replace(b'\r\n', b'\n')
            files[f'{folder}/{f.name}'] = data
    tile = {} if name == '1.0' else {'tile': setting(car, 'tile')}
    old, by_anchor = stock_pages(car, make_pages)
    pages, listing, said = make_pages.make(old, car, int(os.environ.get('GARAGE_TEST_MARK', 10000)), **tile, **seats(car, make_pages), **({'by_anchor': True} if by_anchor else {}))
    print(('The page: ' if len(pages) == 1 else 'The two pages: ')+'; '.join(said))
    files.update({f'pages/{n}': d for n, d in pages.items()})
    files['pages/pages.txt'] = listing.encode('ascii')
    files['garage.conf'] = conf_to_send(car)
    small = base/'car/icons-800x480' if setting(car, 'screen') == '7' else None                # the small screen (800 x 480) needs smaller ones
    if small and small.is_dir():
        files.update({f'icons/{f.name}': f.read_bytes() for f in Path(small).iterdir() if f'icons/{f.name}' in files})
    missing = [n for n in ('bin/garaged', 'run/garage.sh', 'qml/Home.qml', 'icons/garage', 'units/garage.service') if not files.get(n)]
    if missing:
        stop(f'Not complete on this PC: {missing}')
    total = hashlib.md5(''.join(hashlib.md5(files[n]).hexdigest() for n in sorted(files)).encode()).hexdigest()
    version = f"{(base/'VERSION').read_text().strip()} ({total[:8]})"
    files['run/version'] = (version+'\n').encode()
    for f in designs.all_of(base/'car/designs'):                # not part of the version: a new one needs no trial start, and a damaged one switches nothing off
        faults = designs.check(f)
        if faults:
            print(f'The design {f.name} stays here: {faults[0]}')
        else:
            files.update({f'designs/{f.name}/{n}': d for n, d in designs.files(f).items()})
    files['installer.sh'] = (APP/'car/run/garage.sh').read_bytes().replace(b'\r\n', b'\n')      # always the present one: an older version may have had an installer with faults
    files['files.md5'] = ''.join(f'{hashlib.md5(d).hexdigest()}  {n}\n' for n, d in sorted(files.items())).encode()
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode='w', format=tarfile.USTAR_FORMAT) as tar:
        for name in sorted(files):
            i = tarfile.TarInfo(name)
            i.size, i.mode = len(files[name]), 0o755 if name.startswith('bin/') or name == 'run/garage.sh' else 0o644
            i.uname = i.gname = 'root'
            i.mtime = 1798000000
            tar.addfile(i, io.BytesIO(files[name]))
    print(f'Garage {version}: {len(files)} files, {len(out.getvalue())//1024} kB')
    return out.getvalue(), version


def one_at_a_time(what):
    """A folder in the NAC's memory is the lock: it can't be made twice. It says who holds it; one that nobody holds any more is taken over."""
    return ('B=/tmp/garage-busy; read -r now rest </proc/uptime; now=${now%%.*}; if ! mkdir $B 2>/dev/null; then read -r p since name rest 2>/dev/null <$B/who; '
            'if [ -z "$p" ]; then sleep 2; read -r p since name rest 2>/dev/null <$B/who; fi; '      # made just now: who holds it comes a moment later
            'if [ -n "$p" ] && [ -d "/proc/$p" ] && [ $((now-since)) -lt 900 ]; then echo "$name $((now-since))"; exit 77; fi; mkdir -p $B; fi; '
            f'echo "$$ $now {what}" >$B/who; trap \'read -r p rest 2>/dev/null <$B/who; [ "$p" != $$ ] || rm -rf /tmp/garage-busy\' EXIT; trap "exit 78" HUP INT TERM; ')


def unpack(folder):
    return (f'rm -rf {folder}; mkdir -p {folder} && tar -xf - -C {folder} && cd {folder} && md5sum -c files.md5 >/dev/null 2>&1 || '
            f'{{ echo "the files did not arrive complete, nothing was changed"; cd /; rm -rf {folder}; exit 72; }}; cd /; ')


def on_its_own(command, seconds):
    """The NAC finishes the work even if the Wi-Fi breaks off in the middle. Until then the work itself holds the lock (one_at_a_time)."""
    return ('L=/tmp/garage-run.$$; '
            f"( trap '' HUP; read -r me rest </proc/self/stat; read -r p since name <$B/who; echo \"$me $since $name\" >$B/who; {{ {command}; }} >$L.log 2>&1 </dev/null; echo $? >$L.new; "
            'rm -rf /tmp/garage-busy; mv $L.new $L.end; sleep 60; rm -f $L.log $L.end ) >/dev/null 2>&1 </dev/null & '
            f'n=0; while [ ! -e $L.end ] && [ $n -lt {seconds} ]; do sleep 1; n=$((n+1)); done; cat $L.log; '
            'exit $(cat $L.end 2>/dev/null || echo 73)')


def still_working(car, code):
    """73: not a failure, only longer than expected."""
    if code == 73:
        stop(f'STILL WORKING. The NAC goes on by itself. Look again in a minute: {LOOK.format(car=car)}')


def not_both(car):
    """The probe kit reads the same messages: never both at once."""
    return ('p=$(cat /tmp/nacprobe/out/pid 2>/dev/null); if [ -n "$p" ] && [ -d "/proc/$p" ]; then '
            f'echo "the probe kit is recording: first end that with probe.cmd {car} fetch (it also brings the recording to the laptop), then this again"; exit 76; fi; ')


INSTALL = 'sh /tmp/garage-new/installer.sh install /tmp/garage-new; c=$?; rm -rf /tmp/garage-new; '


def same_car(car):
    """Before Garage goes to the NAC: is it the car that was chosen, and what does it have?"""
    set_equipment(car, compare(car))


def compare(car):
    """-> what the coding says ({}: nothing). Does its own coding say the same car? It asks if not. A coding that says nothing stops nobody: then the owner's word counts, as before."""
    code, out = ssh(car, right_nac(car)+which_car.ASK)
    if code == 71:
        told(car, code, b'')
    numbers = which_car.coded(out)[0] if not code else None
    if numbers is None:
        print(f'\nThis NAC does not say clearly which car it is in. Your choice counts: {car}.')
        return {}
    kind = DRIVE.get(car) or setting(car, 'powertrain')
    if numbers['energy'] is None and kind in which_car.ENGINE:       # its name does not say petrol or diesel: there the owner's word counts
        numbers['energy'] = {'petrol': 0, 'diesel': 3}[kind]
    found = which_car.car_of(numbers)
    coded = f"{found['brand']} {found['model'] or 'with carline '+str(numbers['carline'])}, {found['kind'] or 'a drive that Garage does not know'}".strip()
    if found['kind'] != kind or car in DRIVE and (found['brand'] != 'Peugeot' or found['name'] not in ('', car)):       # a name of the owner's own says only what drives the car
        words = f'THE CODING DOES NOT FIT. This NAC is coded as: {coded}. You have chosen: {NAMES.get(car, car)}, {kind}.\nWith the wrong car Garage may show wrong numbers.'
        if '--yes' in sys.argv:                                  # said before anybody could know of this
            stop(f'{words}\nNothing was done. If your choice is right, do it again without --yes and say so.')
        ask(f'{words} Go on with your choice?')
        return numbers
    if not found['name']:
        print(f'\nGarage does not know the car with this coding ({coded}). Your choice counts: {car}.')
        return numbers
    print(f'\nThe coding fits: {coded}.')
    if found['pictures'] and not setting(car, 'carline'):        # one that the owner has written stays
        set_line(settings_file(car), 'carline', found['pictures'])
        print(f'Its own pictures are chosen in {WS/car/"garage.conf"} (carline={found["pictures"]}).')
    return numbers


# ---- the commands ----
def try_(car, name=None):
    knows(car, name)
    fresh_backup(car)
    same_car(car)
    data, version = package(car, name)
    ask(f'This shows Garage {version} on the {car} out of the NAC\'s memory. Two programs of the NAC restart (Applications and i-Cockpit\n'
        'Amplify): the screen may go back to its start page for some seconds. Nothing is kept: a restart of the NAC takes all of it away.\n'
        'Only with the car parked.')
    code = told(car, *ssh(car, right_nac(car)+one_at_a_time('try')+not_both(car)+'[ ! -e /opt/garage/pages/pages.txt ] || { echo "Garage is installed or being tried already"; exit 74; }; '
                          + unpack('/tmp/garage-try')+on_its_own('sh /tmp/garage-try/run/garage.sh try', 90), data))
    note(car, f'try {version}: exit code {code}')
    still_working(car, code)
    if code:
        stop('The trial did not start. A restart of the NAC takes everything away in any case.')
    print('\nNow press the Applications button on the car: "Garage" is the last tile'+(' of Vehicle Apps' if setting(car, 'tile') != 'connectivity' and name != '1.0' else '')+f'. To end the trial: {CLI} {car} try-end,\nor restart the NAC.')


def install(car, name=None):
    knows(car, name)
    fresh_backup(car)
    same_car(car)
    data, version = package(car, name)
    ask(f'This keeps Garage {version} in /opt/garage on the NAC of the {car} and adds its start units. The next start of the NAC is a\n'
        f'trial start: Garage is there once. The start after that is without it, until you say: {CLI} {car} on'
        + ('' if name and not (VERSIONS/name/'car/run/rescue.sh').exists() else
           '\nThe recovery comes with it, in /opt/garage-rescue. It only counts and writes down; it switches nothing off.'))
    code = told(car, *ssh(car, right_nac(car)+one_at_a_time('install')+not_both(car)+unpack('/tmp/garage-new')+on_its_own(INSTALL+'[ $c = 0 ]', 180), data))
    note(car, f'install {version}: exit code {code}')
    still_working(car, code)
    if code:
        stop(f'NOT INSTALLED. The NAC goes on with its own pages. What is there now: {CLI} {car} status')
    print('\nInstalled. Restart the NAC now for the trial start (hold the volume knob for 15 to 20 seconds, until the screen goes dark), then look at\n'
          f'Garage. Leave the NAC on for two minutes: only then this start counts as good, and {CLI} {car} on works.')


def back(car):
    """The version that was on this NAC before, over the present one. It had good starts here, so it stays switched on if this one is."""
    kept = sorted((f.name for f in VERSIONS.iterdir() if f.is_dir() and re.fullmatch(r'[0-9.]+', f.name)), key=lambda n: [int(x) for x in n.split('.')]) if VERSIONS.exists() else []
    present = (APP/'VERSION').read_text().strip()
    code, out = ssh(car, right_nac(car)+'[ -e /opt/garage/installed ] || { echo "Garage is not installed on this NAC"; exit 1; }; '
                                        'read -r now rest 2>/dev/null </opt/garage/run/version; read -r before rest 2>/dev/null </opt/garage/state/previous; echo "- ${now:-?} ${before:-?}"; exit 0')
    if code:
        told(car, code, out)
        stop('NOT DONE.')
    now, before = (out.decode('ascii', 'replace').split()+['?', '?', '?'])[1:3]
    said = ''
    if before == '?':                                            # nothing noted: this is the first version there, or an older one had no such note
        before = ([n for n in kept if n != now] or ['?'])[-1]
        said = '\nThe NAC has not noted which version was there before. This is the newest one kept on this PC.'
        if before == '?':
            stop('There is no older version on this PC.')
    if before != present and before not in kept:
        stop(f"Version {before} was there before, but it is not on this PC. Kept versions: {', '.join(kept) or 'none'}. Choose one with: {CLI} {car} install VERSION")
    data, version = package(car, None if before == present else before)
    ask(f'This puts Garage {version} over version {now} on the NAC of the {car}. The drives it has kept stay. It counts from the next restart of the NAC.{said}')
    code = told(car, *ssh(car, right_nac(car)+one_at_a_time('back')+not_both(car)+unpack('/tmp/garage-new')+on_its_own(
        '[ -e /opt/garage/state/off ]; was_off=$?; '+INSTALL+f'[ $c != 0 ] || [ $was_off = 0 ] || sh {SCRIPT} on || c=79; ( exit $c )', 180), data))
    note(car, f'back to {version}: exit code {code}')
    still_working(car, code)
    if code == 79:
        stop('The older version is there, but it was made with other settings than last time, so it has to prove itself once more: restart the NAC,\n'
             f'leave it on for two minutes, then: {CLI} {car} on')
    if code:
        stop(f'NOT DONE. Look at what is there now: {CLI} {car} status')
    print('\nDone. Restart the NAC (hold the volume knob for 15 to 20 seconds, until the screen goes dark): then the older version is there.')


# nothing to talk to: not installed, or an installation that was cut off in the middle
NOT_THERE = (f'[ -e {SCRIPT} ] || {{ if [ -s /opt/garage/state/off ]; then echo "Garage is switched OFF: $(cat /opt/garage/state/off)"; else echo "Garage is not on this NAC"; fi; exit 0; }}; ')


def simple(car, what, *more):
    code = told(car, *ssh(car, right_nac(car)+('' if what == 'status' else one_at_a_time(what))+NOT_THERE+f'sh {SCRIPT} {what} {" ".join(more)}'))
    if what != 'status':
        note(car, f'{what}: exit code {code}')
        if code:
            stop('NOT DONE.')


def try_end(car):
    code = told(car, *ssh(car, right_nac(car)+one_at_a_time('try-end')+'[ -d /tmp/garage-try ] || { echo "nothing is being tried"; exit 0; }; '
                          'cp /tmp/garage-try/run/garage.sh /tmp/garage-end.sh; '+on_its_own('sh /tmp/garage-end.sh try-end; rm -rf /tmp/garage-try /tmp/garage-end.sh', 90)))
    note(car, f'try-end: exit code {code}')
    still_working(car, code)


# -> M: the mods that the recovery has switched off, " 01 03". Their marks stay when Garage and the recovery are removed
MARKED = ('M=; for f in /opt/nac-unchained/features/*/DISABLED; do [ "$(cat "$f" 2>/dev/null)" = recovery ] || continue; m=${f%/DISABLED}; m=${m##*/}; M="$M ${m%%-*}"; done; ')


def uninstall(car, *more):
    every = 'all' in more
    ask(f'This takes Garage off the NAC of the {car}'+(' together with all the drives it has kept, and the recovery with it.' if every else '. The drives it has kept stay in /opt/garage/data.\n'
        'A recovery that only watches goes too; one that is switched on stays, because it also looks after the mods.'))
    script = (APP/'car/run/garage.sh').read_bytes().replace(b'\r\n', b'\n')      # the present one, also over an older version or what is left of one
    code = told(car, *ssh(car, right_nac(car)+one_at_a_time('uninstall')+MARKED
                          + f'[ -z "$M" ] || echo "The recovery has switched off the mods$M, and they stay off. On again, also later: {CLI} {car} rescue undo"; '
                          + '[ -e /opt/garage/run ] || [ -e /opt/garage/state ] || [ -e /opt/garage-rescue ] || ls /etc/systemd/system/garage*.service >/dev/null 2>&1 || '
                            '{ echo "Garage is not on this NAC"; exit 0; }; '
                          + f'E=/tmp/garage-end.sh; cat >$E; [ "$(md5sum <$E | cut -c1-32)" = {hashlib.md5(script).hexdigest()} ] || {{ rm -f $E; echo "the script did not arrive complete, nothing was changed"; exit 72; }}; '
                          + on_its_own(f'sh /tmp/garage-end.sh uninstall {"all" if every else ""}; c=$?; rm -f /tmp/garage-end.sh; [ $c = 0 ]', 90), script))
    note(car, f'uninstall: exit code {code}')
    still_working(car, code)
    if code:
        stop('NOT REMOVED completely. What is still there does nothing.')
    print('\nRestart the NAC: then its own pages show again.')


def rescue(car, what='status', n=''):
    """The recovery (car/run/rescue.sh). It has a folder of its own on the NAC and also looks after the mods."""
    words = {'status': 'status', 'off': 'mode off', 'watch': 'mode watch', 'on': 'mode on', 'reset': 'reset', 'test': f'test {n}'}
    if what == 'undo':
        return undo(car)
    if what not in words or (what == 'test') != (n in tuple('123456789')):
        stop('rescue, rescue on, rescue watch, rescue off, rescue reset, rescue undo, or rescue test 1 ... 9')
    if what == 'on':
        ask(f'This switches the recovery on the NAC of the {car} on. After 2 starts of the NAC in a row that failed, it switches Garage off, after 3 all\n'
            f'mods of nac_unchained too. Nothing is deleted, and only you can switch them on again: {CLI} {car} rescue undo')
    if what == 'test':
        ask(f'The next {n} starts of the NAC will count as failed, although nothing is broken. If the recovery is switched on, it really switches off:\n'
            'Garage after 2 of them, all mods after 3. If it only watches, it writes down what it would do.')
    code = told(car, *ssh(car, right_nac(car)+('' if what == 'status' else one_at_a_time('rescue'))+f'[ -e {RESCUE} ] || {{ echo "The recovery is not on this NAC. It comes with: install"; exit 1; }}; '
                               + (f'sh {RESCUE} acted; ' if what == 'status' else '')+f'sh {RESCUE} {words[what]}'))
    if what != 'status':
        note(car, f'rescue {words[what]}: exit code {code}')
    if code:
        stop('NOT DONE.' if what != 'status' else 'Nothing to show.')


def undo(car):
    """What the recovery has switched off is on again. A mod that somebody else switched off stays off."""
    ask(f'This switches on again what the recovery has switched off on the NAC of the {car}: its mods, and Garage with a trial start.\n'
        'It counts after a restart of the NAC. What you have switched off yourself stays off.')
    code, out = ssh(car, right_nac(car)+one_at_a_time('rescue')+MARKED+'L=$M; for n in $L; do rm -f /opt/nac-unchained/features/$n-*/DISABLED; done; sync; '
                    + MARKED+'[ -z "$M" ] || { echo "the mods$M could not be switched on"; exit 1; }; G=; '
                    'case $(cat /opt/garage/state/off 2>/dev/null) in recovery*) sh /opt/garage/run/garage.sh once || exit 1; G=1 ;; '
                    f'*) [ ! -e {RESCUE} ] || sh {RESCUE} reset ;; esac; '
                    'if [ -n "$L$G" ]; then echo "on again: ${L:+the mods$L}${G:+${L:+, and }Garage}"; else echo "the recovery has switched nothing off"; fi')
    told(car, code, out)
    note(car, f'rescue undo: exit code {code}')
    if code:
        stop('NOT DONE completely. The same command again.')
    if b'on again: ' in out:
        print('\nRestart the NAC now. If Garage was switched off too, this is a trial start: leave the NAC on for two minutes, then\n'
              f'{CLI} {car} on')


def settings(car):
    f = settings_file(car)
    text = conf_to_send(car)
    code = told(car, *ssh(car, right_nac(car)+one_at_a_time('settings')+'[ -d /opt/garage/data ] || { echo "Garage is not on this NAC"; exit 1; }; C=/opt/garage/garage.conf; '
                          f'cat >$C.new; if [ "$(md5sum <$C.new | cut -c1-32)" = {hashlib.md5(text).hexdigest()} ] && sync && mv -f $C.new $C; then sync; echo "settings are there"; '
                          'else rm -f $C.new; echo "The settings did not arrive complete. The old ones stay."; exit 1; fi', text))
    if code:
        stop(f'The settings of {f} were not sent.')
    print('They count when Garage is opened the next time. Only after a restart of the NAC: car, power_plus, stand_minutes. Only with the next\n'
          'install or try: tile, massage.')


def design(car, what='list', name=''):
    """Designs for the whole screen (car/qml/Stage.qml)."""
    there = NOT_THERE+f'grep -q "^design()" {SCRIPT} || {{ echo "This version of Garage has no designs yet. Install the present one first"; exit 1; }}; '
    if what == 'list':
        print('On this PC:')
        for f in designs.all_of():
            faults = designs.check(f)
            print(f"  {f.name}{' - can not go to a car: '+faults[0] if faults else ''}")
        told(car, *ssh(car, right_nac(car)+there+f'sh {SCRIPT} design list'))
        return
    if what not in ('add', 'remove') or not re.fullmatch(r'[a-z0-9][a-z0-9-]*', name):
        stop('design, design add NAME, or design remove NAME')
    if what == 'remove':
        ask(f'This takes the design {name} off the NAC of the {car}. It stays on this PC.')
        code = told(car, *ssh(car, right_nac(car)+one_at_a_time('design')+there+f'sh {SCRIPT} design remove {name}'))
    else:
        faults = designs.check(designs.HERE/name)
        if faults:
            stop(f'The design {name} can not go to a car:\n  '+'\n  '.join(faults))
        files = {f'{name}/{n}': d for n, d in designs.files(designs.HERE/name).items()}
        files['files.md5'] = ''.join(f'{hashlib.md5(d).hexdigest()}  {n}\n' for n, d in files.items()).encode()
        ask(f'This puts the design {name} ({sum(map(len, files.values()))//1024} kB) on the NAC of the {car}, into /opt/garage/designs. Nothing restarts.')
        out = io.BytesIO()
        with tarfile.open(fileobj=out, mode='w', format=tarfile.USTAR_FORMAT) as tar:
            for n, d in files.items():
                i = tarfile.TarInfo(n)
                i.size, i.mode = len(d), 0o644
                tar.addfile(i, io.BytesIO(d))
        code = told(car, *ssh(car, right_nac(car)+one_at_a_time('design')+there+unpack('/tmp/garage-design')+on_its_own(
            f'sh {SCRIPT} design add /tmp/garage-design; c=$?; rm -rf /tmp/garage-design; ( exit $c )', 60), out.getvalue()))
    note(car, f'design {what} {name}: exit code {code}')
    still_working(car, code)
    if code:
        stop('NOT DONE.')
    if what == 'add':
        print('\nIt is on the page "Designs" when Garage is opened the next time. If a design of this name was open before: after a restart of the NAC.')


def fetch(car):
    """What the NAC keeps: {file name: its bytes}. All of it, or a stop."""
    code, out = ssh(car, right_nac(car)+'cd /opt/garage 2>/dev/null && [ -d data ] || exit 75; tar -cf - data $(ls state/log 2>/dev/null)')
    if code == 75:
        stop('Garage is not on this NAC, there are no drives to copy.')
    told(car, code, b'')
    try:
        with tarfile.open(fileobj=io.BytesIO(out)) as tar:
            got = {m.name.rsplit('/', 1)[-1]: tar.extractfile(m).read() for m in tar if m.isfile()}
        got = {n: d for n, d in got.items() if re.fullmatch(r'[A-Za-z0-9._-]+', n)}       # nothing that Windows could read as a path
    except tarfile.TarError:
        got = {}
    if code or not got or not out.endswith(bytes(1024)):         # an archive that is complete ends with 1024 zeros
        stop('The copy is not complete. Nothing on this PC was changed. Please try again.')
    return {n: d for n, d in got.items() if n[0] != '.' and not n.endswith('.new')}


# ---- everything the car has said, as a file: for a look at it, and for the preview of the pages in QML Manager
LOOK_AT = '/tmp/garage-look'


def signals():
    """({firmware: {number: (message, first bit, bits)}}, {(message, first bit, bits): name}, {...: how Garage reads the value})"""
    lines = [x.split(';') for x in (HERE/'signals.csv').read_text(encoding='utf-8').splitlines() if x[:1] != '#']
    numbers, names = {v: {} for v in lines[0][:2]}, {}
    for *own, can, start, bits, name in lines[1:]:
        place = can, int(start), int(bits)
        names[place] = name
        for v, n in zip(numbers, own):
            if n:
                numbers[v][int(n)] = place
    table = re.findall(r'^ *"(\d+)": (\{.*\}),?$', (APP/'car/qml/Fields.js').read_text(encoding='utf-8'), re.M)       # Garage's own numbers are those of 44.07.33.32
    known = {numbers['44.07.33.32'][int(n)]: json.loads(x) for n, x in table if int(n) in numbers['44.07.33.32']}
    return numbers, {k: known[k]['label'] if k in known else v for k, v in names.items()}, known


def ranges(numbers):
    """1 2 3 7 -> 1-3 7"""
    out = []
    for n in sorted(numbers):
        if out and out[-1][1] == n-1:
            out[-1][1] = n
        else:
            out.append([n, n])
    return ' '.join(f'{a}-{b}' if a < b else str(a) for a, b in out)


def meaning(how, value, bits):
    """A value in words, if Garage knows how to read it"""
    if value in how.get('none', ()) or bits > 6 and value == (1 << bits)-1:
        return 'not valid'
    if 'map' in how:
        return how['map'].get(str(value), '')
    return f"{round(value*how.get('mul', 1)+how.get('add', 0), 3):g} {how.get('unit', '')}".strip()


def snapshot(car, *_):
    """What the NAC's sensor service has heard from the car. garage-look goes into the NAC's memory, asks once and is taken away again."""
    numbers, names, known = signals()
    cases = ' '.join(f'{v}) n="{ranges(numbers[v])}" ;;' for v in numbers)
    print('Asking the NAC for everything the car has told it. This takes some seconds.')
    code, out = ssh(car, right_nac(car)+f"v=$(sed -n 's/^BUILD_ID=.*NAC_SOC_SYS_\\([0-9.]*\\)_.*/\\1/p' /etc/os-release); echo \"firmware $v\"; case $v in {cases} *) exit 76 ;; esac; "
                    f'd={LOOK_AT}.$$; trap \'rm -rf "$d"\' EXIT; mkdir "$d" && cat >"$d/look" && chmod 700 "$d/look" || exit 74; "$d/look" $n', (HERE/'garage-look').read_bytes())
    lines = out.decode('ascii', 'replace').splitlines()
    firmware = lines[0][9:] if lines and lines[0].startswith('firmware ') else ''
    if code == 76:
        stop(f'This NAC has the firmware {firmware or "?"}. Garage knows the numbers of the signals only for {" and ".join(numbers)}: nothing was asked.')
    if code == 74:
        stop('The little program could not be written into the memory of the NAC. Nothing was changed.')
    told(car, code, b'')
    if code or not lines or lines[-1] != f'end {len(numbers[firmware])}':
        stop('The NAC did not say everything. Nothing was kept. Please try again, with the ignition on.')
    rows = []
    for x in lines[1:-1]:
        n, value, *state = x.split()
        place = numbers[firmware][int(n)]
        row = {'can': place[0], 'start': place[1], 'bits': place[2], 'number': int(n), 'name': names[place], 'value': int(value) if state else None}
        if state:
            row['state'] = int(state[0])
            if place in known:
                row['means'] = meaning(known[place], int(value), place[2])
        rows.append(row)
    heard = sum(r['value'] is not None for r in rows)
    if not heard:
        stop('The NAC has not heard anything from the car yet. Nothing was kept. Switch the ignition on, wait a minute and try again.')
    folder, now = WS/car/'garage-data/snapshots', datetime.datetime.now()
    folder.mkdir(parents=True, exist_ok=True)
    f = folder/f'{car}-{now:%Y%m%d-%H%M%S}.json'
    head = {'format': 'garage snapshot 1', 'firmware': firmware, 'taken': f'{now:%Y-%m-%d %H:%M}'}
    f.write_text(json.dumps(head)[:-1]+', "signals": [\n'+',\n'.join(json.dumps(r, ensure_ascii=False) for r in rows)+'\n]}\n', encoding='utf-8', newline='\n')
    print(f'\n{len(rows)} signals asked for, {heard} have a value, {sum(bool(r["name"]) for r in rows)} have a name.\nSaved: {f}\nThe VIN is not in it, but the mileage is. In QML Manager: File, "Load car snapshot...".')


ON_OFF = {0: 'off', 1: 'on'}
WHICH = {0: 'driver', 1: 'passenger', 2: 'both'}                  # which_car.SEATS_OF


def kept_coding(car):
    """{'massage': 'on' or 'off', 'rear': ...} out of the newest list that "coding" has kept; what it does not say is not in it"""
    for f in sorted((WS/car/'garage-data/coding').glob(f'{car}-*.json'), reverse=True)[:1]:
        try:
            by = {r['name']: r['value'] for r in json.loads(f.read_text(encoding='utf-8'))['settings']}
        except (OSError, ValueError, KeyError, TypeError):
            return {}
        return {**{k: ON_OFF[by[key]] for k, key in which_car.EXTRA.items() if by.get(key) in (0, 1)}, 'seats': WHICH.get(by.get(which_car.SEATS_OF), '')}
    return {}


def in_groups(rows, all_of_them):
    """the settings under the headings of coding.csv, as lines of text; not all_of_them: only those with a plain name"""
    table = [x.split(';') for x in (HERE/'coding.csv').read_text(encoding='utf-8').splitlines() if x[:1] != '#'][1:]
    by, lines, group = {r['name']: r for r in rows}, [], None
    table += [[n, 'Others', n, '', ''] for n in by if n not in {x[0] for x in table}]
    for name, heading, label, values, plain in table:
        r = by.get(name)
        if not r or not (all_of_them or plain):
            continue
        if heading != group:
            group = heading
            lines += ['', heading]
        words, v = values.split('|') if values else [], r['value']
        lines.append(f"  {label}: "+(words[v] if v is not None and v < len(words) else str(v) if v is not None else r['said'] if ' ' in r['said'] or not re.fullmatch('[0-9a-f]{4}', r['said']) else '0x'+r['said']))
    return lines


def once_there(car, name, words):
    """One of the little programs, garage-NAME: into the NAC's memory, run once, taken away again -> (exit code, what it said)"""
    code, out = ssh(car, right_nac(car)+f'd=/tmp/garage-{name}.$$; trap \'rm -rf "$d"\' EXIT; mkdir "$d" && cat >"$d/{name}" && chmod 700 "$d/{name}" || exit 74; "$d/{name}" '+' '.join(words), (APP/'car/bin/garage-seat' if name == 'seat' else HERE/f'garage-{name}').read_bytes())
    if code == 74:
        stop('The little program could not be written into the memory of the NAC. Nothing was changed.')
    told(car, code, b'')
    return code, out


def equipment(car):
    return [setting(car, k) for k in (*(x+'_coded' for x in which_car.EXTRA), 'massage_seats')]


def sends_it(car, before):
    if before != equipment(car):
        print(f'If Garage is on the car already: .\\garage.cmd {car} settings sends it.')


def coding(car, *_):
    """How the car is coded, out of the NAC's "secure" store. garage-coding goes into the NAC's memory, asks once and is taken away again. It can only read."""
    print('Asking the NAC how this car is coded. This takes some seconds.')
    code, out = ssh(car, right_nac(car)+which_car.TABLES)
    if code == 71:
        told(car, code, b'')
    ids = which_car.numbers_of(out) if not code else {}
    if not any(k in ids for k in which_car.STORED.values()):
        stop('This NAC does not say where it keeps its coding. Nothing was asked.')
    names = sorted(ids)
    code, out = once_there(car, 'coding', dict.fromkeys(ids[n] for n in names))
    lines = out.decode('ascii', 'replace').splitlines()
    if code == 3:
        stop('The service that keeps the coding does not run on this NAC. Nothing was asked.')
    said = dict(x.split() for x in lines[:-1] if len(x.split()) == 2)
    if code or not lines or lines[-1] != f'end {len(set(ids.values()))}' or set(said) != set(ids.values()):
        stop('The NAC did not say everything. Nothing was kept. Please try again.')
    rows = []
    for n in names:
        raw = said[ids[n]]
        row = {'name': n, 'number': ids[n], 'value': int(raw, 16) if re.fullmatch('[0-9a-f]{2}', raw) else None}
        if row['value'] is None:
            row['said'] = {'-': 'nothing stored', '?': 'refused', 'long': 'too long'}.get(raw, raw)          # two bytes stay as they are
        rows.append(row)
    if all(r.get('said') in ('nothing stored', 'refused') for r in rows):
        stop('The NAC keeps no coding for these settings. Nothing was kept.')
    folder, now = WS/car/'garage-data/coding', datetime.datetime.now()
    folder.mkdir(parents=True, exist_ok=True)
    f = folder/f'{car}-{now:%Y%m%d-%H%M%S}.json'
    f.write_text(json.dumps({'format': 'garage coding 1', 'taken': f'{now:%Y-%m-%d %H:%M}'})[:-1]+', "settings": [\n'+',\n'.join(json.dumps(r) for r in rows)+'\n]}\n', encoding='utf-8', newline='\n')
    by = {r['name']: r for r in rows}
    values = {k: by.get(key, {}).get('value') for k, key in which_car.STORED.items()}
    whole_list = f.with_suffix('.txt')
    whole_list.write_text(f'How the {NAMES.get(car, car)} is coded, {now:%Y-%m-%d %H:%M}\nA bare number: Garage does not know what it means. Names in capitals are Peugeot\'s own, mostly French.\n'+'\n'.join(in_groups(rows, True))+'\n', encoding='utf-8', newline='\n')
    print('\n'.join('  '+x if x else '' for x in in_groups(rows, False))+'\n')
    if None not in (values['brand'], values['carline'], values['energy']):
        found = which_car.car_of(values)
        print(f"  The car: {found['brand']} {found['model']}, {found['kind']}" if found['model'] else '  Garage does not know the car with these three numbers.')
    print(f"\n{len(rows)} settings asked for, {sum('said' not in r or r['said'] not in ('nothing stored', 'refused', 'too long') for r in rows)} have a value.\nTo read: {whole_list}\nFor programs: {f}\nThe VIN, serial numbers and keys are not asked for.")
    before = equipment(car)
    set_seats(car, ON_OFF.get(values['massage']), WHICH.get(by.get(which_car.SEATS_OF, {}).get('value')))
    set_rear(car, ON_OFF.get(values['rear']))
    sends_it(car, before)


SEATS = ('driver', 'passenger')


def seats_with_massage(car):
    """by the coding: () none, ('driver',) ... None: the NAC does not say. Only these two settings are asked for"""
    code, out = ssh(car, right_nac(car)+which_car.TABLES)
    if code == 71:
        told(car, code, b'')
    ids = which_car.numbers_of(out) if not code else {}
    has, which = ids.get(which_car.SEATS), ids.get(which_car.SEATS_OF)
    if not has or not which:
        return None
    code, out = once_there(car, 'coding', (has, which))
    said = dict(x.split() for x in out.decode('ascii', 'replace').splitlines() if len(x.split()) == 2)
    if code or 'end' not in said:
        return None
    return () if said.get(has) == '00' else {'00': SEATS[:1], '01': SEATS[1:], '02': SEATS}.get(said.get(which)) if said.get(has) == '01' else None


def massage(car, seat='', *_):
    if seat not in ('', *SEATS):
        stop('massage, massage driver or massage passenger')
    if seat:
        ask(f"A test: this opens the car's own massage screen of the {seat}'s seat. Only while the car is parked, with the NAC on and somebody in front of its screen.\nIt starts no massage, and nothing of it stays on the NAC.")
    coded = seats_with_massage(car)
    print('Massage, by the coding: '+('the NAC does not say' if coded is None else f"{' and '.join(coded)}" if coded else 'none of the front seats')+'.')
    if coded is not None:                                        # the tiles go by it, too
        before = equipment(car)
        set_seats(car, 'on' if coded else 'off', 'both' if len(coded) == 2 else ''.join(coded))
        sends_it(car, before)
    if not seat:
        return
    if coded is not None and seat not in coded:
        stop(f'The {seat}\'s seat is coded without massage: the NAC would not open its screen. Nothing was sent.')
    code, out = once_there(car, 'seat', (seat,))
    said = out.decode('ascii', 'replace').strip()
    if code == 0 and said == 'passed on':
        print(f"The NAC has passed it on to its program with the massage screens.\nLook at the car's screen: is the massage screen of the {seat}'s seat there?\nIf not, that program has refused it: the seat does not give a massage program that is valid.")
    elif code == 1 and said == 'nobody took it':
        stop('The NAC took it, but did not pass it on: its program with the massage screens does not run, or not yet. Wait a minute after the start of the NAC and try again.')
    elif code == 3:
        stop("The NAC's screen manager was not there. Nothing was sent.")
    else:
        stop('The connection broke off. It is not certain whether the screen was asked for.')
    note(car, f'massage {seat}: passed on')


def whole(name, line):
    """Is this a line as the recorder writes it? A power cut may have left half a line, or one of zeros."""
    w = line.split(';')
    least, begin, end = (23, 1, 23) if name == 'marks.csv' else {'d': (22, 0, 10), 'm': (9, 1, 9), 'b': (4, 1, 3), 'c': (7, 0, 4)}.get(name[0], (5, 1, 4))       # charges and refuellings; drives, months, best, charges, prices
    try:
        return len(w) >= least and all(math.isfinite(float(x)) for x in w[begin:end])
    except ValueError:
        return False


def rows(text, name):
    """{first number or word of a line: the line}, only whole ones, without the head. A mark has its time behind its kind: the key is "time;kind", so they sort by time"""
    lines = text.decode('utf-8', 'replace').split('\n')[:-1]      # what stands behind the last line end was cut off
    key = (lambda x: ';'.join(x.split(';')[1::-1])) if name == 'marks.csv' else (lambda x: x.split(';')[0])
    return {key(x): x for x in (y.rstrip('\r') for y in lines) if x and x[0] != '#' and whole(name, x)}


def head_of(*texts):
    return next((x for t in texts for x in t.decode('utf-8', 'replace').splitlines() if x[:1] == '#'), '#')


def data(car, what=''):
    if what not in ('', 'back'):
        stop('data, or data back')
    got, target, count = fetch(car), WS/car/'garage-data', 0
    if what:
        return data_back(car, got, target)
    target.mkdir(parents=True, exist_ok=True)
    for name, new in got.items():
        f = target/name
        listed = name.endswith('.csv') or name == 'papers.txt'       # the others are what the reader has learned: any change keeps the one from before ...
        state = name in ('since.txt', 'ignition.txt')                # ... but not what only says how things were a moment ago
        old = f.read_bytes() if f.exists() else b''
        if (len(old) > len(new) or set(rows(old, name))-set(rows(new, name))) if listed else not state and old and old != new and name.endswith('.txt'):
            kept = target/f'{f.stem}-before-{datetime.date.today()}{f.suffix}'     # something that is here is not on the NAC any more: keep both
            while kept.exists():
                kept = kept.with_name(kept.stem+'x'+f.suffix)
            f.replace(kept)
        f.write_bytes(new)
        count += len(rows(new, name)) if name.startswith('drives-') else 0
    print(f'{count} drives, saved in {target}')


def month_line(month, drives):
    """The sum of a month, worked out from its drives as the recorder does it (reader/garaged.c, keep_drive)."""
    x = [[float(w) for w in line.split(';')[:10]] for line in drives.values()]
    return f'{month};{len(x)};'+';'.join(f'{sum(d[k] for d in x):.{n}f}' for k, n in ((3, 2), (4, 3), (5, 3), (6, 3), (7, 3), (9, 2), (1, 0)))


def data_back(car, there, folder):
    """Puts drives that are only on this PC on the NAC again. What the NAC has stays, line by line."""
    here = {f.name: f.read_bytes() for f in folder.glob('*.*') if re.fullmatch(r'drives-20\d\d-\d\d\.csv|(months|prices|best|charges|marks)\.csv|(climate|sign|papers)\.txt', f.name)} if folder.exists() else {}
    if not here:
        stop(f'There are no drives of the {car} on this PC ({folder}).')
    upto = there.get('removed.txt', b'').decode('ascii', 'replace').strip()       # months the NAC took away to keep within data_cap_mb
    for f in sorted(folder.glob('*-before-*.csv')):              # what "data" put aside, because the NAC had less by then
        name = f.name.split('-before-')[0]+'.csv'
        if re.fullmatch(r'drives-20\d\d-\d\d\.csv|(months|prices|charges|marks)\.csv', name):
            old, now = f.read_bytes(), here.get(name, b'')
            lines = {**rows(old, name), **rows(now, name)}
            here[name] = ('\n'.join([head_of(now, old)]+[lines[k] for k in sorted(lines)])+'\n').encode()
    out_of_room = sorted(n for n in here if re.fullmatch(r'drives-20\d\d-\d\d\.csv', n) and re.fullmatch(r'20\d\d-\d\d', upto) and n[7:14] <= upto)
    for name in out_of_room:
        del here[name]
    if out_of_room:
        print(f'The drives up to {upto} stay on this PC only: the NAC removed them to keep within its room for saved drives. To put them back too, '
              'choose "no limit" for that room (Settings, then Install), restart the NAC, and do this again.')
    new, added = {}, 0
    for name, text in here.items():
        if name.startswith('drives-') or name in ('months.csv', 'prices.csv', 'charges.csv', 'marks.csv'):
            lines = {**rows(text, name), **rows(there.get(name, b''), name)}
            new[name] = '\n'.join([head_of(there.get(name, b''), text)]+[lines[k] for k in sorted(lines)])+'\n'
            if name.startswith('drives-'):
                added += len(lines)-len(rows(there.get(name, b''), name))
        elif name not in there:
            new[name] = text.decode('utf-8', 'replace')
    if 'months.csv' in new:
        head, lines = new['months.csv'].splitlines()[0], rows(new['months.csv'].encode(), 'months.csv')
        for name, text in new.items():
            if name.startswith('drives-'):
                lines[name[7:14]] = month_line(name[7:14], rows(text.encode(), name))
        new['months.csv'] = '\n'.join([head]+[lines[k] for k in sorted(lines)])+'\n'
    new = {n: t.encode() for n, t in new.items() if t.encode() != there.get(n)}
    if not new:
        print('There is nothing else to put back.' if out_of_room else 'Everything that is on this PC is on the NAC already.')
        return
    ask(f'This puts {added} drives{" and your papers" if "papers.txt" in new else ""} of this PC on the NAC of the {car} again. Everything that is on the NAC stays. The recorder pauses for some seconds.')
    files = {**new, 'before': ''.join(f"{hashlib.md5(there[n]).hexdigest() if n in there else 'none'} {n}\n" for n in new).encode()}
    files['files.md5'] = ''.join(f'{hashlib.md5(d).hexdigest()}  {n}\n' for n, d in files.items()).encode()
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode='w', format=tarfile.USTAR_FORMAT) as tar:
        for name, d in files.items():
            i = tarfile.TarInfo(name)
            i.size, i.mode = len(d), 0o644
            tar.addfile(i, io.BytesIO(d))
    code = told(car, *ssh(car, right_nac(car)+one_at_a_time('data')+'[ -d /opt/garage/data ] || exit 75; '+unpack('/tmp/garage-back')+on_its_own(
        'cd /tmp/garage-back; D=/opt/garage/data; c=0; systemctl stop garaged.service 2>/dev/null; n=0; while [ $n -lt 10 ] && [ -n "$(pidof garaged)" ]; do n=$((n+1)); sleep 1; done; '
        'while read -r was f; do x=none; [ ! -e $D/$f ] || x=$(md5sum <$D/$f | cut -c1-32); [ "$x" = $was ] || c=3; done <before; '
        f'if [ $c = 0 ]; then for f in {" ".join(new)}; do cp $f $D/$f.new && [ "$(md5sum <$f)" = "$(md5sum <$D/$f.new)" ] && {{ fsync $D/$f.new 2>/dev/null || sync; }} && mv -f $D/$f.new $D/$f || {{ rm -f $D/$f.new; c=4; }}; done; sync; fi; '
        'systemctl start garaged.service 2>/dev/null; cd /; rm -rf /tmp/garage-back; '
        'case $c in 0) echo "the drives are there" ;; 3) echo "a drive was saved in between, nothing was changed. Please try again" ;; *) echo "not everything could be written (no room?)" ;; esac; [ $c = 0 ]', 60), out.getvalue()))
    note(car, f'data back, {added} drives: exit code {code}')
    still_working(car, code)
    if code:
        stop('NOT DONE.')


def new(car, kind='', screen=''):
    """A car that Garage does not know by its name: its folder and its garage.conf on this PC. Nothing is sent."""
    folder, f = WS/car, WS/car/'garage.conf'
    if kind not in KINDS or screen not in ('', '7', '10'):
        stop(f'{CLI} {car} new petrol      (or diesel, hybrid, electric; with a 7 inch screen: new petrol 7)')
    if car in DRIVE:
        stop(f'Garage knows the {car} already, no "new" is needed.' if kind == DRIVE[car] else
             f'"{car}" stands for the {NAMES[car]} here. Take another name for yours: {CLI} {car.replace("e2008", "2008")}-{kind} new {kind}')
    if f.exists():
        stop(f'There is a {car} already: {f}\nWhat drives it stands there in the line powertrain=. Nothing was changed.')
    if folder.exists() and not (folder/'backup').is_dir() and any(folder.iterdir()):
        stop(f'{folder} is there already, with other things in it. Take another name. Nothing was changed.')
    folder.mkdir(parents=True, exist_ok=True)
    settings_file(car, kind)
    if screen == '7':
        f.write_bytes(f.read_text(encoding='utf-8').replace('\nscreen=10\n', '\nscreen=7\n').encode())
    print(f'{car}: {kind}. Its settings: {f}')
    if kind in SISTER:
        like, words = SISTER[kind]
        print(f'If it has the same drive as the {like} ({words}), write like={like} there:\nthen the ' + ('kW, the range by road and the charging times' if kind == 'electric' else 'kW') + ' that were worked out for that one are shown for yours too.')
    print(('Next:' if backups(car) else f'Next comes the backup, over the board\'s Wi-Fi: {PROBE} {car} backup\nThen:')+f' {CLI} {car} try')
    print('Only NAC Wave 4 with firmware 44.07.33.32 or 44.06.44.22: on any other the installer stops and changes nothing.')


def set_line(f, name, value):
    """one line of a garage.conf"""
    text = f.read_text(encoding='utf-8')
    new_text = re.sub(rf'(?m)^{name}=.*$', f'{name}={value}', text)
    if new_text != text:
        f.write_bytes(new_text.encode())


def folder_of(mark):
    """the cars on this PC with a backup of this very NAC"""
    sums = hashlib.md5(mark).hexdigest()

    def same(car):
        for f in backups(car):
            try:
                with tarfile.open(f) as tar:
                    return hashlib.md5(tar.extractfile(MARK).read()).hexdigest() == sums
            except (KeyError, tarfile.TarError, OSError):
                continue
        return None                                              # no backup that says it
    return {f.name: same(f.name) for f in WS.iterdir() if f.is_dir() and re.fullmatch(NAME, f.name) and (f.name in DRIVE or (f/'garage.conf').exists())}


def auto():
    """Which car is it? The NAC's own coding says it (which_car.py). Writes only garage.conf on this PC."""
    by_hand = 'Say it yourself then: .\\garage.cmd 508 (or 508-pse, 508-diesel, e2008) status, or for any other car .\\garage.cmd NAME new petrol (diesel, hybrid, electric).'
    code, out = ssh(AUTO, which_car.ASK)
    numbers, mark = which_car.coded(out)
    if numbers is None:
        stop(f'This NAC does not say clearly which car it is in. Nothing was changed.\n{by_hand}')
    found = which_car.car_of(numbers)
    print(f"\nThe NAC calls this car: {numbers['called']}" if numbers['called'] else f"\nThe NAC's coding (zone 2108): brand {numbers['brand']}, carline {numbers['carline']}, drive {numbers['energy']}")
    if found['kind'] == which_car.EITHER:
        stop(f"This is a {found['brand']} {found['model']} with an engine only. Its name does not say petrol or diesel. Nothing was changed.\n{by_hand}")
    if not found['name']:
        stop(f"Garage does not know the car with this coding{' ('+found['brand']+', '+found['kind']+')' if found['brand'] and found['kind'] else ''}. Nothing was changed.\n{by_hand}")
    name, kind = found['name'], found['kind']
    there = folder_of(mark) if mark.strip(b'0:\0\r\n ') else {}
    own = [c for c, same in there.items() if same and c not in DRIVE and setting(c, 'powertrain') == kind] if not there.get(name) else []
    if own:                                                      # the owner has given it a name already
        name = own[0]
    elif name not in DRIVE:                                      # a name that stands for another car stays with that one
        n, base = 2, name
        while (WS/name).exists() and not (there.get(name) is None and (WS/name/'garage.conf').exists() and setting(name, 'powertrain') == kind):
            name, n = f'{base}-{n}', n+1
    elif there.get(name) is False:
        stop(f'This NAC is coded as a {found["brand"]} {found["model"]}, but the backup in {WS/name} is of another NAC. Nothing was changed.\n'
             f'Two of the same car need two folders of Garage on this PC, one for each.')
    f = settings_file(name, None if name in DRIVE else kind)
    set_line(f, 'carline', found['pictures'] or '')
    set_equipment(name, numbers)
    print(f"This is a {found['brand']} {found['model']}, {kind}.\nIts name here: {name}\nIts settings: {f}")
    if name not in DRIVE and kind in SISTER and not setting(name, 'like') and not (may_rear(name) and setting(name, 'rear') != 'off' and 'on' in (setting(name, 'rear'), setting(name, 'rear_coded'))):
        like, words = SISTER[kind]
        print(f'The coding does not say which battery and motor it has. If they are those of the {like} ({words}), write like={like} there.')
    print('Is that not your car? Then use the name of yours in the commands instead. '+('Next:' if backups(name) else f'Next comes the backup: {PROBE} {name} backup\nThen:')+f' .\\garage.cmd {name} try')


def main():
    args = [a for a in sys.argv[1:] if a != '--yes']
    commands = {'status': lambda c, *a: simple(c, 'status'), 'on': lambda c, *a: simple(c, 'on'), 'once': lambda c, *a: simple(c, 'once'),
                'off': lambda c, *a: simple(c, 'off', '"from the laptop"'), 'try': try_, 'try-end': lambda c, *a: try_end(c),
                'install': install, 'back': lambda c, *a: back(c), 'uninstall': uninstall, 'rescue': rescue, 'settings': lambda c, *a: settings(c), 'design': design, 'data': data, 'snapshot': snapshot, 'coding': coding, 'massage': massage, 'new': new}
    if [a.lower() for a in args] == [AUTO]:
        auto()
        return 0
    if len(args) < 2 or args[0].lower() == AUTO or not re.fullmatch(NAME, args[0].lower()) or args[1].lower() not in commands:
        help_text = __doc__.replace(r'.\garage.cmd', CLI).replace('garage.cmd CAR', CLI+' CAR')
        print(help_text.replace('\\', '/') if sys.platform == 'darwin' else __doc__)
        return 2
    car, what = args[0].lower(), args[1].lower()
    if what != 'new' and car not in DRIVE and not (WS/car/'garage.conf').exists():
        stop(f'There is no car "{car}" on this PC yet. Say first what drives it, for example: {CLI} {car} new petrol')
    commands[what](car, *[a.lower() for a in args[2:4 if what in ('rescue', 'design', 'new') else 3]])
    return 0


if __name__ == '__main__':
    sys.exit(main())
