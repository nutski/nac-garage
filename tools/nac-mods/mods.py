"""mods.cmd CAR COMMAND  - changes the release of nac_unchained on the car's NAC, over the board's Wi-Fi.

  status [NN]          which mods are there, of which release, what is set differently from the author; what complains   (changes nothing)
                       With a number: all that this mod says about itself
  remove               1. keeps your settings on this PC, then removes all mods with the author's own uninstallers. Then: restart the NAC
  check                2. after the restart: is every place as Peugeot made it?                                          (changes nothing)
  install [RELEASE] [+NN ...] [-NN ...]
                       3. the same mods again, out of ONE release (the newest one kept here), with your settings. "+10" adds mod 10,
                          also later: what is there already stays as it is. "-10" leaves mod 10 out: for a way back to how it was
                          before that mod. Then: restart the NAC. Of the camera mods 08 and 28 only one can be on a car
  off NN | on NN       one mod off or on without removing it, as the switch in Garage does it. For a mod of our own (28, 30) that has switched itself
                       off, "on" is a new try. Then: restart the NAC
  map [NUMBER]         how high the phone's map sits on the instrument cluster (mod 06): 0 to 100, a larger number moves it up. Without a
                       number it only says what is set. No restart: unplug the phone and plug it in again
                       (releases before 2.0; since 2.0 the map is moved in Garage, on the page Adjust)
  fetch                (no CAR) downloads nac_unchained from its author, always the release in known.json, and completes mod 28. Needs the
                       internet: do it before the PC joins the board's Wi-Fi
  list                 which mods are on the NAC, in one line each for the installer window                                         (changes nothing)
  keep                 takes the present state of the folder nac_unchained as a new release (after a "git pull"). Only on this PC

Our own mods lie in tools\\nac-mods\\own and go with every release (28: the camera of a car with two cameras, front and rear; 29: battery, range and
outside temperature in the corner of Android Auto and CarPlay, for both cars, needs mod 03 and Garage 2.4). Since nac_unchained 2.2 mod 08 draws the camera of both kinds of car:
"install +28" leaves 08 out, "install +08" leaves 28 out.
CAR is 508 or e2008. The way back to an older release: remove, restart, install OLDER -10 -29 (e2008: also +08), restart. What was on the car last:
243e08b on the 508, 1e07ce8 on the e-2008. The kept releases are in tools\\nac-mods\\releases.
All of it needs the car parked and the phone unplugged; "remove" and "install" also a backup that is not older than 14 days."""
import datetime
import hashlib
import importlib.util
import io
import json
import os
import re
import shutil
import ssl
import subprocess
import sys
import tarfile
import urllib.request
import zipfile
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
_spec = importlib.util.spec_from_file_location('garage', HERE.parents[1]/'garage/tools/garage.py')
G = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(G)                                     # the connection, "is it the right NAC", the lock: as for Garage
CLI = './mods.sh' if sys.platform == 'darwin' else 'mods.cmd'
G.LOOK = (CLI if sys.platform == 'darwin' else r'.\mods.cmd')+' {car} status'
RELEASES = Path(os.environ.get('MODS_TEST_RELEASES', HERE/'releases'))
OPENED = RELEASES.parent/'opened'                               # since 2.0 a mod's files are packed; open.py unpacks them here, to be compared and tested. Never sent to a car
OWN = Path(os.environ.get('MODS_TEST_OWN', HERE/'own'))          # our own mods, built like those of nac_unchained but no part of it
CLONE = HERE.parents[1]/'nac_unchained'
KNOWN = HERE/'known.json'                                       # the release that "fetch" gets: its commit, the checksum of its files, of each feature-apply.sh
# where our own mods are: in the public repository each in the folder that explains it
OWNS = [OWN] if 'MODS_TEST_OWN' in os.environ else [OWN, HERE.parents[1]/'vp2-camera', HERE.parents[1]/'aa-corner']
P = '/var/temp/NAC_UNCHAINED'
N = '/opt/nac-unchained'
F = N+'/features'
CAMS = ('08', '28')                                        # the camera mods: only one of them on a car. The one that is added takes the place of the others
CAMERA = {}                                                     # whose camera a mod of one car draws: none here
CARS_CAMERAS = {'508': 2, 'e2008': 1}                           # one at the back (VisioPark 1) or a front and a rear one (VisioPark 2); any other car is asked (car_info)
CAMERA_FW = '44.07.33.32'                                       # our mod 28 is made for this firmware only
BASE = {'508': ('cirocco-508', 'cirocco'), 'e2008': ('visteon-2008', 'visteon')}      # which instrument cluster, for mod 06: since 2.0 there is a base for each car, before one for each maker
CLUSTERS = {'508-pse': BASE['508'], '508-diesel': BASE['508']}
LAYOUT = re.compile(r'(CARPLAY_)?(PICTURE|CROP_[A-Z_]+)|SRC_[A-Z]+|FULL_HEIGHT|SIZE_[A-Z]+|EXTRA')      # mod 06: how the maps are laid out. Since 2.0 in another way
NEEDS = {'29': '03'}                                            # the corner lies in the climate band that mod 03 makes invisible
ROOM = 45000                                                    # kB that must be free in /opt and /var, one partition
# How high the phone's map sits on the cluster (inset_bottom in mod 06's line PICTURE), if the author's own value, 8, still stands there.
# 508: what owners of a 508 recommend for Google Maps, https://github.com/Omelnyk55/nac_unchained/issues/28 and the README of mod 06. Waze: 100
MAP = {'508': '60'}
# What is switched on in a mod that is new on the car, where it is not everything (the user's choice, 30 December 2026). Mod 10 since release 2.1: only the Navi key, which opens
# the phone as it was left, and the repair of the covers' memory. What is shown on the instrument cluster stays as it is; all of it can be switched in Garage: Mods, Adjust
CHOSEN = {'10': ('NAVI_KEY', {'CARPLAY_TEXT': '0', 'CARPLAY_COVER': '0', 'COVER_FRESH': '0', 'AA_TRACK_TEXT': '0'}, 'only the Navi key (it opens Android Auto or CarPlay) and the memory repair are on')}
stop = G.stop


# ---- releases on this PC ----
def releases():
    """newest first: [(name, when), ...]"""
    found = [(f.name, (f/'RELEASE').read_text(encoding='utf-8').split()[1]) for f in RELEASES.iterdir() if (f/'RELEASE').exists()] if RELEASES.is_dir() else []
    return sorted(found, key=lambda r: r[1], reverse=True)


