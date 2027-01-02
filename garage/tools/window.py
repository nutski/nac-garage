"""window.py - Garage's installer as one window with buttons, for everybody who doesn't like commands. "Garage Installer.cmd" opens it.

It does nothing by itself: each button runs one command of garage.py (or the backup of the probe kit), the same ones as in the README, and passes on
their questions word for word. Without a click on "Yes" nothing is changed. Everything that decides whether something may be done stays in garage.py.
When it opens it asks the car's screen which car it is in; that only reads. One step after the other: car, connection, backup, install, restart, keep it.
"""
import codecs
import concurrent.futures
import datetime
import ipaddress
import importlib.util
import os
import queue
import re
import socket
import subprocess
import sys
import threading
import time
import traceback
import tkinter as tk
import webbrowser
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location('garage', HERE/'garage.py')
G = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(G)
WIFI = 'OPEN-MY-NAC'
# laptop and car in the same Wi-Fi (no board): only commands that change something are begun after a few looks at the connection
CHANGES = ('install', 'try', 'back', 'uninstall', 'remove')
MODS_PY = HERE.parents[1]/'tools/nac-mods/mods.py'              # the mods of nac_unchained and our own 28 and 29
M = None
if MODS_PY.exists():
    _spec = importlib.util.spec_from_file_location('mods', MODS_PY)
    M = importlib.util.module_from_spec(_spec)
    _spec.loader.exec_module(M)
# number: what stands on the button
MODS = {'01': 'Android Auto starts itself', '02': 'Wireless Android Auto and CarPlay', '03': 'Full screen', '04': 'Old map, deprecated: use 06',
        '05': 'Faster screen and touch', '06': 'Phone map in the cluster', '07': 'Less load (diagnostics off)', '08': 'Camera: 08 (VP1 and VP2)',
        '09': 'Themes (Peugeot only)', '10': 'Navi key and music extras', '28': 'Camera: 28 (other choice for VP2)', '29': 'Battery over Android Auto'}
PROMPT = 'Type yes to go on: '                                   # garage.py, ask()
NO_WINDOW = getattr(subprocess, 'CREATE_NO_WINDOW', 0)
GUIDE = 'https://github.com/bogdancraciun67/nac-garage'
COFFEE = 'https://revolut.me/bogdanp4w'                        # as in the README, "Support"
KNOWN = {'508': 'Peugeot 508 Hybrid', '508-pse': 'Peugeot 508 PSE', '508-diesel': 'Peugeot 508 1.5 diesel', 'e2008': 'Peugeot e-2008'}
MOTORS = {'508': '225 hp, front-wheel drive', '508-pse': '360 hp, two electric motors', '508-diesel': 'BlueHDi 130 hp'}          # beside the three 508, to tell them apart
KINDS = {'petrol': 'Petrol', 'diesel': 'Diesel', 'hybrid': 'Plug-in hybrid', 'electric': 'Electric'}
PARTS = [('sport', 'Sport', 'sprint times, only while driving on your own'), ('papers', 'Papers', 'inspection, insurance, vignettes, your own reminders'), ('switches', 'Mods', 'switch your mods of nac_unchained on and off'),
         ('adjust', 'Adjust', 'the mods\' own settings, like the height of the map'), ('designs', 'Designs', 'ten looks for the whole screen'), ('break', 'Break', 'five games, only while the car stands'),
         ('height', 'Hills', 'metres up and down on each drive, what a climb costs')]


# the other things in garage.conf that the step Settings sets: (name, words, [(value, words)], counts after, only for these drives or cars)
ENGINES, BATTERIES, FUELS, TANK = ('petrol', 'diesel', 'hybrid'), ('electric', 'hybrid'), ('petrol', 'diesel', 'hybrid'), ('petrol', 'diesel')
CHOICES = [('units', 'Display units', [('car', 'as the car says'), ('metric', 'Metric'), ('uk', 'UK')], 'restart', None),
           ('stand_minutes', 'A drive ends after', [('5', '5 min'), ('10', '10 min'), ('15', '15 min'), ('30', '30 min')], 'restart', None),
           ('data_cap_mb', 'Room for saved drives', [('5', '5 MB'), ('10', '10 MB'), ('20', '20 MB'), ('0', 'no limit')], 'restart', None),
           ('cold_oil', 'Engine "cold" below', [('50', '50 \u00b0C'), ('60', '60 \u00b0C'), ('70', '70 \u00b0C'), ('0', 'never')], 'restart', ENGINES),
           ('turbo_hint', 'Turbo cool-down hint', [('on', 'on'), ('off', 'off')], 'restart', TANK),
           ('tile', 'The tile is in', [('vehicle', 'Vehicle Apps'), ('connectivity', 'Connectivity')], 'install', None),
           ('screen', 'Screen', [('10', '10 inch'), ('7', '7 inch')], 'install', None),
           ('massage', 'Front seat massage', [('auto', 'as the car says'), ('on', 'yes'), ('off', 'no')], 'install', 'massage'),
           ('rear', 'Rear electric motor', [('auto', 'as the car says'), ('on', 'yes'), ('off', 'no')], 'restart', 'rear')]          # these two are not offered if the car's coding says that it has none
# the pictures of a drive that the firmware has: garage.conf picture=, the numbers are the same as in car/qml/Car.js
MASS = {'508': 1850, '508-pse': 1940, 'e2008': 1640}                              # what Garage takes as the car's weight when the owner says none: the same numbers as in car/qml/Car.js
PICTURES = {'hybrid': [('29', '508 SW Hybrid'), ('30', '508 Fastback Hybrid'), ('33', '3008 Hybrid'), ('34', '5008 Hybrid'), ('35', '508 PSE Fastback'), ('36', '508 PSE SW')],
            'electric': [('25', 'e-2008'), ('26', 'e-208')]}
WHEN = {'restart': 'after a restart', 'install': 'with Install'}


def kind_of(car):
    """what drives it, out of its name or its garage.conf"""
    if car in G.DRIVE:
        return G.DRIVE[car]
    f = G.WS/car/'garage.conf'
    said = re.search(r'^powertrain=(\w+)', f.read_text(encoding='utf-8'), re.M) if f.exists() else None
    return said[1] if said else ''


def offered(car):
    """the choices that fit this car"""
    kind = kind_of(car)
    now = values_of(car)
    has = lambda what: now[what] in ('on', 'off') or now[what+'_coded'] != 'off'
    return [c for c in CHOICES if c[4] is None or (has('massage') if c[4] == 'massage' else has('rear') and kind == 'hybrid' and car not in G.DRIVE if c[4] == 'rear' else kind in c[4])]


def pictures(car):
    """[(number, words)] to choose from, none for petrol and diesel and on the small screen"""
    return [] if values_of(car).get('screen') == '7' else PICTURES.get(kind_of(car), [])


def mods_ready():
    """the mods are on this PC, this nac_unchained or a newer one, mod 28 complete"""
    camera = M.own('28')
    return M.fetched() and (not camera or M.camera_complete(camera))


def mods_version():
    """"2.1" out of the newest release on this PC, "" while there is none"""
    if not M.releases():
        return ''
    found = re.search(r'v([\d.]+)', (M.RELEASES/M.releases()[0][0]/'RELEASE').read_text(encoding='utf-8'))
    return found[1] if found else M.releases()[0][0]


def mods_for(car):
    """the numbers that can be ticked for this car"""
    release = M.releases()[0][0] if M.releases() else ''
    there = [n for n in MODS if release and M.folder_of(release, n) and M.fits(release, n)]
    return [n for n in there if (car not in M.BASE or M.CAMERA.get(n, car) == car)]


def cameras_for(car, seen=()):
    """the camera mods that can be chosen. seen: what the car says of itself (how many cameras, screen width, firmware), '?' where it does not"""
    cameras, screen, firmware = seen or ('?', '?', '?')
    cameras = cameras if cameras != '?' else str(M.CARS_CAMERAS.get(car, '?'))
    fits = {'08': not (cameras == '2' and screen in ('800', '1280')), '28': cameras != '1' and firmware in ('?', M.CAMERA_FW)}
    return [n for n in mods_for(car) if n in M.CAMS and fits[n]]


def conf_text(car):
    f = G.WS/car/'garage.conf'
    return G.newer((f if f.exists() else G.APP/'car/garage.conf').read_text(encoding='utf-8'), car)


def values_of(car):
    """{name: value} of everything in the car's garage.conf, a line it has not yet: the template's"""
    lines = lambda text: dict(x.strip().split('=', 1) for x in text.splitlines() if '=' in x and x[:1] != '#')
    return {**lines((G.APP/'car/garage.conf').read_text(encoding='utf-8')), **lines(conf_text(car))}


def price(words):
    """"1,30" -> "1.30", nothing -> "" (no price), anything else that is no price -> None"""
    t = words.strip().replace(',', '.')
    if not t:
        return ''
    return f'{float(t):.2f}' if re.fullmatch(r'\d{1,2}(\.\d{1,2})?', t) and float(t) >= 0.01 else None


def weight(words):
    """"1780" or " 1780 " -> "1780", nothing -> "" (Garage's own), anything else -> None"""
    t = words.strip()
    if not t:
        return ''
    return str(int(t)) if re.fullmatch(r'\d{3,4}', t) and 800 <= int(t) <= 3500 else None


def own_mass(car):
    """the weight Garage takes for this car when the owner says none, 0 = none"""
    return MASS.get(car) or MASS.get(values_of(car).get('like', ''), 0)


def chosen(car):
    """the settings of this car were saved in the window"""
    return (G.WS/car/'settings-chosen').exists()


# ---- without the window ----
def plain(text):
    """the commands in garage.py's sentences -> the names of the buttons here"""
    text = text.replace('./garage.sh', 'garage.cmd').replace('./mods.sh', 'mods.cmd')
    for find, put in ((r'Say it yourself then: .*$', 'Please choose it yourself.'), (r'mods\.cmd fetch', '\u201cDownload the mods\u201d'), (r'mods\.cmd [\w-]+ remove\b', '\u201cRemove the old mods\u201d'), (r'mods\.cmd [\w-]+ install\b( [+-]\d\d)?', '\u201cInstall the ticked mods\u201d'),
                      (r'Take another name for yours: \S*garage\.cmd (\S+) new \w+', r'Take another name for yours, like \1.'), (r'First make a new one: .*? backup\b', 'Please make a new one first.'), (r'It comes first: .*? backup\b', 'Please make it first.'), (r'choose one with: .*$', ''),
                      (r'[^\s:]*garage\.cmd [\w-]+ on\b', '\u201cKeep it\u201d'), (r'[^\s:]*garage\.cmd [\w-]+ try-end\b', '\u201cEnd the trial\u201d'), (r'[^\s:]*garage\.cmd [\w-]+ status\b', '\u201cLook again\u201d'),
                      (r'[^\s:]*garage\.cmd [\w-]+ rescue undo\b', '\u201cMods on again\u201d'), (r'[^\s:]*garage\.cmd [\w-]+ try\b', '\u201cOnly try it\u201d'), (r'[^\s:]*garage\.cmd [\w-]+ back\b', '\u201cGo back\u201d'),
                      (r'[^\s:]*garage\.cmd [\w-]+ uninstall\b( all)?', '\u201cTake it off\u201d'), (r'[^\s:]*mods\.cmd [\w-]+ status\b', 'the mods')):
        text = re.sub(find, put, text, flags=re.M)
    return re.sub('(\u201d)(?=\n|$)', r'\1.', text)


def question(text):
    """what garage.py asked last: the paragraph before its prompt"""
    return text[:-len(PROMPT)].rstrip('\n').rpartition('\n\n')[2].strip() if text.endswith(PROMPT) else ''


def reason(text):
    """why something was not done: the last paragraph, and what the NAC itself said before it"""
    parts = [p.strip() for p in text.replace(PROMPT, '').strip().split('\n\n') if p.strip()]
    if not parts:
        return 'It did not answer. Nothing more is known.'
    last, says = parts[-1], [p for p in parts[:-1] if p.startswith('The NAC says:')]
    if says and len(last) < 200:
        last = '\n'.join(x.strip() for x in says[-1].splitlines()[1:5])+'\n'+last
    last = plain(last)
    return last if len(last) < 520 else last[:500].rsplit(' ', 1)[0]+' \u2026 (all of it: Details)'


def state_of(text):
    """the answer of "status" -> what the window needs to know"""
    find = lambda what: (re.search(what, text, re.M) or [None, ''])[1]
    s = {'there': bool(re.search(r'^\s*installed in /opt/garage', text, re.M)), 'trying': 'running from memory only' in text, 'on': bool(re.search(r'^\s*switched on$', text, re.M)),
         'off': find(r'^\s*switched OFF: (.*?)(?: - but the next start is a trial start)?$') or find(r'^\s*Garage is switched OFF: (.*)$'), 'trial': 'but the next start is a trial start' in text,
         'version': find(r'^\s*version (\S+)'), 'before': find(r'before it (\S+?)[;)]?(?:\s|$)'), 'broken': re.findall(r'^\s*!! (.*)$', text, re.M),
         'recovery': find(r'^\s*recovery: (.*)$'), 'none': bool(re.search(r'Garage is not (installed|on this NAC)', text))}
    s['known'] = s['there'] or s['trying'] or s['none'] or bool(s['off'])
    s['again'] = next((x for x in [s['off'], *s['broken']] if re.search('not finished|is damaged|could not be written', x)), '')      # it is there, but not whole: install once more
    return s


def cars():
    """[(name, words)]: the two that Garage knows, and those with a folder of their own"""
    found = dict(KNOWN)
    for f in sorted(G.WS.glob('*/garage.conf')):
        kind = re.search(r'^powertrain=(\w+)', f.read_text(encoding='utf-8'), re.M)
        if f.parent.name not in found and re.fullmatch(G.NAME, f.parent.name) and kind and kind[1] in KINDS:
            found[f.parent.name] = f'{f.parent.name} \u00b7 {KINDS[kind[1]]}'
    return list(found.items())


def backup_age(car):
    """days since the newest backup, None: there is none"""
    all_ = G.backups(car)
    return (datetime.datetime.now()-datetime.datetime.fromtimestamp(all_[0].stat().st_mtime)).days if all_ else None


def parts_of(car):
    """{part: on or off} out of the car's garage.conf; one that it does not have yet is as in the template, which garage.py adds before it sends"""
    said = values_of(car)
    return {k: said.get(k) == 'on' for k, *_ in PARTS}


def keep_parts(car, wanted, more=()):
    """writes them into the car's garage.conf, every other line stays"""
    f = G.WS/car/'garage.conf'
    text = conf_text(car)
    if not f.exists():
        text = text.replace('\ncar=508\n', f'\ncar={car}\n')
        f.parent.mkdir(parents=True, exist_ok=True)
    for k, v in [*((k, 'on' if v else 'off') for k, v in wanted.items()), *more]:
        text, n = re.subn(rf'^{k}=.*$', f'{k}={v}', text, flags=re.M)
        if not n:
            text = text.rstrip('\n')+f'\n{k}={v}\n'
    f.write_bytes(text.encode('utf-8'))


def quiet(*line, seconds=15):
    """a local program -> (exit code, its output)"""
    try:
        r = subprocess.run(line, capture_output=True, timeout=seconds, creationflags=NO_WINDOW)
        return r.returncode, r.stdout.decode('utf-8', 'replace')
    except (OSError, subprocess.TimeoutExpired):
        return 1, ''


def local_addresses():
    # The Mac's hostname may resolve only to loopback, even on Wi-Fi.
    if sys.platform == 'darwin':
        return re.findall(r'^\s*inet ([\d.]+)', quiet('/sbin/ifconfig', '-a')[1], re.M)
    return [i[4][0] for i in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET)]


def find_nac(seconds=1.5):
    """the NAC's address on the board's Wi-Fi: the board hands them out, so it is not always the same one. None: nobody answers like one"""
    if os.environ.get('GARAGE_TEST_SSH'):
        return '192.168.4.2'
    own = set(local_addresses())
    if not any(a.startswith('192.168.4.') for a in own) and not os.environ.get('NAC_ADDRESS'):
        return None                                              # not on the board's Wi-Fi: nothing is asked in another network

    def there(a):
        try:
            with socket.create_connection((a, 22), seconds) as s:
                s.settimeout(seconds)
                return s.recv(4) == b'SSH-'
        except OSError:
            return False
    those = [a for a in dict.fromkeys([os.environ.get('NAC_ADDRESS'), *(f'192.168.4.{n}' for n in range(2, 13))]) if a and a not in own]
    with concurrent.futures.ThreadPoolExecutor(len(those)) as pool:
        return next((a for a, yes in zip(those, pool.map(there, those)) if yes), None)


def connect():
    """-> (address or None, what is wrong)"""
    nac = find_nac()
    if nac:
        return nac, ''
    if sys.platform == 'darwin':
        return None, f'Join {WIFI} in Wi-Fi settings, wait for the car screen to start, then press Connect again.'
    if WIFI not in quiet('netsh', 'wlan', 'show', 'interfaces')[1]:
        if quiet('netsh', 'wlan', 'show', 'profiles', f'name={WIFI}')[0]:
            return None, f'This laptop is not on the Wi-Fi {WIFI}. Choose it in the Wi-Fi list, then press Connect again.'
        if quiet('netsh', 'wlan', 'connect', f'name={WIFI}')[0]:
            return None, f'The Wi-Fi {WIFI} is not there. Is the board in the USB port, and is the car\'s screen on?'
    for _ in range(4):
        time.sleep(3)
        nac = find_nac()
        if nac:
            return nac, ''
    return None, 'The board is there, but the car\'s screen does not answer. Wait a minute until it has started, then press Connect again.'


# ---- laptop and car in the same Wi-Fi: no board. Only after the press on "Connect", only the private network the laptop is in, only port 22 ----
def private(a):
    try:
        return any(ipaddress.ip_address(a) in ipaddress.ip_network(x) for x in ('10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16'))
    except ValueError:
        return False


def networks():
    """(all addresses of this laptop, the private ones of them: the way out first). Nothing is sent"""
    own = local_addresses()
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(('192.0.2.1', 9))                          # only asks the OS which route it would take
            own = [s.getsockname()[0], *own]
    except OSError:
        pass
    return own, list(dict.fromkeys(a for a in own if private(a)))


def sizes():
    """{address of this laptop: how many leading bits its network has}. Nothing is sent"""
    if sys.platform == 'darwin':
        code, out = quiet('/sbin/ifconfig', '-a')
        prefixes = {}
        if code:
            return prefixes
        for address, mask in re.findall(r'^\s*inet ([\d.]+)\s+netmask\s+(\S+)', out, re.M):
            try:
                if mask.startswith('0x'):
                    mask = str(ipaddress.IPv4Address(int(mask, 16)))
                prefixes[address] = ipaddress.IPv4Network((address, mask), strict=False).prefixlen
            except ValueError:
                continue
        return prefixes
    code, out = quiet('powershell', '-NoProfile', '-Command', 'Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { "$($_.IPAddress) $($_.PrefixLength)" }')
    return {} if code else {a: int(n) for a, n in re.findall(r'^([\d.]+) (\d+)\s*$', out, re.M)}


def rounds(own, net, bits):
    """the addresses to look at, nearest first: the 254 beside the laptop on each private network, then the rest of a larger one (to 4094)"""
    near = [[f'{a.rsplit(".", 1)[0]}.{n}' for n in range(1, 255)] for a in net]
    for those in near:
        yield [a for a in those if a not in own]
    for a, those in zip(net, near):
        if bits.get(a, 24) < 24:
            seen = set(those) | set(own)
            yield [str(x) for x in ipaddress.ip_network(f'{a}/{max(bits[a], 20)}', strict=False).hosts() if str(x) not in seen]