def known_entry(release):
    """what known.json says about a release, {} if nothing"""
    if not KNOWN.exists():
        return {}
    k = json.loads(KNOWN.read_text(encoding='utf-8'))
    return next((x for x in [k, *k.get('older', [])] if x['release'] == release), {})


def all_releases():
    """releases() and those that known.json knows and this PC does not keep: a car may still have one of them"""
    here = releases()
    if not KNOWN.exists():
        return here
    k = json.loads(KNOWN.read_text(encoding='utf-8'))
    more = [(x['release'], x['when']) for x in k.get('older', []) if x['release'] not in dict(here)]
    return sorted(here+more, key=lambda r: r[1], reverse=True)


def fetched():
    """the release that known.json names, or a newer one, is on this PC"""
    k = json.loads(KNOWN.read_text(encoding='utf-8')) if KNOWN.exists() else {}
    return bool(releases()) and releases()[0][1] >= k.get('when', '')


def own(n):
    return next((d for o in OWNS for d in o.glob(n+'_*') if d.is_dir()), None)


def folder_of(release, n):
    return next(iter((RELEASES/release).glob(n+'_*')), None) or own(n)


def fits(release, n):
    """our own mods need the part of the framework that recognises the firmware; releases before 9aaf8af don't have it"""
    return not own(n) or (RELEASES/release/'_framework/fw-detect.sh').exists()


def plain(data):
    return data.replace(b'\r\n', b'\n')


def release_of(n, script):
    """the releases that have exactly this feature-apply.sh"""
    same = []
    for name, _ in all_releases():
        if mark_of(name, n) == hashlib.md5(plain(script)).hexdigest():
            same.append(name)
    return same


def mark_of(release, n):
    """the md5 of this release's feature-apply.sh: opened on this PC, or, where it is packed and cannot be opened, out of known.json"""
    d, k = folder_of(release, n), known_entry(release)
    if k and not own(n) and (not d or (d/'pack.bin').exists() and not (OPENED/release/d.name/'payload/feature-apply.sh').exists()):
        return k['scripts'].get(n)
    script = script_of(release, n)
    return None if script is None else hashlib.md5(script).hexdigest()


def script_of(release, n):
    """this release's feature-apply.sh, also when it is packed"""
    d = folder_of(release, n)
    if not d:
        return None
    f = OPENED/release/d.name/'payload/feature-apply.sh' if (d/'pack.bin').exists() else d/'payload/feature-apply.sh'
    if not f.exists():
        stop(f'Release {release} is packed and was not opened on this PC yet. First: python tools\\nac-mods\\open.py {release}')
    return plain(f.read_bytes())


def clusters(car):
    """the ready settings of mod 06 that fit this car's instrument cluster, the newest way first. Another car: what was chosen, else none"""
    if car in BASE:
        return BASE[car]
    f = G.WS/car/'mods/base.txt'
    return CLUSTERS.get(car) or ((f.read_text(encoding='utf-8').strip(),) if f.exists() else ('',))


def base_of(release, car):
    d, those = folder_of(release, '06'), clusters(car)
    return next((b for b in those if d and (d/f'bases/base-{b}.config').exists()), those[-1])


def chosen_for(release, n, car):
    """(the settings of a mod that is new on the car, in words)"""
    sign, settings, words_ = CHOSEN.get(n, ('', {}, ''))
    return (dict(settings), words_) if sign and sign in values(standard(release, n, car)) else ({}, '')


def standard(release, n, car):
    d = folder_of(release, n)
    f = d/f'bases/base-{base_of(release, car)}.config' if n == '06' and base_of(release, car) else d/'payload/config'
    return plain(f.read_bytes()).decode('utf-8', 'replace') if f.exists() else ''


# ---- settings: only what differs from the author's own values is taken over ----
LINE = re.compile(r'^([A-Z][A-Z0-9_]*)=(.*?)[ \t]*$', re.M)


AUTO = re.compile(r'^(SIZE_[A-Z]+)=(\d+,\d+) +# auto: \2 - .*$', re.M)      # a number that mod 06's installer has read from the NAC: not one of yours


def values(text):
    return {m[1]: m[2] for m in LINE.finditer(AUTO.sub(r'\1=auto', text)) if m[1] != 'CONFIG_VERSION'}


def words(value):
    """'"a=1 b=2"' -> {a: 1, b: 2}; None if it is something else"""
    w = value.strip('"').split()
    return {x.split('=', 1)[0]: x.split('=', 1)[1] for x in w} if value[:1] == '"' and w and all('=' in x for x in w) else None


def differences(mine, author):
    """{KEY: value} or {KEY: {word: value}}"""
    a, b, out = values(mine), values(author), {}
    for k, v in a.items():
        if b.get(k) == v:
            continue
        wa, wb = words(v), words(b.get(k, ''))
        out[k] = {x: y for x, y in wa.items() if wb.get(x) != y} if wa and wb else v
    return out


def with_settings(text, changed):
    """(the new release's file with these values in it, what it has no place for)"""
    lost, have = [], values(text)
    for k, v in changed.items():
        if k not in have:
            lost.append(k)
            continue
        if isinstance(v, dict):
            w = words(have[k])
            if w is None:
                lost.append(k)
                continue
            v = '"'+' '.join(f'{x}={y}' for x, y in {**w, **v}.items())+'"'
        text = re.sub(rf'^{k}=.*$', lambda _: f'{k}={v}', text, count=1, flags=re.M)
    return text, lost


# ---- mod 06: the layout of the maps before 2.0 and since ----
def in_cuts(config):
    """since 2.0: CROP_... and SIZE_..., with numbers made for each car. Numbers of the old way mean nothing there, and the other way round"""
    return bool(re.search(r'^#?(CARPLAY_)?CROP_FULL=', config, re.M))


def layout_from_before(car, cuts):
    """the layout you had the last time with this kind of release, out of the readings on this PC"""
    for f in sorted((G.WS/car/'mods').glob('before-*.json'), reverse=True):
        six = json.loads(f.read_text(encoding='utf-8'))['mods'].get('06')
        if six and six.get('changed') is not None and in_cuts(six['config']) == cuts:
            return {k: v for k, v in six['changed'].items() if LAYOUT.fullmatch(k)}
    return {}


def last_time(car, n):
    """the settings of a mod that is not among those of today, out of the readings on this PC: for the way back from 30 to 08"""
    for f in sorted((G.WS/car/'mods').glob('before-*.json'), reverse=True):
        old = json.loads(f.read_text(encoding='utf-8'))['mods'].get(n)
        if old and old.get('changed') is not None:
            return {**old, 'off': False}
    return None