def searched():
    """the network that Connect would look through, in words: so that a wrong one (a VPN, a work network) is seen before the press"""
    try:
        net = networks()[1]
    except OSError:
        net = []
    return f' ({net[0].rsplit(".", 1)[0]}.1 to .254)' if net else ''


def banner(address, seconds=3.0):
    """something there speaks SSH"""
    try:
        with socket.create_connection((address, 22), seconds) as s:
            s.settimeout(seconds)
            return s.recv(4) == b'SSH-'
    except OSError:
        return False


def ask_nac(car, address):
    """who is it? 'mine' (the firmware name of a NAC, and this car's Wi-Fi mark as in its backup), 'other' (another NAC), 'nac' (no backup to compare),
    '' (not a NAC: a NAS, a Home Assistant ...). Only read, no password offered, no key of it kept"""
    fake = os.environ.get('GARAGE_TEST_SSH')
    own = Path(os.environ.get('SystemRoot', r'C:\Windows'))/'System32/OpenSSH/ssh.exe'
    line = [sys.executable, '-X', 'utf8', fake] if fake else [str(own) if own.exists() else 'ssh']
    # a device that is not yet known to be a NAC gets nothing of the owner's own: none of this PC's ssh settings, no agent, and no key but this car's
    key = G.WS/'508/.ssh_nac508' if car == '508' else G.WS/car/'.ssh_nac' if car else None
    line += ['-F', 'none', *(['-i', str(key), '-o', 'IdentitiesOnly=yes'] if key and key.exists() else ['-o', 'PubkeyAuthentication=no'])]
    for o in ('ConnectTimeout=6', 'BatchMode=yes', 'PasswordAuthentication=no', 'KbdInteractiveAuthentication=no', 'StrictHostKeyChecking=no', 'UserKnownHostsFile='+os.devnull, 'LogLevel=ERROR',
              'IdentityAgent=none', 'ForwardAgent=no', 'ClearAllForwardings=yes'):
        line += ['-o', o]
    command = f'echo {G.HERE_I_AM}; grep -h ^BUILD_ID= /etc/os-release 2>/dev/null'
    if car and G.backups(car):
        command += f'; [ "$(cat /{G.MARK} 2>/dev/null | md5sum | cut -c1-32)" = {G.identity(car)} ] && echo MINE || echo OTHER'
    try:
        done = subprocess.run(line+[f'root@{address}', command], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=20, creationflags=NO_WINDOW)
    except (OSError, subprocess.TimeoutExpired):
        return ''
    text = done.stdout.decode('utf-8', 'replace')
    if not text.startswith(G.HERE_I_AM+'\n') or not re.search(r'^BUILD_ID=.*NAC', text, re.M):
        return ''
    return 'mine' if re.search(r'^MINE$', text, re.M) else 'other' if re.search(r'^OTHER$', text, re.M) else 'nac'