def moved(car, release, old):
    """(settings of mod 06 for this release, the layout that is left behind): only when it goes from one way to the other"""
    mine, cuts = old['changed'], in_cuts(standard(release, '06', car))
    if mine is None or not old.get('config') or in_cuts(old['config']) == cuts:
        return mine, {}
    return ({**{k: v for k, v in mine.items() if not LAYOUT.fullmatch(k)}, **layout_from_before(car, cuts)},
            {k: v for k, v in mine.items() if LAYOUT.fullmatch(k)})


# ---- how high the phone's map sits on the cluster (releases before 2.0) ----
def chosen(car):
    """what was set with "map" the last time, else what owners of this car recommend, else nothing"""
    f = G.WS/car/'mods/map.txt'
    return f.read_text(encoding='utf-8').strip() if f.exists() else MAP.get(car)


def keep_number(car, number):
    """so that the next installation of the mods sets it again"""
    f = G.WS/car/'mods/map.txt'
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text(number+'\n', encoding='utf-8')


def height(config):
    return (words(values(config).get('PICTURE', '')) or {}).get('inset_bottom')


def raised(car, release, changed):
    """mod 06's settings with that height, unless there is one of your own already"""
    mine, number = (changed or {}).get('PICTURE', {}), chosen(car)
    if in_cuts(standard(release, '06', car)):                    # there the height is right for each car
        return changed
    if number in (None, height(standard(release, '06', car))) or not isinstance(mine, dict) or 'inset_bottom' in mine:
        return changed
    return {**(changed or {}), 'PICTURE': {**mine, 'inset_bottom': number}}


# ---- the NAC ----
def look(car):
    """what is there: {NN: {place, script, config, off, tripped, release, changed}}, or a stop"""
    code, out = G.ssh(car, G.right_nac(car)+f'cd {F} 2>/dev/null || exit 75; L=$(ls -d [0-9][0-9]-*/feature-apply.sh [0-9][0-9]-*/config [0-9][0-9]-*/DISABLED [0-9][0-9]-*/state/tripped 2>/dev/null); '
                           '[ -n "$L" ] || { ls -d [0-9][0-9]-* >/dev/null 2>&1 && exit 78; exit 75; }; tar -cf - $L')
    if code == 75:
        return {}, b''
    if code == 78:
        stop('Of a mod only an empty folder is left on this NAC: its uninstaller did not finish. The NAC works without it.\n'
             'Please change nothing more, and show this to Claude first.')
    G.told(car, code, b'')
    mods = {}
    try:
        with tarfile.open(fileobj=io.BytesIO(out)) as tar:
            for m in tar:
                place, _, name = m.name.partition('/')
                mod = mods.setdefault(place[:2], {'place': place, 'off': False, 'tripped': False, 'script': b'', 'config': ''})
                data = tar.extractfile(m).read() if m.isfile() else b''
                if name == 'DISABLED':
                    mod['off'] = True
                elif name == 'state/tripped':
                    mod['tripped'] = re.sub(r'[^A-Za-z0-9 .,:()-]', '', plain(data).decode('utf-8', 'replace').split('\n')[0])[:120].strip() or 'it does not say why'
                elif name == 'config':
                    mod['config'] = plain(data).decode('utf-8', 'replace')
                else:
                    mod['script'] = data
    except tarfile.TarError:
        mods = {}
    if code or not mods or not out.endswith(bytes(1024)):
        stop('The NAC did not say completely what is there. Nothing was changed. Please try again.')
    for n, mod in mods.items():
        mod['release'] = release_of(n, mod['script'])
        like = mod['release'][0] if mod['release'] else releases()[0][0] if own(n) else None              # an older version of our own: compared with the one on this PC
        if like and not folder_of(like, n):                      # a release that is only known from known.json: compared with the newest one here
            like = releases()[0][0] if releases() else None
        mod['changed'] = differences(mod['config'], standard(like, n, car)) if like else None
    return mods, out


def car_info(car):
    """{'cameras': 1 | 2 | None, 'screen': its width | None, 'firmware': '44.07.33.32' | ''}: only read. How many cameras, as the author's own
    installer finds it: the camera program has libVP1.so or libVP2.so loaded"""
    cmd = ("p=$(systemctl show --no-pager -p MainPID ovip-parking-aid.service 2>/dev/null | sed -n 's/^MainPID=//p'); c=none; "
           "case $p in ''|0|*[!0-9]*) ;; *) if grep -q '/libVP2\\.so' /proc/$p/maps 2>/dev/null; then c=2; elif grep -q '/libVP1\\.so' /proc/$p/maps 2>/dev/null; then c=1; fi ;; esac; "
           "echo \"CAMERAS $c\"; echo \"SCREEN $(cut -d, -f1 /sys/class/graphics/fb0/virtual_size 2>/dev/null)\"; sed -n 's/^BUILD_ID=/BUILD /p' /etc/os-release; exit 0")
    code, out = G.ssh(car, G.right_nac(car)+cmd)
    G.told(car, code, b'')
    text = out.decode('utf-8', 'replace')
    cameras, screen, build = (re.search(x, text, re.M) for x in (r'^CAMERAS ([12])\b', r'^SCREEN (\d+)', r'^BUILD (.*)$'))
    firmware = re.sub(r'[^0-9.]', '', (build[1].split('NAC_SOC_SYS_')+[''])[1].split('_')[0]) if build else ''
    return {'cameras': int(cameras[1]) if cameras else CARS_CAMERAS.get(car), 'screen': int(screen[1]) if screen else None, 'firmware': firmware}


def said(changed):
    return '; '.join(f'{k}={" ".join(f"{x}={y}" for x, y in v.items()) if isinstance(v, dict) else v}' for k, v in changed.items()) or 'as the author made it'


def said_of(mod):
    return 'of a release that is not on this PC' if mod['changed'] is None else said(mod['changed'])


def common(mods):
    """releases that all of these belong to (our own mods go with every one)"""
    all_ = [set(m['release']) for n, m in mods.items() if not own(n)]
    return [r for r, _ in all_releases() if mods and all(r in s for s in all_)]


def origin(n, mod):
    if own(n):
        return 'our own' if mod['release'] else f'our own, another version than on this PC ("install +{n}" brings that one)'
    return '/'.join(mod['release']) or 'unknown release'


def status(car, *which):
    settle(car)
    mods, _ = look(car)
    if which:
        if which[0] not in mods:
            stop(f'There is no mod {which[0]} on this NAC. There are: {", ".join(sorted(mods)) or "no mods"}.')
        code, out = G.ssh(car, G.right_nac(car)+f"sh {F}/{mods[which[0]]['place']}/feature-apply.sh --status 2>&1 </dev/null; exit 0")
        G.told(car, code, b'')
        print('\n'+out.decode('utf-8', 'replace').strip())
        return
    if not mods:
        print('\nNo mod of nac_unchained is on this NAC.')
        return
    print()
    for n, m in sorted(mods.items()):
        print(f"  {m['place']:22} {'OFF' if m['off'] else 'on ':4} {'STEPPED ASIDE BY ITSELF  ' if m['tripped'] else ''}{origin(n, m)}   settings: {said_of(m)}")
        if m['tripped']:
            print(f"      why: {m['tripped']}{f'. A new try: {CLI} {car} on {n}' if own(n) and not m['off'] else ''}")
    same = common(mods)
    print('\nAll of them belong to release '+same[0]+'.' if same else '\nATTENTION: they are not all of one release. Never mix releases: remove, restart, install.')
    code, out = G.ssh(car, G.right_nac(car)+f'for d in {F}/[0-9][0-9]-*; do sh $d/feature-apply.sh --status 2>&1 </dev/null | grep "!!"; done; exit 0')
    print('What complains:\n  '+out.decode('utf-8', 'replace').strip().replace('\n', '\n  ') if out.strip() else 'Nothing complains.')


def package_file(f):
    return f.is_file() and f.name != '.DS_Store' and not f.name.startswith('._')


def package(release, car, ids, restore, over=()):
    files = {'_change/change.sh': plain((HERE/'change.sh').read_bytes()), '_change/base': base_of(release, car).encode()+b'\n', '_change/release': release.encode()+b'\n',
             '_change/over': ' '.join(over).encode()+b'\n'}
    root = RELEASES/release
    use = [root/'install-all.sh', root/'uninstall-all.sh', *(root/'_framework').rglob('*')]
    for n in ids:
        d = folder_of(release, n)
        if not d:
            stop(f'Release {release} has no mod {n}. Nothing was changed.')
        use += [f for f in d.rglob('*') if 'images' not in f.relative_to(d).parts[:1]]
    for f in use:
        if package_file(f):
            files[f.relative_to(root if root in f.parents else next(o for o in OWNS if o in f.parents)).as_posix()] = plain(f.read_bytes()) if f.suffix == '.sh' else f.read_bytes()
    now = releases()[0][0]
    for n in ids:                                                # the newest check of each: it only reads, and the first releases had none for some mods
        d = folder_of(now, n)
        newest = plain((d/'check-clean.sh').read_bytes())
        if b'payload/feature-apply.sh' in newest and release != now:   # it asks the script beside it, which knows the places of its own release (mod 10: five before 2.1, then six): both as they are, in a folder of their own
            for f in [*d.rglob('*'), *(RELEASES/now/'_framework').glob('*open*')]:
                if package_file(f) and 'images' not in f.relative_to(d.parent).parts:
                    files['_newest/'+f.relative_to(d.parent).as_posix()] = plain(f.read_bytes()) if f.suffix == '.sh' else f.read_bytes()
        else:
            files[f'{folder_of(release, n).name}/check-clean.sh'] = newest
    files.update({f'_change/restore/{n}': d for n, d in restore.items()})
    files['files.md5'] = ''.join(f'{hashlib.md5(d).hexdigest()}  {n}\n' for n, d in sorted(files.items())).encode()
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode='w', format=tarfile.USTAR_FORMAT) as tar:
        for name in sorted(files):
            i = tarfile.TarInfo(name)
            i.size, i.mode, i.uname, i.gname, i.mtime = len(files[name]), 0o755 if name.endswith('.sh') else 0o644, 'root', 'root', 1798000000
            tar.addfile(i, io.BytesIO(files[name]))
    return out.getvalue()


def send(car, name, data, keep=''):
    """the package in place of the one that lies in /var/temp: whole or not at all"""
    print(f'Sending {len(data)//1024} kB. This takes some minutes, how many depends on the Wi-Fi.')
    code = G.told(car, *G.ssh(car, G.right_nac(car)+G.one_at_a_time(name)+f'f=$(df -k /var/temp /opt 2>/dev/null | awk \'NR > 1 && NF > 4 {{ if (m == "" || $(NF-2) < m) m = $(NF-2) }} END {{ print m+0 }}\'); '
                    f'[ "$f" -ge {ROOM} ] || {{ echo "only $f kB are free, {ROOM} are needed. Nothing was changed"; exit 76; }}; mkdir -p /var/temp; '
                    + G.unpack(P+'.new')+f'{keep}rm -rf {P}.old; if [ -e {P} ]; then mv {P} {P}.old || exit 76; fi; mv {P}.new {P} && sync && rm -rf {P}.old', data))
    if code:
        stop('NOT SENT. The mods on the NAC are as they were.')


def run(car, what, ids, seconds):
    """change.sh on the NAC; its whole output is kept on this PC"""
    code, out = G.ssh(car, G.right_nac(car)+G.one_at_a_time('mods-'+what)+f'[ -f {P}/_change/change.sh ] || {{ echo "Nothing was sent to this NAC yet"; exit 72; }}; '
                      + G.on_its_own(f'sh {P}/_change/change.sh {what} {" ".join(ids)}', seconds))
    if code in (71, 77):
        G.told(car, code, out)
    text = out.decode('utf-8', 'replace')
    log = G.WS/car/'mods'/f'{datetime.datetime.now():%Y-%m-%d_%H%M%S}-{what}.txt'
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_text(text, encoding='utf-8')
    G.note(car, f'mods {what} {" ".join(ids)}: exit code {code}')
    short = [x for x in text.splitlines() if re.search(r'!!|ERROR|^=====|^[A-Z][A-Z ]+:|^\d\d: |LEFT|The NAC|There are|The author', x)]
    print('\nThe NAC says:\n  '+'\n  '.join(short)+f'\nAll of it: {log}')
    if code == 73:
        stop(f'STILL WORKING. The NAC goes on by itself. Wait two minutes, then: {CLI} {car} status')
    return code


# ---- what was there before: one file until the new release is installed completely ----
def memory(car):
    return G.WS/car/'mods/before.json'


def over(old):
    """is that change behind us? Installed again completely; or everything was removed, and what lies there now somebody has put there by hand"""
    return bool(old.get('done') or old.get('removed') and not old.get('asked'))


def first_reading(car):
    """what a first try has read, if the present one is not the first"""
    f = memory(car)
    old = json.loads(f.read_text(encoding='utf-8')) if f.exists() else {}
    return old['mods'] if old.get('begun') and not over(old) else {}