def find_wifi(car, last=''):
    """every NAC in the laptop's own private network that answers: [(address, 'mine' | 'other' | 'nac')]. The address of last time first"""
    own, net = networks()
    if not net:
        return []
    if private(last) and last not in own and last.rsplit('.', 1)[0] in {x.rsplit('.', 1)[0] for x in net} and banner(last) and ask_nac(car, last) == 'mine':
        return [(last, 'mine')]
    for those in rounds(own, net, sizes()):
        with concurrent.futures.ThreadPoolExecutor(min(256, max(64, len(those)//4))) as pool:
            open_ = [a for a, yes in zip(those, pool.map(banner, those)) if yes]
        found = [(a, kind) for a in open_[:8] if (kind := ask_nac(car, a))]
        if found:
            return found
    return []


def connect_wifi(car, last=''):
    """-> (address or None, what is wrong, [the addresses to choose from])"""
    found = find_wifi(car, last)
    mine = [a for a, kind in found if kind in ('mine', 'nac')]
    if len(mine) == 1:
        return mine[0], '', []
    if mine:
        return None, 'Two NACs answer in this Wi-Fi. Which one is this car\u2019s?', mine
    if found:
        return None, 'A NAC answers, but not the one of this car: the address of its Wi-Fi is not the one in your backup.', []
    return None, 'Nobody found. Is the car\u2019s screen on, and in the same Wi-Fi as this laptop? Some guest networks and phone hotspots keep devices apart. If you know the car\u2019s address (a phone\u2019s hotspot often lists it), type it below.', []


def weak(car, address, times=4):
    """before something is installed over a house\u2019s Wi-Fi: a few short looks. -> '' or what to say"""
    slow = 0
    for _ in range(times):
        begun = time.time()
        if not ask_nac(car, address):
            return 'The connection to the car is not steady: a look did not get through. Nothing was begun. Use the board, or bring the car closer to the router.'
        slow += time.time()-begun > 5
    return 'The connection to the car is slow. Nothing was begun. Use the board, or bring the car closer to the router.' if slow > 1 else ''


def link_of(car):
    """'wifi' or 'board', as chosen for this car the last time"""
    f = G.WS/car/'link.txt' if car else None
    return 'wifi' if f and f.exists() and f.read_text(encoding='utf-8').strip() == 'wifi' else 'board'


class Job(threading.Thread):
    """a command in the background: its text, its questions and its end come as events"""
    def __init__(self, line, env, events):
        super().__init__(daemon=True)
        self.line, self.env, self.events, self.p = line, env, events, None

    def run(self):
        text, asked, decode = '', 0, codecs.getincrementaldecoder('utf-8')('replace').decode
        try:
            self.p = subprocess.Popen(self.line, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=self.env, creationflags=NO_WINDOW, cwd=G.APP)
        except OSError as e:
            return self.events.put(('end', 1, str(e)))
        while piece := os.read(self.p.stdout.fileno(), 65536):
            text += decode(piece).replace('\r', '')
            self.events.put(('text', text))
            if text.endswith(PROMPT) and len(text) > asked:
                asked = len(text)
                self.events.put(('ask', question(text)))
        self.events.put(('end', self.p.wait(), text))

    def answer(self, yes):
        try:
            self.p.stdin.write(b'yes\n' if yes else b'no\n')
            self.p.stdin.flush()
        except OSError:
            pass


# ---- the window ----
BG, SIDE, CARD, LINE, TEXT, DIM, BLUE, GREEN, WARN = '#0c1117', '#111922', '#18222d', '#2a3745', '#f2f5f8', '#93a1b0', '#1f8fe0', '#5fd08a', '#ffb454'
STEPS = [('car', 'Your car'), ('connect', 'Connect'), ('backup', 'Backup'), ('settings', 'Settings'), ('install', 'Install'), ('restart', 'Restart the screen'), ('keep', 'Keep it')]


class Window:
    def __init__(self, car='', place=''):
        try:
            import ctypes
            ctypes.windll.shcore.SetProcessDpiAwareness(1)
        except (ImportError, AttributeError, OSError):
            pass
        self.root = tk.Tk()
        self.root.title('Garage Installer')
        self.root.configure(bg=BG)
        dots, wide, high = self.root.winfo_fpixels('1i')/96, self.root.winfo_screenwidth(), self.root.winfo_screenheight()-85*self.root.winfo_fpixels('1i')/96       # without its own title and Windows' bar
        self.u = max(1.0, min(dots, high/690, (wide-20)/1040))
        place = place or f'+{max(0, (wide-self.px(1040))//2)}+{max(0, round(high-self.px(690))//2)}'
        self.root.geometry(f'{self.px(1040)}x{self.px(690)}{place}')
        self.root.resizable(False, False)
        self.root.protocol('WM_DELETE_WINDOW', self.close)
        self.new = (G.APP/'VERSION').read_text(encoding='utf-8').strip()
        self.finding = self.by_itself = False                     # once connected, the car's screen is asked which car it is in; by_itself: nobody has pressed "Find my car"
        self.car, self.nac, self.state, self.page, self.aim = car, None, None, '', ''      # aim: an older version that was gone back to on purpose
        self.job, self.then, self.said, self.note, self.good, self.events, self.closing = None, None, '', '', True, queue.Queue(), False
        self.form, self.side_of_settings = None, 'pages'
        self.link, self.choices = tk.StringVar(value='board'), []          # how the car is reached: the board, or the same Wi-Fi; which NAC, when two answer
        self.mods_seen, self.ticks = None, {}                    # (car, on the NAC, known on this PC, their release) once it was looked at; {number: ticked}
        self.wanted = None                                       # (car, ticked numbers): kept while the old mods are taken off and the screen restarts
        self.side = tk.Frame(self.root, bg=SIDE, width=self.px(270))
        self.side.pack(side='left', fill='y')
        self.side.pack_propagate(False)
        self.main = tk.Frame(self.root, bg=BG)
        self.main.pack(side='left', fill='both', expand=True)
        try:                                                     # a dark bar above it, too
            self.root.update_idletasks()
            ctypes.windll.dwmapi.DwmSetWindowAttribute(ctypes.windll.user32.GetParent(self.root.winfo_id()), 20, ctypes.byref(ctypes.c_int(1)), 4)
        except (NameError, AttributeError, OSError):
            pass
        self.root.after(50, self.look)
        self.go('car')
        if not car:
            self.find(by_itself=True)

    def px(self, n):
        return round(n*self.u)

    def font(self, size, bold=False):
        if sys.platform == 'darwin':
            return ('Helvetica Neue', -self.px(size), 'bold' if bold else 'normal')
        return ('Segoe UI Semibold' if bold else 'Segoe UI', -self.px(size))

    # ---- pieces
    def text(self, where, words, size=17, color=TEXT, bold=False, wide=690, **pack):
        label = tk.Label(where, text=words, font=self.font(size, bold), fg=color, bg=where['bg'], justify='left', anchor='w', wraplength=self.px(wide))
        label.pack(anchor='w', **{'pady': (0, self.px(10)), **pack})
        return label

    def button(self, where, words, do, big=True, color=BLUE, side=None, **pack):
        b = tk.Button(where, text=words, command=do, font=self.font(20 if big else 16, big), fg=TEXT, bg=color if big else CARD, activebackground=LINE, activeforeground=TEXT, disabledforeground=DIM,
                      relief='flat', bd=0, highlightthickness=1 if not big else 0, highlightbackground=LINE, cursor='hand2', padx=self.px(26 if big else 16), pady=self.px(12 if big else 7))
        b.pack(**{**({'side': side, 'padx': (0, self.px(12))} if side else {'anchor': 'w', 'pady': (0, self.px(10))}), **pack})
        return b

    def pick(self, where, words, var, value=None, do=None, width=0, size=17, **pack):
        """a choice as a button that lights up: one of several (value), or on and off"""
        look = dict(text=words, variable=var, command=do or (lambda: None), indicatoron=False, font=self.font(size, True), fg=TEXT, bg=CARD, selectcolor=BLUE, activebackground=LINE, activeforeground=TEXT,
                    relief='flat', offrelief='flat', overrelief='flat', bd=0, highlightthickness=0, cursor='hand2', padx=self.px(14 if size > 15 else 10), pady=self.px(6 if size > 15 else 3), width=width)
        c = tk.Checkbutton(where, **look) if value is None else tk.Radiobutton(where, value=value, **look)
        c.pack(**pack)
        return c

    def row(self, where=None, **pack):
        f = tk.Frame(where or self.body, bg=(where or self.body)['bg'])
        f.pack(anchor='w', fill='x', **{'pady': (self.px(6), self.px(6)), **pack})
        return f

    def done(self, step):
        s = self.state or {}
        here = s.get('there') and s.get('version') == (self.aim or self.new) and not s.get('again')
        age = backup_age(self.car) if self.car else None
        return {'car': bool(self.car), 'connect': bool(self.nac), 'backup': age is not None and age <= G.FRESH, 'settings': bool(self.car) and chosen(self.car), 'install': bool(here), 'restart': bool(here and not s['trial']), 'keep': bool(here and s['on'])}[step]

    def next(self):
        """the first step that is still to do"""
        return next((s for s, _ in STEPS if not self.done(s)), 'done')

    # ---- drawing
    def go(self, page, note='', good=True):
        """shows a page; note: what the last command has brought"""
        self.page, self.note, self.good = page, note, good
        self.draw()

    def draw(self):
        for f in (self.side, self.main):
            for w in f.winfo_children():
                w.destroy()
        tk.Label(self.side, text='Garage', font=self.font(34, True), fg=TEXT, bg=SIDE).pack(anchor='w', padx=self.px(26), pady=(self.px(26), 0))
        tk.Label(self.side, text=f'{self.new} \u00b7 for NAC Wave 4', font=self.font(14), fg=DIM, bg=SIDE).pack(anchor='w', padx=self.px(27), pady=(0, self.px(22)))
        self.marks = {}
        for n, (step, words) in enumerate(STEPS, 1):
            now, ok = self.page == step, self.done(step)
            f = tk.Frame(self.side, bg=CARD if now else SIDE, cursor='hand2')
            f.pack(fill='x')
            dot = tk.Label(f, text='\u2713' if ok else str(n), font=self.font(17, True), fg=GREEN if ok else TEXT if now else DIM, bg=f['bg'], width=2)
            dot.pack(side='left', padx=(self.px(22), self.px(8)), pady=self.px(9))
            name = tk.Label(f, text=words, font=self.font(18, now), fg=TEXT if now or ok else DIM, bg=f['bg'])
            name.pack(side='left')
            for w in (f, dot, name):
                w.bind('<Button-1>', lambda _, s=step: self.may() and self.go(s))
            self.marks[step] = dot['text']
        if M and self.car:
            now = self.page == 'mods'
            f = tk.Frame(self.side, bg=CARD if now else SIDE, cursor='hand2')
            f.pack(fill='x', pady=(self.px(10), 0))
            dot = tk.Label(f, text='+', font=self.font(17, True), fg=TEXT if now else DIM, bg=f['bg'], width=2)
            dot.pack(side='left', padx=(self.px(22), self.px(8)), pady=self.px(9))
            name = tk.Label(f, text='Mods', font=self.font(18, now), fg=TEXT if now else DIM, bg=f['bg'])
            name.pack(side='left')
            for w in (f, dot, name):
                w.bind('<Button-1>', lambda _: self.may() and self.go('mods'))
        if self.car:
            low = tk.Frame(self.side, bg=SIDE)
            low.pack(side='bottom', fill='x', padx=self.px(22), pady=self.px(20))
            tk.Label(low, text=dict(cars()).get(self.car, self.car), font=self.font(15, True), fg=TEXT, bg=SIDE).pack(anchor='w', pady=(0, self.px(2)))
            tk.Label(low, text=self.words_of_state(), font=self.font(13), fg=DIM, bg=SIDE, justify='left', wraplength=self.px(225)).pack(anchor='w', pady=(0, self.px(12)))
            self.button(low, 'More', lambda: self.may() and self.go('more'), big=False)
        self.body = tk.Frame(self.main, bg=BG)
        self.body.pack(fill='both', expand=True, padx=self.px(40), pady=(self.px(34), 0))
        self.foot = tk.Frame(self.main, bg=BG)
        self.foot.pack(side='bottom', fill='x', padx=self.px(40), pady=self.px(18))
        getattr(self, 'page_'+self.page)()
        if self.note:
            f = tk.Frame(self.body, bg=CARD, highlightthickness=1, highlightbackground=GREEN if self.good else WARN)
            f.pack(fill='x', pady=(self.px(14), 0))
            self.text(f, self.note, 16, padx=self.px(18), pady=self.px(12), wide=640)
        self.foot_line()

    def words_of_state(self):
        s = self.state
        if not self.nac:
            return 'Not connected'
        if not s or not s['known']:
            return 'Connected'
        if s['trying']:
            return 'Garage is being tried'
        if not s['there']:
            return 'No Garage on it yet' if not s['off'] else 'Garage is off'
        return f"Garage {s['version']}, "+('switched on' if s['on'] else 'waiting for its trial start' if s['trial'] else 'in its trial' if s['off'].startswith('only trial') else 'switched off')

    def foot_line(self):
        if self.said and self.page != 'details':
            before = self.page, self.note, self.good
            self.button(self.foot, 'Details', lambda: self.may() and (setattr(self, 'before', before), self.go('details')), big=False, side='left')
        b = self.button(self.foot, 'Help on the web', lambda: webbrowser.open(GUIDE), big=False, side='right')
        b.pack_configure(padx=0)

    def page_details(self):
        self.title('What was said')
        self.button(self.body, 'Back', lambda: self.go(*self.before), big=False)
        t = tk.Text(self.body, font=('Consolas', -self.px(14)), fg=TEXT, bg=SIDE, relief='flat', height=25, wrap='word', padx=self.px(12), pady=self.px(8))
        t.insert('1.0', self.said.replace(PROMPT, '').strip())
        t.configure(state='disabled')
        t.pack(fill='both', expand=True)

    # ---- the pages
    def title(self, words, more=''):
        self.text(self.body, words, 32, bold=True, pady=(0, self.px(12)))
        if more:
            self.text(self.body, more, 18, DIM, pady=(0, self.px(18)))

    def page_car(self):
        self.title('Which car is it?', f'Garage is for the NAC Wave 4 screen with firmware 44.07.33.32 or 44.06.44.22. On any other it stops and changes nothing.')
        f = self.row()
        self.button(f, 'Find my car', self.find, side='left')
        self.button(f, 'Another car \u2026', self.another, big=False, side='left')
        for name, words in cars():
            words += f' \u00b7 {MOTORS[name]}' if name in MOTORS else ''
            self.button(self.body, words, lambda n=name: self.choose(n), big=False, pady=(0, self.px(6))).configure(font=self.font(20), width=44, anchor='w', pady=self.px(4), bg=BLUE if name == self.car else CARD)

    def find(self, by_itself=False):
        """the car's screen says which car it is (garage.cmd auto); connects first"""
        if self.may():
            self.finding, self.by_itself = True, by_itself
            self.connect()

    def ask_car(self):
        def then(code, text):
            name = re.search(r'^Its name here: (\S+)$', text, re.M)
            if code or not name:
                self.nac = None if 'NO CONNECTION' in text else self.nac
                return self.go('car', reason(text), False)
            self.it = name[1], re.search(r'^(This is a .*)$', text, re.M)[1], 'write like=' in text
            self.is_mine() if G.backups(name[1]) else self.go('found')          # with a backup the owner has said so before
        self.command([], 'Asking the car\'s screen which car it is in', then, line=self.python_line('auto'))

    def page_found(self):
        name, words, like = self.it
        self.title(words, 'So says the coding of the car\'s screen. Is that your car?')
        if like:
            self.text(self.body, 'The coding does not say which battery and motor it has. If they are those of the 508 or the e-2008, write that into its garage.conf (like=).', 16, DIM)
        f = self.row()
        self.button(f, 'Yes, that is my car', self.is_mine, side='left')
        self.button(f, 'No, I choose it', lambda: self.go('car'), big=False, side='left')

    def is_mine(self):
        if self.it[0] != self.car:
            self.state = self.form = None
            self.aim = ''
        self.car = self.it[0]
        self.status() if G.backups(self.car) else self.go('backup', 'Connected.')

    def choose(self, car):
        if not self.may():
            return
        if car != self.car:
            self.state = self.nac = self.form = None
            self.choices = []
            self.aim = ''
        self.car = car
        self.go(self.next())

    def another(self):
        self.name, self.kind, self.small, self.like, self.rear = tk.StringVar(value='3008'), tk.StringVar(value='petrol'), tk.IntVar(), tk.IntVar(), tk.IntVar()
        self.go('new')

    def page_new(self):
        self.title('Another car', 'You are among the first with it. Garage shows what your car really sends, and nothing is changed on the car itself.')
        f = self.row()
        tk.Label(f, text='A short name', font=self.font(17), fg=TEXT, bg=BG, width=14, anchor='w').pack(side='left')
        tk.Entry(f, textvariable=self.name, font=self.font(19), fg=TEXT, bg=CARD, insertbackground=TEXT, relief='flat', width=16).pack(side='left', ipady=self.px(6))
        f = self.row()
        tk.Label(f, text='It drives with', font=self.font(17), fg=TEXT, bg=BG, width=14, anchor='w').pack(side='left')
        for k, words in KINDS.items():
            self.pick(f, words, self.kind, k, self.sister, side='left', padx=(0, self.px(8)))
        self.text(self.body, 'Only if it is so:', 15, DIM, pady=(self.px(14), self.px(4)))
        self.pick(self.body, 'Small 7-inch screen', self.small, anchor='w', pady=(0, self.px(8)))
        self.twin = self.pick(self.body, '', self.like, do=lambda: self.rear.set(0))
        self.motor2 = self.pick(self.body, 'Electric motor at the rear too (4-wheel drive)', self.rear, do=lambda: self.like.set(0))
        self.after_twin = tk.Frame(self.body, bg=BG)
        self.after_twin.pack(anchor='w')
        self.button(self.body, 'Go on', self.make, pady=(self.px(14), 0))
        self.sister(False)

    def sister(self, clicked=True):
        words = {'electric': '50 kWh battery and 100 kW motor: e-208, DS 3, Corsa-e, Mokka-e (up to 2023)', 'hybrid': '225 hp and front-wheel drive: 3008, DS 7, C5 Aircross, Grandland X'}.get(self.kind.get())
        if clicked:
            self.like.set(0)
            self.rear.set(0)
        self.twin.pack_forget()
        self.motor2.pack_forget()
        if words:
            self.twin.configure(text=words)
            self.twin.pack(anchor='w', before=self.after_twin)
        if self.kind.get() == 'hybrid':
            self.motor2.pack(anchor='w', before=self.after_twin, pady=(self.px(8), 0))

    def make(self):
        name, kind = self.name.get().strip().lower().replace(' ', '-'), self.kind.get()
        if not re.fullmatch(G.NAME, name):
            return self.warn('Only small letters, digits and "-" for the name, like 3008 or 208-diesel.')
        like = [('like', {'electric': 'e2008', 'hybrid': '508'}[kind])] if self.like.get() else []
        like += [('rear', 'on')] if kind == 'hybrid' and self.rear.get() else []

        def then(code, text):
            if code:
                self.car = before
                return self.go('car', reason(text), False)
            if like:
                keep_parts(name, {}, like)
            self.car, self.state, self.nac = name, None, None
            self.go(self.next(), f'{name} is on the list now.')
        before, self.car = self.car, name
        self.command(['new', kind]+(['7'] if self.small.get() else []), 'Making its folder on this PC', then)

    def warn(self, words):
        self.go(self.page, words, False)

    def page_connect(self):
        self.title('Connect the laptop to the car', 'The car is parked and its ignition is on.')
        self.link.set(link_of(self.car))
        f = self.row(pady=(0, self.px(12)))
        for value, words in (('board', 'With the board'), ('wifi', 'Same Wi-Fi')):
            self.pick(f, words, self.link, value, do=self.link_changed, size=15, side='left', padx=(0, self.px(6)))
        wifi = self.link.get() == 'wifi'
        steps = ('In the car: join your Wi-Fi in the screen\'s own settings. The phone is unplugged.', 'Put this laptop into the same Wi-Fi. A VPN on this laptop: switch it off.', f'Press Connect. It looks for the car\'s screen in this network only{searched()}.') if wifi else (
            'The board is in the USB port of the car\'s screen, and the phone is unplugged.', 'Wait a minute, until the screen has started completely.', f'Join {WIFI} in Wi-Fi settings. Internet access will pause.' if sys.platform == 'darwin' else f'This laptop goes to the Wi-Fi {WIFI}. It has no internet meanwhile.')
        for n, words in enumerate(steps, 1):
            f = self.row(pady=(0, self.px(4)))
            tk.Label(f, text=str(n), font=self.font(20, True), fg=BLUE, bg=BG, width=2).pack(side='left', anchor='n')
            self.text(f, words, 18, side='left', wide=640)
        if wifi:
            self.text(self.body, 'Only your own Wi-Fi with a password, never a public one: a rooted screen lets everything in that network in. Afterwards delete that network in the car. While the car is in your Wi-Fi, wireless Android Auto (mod 02) does not work.', 14, WARN, pady=(self.px(8), 0))
        f = self.row(pady=(self.px(14), 0))
        self.button(f, 'Connect', self.connect, side='left')
        wifi_cmd = ('/usr/bin/open', 'x-apple.systempreferences:com.apple.wifi-settings-extension') if sys.platform == 'darwin' else ('cmd', '/c', 'start', 'ms-availablenetworks:')
        self.button(f, 'Open the Wi-Fi list', lambda: quiet(*wifi_cmd), big=False, side='left')
        for a in self.choices:                                   # two NACs answered
            self.button(f, a, lambda x=a: self.found(x, '', None), big=False, side='left')
        if wifi:
            f = self.row(pady=(self.px(10), 0))
            self.text(f, 'Or type the car\u2019s address:', 15, DIM, side='left', pady=0)
            self.typed = tk.Entry(f, font=self.font(15), width=16, bg=BG, fg='white', insertbackground='white')
            self.typed.pack(side='left', padx=self.px(8))
            self.typed.bind('<Return>', lambda _: self.connect(at=self.typed.get()))
            self.button(f, 'Use it', lambda: self.connect(at=self.typed.get()), big=False, side='left')
        self.text(self.body, ('The first time ever the board is still needed, to open the car\'s screen once: \u201cHelp on the web\u201d, step 1.' if wifi else 'The first time ever? The board opens the car\'s screen once: \u201cHelp on the web\u201d, step 1.'), 15, DIM, pady=(self.px(10), 0))

    def link_changed(self):
        f = G.WS/self.car/'link.txt'
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(self.link.get()+'\n', encoding='utf-8')
        self.choices, self.nac, self.state = [], None, None
        self.go('connect')

    def connect(self, page=None, at=None):
        if not self.may():
            return
        if at is not None:
            at = at.strip()
            if not private(at):
                return self.go('connect', 'That is not an address of a home or hotspot network, like 192.168.1.23 or 10.0.0.5.', False)

        car, wifi = self.car, link_of(self.car) == 'wifi'
        last = G.WS/car/'address.txt'
        last = last.read_text(encoding='utf-8').strip() if car and last.exists() else ''

        def work():
            choices = []
            try:
                if at:
                    kind = ask_nac(car, at)
                    nac, wrong = (at, '') if kind in ('mine', 'nac') else (None, 'A NAC answers there, but not the one of this car.' if kind else f'No NAC answers at {at}. Is the car\u2019s screen on, and in the same Wi-Fi?')
                elif wifi:
                    nac, wrong, choices = connect_wifi(car, last)
                else:
                    nac, wrong = connect()
            except (Exception, SystemExit) as e:                 # whatever it was: the window must go on
                nac, wrong = None, f'Could not check the network ({e}). Please try again.'
            self.events.put(('found', nac, wrong, page, choices))
        self.choices = []
        self.waiting('Looking for the car', 'This takes up to a minute.')
        self.job = threading.Thread(target=work, daemon=True)
        self.job.start()

    def found(self, nac, wrong, page, choices=()):
        self.job, self.nac, self.choices = None, nac, list(choices)
        finding, self.finding = self.finding or not self.car, False
        if nac and self.car and link_of(self.car) == 'wifi':
            f = G.WS/self.car/'address.txt'
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_text(nac+'\n', encoding='utf-8')
        if finding:
            self.state = None
            by_itself, self.by_itself = self.by_itself, False
            if nac:
                return self.ask_car()
            return self.go('car', 'Not connected to the car yet. Once this laptop is on its Wi-Fi, \u201cFind my car\u201d chooses for you.' if by_itself else wrong.replace('press Connect again', 'press \u201cFind my car\u201d again'), by_itself)
        if not nac:
            self.state = None
            return self.go('connect', wrong, False)
        if not G.backups(self.car):
            return self.go('backup', 'Connected.')
        self.status(page)

    def status(self, page=None):
        def then(code, text):
            self.state = state_of(text) if not code else None
            if code:
                self.nac = None if 'NO CONNECTION' in text else self.nac
                return self.go('connect' if not self.nac else self.page, reason(text), False)
            self.go(page or self.next(), 'Connected. '+self.words_of_state()+'.' if not self.state['broken'] else plain(self.state['broken'][0]), not self.state['broken'])
        self.command(['status'], 'Asking the car\'s screen how it is', then)

    def page_backup(self):
        age = backup_age(self.car)
        self.title('Back up the car\'s screen', 'Copies the settings and programs of the car\'s screen that belong to you onto this PC. Nothing on the car is changed. One to three minutes.')
        if age is not None:
            until = datetime.date.today()+datetime.timedelta(days=G.FRESH-age)
            self.text(self.body, f'The last one is from {"today" if not age else "yesterday" if age == 1 else f"{age} days ago"}'+(f', good until {until.day} {until:%B}.' if age <= G.FRESH else f'. More than {G.FRESH} days: please make a new one.'), 18, GREEN if age <= G.FRESH else WARN)
        f = self.row()
        fresh = age is not None and age <= G.FRESH
        if fresh:
            self.button(f, 'Go on', lambda: self.go(self.next()), side='left')
        self.button(f, 'Back up again' if fresh else 'Back up', self.backup, big=not fresh, side='left')
        self.text(self.body, 'It holds passwords and the car\'s identity. Keep it on this PC and never post it.', 15, DIM, pady=(self.px(16), 0))

    def backup(self):
        def then(code, text):
            if code:
                return self.go('backup', reason(text), False)
            self.go('backup', 'The backup is there.') if self.state else self.status()
        if self.needs_nac():
            line = ['/bin/bash', str(G.PROBE), self.car, 'backup'] if sys.platform == 'darwin' else f'cmd /d /s /c ""{G.PROBE}" {self.car} backup"'
            self.command([], 'Copying from the car to this PC', then, line=line, more='One to three minutes. Leave the car\'s screen on.')

    def page_install(self):
        s = self.state or {}
        if self.done('install'):
            self.title(f'Garage {self.aim or self.new} is on the car', 'Nothing to install.' if not self.aim or self.aim == self.new else 'You went back to it.')
            f = self.row()
            self.button(f, 'Go on', lambda: self.go(self.next()), side='left')
            return self.button(f, f'Update to {self.new}' if self.aim and self.aim != self.new else 'Install again', self.install, big=False, side='left')
        now, again = s.get('version') if s.get('there') else '', s.get('again')
        self.title(f'Install Garage {self.new}'+(' once more' if again else f' over {now}' if now else ''), ('What is on the car is not whole: '+plain(again).replace(' Run install again', '').rstrip('.')+'. ' if again else '')+'Two pages and one tile more in Applications. No file of Peugeot\'s is changed. '+('Your drives stay. ' if now else '')+'It can be taken off completely at any time.')
        f = self.row()
        if s.get('trying'):
            self.button(f, 'End the trial', lambda: self.command(['try-end'], 'Ending the trial', self.after('install')), side='left')
        else:
            self.button(f, 'Update' if now and not again else 'Install', self.install, side='left')
            if not now:
                self.button(f, 'Only try it', lambda: self.needs_nac() and self.command(['try'], 'Showing Garage out of the memory', self.after('install', 'It is there until the next restart: Applications \u203a Vehicle Apps, the last tile.')), big=False, side='left')
        self.text(self.body, '\u201cOnly try it\u201d keeps nothing: a restart of the car\'s screen takes it away.' if not now else '' if again else f'You can go back to {now} later: \u201cMore\u201d.', 15, DIM, pady=(self.px(14), 0))

    def after(self, page, words=''):
        """the usual end of a command: said, and looked at once more. If it was not done, the page stays where the button was"""
        def then(code, text):
            wrong = reason(text) if code else ''
            if 'NO CONNECTION' in text:
                self.nac = self.state = None
            if code and (not self.nac or 'Nothing was done' in text):
                return self.go(self.page if self.nac else 'connect', wrong, False)

            def seen(code_, text_):                              # also after a failure: what is there now?
                self.state = state_of(text_) if not code_ else None
                self.go(self.page if code else page, wrong or words or 'Done.', not code)
            self.command(['status'], 'Looking once more', seen)
        return then

    def back(self):
        def then(code, text):
            there = 'The older version is there' in text         # it is, but it has to prove itself once more
            if code and not there:
                return self.after('more')(code, text)
            self.aim = re.search(r'This puts Garage (\S+)', text)[1]
            self.after('restart', 'The older version is there. It has to prove itself once more, like the first time.' if there else 'The older version is there, with all your drives. It counts from the next restart.')(0, text)
        if self.needs_nac():
            self.command(['back'], 'Putting the older version back', then)

    def install(self):
        self.aim = ''
        if self.needs_nac():
            done = self.after('restart', 'Garage is on the car. Its first start is a trial.')

            def then(code, text):                                # an install keeps the car's old garage.conf: what is chosen here goes there now
                if code:
                    return done(code, text)
                self.command(['settings'], 'Sending your settings to the car', lambda c, t: done(c, t))
            self.command(['install'], 'Installing Garage', then, more='Leave the laptop here until it is done.')

    def page_restart(self):
        self.title('Restart the car\'s screen')
        f = self.row()
        c = tk.Canvas(f, width=self.px(170), height=self.px(170), bg=BG, highlightthickness=0)
        c.pack(side='left', padx=(0, self.px(26)))
        p = self.px
        c.create_oval(p(35), p(35), p(135), p(135), fill=CARD, outline=LINE, width=p(3))
        c.create_oval(p(52), p(52), p(118), p(118), fill=SIDE, outline=LINE, width=p(2))
        c.create_arc(p(14), p(14), p(156), p(156), start=90, extent=-300, style='arc', outline=BLUE, width=p(7))
        c.create_text(p(85), p(85), text='15\u201320 s', fill=TEXT, font=self.font(17, True))
        g = tk.Frame(f, bg=BG)
        g.pack(side='left', anchor='n')
        for words in ('Hold the volume knob for 15 to 20 seconds, until the screen goes dark.', 'Wait until it has started again. Look at Garage: Applications \u203a Vehicle Apps, the last tile.', 'Leave the screen on for two minutes. Only then this start counts as good.'):
            self.text(g, words, 18, wide=480)
        self.button(self.body, 'It is on again', lambda: self.connect(None), pady=(self.px(8), 0))

    def page_keep(self):
        s = self.state or {}
        if self.done('keep'):
            return self.page_done()
        why = s.get('off', '')
        self.title('Does everything work?', 'Garage is there for this one start. \u201cKeep it\u201d switches it on for good.' if not why or why.startswith('only trial') else f'Garage is switched off: {why}.')
        f = self.row()
        self.button(f, 'Keep it', self.keep, side='left')
        self.button(f, 'Take it off again', self.take_off, big=False, side='left')

    def keep(self):
        def then(code, text):
            if code and ('was not confirmed' in text or 'still to come' in text):
                return self.go('again')
            self.after('done')(code, text) if not code else self.go('keep', reason(text), False)
        if self.needs_nac():
            self.command(['on'], 'Switching Garage on for good', then)

    def page_again(self):
        self.title('One more trial start', 'The last start does not count as good yet: the screen was on for less than two minutes, or something went wrong. Nothing is lost.')
        f = self.row()
        self.button(f, 'Another trial start', lambda: self.needs_nac() and self.command(['once'], 'Preparing one more trial start', self.after('restart', 'The next start is a trial start.')), side='left')
        self.button(f, 'Take it off again', self.take_off, big=False, side='left')

    def page_done(self):
        self.title('Garage is yours', 'It is there after every start from now on: Applications \u203a Vehicle Apps, the last tile.')
        for words in ('Now take the board out of the USB port and restart the car\'s screen once more. Then nobody else can get in over its Wi-Fi.', 'More pages, like the designs and the games, are switched on under \u201cSettings\u201d.', 'Come back with this window whenever you like: for the drives, for an update, or to take it off.'):
            self.text(self.body, words, 18)
        self.button(self.body, 'Close', self.close, pady=(self.px(10), 0))
        self.text(self.body, 'Garage is free. If you like it, you can buy me a coffee. It is optional and gives nothing extra.', 15, DIM, pady=(self.px(18), self.px(6)))
        self.button(self.body, '\u2615 Buy me a coffee', lambda: webbrowser.open(COFFEE), big=False)

    def page_settings(self):
        if not self.car:
            self.title('Settings', 'Choose your car first.')
            return self.button(self.body, 'Your car', lambda: self.go('car'))
        if not self.form or self.form[0] != self.car or any(c[0] not in self.form[2] for c in offered(self.car)):            # the values stay while you go from one side to the other
            now = values_of(self.car)
            more = {c[0]: tk.StringVar(value=now.get(c[0], '')) for c in offered(self.car)}
            more.update({k: tk.StringVar(value=now.get(k, '')) for k in ('price_kwh', 'price_litre', 'mass_kg')}, money=tk.StringVar(value=now.get('money') if now.get('money') in ('lei', '£') else '\u20ac'))
            if pictures(self.car):
                more['picture'] = tk.StringVar(value=now.get('picture', ''))
            self.form = (self.car, {k: tk.IntVar(value=v) for k, v in parts_of(self.car).items()}, more, now)
        _, parts, more, now = self.form
        self.title('Settings')
        tight = self.side_of_settings == 'values'                # up to eight rows, and what was said below them
        f = self.row(pady=(0, self.px(6 if tight else 14)))
        self.tab = tk.StringVar(value=self.side_of_settings)      # kept on the window: a variable that Python forgets leaves its buttons blank
        sides = [('pages', 'What Garage shows'), ('values', 'Values')]+([('picture', 'Car picture')] if 'picture' in more else [])
        if self.side_of_settings not in dict(sides):             # the car before had a picture to choose, this one has none
            self.side_of_settings = 'pages'
            self.tab.set('pages')
        for value, words in sides:
            self.pick(f, words, self.tab, value, lambda v=value: self.settings_side(v), side='left', padx=(0, self.px(8)))
        if self.side_of_settings == 'pages':
            self.text(self.body, 'Drives, battery or tank, consumption and range are always there. Blue ones come on top:', 15, DIM)
            for k, words, about in PARTS:
                f = self.row(pady=(0, self.px(3)))
                self.pick(f, words, parts[k], width=9, size=15, side='left', padx=(0, self.px(14)))
                tk.Label(f, text=about, font=self.font(15), fg=DIM, bg=BG).pack(side='left')
        elif self.side_of_settings == 'picture':
            self.text(self.body, 'The picture of your car on the page with the drive. Choose it only if the wrong car is shown: nothing else changes.', 15, DIM)
            for value, words in [('', 'Automatic'), *pictures(self.car)]:
                self.pick(self.body, words, more['picture'], value, width=22, size=15, anchor='w', pady=(0, self.px(3)))
        else:
            kind = kind_of(self.car)
            f = self.row(pady=(0, self.px(2)))
            tk.Label(f, text='Prices', font=self.font(16), fg=TEXT, bg=BG, width=20, anchor='w').pack(side='left')
            for name, words, fits in (('price_kwh', 'a kWh', BATTERIES), ('price_litre', 'a litre', FUELS)):
                if kind in fits or not kind:
                    tk.Label(f, text=words, font=self.font(15), fg=DIM, bg=BG).pack(side='left', padx=(0, self.px(6)))
                    tk.Entry(f, textvariable=more[name], font=self.font(16), fg=TEXT, bg=CARD, insertbackground=TEXT, relief='flat', width=6, justify='center').pack(side='left', ipady=self.px(3), padx=(0, self.px(12)))
            for value in ('\u20ac', 'lei', '£'):
                self.pick(f, value, more['money'], value, size=15, side='left', padx=(0, self.px(4)))
            self.text(self.body, 'Only until you set prices on the page Settings in the car. Empty: no costs are shown.', 13, DIM, pady=(0, self.px(6)))
            f = self.row(pady=(0, self.px(8)))
            tk.Label(f, text='Weight with driver, kg', font=self.font(16), fg=TEXT, bg=BG, width=20, anchor='w').pack(side='left')
            tk.Entry(f, textvariable=more['mass_kg'], font=self.font(16), fg=TEXT, bg=CARD, insertbackground=TEXT, relief='flat', width=6, justify='center').pack(side='left', ipady=self.px(3), padx=(0, self.px(12)))
            tk.Label(f, text=f'empty: about {own_mass(self.car)}' if own_mass(self.car) else 'empty: none is known for this car', font=self.font(13), fg=DIM, bg=BG).pack(side='left')
            for name, words, choices, counts, _ in offered(self.car):
                f = self.row(pady=(0, self.px(2)))
                tk.Label(f, text=words, font=self.font(16), fg=TEXT, bg=BG, width=20, anchor='w').pack(side='left')
                for value, said in choices:
                    self.pick(f, said, more[name], value, size=15, side='left', padx=(0, self.px(5))).configure(pady=self.px(1))
                tk.Label(f, text=WHEN[counts], font=self.font(13), fg=DIM, bg=BG).pack(side='left', padx=(self.px(8), 0))
        there = (self.state or {}).get('there')
        self.button(self.body, 'Send to the car' if there and self.nac else 'Keep these settings', self.save_settings, pady=(self.px(6 if tight else 14), 0)).configure(pady=self.px(8 if tight else 12))
        if not there:
            self.text(self.body, 'They go to the car with Garage.', 15, DIM)

    def settings_side(self, value):
        self.side_of_settings = value
        self.go('settings')

    def save_settings(self):
        if not self.may():
            return
        car, parts, more, now = self.form
        values = {name: var.get() for name, var in more.items()}
        for name, words in (('price_kwh', 'a kWh'), ('price_litre', 'a litre')):
            if name in values:
                values[name] = price(values[name])
                if values[name] is None:
                    self.side_of_settings = 'values'
                    return self.warn(f'The price of {words} is a number like 1.30, up to 99.99. Nothing was saved.')
        values['mass_kg'] = weight(values['mass_kg'])
        if values['mass_kg'] is None:
            self.side_of_settings = 'values'
            return self.warn('The weight is a whole number of kg from 800 to 3500, or nothing. Nothing was saved.')
        later = [words for name, words, _, counts, _ in offered(car) if counts == 'install' and values[name] != now.get(name, '')]
        keep_parts(car, {k: bool(v.get()) for k, v in parts.items()}, list(values.items()))
        (G.WS/car/'settings-chosen').write_bytes(b'')
        self.form = None
        said = f' {", ".join(later)}: with the next Install.' if later else ''
        if (self.state or {}).get('there') and self.nac:
            return self.command(['settings'], 'Sending your settings to the car', self.after('settings', 'They are on the car. They count when Garage is opened the next time, some after a restart of the car\'s screen.' + said))
        self.go(self.next(), 'Your settings are kept. They go to the car with Garage.')

    def page_mods(self):
        self.title('Mods', f'nac_unchained {mods_version()} by Omelnyk55; 28 and 29 are ours. At your own risk.')
        if not mods_ready():
            self.text(self.body, 'First the mods come onto this PC, from their authors. This needs the internet: do it before this laptop goes to the car\'s Wi-Fi.', 16)
            return self.button(self.body, 'Download the mods', self.mods_fetch)
        if not self.mods_seen or self.mods_seen[0] != self.car:
            self.text(self.body, 'They are on this PC. Now a look at which of them the car has: the car parked, the phone unplugged.', 16)
            return self.button(self.body, 'Look at the car', self.mods_look)
        _, on, kept, release, seen = self.mods_seen
        self.__dict__.pop('base', None)
        cameras = cameras_for(self.car, seen)
        both = sorted(set(on) & set(M.CAMS))
        if len(both) > 1:                                        # put there by hand: two programs cannot draw one camera
            self.text(self.body, f'Two camera mods are on this car ({" and ".join(both)}). Only one can draw the camera: \u201cRemove the old mods\u201d, restart the screen, then install.', 16, WARN)
            return self.button(self.body, 'Remove the old mods', self.mods_remove)
        count = seen[0] if seen[0] != '?' else str(M.CARS_CAMERAS.get(self.car, '?'))
        self.text(self.body, {'1': 'This car has one rear camera (VisioPark 1). Only one camera mod.', '2': 'This car has a front and a rear camera (VisioPark 2). 08 for two cameras is new and not yet tried in a car. 28 is tried in a 508.'}.get(
            count, '08 is for one rear camera (VisioPark 1) and, new, for two (VisioPark 2). 28 only for two: there 08 is new and not yet tried in a car, 28 is tried in a 508. Only one camera mod.'), 14, WARN, pady=(0, self.px(4)))
        if on:
            of = f'nac_unchained {mods_version()}' if release == M.releases()[0][0] else 'an older or mixed version'
            self.text(self.body, f'On the car: {", ".join(on)} ({of}). To install them again: remove the old mods, restart, install.', 14, GREEN, pady=(0, self.px(6)))
        if cameras:
            f = self.row(pady=(0, self.px(5)))
            self.text(f, 'Camera:', 14, DIM, side='left', pady=0)
            for value, words in [('', 'none')]+[(n, {'08': '08 (VP1 and VP2)', '28': '28 (other choice for VP2)'}[n]+('  \u2713 on the car' if n in on else '')) for n in cameras]:
                self.pick(f, words, self.camera, value, size=13, side='left', padx=(self.px(6), 0))
        grid = tk.Frame(self.body, bg=BG)
        grid.pack(anchor='w')
        numbers, columns = [n for n in mods_for(self.car) if n not in M.CAMS], [tk.Frame(grid, bg=BG), tk.Frame(grid, bg=BG)]
        for column in columns:
            column.pack(side='left', anchor='n', padx=(0, self.px(6)))
        for i, n in enumerate(numbers):
            c = self.pick(columns[i//((len(numbers)+1)//2)], f'{n}  {MODS[n]}'+('  \u2713 on the car' if n in on else ''), self.ticks[n], size=14, width=36, pady=(0, self.px(3)))
            c.configure(anchor='w')
        bases = [] if self.car in M.BASE or self.car in M.CLUSTERS or '06' in on else sorted(x.stem[5:] for x in (M.folder_of(M.releases()[0][0], '06')/'bases').glob('base-*.config'))
        if bases:                                                # mod 06 asks which car the cluster is from; a car it does not know by name is asked here
            self.text(self.body, 'For 06: which instrument cluster is yours?', 14, DIM, pady=(self.px(4), self.px(2)))
            chosen_ = G.WS/self.car/'mods/base.txt'
            self.base = tk.StringVar(value=chosen_.read_text(encoding='utf-8').strip() if chosen_.exists() else '')
            f = self.row(pady=0)
            for i, value in enumerate(['', *bases]):
                if i == 4:
                    f = self.row(pady=(self.px(3), 0))
                self.pick(f, value or 'none of these', self.base, value, size=13, side='left', padx=(0, self.px(4)))
        notes = ['08 looks different from the version before (buttons on the left, more contrast): Mods \u203a Adjust, Buttons: bottom, Contrast: 0.'] if '08' in cameras else []
        if '28' in cameras:
            notes.append('28: press the Car key twice to see the camera. It stretches the reversing picture; two knob restarts in a row switch it off.')
        if '10' in numbers and '08' in cameras:
            notes.append('10 with 08 on two cameras: hold the Car key 2 seconds for the camera.')
        notes.append('29 needs 03. 04 and 06 never together.')
        self.text(self.body, ' '.join(notes), 13, DIM, pady=(self.px(6), self.px(4)))
        f = self.row()
        self.button(f, 'Install the ticked mods', self.mods_install, side='left').configure(pady=self.px(5))
        if on:
            self.button(f, 'Remove the old mods', self.mods_remove, big=False, side='left')
        self.button(f, 'Look again', self.mods_look, big=False, side='left')

    def mods_line(self, *words):
        python = Path(sys.executable).with_name('python.exe')
        return [str(python if python.exists() else sys.executable), '-I', '-u', '-X', 'utf8', str(MODS_PY), *words]

    def mods_fetch(self):
        def then(code, text):
            self.go('mods', reason(text) if code else 'The mods are on this PC.', not code)
        self.command(['fetch'], 'Downloading the mods', then, line=self.mods_line('fetch'), more='Some minutes.')

    def mods_ok(self):
        """connected, and a backup to fall back on"""
        if not self.needs_nac():
            return False
        age = backup_age(self.car)
        if age is None or age > G.FRESH:
            self.go('backup', 'The mods need a fresh backup first.', False)
            return False
        return True

    def mods_look(self, note=''):
        if not self.mods_ok():
            return

        def then(code, text):
            if code:
                self.mods_seen = None
                return self.go('mods', reason(text), False)
            found = {k: (re.search(rf'^{k}((?: \d\d)*) *$', text, re.M) or [None, ''])[1].split() for k in ('ON', 'KEPT')}
            seen = tuple((re.search(rf'^{k} (\S+)', text, re.M) or [None, '?'])[1] for k in ('CAMERAS', 'SCREEN', 'FIRMWARE'))
            self.mods_seen = (self.car, found['ON'], found['KEPT'], (re.search(r'^OF (\S+)', text, re.M) or [None, '-'])[1], seen)
            ticked = self.wanted[1] if self.wanted and self.wanted[0] == self.car else {*found['ON'], *found['KEPT']}
            self.ticks = {n: tk.IntVar(value=int(n in ticked)) for n in MODS}
            fit = cameras_for(self.car, seen)
            self.camera = tk.StringVar(value=next((n for n in [*found['ON'], *sorted(ticked)] if n in ticked and n in fit), ''))
            self.go('mods', note)
        self.command(['list'], 'Looking at the mods on the car', then, line=self.mods_line(self.car, 'list'))

    def picked(self):
        """the ticked numbers and the camera of the one choice"""
        fit = cameras_for(self.car, self.mods_seen[4])
        return sorted([n for n in mods_for(self.car) if n not in M.CAMS and self.ticks[n].get()]+([self.camera.get()] if self.camera.get() in fit else []))

    def mods_remove(self):
        self.wanted = (self.car, set(self.picked()))
        self.mods_do(['remove'], 'Removing the old mods', 'The old mods are off. Restart the car\'s screen (hold the volume knob until it goes dark). Then \u201cLook at the car\u201d and \u201cInstall the ticked mods\u201d: your ticks are kept.')

    def mods_install(self):
        _, on, kept, release, _ = self.mods_seen
        ticked = self.picked()
        words = [f'+{n}' for n in ticked if n not in on]+[f'-{n}' for n in kept if n not in ticked and n not in on]
        if on and (release != M.releases()[0][0] or set(on)-set(kept) or set(on)-set(ticked)):
            return self.warn('The mods on the car have to go first: \u201cRemove the old mods\u201d, restart the screen, then install. Your ticks are kept.')
        if not [n for n in ticked if n not in on]:
            return self.warn('Those are on the car already. To install them again, first \u201cRemove the old mods\u201d.' if ticked else 'Nothing is ticked.')
        if '+06' in words and hasattr(self, 'base'):
            f = G.WS/self.car/'mods/base.txt'
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_text(self.base.get()+'\n', encoding='utf-8')
        self.mods_do(['install', *words], 'Installing the mods', 'They are installed. Restart the car\'s screen (hold the volume knob until it goes dark), and try them.')

    def mods_do(self, words, doing, done):
        if not self.mods_ok():
            return

        def then(code, text):
            if code:
                return self.go('mods', reason(text), False)
            self.mods_seen = None
            if words[0] == 'install':
                self.wanted = None
            self.go('mods', done)
        self.command(words, doing, then, line=self.mods_line(self.car, *words), more='This takes some minutes. Leave the car and the laptop as they are.')

    def page_more(self):
        self.title('More')
        s = self.state or {}
        rows = [('Look again', 'How is Garage doing?', self.look_again), ('Copy my drives', 'All drives that the car has kept, onto this PC', lambda: self.simply(['data'], 'Copying your drives', 'They are in ')),
                ('Go back', f"To version {s['before']}, the one before" if s.get('before') else 'To the version that was there before', self.back)]
        rows += [('Switch off', 'Without Garage from the next start on. Everything is kept', lambda: self.simply(['off'], 'Switching Garage off'))] if s.get('on') else [('Switch on', 'For good, after a trial start that went well', self.keep)]
        rows += [('Safety net off', 'It only watches then, and switches nothing off', lambda: self.simply(['rescue', 'watch'], 'Switching the safety net off')) if re.match(r'on\b', s.get('recovery', '')) else
                 ('Safety net on', 'Garage goes off after 2 failed starts in a row, all mods after 3', lambda: self.simply(['rescue', 'on'], 'Switching the safety net on')),
                 ('Mods on again', 'What the safety net has switched off', lambda: self.simply(['rescue', 'undo'], 'Switching on again')), ('Take it off', 'Garage goes, your drives stay on the car', self.take_off)]
        for words, more, do in rows:
            f = self.row(pady=(0, self.px(4)))
            self.button(f, words, do, big=False, side='left').configure(width=14)
            tk.Label(f, text=more, font=self.font(16), fg=DIM, bg=BG).pack(side='left')

    def look_again(self):
        self.connect('more') if not self.nac else self.status('more')

    def simply(self, words, doing, where=''):
        if not self.needs_nac():
            return
        good = {'data': f'Your drives are on this PC: {G.WS/self.car/"garage-data"}' if where else ''}.get(words[0], '')
        self.command(words, doing, self.after('more', good))

    def take_off(self):
        if self.needs_nac():
            net = ' The safety net stays on, for the mods.' if re.match(r'on\b', (self.state or {}).get('recovery', '')) else ''
            self.command(['uninstall'], 'Taking Garage off', self.after('more', 'Garage is off the car. Restart the car\'s screen: then its own pages are back. Your drives are still there, in case you come back.'+net))

    # ---- commands
    def may(self):
        return not self.job

    def needs_nac(self):
        if not self.may():
            return False
        if self.nac:
            return True
        self.go('connect', 'Please connect to the car first.', False)
        return False

    def python_line(self, *words):
        python = Path(sys.executable).with_name('python.exe')    # with pythonw.exe there would be no output
        return [str(python if python.exists() else sys.executable), '-I', '-u', '-X', 'utf8', str(HERE/'garage.py'), *words]

    def command(self, words, doing, then, line=None, more=''):
        if not self.may():
            return
        if self.nac and words[:1] and words[0] in CHANGES and link_of(self.car) == 'wifi':
            car, nac = self.car, self.nac

            def work():
                try:
                    wrong = weak(car, nac)
                except (Exception, SystemExit) as e:
                    wrong = f'The connection could not be looked at ({e}). Nothing was begun.'
                self.events.put(('checked', wrong, (words, doing, then, line, more)))
            self.waiting('Checking the connection', 'A few short looks before anything is changed.')
            self.job = threading.Thread(target=work, daemon=True)
            return self.job.start()
        self.run_command(words, doing, then, line, more)

    def run_command(self, words, doing, then, line=None, more=''):
        python = Path(sys.executable).with_name('python.exe')    # with pythonw.exe there would be no output
        self.then, self.doing, self.more = then, doing, more
        self.job = Job(line or self.python_line(self.car, *words), {**os.environ, 'GARAGE_WINDOW': '1', **({'NAC_ADDRESS': self.nac} if self.nac else {})}, self.events)
        self.waiting(doing, more)
        self.job.start()

    def waiting(self, doing, more=''):
        for w in [*self.body.winfo_children(), *self.foot.winfo_children()]:
            w.destroy()
        self.title(doing+' \u2026', more)
        self.bar = tk.Canvas(self.body, width=self.px(560), height=self.px(6), bg=CARD, highlightthickness=0)
        self.bar.pack(anchor='w')
        self.line = self.text(self.body, '', 15, DIM, pady=(self.px(16), 0))

    def look(self):
        """ten times a second: what the background has to say"""
        try:
            self.hear()
        except Exception as e:                                   # a fault in this window: it goes on, and what was said stays readable
            if self.job and not self.job.is_alive():
                self.job = self.then = None
            self.said += '\n'+traceback.format_exc()
            if not self.job:
                self.go('connect' if self.car else 'car', f'Something went wrong in this window ({e}). Nothing more was done. Please connect again: then it shows how the car\'s screen is.', False)
        finally:
            self.root.after(100, self.look)

    def hear(self):
        try:
            while True:
                what, *more = self.events.get_nowait()
                if what == 'text':
                    self.said = more[0]
                    lines = [x.strip() for x in plain(more[0]).splitlines() if x.strip()]
                    if lines and self.line.winfo_exists():
                        self.line.configure(text=lines[-1][:200])
                elif what == 'ask':
                    self.asked(more[0])
                elif what == 'found':
                    self.found(*more)
                elif what == 'checked':
                    wrong, args = more
                    self.job = None
                    if wrong:
                        self.go(self.page, wrong, False)
                    else:
                        self.run_command(*args)
                else:
                    self.said, self.job, self.closing = more[1], None, False
                    then, self.then = self.then, None
                    then(*more)
        except queue.Empty:
            pass
        if self.job and getattr(self, 'bar', None) and self.bar.winfo_exists():
            w, at = self.px(560), (time.time()*.5) % 1
            self.bar.delete('all')
            self.bar.create_rectangle(w*(at*1.3-.3), 0, w*at*1.3, self.px(6), fill=BLUE, outline='')

    def asked(self, words):
        """garage.py's own question, in its own words"""
        self.closing = False
        for w in [*self.body.winfo_children(), *self.foot.winfo_children()]:
            w.destroy()
        self.title('Shall I go on?')
        self.text(self.body, ' '.join(plain(words).split('\n')).replace('  ', ' '), 18, pady=(0, self.px(22)))
        f = self.row()
        self.yes = self.button(f, 'Yes, go on', lambda: self.answer(True), side='left')
        self.no = self.button(f, 'No', lambda: self.answer(False), big=False, side='left')

    def answer(self, yes):
        if self.job:
            self.waiting(self.doing, self.more if yes else '')
            self.job.answer(yes)

    def close(self):
        if self.job and not self.closing:
            self.closing = True                                  # the second click closes
            words = 'Something is still running. Please wait until it is done. (Once more on X closes the window; the car finishes by itself what was begun.)'
            if self.line.winfo_exists():
                self.line.configure(text=words)
            else:                                                # a question is on the window: closing it is a no
                self.text(self.body, 'Please say yes or no first. (Once more on X closes the window, and nothing is done.)', 16, WARN, pady=(self.px(16), 0))
            return
        self.root.destroy()


if __name__ == '__main__':
    Window(sys.argv[1] if len(sys.argv) > 1 and re.fullmatch(G.NAME, sys.argv[1]) else '').root.mainloop()