def counts(first, now):
    """of two readings of a mod the first one: since then the author's own values may lie there, or a failed uninstaller has switched it off.
    Only the release is taken from the second one if the first could not say it, and only if the settings are still the same file"""
    if not first:
        return now
    return {**first, 'changed': now['changed'], 'release': now['release']} if first['changed'] is None and first['config'] == now['config'] else first


def remember(car, mods, raw):
    f = memory(car)
    old = json.loads(f.read_text(encoding='utf-8')) if f.exists() else {}
    if over(old):
        f.replace(f.with_name(f"before-{old['when']}.json"))
        old = {}
    now = {n: {'off': m['off'], 'changed': m['changed'], 'release': m['release'], 'config': m['config']} for n, m in mods.items()}
    first = first_reading(car)                                   # a second try: some may be gone already
    now = {n: counts(first.get(n), now.get(n) or first[n]) for n in {**now, **first}}
    new = {'when': old.get('when') or f'{datetime.datetime.now():%Y-%m-%d_%H%M%S}', 'begun': bool(old.get('begun')), 'done': False, 'mods': now}
    f.parent.mkdir(parents=True, exist_ok=True)
    f.with_name(f"mods-{datetime.datetime.now():%Y-%m-%d_%H%M%S}.tar").write_bytes(raw)
    write(car, new)
    return new


def write(car, kept):
    f = memory(car)
    f.with_suffix('.new').write_text(json.dumps(kept, indent=1), encoding='utf-8')
    f.with_suffix('.new').replace(f)


def remembered(car):
    f = memory(car)
    if not f.exists():
        stop('This PC does not know which mods were there. "remove" comes first.')
    return json.loads(f.read_text(encoding='utf-8'))


def settle(car):
    """an installation whose end this PC did not see (the connection broke off): the NAC knows whether it was completed"""
    f = memory(car)
    kept = json.loads(f.read_text(encoding='utf-8')) if f.exists() else {}
    if kept.get('asked') and not kept.get('done'):
        code, out = G.ssh(car, G.right_nac(car)+f'cat {P}/_change/installed 2>/dev/null; exit 0')
        if code == 0 and out.decode('utf-8', 'replace').split() == kept['asked']:
            write(car, {**kept, 'done': True})
            print('\nThe last installation was completed: the NAC says so.')
    return kept


# ---- what was there before the first install: the release from its author ----
def camera_complete(d):
    """every file its list names is there. A folder completed before 44.06.44.22 was added has the libraries, but not the page for that firmware"""
    names = d/'payload/payload.md5'
    return (d/'payload/libs').is_dir() and (not names.exists() or all((d/'payload'/line.split(None, 1)[1]).is_file() for line in names.read_text(encoding='ascii').splitlines() if line.strip()))


def camera():
    """mod 28 is complete only with better_camera's files, which only their author gives out: fetched once, checked by its own script"""
    d = own('28')
    script = HERE.parents[1]/'vp2-camera/get_better_camera.py'
    if d and not camera_complete(d) and script.exists():
        if subprocess.run([sys.executable, '-I', '-X', 'utf8', str(script)]).returncode:
            stop(f'Mod 28 could not be completed. With the internet on: {CLI} fetch. Nothing was changed on the car.')


def files_mark(folder):
    h = hashlib.sha256()
    for f in sorted(folder.rglob('*'), key=lambda f: f.relative_to(folder).as_posix()):
        n = f.relative_to(folder).as_posix()
        if f.is_file() and n != 'RELEASE':
            h.update(f'{n} {hashlib.sha256(f.read_bytes()).hexdigest()}\n'.encode())
    return h.hexdigest()


def fetch():
    k = json.loads(KNOWN.read_text(encoding='utf-8'))
    to = RELEASES/k['release']
    if (to/'RELEASE').exists():
        print(f"nac_unchained {k['tag']} is on this PC already.")
    else:
        url = f"https://codeload.github.com/Omelnyk55/nac_unchained/zip/{k['commit']}"
        print(f'Downloading nac_unchained from its author: {url}\nThis takes some minutes.')
        try:
            with urllib.request.urlopen(url, timeout=120) as answer:
                raw = answer.read()
        except OSError as e:
            stop(f'NOT DOWNLOADED ({e}). This needs the internet: not on the Wi-Fi of the board.')
        part = RELEASES/(k['release']+'.new')
        shutil.rmtree(part, ignore_errors=True)
        with zipfile.ZipFile(io.BytesIO(raw)) as z:
            for i in z.infolist():
                name = i.filename.split('/', 1)[1] if '/' in i.filename else ''
                if i.is_dir() or not name or name.startswith('third_party/'):
                    continue
                if ':' in name or '\\' in name or name.startswith('/') or '..' in name.split('/'):
                    stop('NOT KEPT: the download holds a file name that is not to be trusted.')
                f = part/name
                f.parent.mkdir(parents=True, exist_ok=True)
                f.write_bytes(z.read(i))
        if files_mark(part) != k['files_sha256']:
            shutil.rmtree(part)
            stop('NOT KEPT: the files are not the ones this tool was made with. Nothing was changed. Please report it.')
        (part/'RELEASE').write_text(f"{k['release']} {k['when']} {k['tag']}\n", encoding='utf-8')
        part.rename(to)
        print('Kept on this PC.')
    camera()


def list_(car):
    settle(car)
    mods, _ = look(car)
    f = memory(car)
    kept = json.loads(f.read_text(encoding='utf-8')) if f.exists() else {}
    info = car_info(car)
    print('ON '+' '.join(sorted(mods)))
    print('OF '+(common(mods)[0] if mods and common(mods) else '-'))
    print('KEPT '+' '.join(sorted(kept.get('mods', {}))))
    print(f"CAMERAS {info['cameras'] or '?'}")
    print(f"SCREEN {info['screen'] or '?'}")
    print(f"FIRMWARE {info['firmware'] or '?'}")


# ---- the commands ----
def remove(car, *_):
    G.fresh_backup(car)
    settle(car)
    mods, raw = look(car)
    if not mods:
        print('\nNo mod of nac_unchained is on this NAC. There is nothing to remove.')
        return
    newest = releases()[0][0]
    unknown = [n for n in mods if not folder_of(newest, n)]
    if unknown:
        stop(f'Mod {" ".join(unknown)} is not in release {newest}: this tool has no uninstaller for it. Nothing was changed.')
    ids = sorted(mods)
    first = first_reading(car)
    for n in ids:
        m = counts(first.get(n), mods[n])
        print(f"  {mods[n]['place']:22} {'OFF' if m['off'] else 'on ':4} settings: {said_of(m)}{'   (as read before the first try)' if n in first else ''}")
    G.ask(f'This removes these {len(ids)} mods from the NAC of the {car} with the uninstallers of release {newest}. Your settings are kept on this PC first.\n'
          'Only with the car parked and the phone unplugged. It counts after a restart of the NAC.')
    kept = remember(car, mods, raw)
    send(car, 'mods-send', package(newest, car, sorted(kept['mods']), {}))      # all of them: "check" looks at those too that went in a first try
    write(car, {**kept, 'begun': True})
    if run(car, 'remove', ids, 420):
        stop('NOT ALL REMOVED. What is still there goes on working. The same command again finishes the job.')
    write(car, {**kept, 'begun': True, 'removed': True})
    print(f'\nRemoved. Now restart the NAC (hold the volume knob for 15 to 20 seconds, until the screen goes dark), then: {CLI} {car} check')


def check(car, *_):
    ids = sorted(remembered(car)['mods'])
    code = run(car, 'check', ids, 300)
    if code == 3:
        stop('Restart the NAC, then try again.')
    if code == 72:
        stop(f'NOTHING TO CHECK. The files for it are not on this NAC. Please look first: {CLI} {car} status')
    if code:
        stop('NOT CLEAN. Please do not install anything yet: show the file above to Claude first.')
    print(f'\nEverything is as Peugeot made it. Next: {CLI} {car} install')


def install(car, *more):
    G.fresh_backup(car)
    if not releases():
        stop(f'The mods are not on this PC yet. With the internet on, first: {CLI} fetch')
    if not memory(car).exists():                                 # the first time: nothing to take over, and nothing may be there
        if look(car)[0]:
            stop(f'This PC does not know which mods were there, and there are mods on this NAC. First: {CLI} {car} remove, then restart the NAC. Nothing was changed.')
        memory(car).parent.mkdir(parents=True, exist_ok=True)
        write(car, {'when': f'{datetime.datetime.now():%Y-%m-%d_%H%M%S}', 'begun': False, 'done': False, 'mods': {}})
    settle(car)
    kept = remembered(car)
    if kept.get('done') and not more:
        print('\n(These were installed completely before. Going on is only useful after another "remove".)')
    names = [r for r, _ in releases()]
    add = [w[1:] for w in more if re.fullmatch(r'\+\d\d', w)]
    out = [w[1:] for w in more if re.fullmatch(r'-\d\d', w)]
    want = [w for w in more if w[:1] not in '+-']
    if len(set(add) & set(CAMS)) > 1:
        stop('Only one mod can draw the camera: 08 or 28. Say which one. Nothing was changed.')
    if len(want) > 1 or len(add)+len(out)+len(want) != len(more) or set(add) & set(out) or any(w not in names for w in want):
        stop(f'Like this: {CLI} {car} install    or    {CLI} {car} install {names[-1]}    or    {CLI} {car} install +10\nReleases on this PC: {", ".join(names)}')
    out += [x for n in add if n in CAMS for x in CAMS if x != n and x not in out]
    release = want[0] if want else names[0]
    if '28' in add or '28' in kept['mods']:
        camera()
    there = [n for n in kept['asked'][1:] if kept['asked'][0] == release] if kept.get('done') else []      # what the last complete installation has brought: also what was added by "+NN"
    out += [x for n in there if n in CAMS for x in CAMS if x != n and x in kept['mods'] and x not in out]      # the camera that was changed the last time stays changed
    ids = sorted(n for n in {*(n for n in [*kept['mods'], *there] if folder_of(release, n)), *add} if fits(release, n) and n not in out)
    if any(not fits(release, n) for n in add):
        stop(f'Mod {" ".join(n for n in add if not fits(release, n))} needs a newer release than {release}. Nothing was changed.')
    dropped = [n for n in kept['mods'] if n not in ids and n not in out]
    now = look(car)[0] if out or any(own(n) for n in add) or set(CAMS) & set(ids) else {}
    over = [n for n in add if own(n) and n in now and (now[n]['tripped'] or not now[n]['release'])]      # its installer goes over it: the version of this PC, or a new try
    if {'04', '06'} <= set(ids) or car in BASE and any(CAMERA.get(n, car) != car for n in ids):
        stop('04 and 06 are never installed together. Nothing was changed.')
    for n, other in NEEDS.items():
        if n in ids and other not in ids:
            stop(f'Mod {n} needs mod {other}, and that one would not be there. Nothing was changed.')
    cams = [n for n in ids if n in CAMS]
    if len(cams) > 1:
        stop('Only one mod can draw the camera. Two were there or were tried: say which one you want, +08 or +28. Nothing was changed.')
    other = next((x for x in CAMS if x in now and cams and x != cams[0]), None)     # also one that is only partly there, after an installation that broke off, or switched off
    if other:
        stop(f'Mod {other} is on this NAC, and only one mod can draw the camera: never {cams[0]} and {other} together. First remove the old mods and restart: {CLI} {car} remove. Nothing was changed.')
    info = car_info(car) if set(ids) & set(CAMS) or '10' in ids else {}
    two = info.get('cameras')
    if '28' in ids and two == 1:
        stop('Mod 28 is for a car with two cameras, front and rear. This one has one camera: take 08. Nothing was changed.')
    if '28' in ids and info.get('firmware') not in (None, '', CAMERA_FW):
        stop(f"Mod 28 is made for firmware {CAMERA_FW} only; this car has {info['firmware']}. Take 08. Nothing was changed.")
    if '08' in ids and two == 2 and 'TWO_CAMERAS' not in values(standard(release, '08', car)):
        stop(f'Mod 08 of release {release} draws one camera only. nac_unchained 2.2 draws two: first, with the internet on, {CLI} fetch. Nothing was changed.')
    if '08' in ids and two == 2 and info.get('screen') in (800, 1280):
        stop('On a car with two cameras mod 08 needs a screen 1920 wide: its installer would install nothing on this one. Nothing was changed.')
    if set(out) & set(now):                                      # leaving out is not taking away
        stop(f'Mod {" ".join(sorted(set(out) & set(now)))} is on this NAC, and "-" does not take a mod away. Either all of them first: {CLI} {car} remove. Or only switch it off: {CLI} {car} off {min(set(out) & set(now))}. Nothing was changed.')
    key = '0' if '28' in ids else '1' if '08' in ids and two == 2 else None       # 28 listens to the key pressed twice, mod 10 to the key held
    restore, lines = {}, []
    if key and '10' in ids and '10' in now and '10' not in add and (key == '0' or '08' not in now) and values(now['10']['config']).get('CAR_KEY', key) != key:
        over = [*over, '10']
    for n in ids:
        if n in over:
            if n == '10' and key and (key == '0' or '08' not in now) and values(now[n]['config']).get('CAR_KEY', key) != key:
                restore[n+'.config'] = with_settings(now[n]['config'], {'CAR_KEY': key})[0].encode('utf-8')
                lines.append(f"  {n}: once more, with the settings it has on the NAC, and the Car key {'held no more: 28 has it, pressed twice' if key == '0' else 'held: the camera (two cameras)'}")
                continue
            lines.append(f"  {n}: {'has switched itself off: a new try' if now[n]['tripped'] else 'the version of this PC over the one that is there'}, with the settings it has on the NAC")
            continue
        if n in there and n not in kept['mods'] and (n not in add or n in now):
            lines.append(f'  {n}: stays as it is')
            continue
        first, why = chosen_for(release, n, car)
        old = kept['mods'].get(n) or (last_time(car, n) if n in CAMS else None) or {'off': False, 'changed': first, 'new': True}
        mine, left = moved(car, release, old) if n == '06' else (old['changed'], {})
        want_ = raised(car, release, mine) if n == '06' else mine
        if old['off']:
            restore[n+'.off'] = b'off\n'
        lost = []
        if want_:
            text, lost = with_settings(standard(release, n, car), want_)
            restore[n+'.config'] = text.encode('utf-8')
        if mine is None:
            lines.append(f'  {n}: ATTENTION, your old settings came from an unknown release. They are not taken over; they are kept in {memory(car)}')
        else:
            lines.append(f'  {n}: '+('new, ' if old.get('new') else '')+(why if old.get('new') and mine else f'with your settings: {said(mine)}' if mine else said(mine))+(', switched off as before' if old['off'] else ''))
        if left:
            lines.append(f'      The maps are laid out in another way in this release: its own numbers for this car ({base_of(release, car)}) count. Yours stay on this PC for a way back: {said(left)}')
        if want_ != mine:
            lines.append(f'      and the phone\'s map higher up on the cluster: {height(text)} instead of {height(standard(release, n, car))}'
                         +(' (what owners of a 508 recommend)' if chosen(car) == MAP.get(car) else ' (what you had set)'))
        if lost:
            lines.append(f'      This release has no place for: {", ".join(lost)}')
        if n == '10' and key and (key == '0' or old.get('new') or '08' not in kept['mods']):
            text = restore.get(n+'.config', standard(release, n, car).encode('utf-8')).decode('utf-8')
            if values(text).get('CAR_KEY', key) != key:
                restore[n+'.config'] = with_settings(text, {'CAR_KEY': key})[0].encode('utf-8')
                lines.append(f"      the Car key {'held does nothing: 28 has the key, pressed twice' if key == '0' else 'held: the camera (two cameras)'}")
    print('\n'.join(lines))
    if out:
        print(f'  left out, as you want it: {", ".join(sorted(set(out)))}')
    if dropped:
        print(f'  not in this release, so not installed: {", ".join(dropped)}')
    G.ask(f'This installs these {len(ids)} mods out of release {release} on the NAC of the {car} (instrument cluster {base_of(release, car) or "as the author made it"}).\n'
          'Mods of this release that are complete there stay as they are. Before that the NAC is looked at once more. Only with the car parked and the phone unplugged. It counts after a restart of the NAC.')
    send(car, 'mods-send', package(release, car, ids, restore, over),       # a second try goes on where the first one ended; the removal is not forgotten either
         keep=f'[ "$(cat {P}/_change/release 2>/dev/null)" != {release} ] || cp {P}/_change/installing {P}.new/_change/ 2>/dev/null; cp {P}/_change/removed {P}/_change/installed {P}.new/_change/ 2>/dev/null; ')
    write(car, {**kept, 'asked': [release, *ids]})
    code = run(car, 'install', ids, 600)
    if code in (3, 4, 5):
        write(car, kept)
        stop('NOTHING WAS INSTALLED.')
    if code:
        stop(f'NOT COMPLETE. The same command again tries once more. Or everything away again: {CLI} {car} remove')
    write(car, {**kept, 'asked': [release, *ids], 'done': True})
    print(f'\nInstalled. Now restart the NAC, and look: {CLI} {car} status')


def switch(car, to, *which):
    """one mod off or on, as Garage's helper does it: the mark in its folder, then its own script and the shared list of libraries"""
    mods, _ = look(car)
    if len(which) != 1 or which[0] not in mods:
        stop(f'Like this: {CLI} {car} {to} 28. On this NAC there are: {", ".join(sorted(mods)) or "no mods"}. Nothing was changed.')
    n = which[0]
    m, again = mods[n], to == 'on' and not mods[n]['off'] and mods[n]['tripped']
    if (to == 'off') == m['off'] and not again:
        print(f"\n{m['place']} is {to} already. Nothing was changed.")
        return
    if to == 'on' and n in CAMS:
        other = next((x for x in CAMS if x != n and x in mods and not mods[x]['off']), None)
        if other:
            stop(f"{mods[other]['place']} is on, and only one mod can draw the camera. First: {CLI} {car} off {other}. Nothing was changed.")
    if to == 'on' and n in ('10', '28') and '10' in mods and '28' in mods and not mods['28' if n == '10' else '10']['off'] \
            and values(mods['10']['config']).get('CAR_KEY') == '1' and 'double_click_camera=1' in mods['28']['config']:
        stop('The Car key held (mod 10) and pressed twice (mod 28) are not to be on together. In Garage, Mods > Adjust: switch one of the two off. Nothing was changed.')
    without = [mods[x]['place'] for x, other in NEEDS.items() if other == n and x in mods and not mods[x]['off']]
    if to == 'off' and without:
        print(f"\n{' and '.join(without)} needs {m['place']}: it will show nothing until that is on again.")
    G.ask(f"This {'gives '+m['place']+', which has switched itself off, a new try' if again else 'switches '+m['place']+' '+to} on the NAC of the {car}. Nothing is removed, your settings stay.\n"
          'Only with the car parked. It counts after a restart of the NAC.')
    d = f"{F}/{m['place']}"
    mark = {'off': f'true >{d}/DISABLED; [ -e {d}/DISABLED ]', 'on': f'rm -f {d}/DISABLED; [ ! -e {d}/DISABLED ]'}
    one = lambda x: f'{{ {mark[x]} || {{ echo "!! the mark could not be written"; exit 76; }}; sh {d}/feature-apply.sh || c=1; }}'
    code, out = G.ssh(car, G.right_nac(car)+G.one_at_a_time('mods-'+to)+f'[ -f {d}/feature-apply.sh ] || exit 76; '
                      + G.on_its_own(f'( c=0; {one("off")+"; " if again else ""}{one(to)}; [ ! -f {N}/preload-sync.sh ] || sh {N}/preload-sync.sh || c=1; sync; exit $c )', 180))
    G.told(car, code, out)
    G.note(car, f'mods {to} {n}: exit code {code}')
    if code == 73:
        stop(f'STILL WORKING. The NAC goes on by itself. Wait a minute, then: {CLI} {car} status')
    if code:
        stop(f'Its script complains: see the lines with !! above. Please look: {CLI} {car} status')
    print(f"\n{m['place']} is {to}. Now restart the NAC, and look: {CLI} {car} status")


def map_(car, *number):
    """one number in one line of mod 06; its own script then gives it to the NAC"""
    if number and not (re.fullmatch(r'\d{1,3}', number[0]) and int(number[0]) <= 100):
        stop(f'A number from 0 to 100, like this: {CLI} {car} map 60')
    mods, _ = look(car)
    if '06' not in mods or mods['06']['off']:
        stop('Mod 06, which draws the phone\'s map on the instrument cluster, is not on this NAC or is switched off. Nothing was changed.')
    config = mods['06']['config']
    if in_cuts(config):
        stop('Since release 2.0 the map is laid out for each car, and moved in Garage: Mods, Adjust, "Phone map in the cluster". Nothing was changed.')
    now = height(config)
    if now is None:
        stop('The settings of mod 06 have no such number on this NAC. Nothing was changed.')
    print(f'\nThe map on the instrument cluster: {now}. The author\'s own value is 8. A larger number moves the car and the cards up.\n'
          'Owners of a 508 recommend 60 with Google Maps (above 70 to 80 its arrival card is partly cut off) and 100 with Waze.')
    if not number:
        return
    new = str(int(number[0]))
    if new == now:
        keep_number(car, new)
        print(f'It is {now} already. Nothing was changed. The next installation of the mods keeps this number.')
        return
    G.ask(f'This sets the map on the instrument cluster of the {car} from {now} to {new}. Only this number changes. No restart.')
    data = with_settings(config, {'PICTURE': {'inset_bottom': new}})[0].encode('utf-8')
    kept = G.WS/car/'mods'/f'{datetime.datetime.now():%Y-%m-%d_%H%M%S}-map-{now}-to-{new}.config'
    kept.parent.mkdir(parents=True, exist_ok=True)
    kept.write_bytes(config.encode('utf-8'))                     # as it was before
    d, sum_ = f"{F}/{mods['06']['place']}", lambda x: hashlib.md5(x).hexdigest()
    code, out = G.ssh(car, G.right_nac(car)+G.one_at_a_time('mods-map')+f"cd {d} || exit 76; is() {{ tr -d '\\r' <$1 | md5sum | cut -c1-32; }}; "
                      f'[ "$(is config)" = {sum_(config.encode("utf-8"))} ] || {{ echo "the settings were changed meanwhile. Nothing was done"; exit 76; }}; '
                      f'cat >config.new && [ "$(is config.new)" = {sum_(data)} ] && mv -f config.new config && sync || {{ rm -f config.new; echo "the number did not arrive. Nothing was changed"; exit 76; }}; '
                      f'sh {d}/feature-apply.sh 2>&1 | grep "!!"; grep -q "inset_bottom={new} " /tmp/nacu06-cluster-video', data)       # what the phone is told next time
    G.told(car, code, out)
    G.note(car, f'mods map {now} -> {new}: exit code {code}')
    if code:
        stop(f'NOT SET. Please look: {CLI} {car} map')
    keep_number(car, new)
    print(f'\nSet to {new}. Now unplug the phone and plug it in again. Not good? Another number, or back: {CLI} {car} map {now}')


def keep():
    git = lambda *w: subprocess.run(['git', '-C', str(CLONE), *w], capture_output=True, check=True).stdout
    name = git('log', '-1', '--format=%h').decode().strip()
    when = git('log', '-1', '--format=%cs').decode().strip()
    tag = git('describe', '--tags', '--always').decode().strip()
    to = RELEASES/name
    if to.exists():
        stop(f'Release {name} is kept already.')
    part = RELEASES/(name+'.new')
    part.mkdir(parents=True)
    with tarfile.open(fileobj=io.BytesIO(git('-c', 'core.autocrlf=false', '-c', 'core.eol=lf', 'archive', '--format=tar', 'HEAD'))) as tar:
        tar.extractall(part, [m for m in tar if not m.name.startswith('third_party')], filter='data')
    twice = [d.name for d in OWN.glob('[0-9][0-9]_*') if next(part.glob(d.name[:2]+'_*'), None)]
    if twice:                                                    # never two mods with one number: ours would hide behind theirs
        shutil.rmtree(part)
        stop(f'Not kept: nac_unchained now has a mod of its own with the number of {twice[0]}. Ours needs another number first. Please show this to Claude.')
    (part/'RELEASE').write_text(f'{name} {when} {tag}\n', encoding='utf-8')
    part.rename(to)
    if next(to.glob('*/pack.bin'), None):
        print(f'Its files are packed. Open them on this PC first: python tools\\nac-mods\\open.py {name}')
    print(f'Kept as release {name} ({when}, {tag}). Now see what is new in it for Garage: python garage\\tests\\mods_known.py')


def main():
    args = [a.lower() for a in sys.argv[1:] if a != '--yes']
    # python.org builds on macOS may lack a CA bundle. Mod 28 inherits this setting too.
    if sys.platform == 'darwin' and 'SSL_CERT_FILE' not in os.environ and 'SSL_CERT_DIR' not in os.environ:
        paths = ssl.get_default_verify_paths()
        if not paths.cafile and not paths.capath and Path('/etc/ssl/cert.pem').is_file():
            os.environ['SSL_CERT_FILE'] = '/etc/ssl/cert.pem'
    commands = {'list': list_, 'status': status, 'remove': remove, 'check': check, 'install': install, 'map': map_, 'off': lambda car, *n: switch(car, 'off', *n), 'on': lambda car, *n: switch(car, 'on', *n)}
    if args in (['keep'], ['fetch']):
        keep() if args == ['keep'] else fetch()
        return 0
    if len(args) < 2 or not re.fullmatch(G.NAME, args[0]) or args[1] not in commands or len(args) > {'install': 15, 'map': 3, 'off': 3, 'on': 3, 'status': 3}.get(args[1], 2):
        print(__doc__.replace('mods.cmd', CLI).replace('\\', '/') if sys.platform == 'darwin' else __doc__)
        return 2
    commands[args[1]](args[0], *args[2:])
    return 0


if __name__ == '__main__':
    sys.exit(main())
