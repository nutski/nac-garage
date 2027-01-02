"""laptop_run_test.py [PART ...] - what garage.cmd (tools/garage.py) sends is really run here, by a shell on this PC: a folder stands for the NAC, its
programs are the stand-ins of script_test.sh (stubs/). With transfers that are cut off, two commands at once, a connection that breaks off in the
middle, and a second try after a failure. No NAC, no car, no network. The two stock pages are invented, so is what is added to them."""
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tarfile
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
APP = HERE.parent
SHELL = shutil.which(os.environ.get('TEST_SHELL', 'sh')) or r'C:\Program Files\Git\usr\bin\sh.exe'
BIN = Path(SHELL).parent
KEPT = ', '.join(sorted((f.name for f in (APP/'versions').iterdir() if f.is_dir() and re.fullmatch(r'\d+(?:\.\d+)*', f.name)), key=lambda n: [int(x) for x in n.split('.')]))
PAGES = (('Conn/Internet/qml/InternetHMILib/INTERNET_0006SkinLogic.qml', 'stock applications\n', 'InternetApplication', 'ovip-sys-conn-internet-app'),
         ('Vehicle/Multidrive/qml/MULTIDRIVE_0017SkinLogic.qml', 'stock amplify\n', 'PpsApplication', 'ovip-sys-veh-polysensorial-app'))
MAKER = f'''import hashlib
PAGES = {PAGES!r}
def pages_of(car, massage=False):
    return [(hashlib.md5(text.encode()).hexdigest(), place, None, program, unit) for place, text, program, unit in PAGES]
def make(old, car="508", valid=10000, tile="vehicle", massage=False):
    made, lines = {{}}, []
    for md5, place, _, program, unit in pages_of(car):
        name = place.rsplit("/", 1)[1]
        assert hashlib.md5(old[name]).hexdigest() == md5
        made[name] = b"own " + old[name]
        lines.append(f"{{md5}} {{hashlib.md5(made[name]).hexdigest()}} {{place}} {{name}} {{program}} {{unit}}\\n")
    return made, "".join(lines), ["invented"]
'''
# in place of ssh: the same command, with the folder's paths in it. CUT: only so many bytes arrive. CUT_OUT: only so many come back. APPEND: a
# file that gets one more line before the second command. BREAK: the connection ends when the work has
# begun; hup = the shell is told so, pipe = nobody listens any more
FAKE = r'''import os, re, subprocess, sys, tempfile, time
from pathlib import Path
root, shell = os.environ["GARAGE_ROOT"], os.environ["FAKE_SHELL"]
command, sent = sys.argv[-1], sys.stdin.buffer.read()
sent = sent[:int(os.environ.get("CUT") or len(sent))]
paths = "opt|tmp|etc|mnt|Data" + ("|proc" if sys.platform == "darwin" else "")
command = re.sub(r"(?<![\w}])/(" + paths + ")/", root.replace("\\", "/")+r"/\1/", command)
command = re.sub(r"\[ \$n -lt \d+ \]", f"[ $n -lt {os.environ.get('WAIT', '3000')} ]", command)
f = Path(tempfile.mkstemp(suffix=".sh", dir=os.environ["FAKE_DIR"])[1])
f.write_bytes(("echo $$ >\"$0.pid\"; "+command+"\n").encode())
kind, more = os.environ.get("BREAK"), os.environ.get("APPEND")
if more and "garage-back" in command:
    with open(more, "ab") as f_:
        f_.write(b"1797990000;1800;1500;33.00;3.100;0.500;0.100;1.200;600;12.50;2;0;80;70;10.0;40;-20;;0.0;0.000;0.000;1:1800/20.0;60;1,2;0,1;0,0;3,4\n")
if os.environ.get("CUT_OUT"):
    done = subprocess.run([shell, f.as_posix()], input=sent, stdout=subprocess.PIPE)
    sys.stdout.buffer.write(done.stdout[:int(os.environ["CUT_OUT"])]); sys.stdout.flush()
    sys.exit(done.returncode)
if not kind or "garage-run" not in command:       # it breaks off only when the work itself has begun
    sys.exit(subprocess.run([shell, f.as_posix()], input=sent).returncode)
given = f.with_suffix(".in"); given.write_bytes(sent)
p = subprocess.Popen([shell, f.as_posix()], stdin=given.open("rb"), stdout=subprocess.PIPE)
sys.stdout.buffer.write(p.stdout.readline()); sys.stdout.flush()
here = Path(os.environ["FAKE_TMP"])
while p.poll() is None and not list(here.glob("garage-run.*.log")):
    time.sleep(0.02)
if kind == "hup":
    subprocess.run([shell, "-c", f"kill -HUP $(cat '{f.as_posix()}.pid')"])
p.stdout.close()
sys.exit(255)
'''
MARK = 'Data/mnt-wt/wifi/node/mac.txt'
checks = failed = 0


def ok(name, is_, should):
    global checks, failed
    checks += 1
    if is_ != should:
        failed += 1
        print(f'FAIL  {name}: {is_!r} instead of {should!r}', flush=True)


def has(name, text, *parts):
    missing = [p for p in parts if p not in text]
    ok(name, missing and (missing, text[-700:]), [])


def until(what, seconds=60):
    end = time.time()+seconds
    while time.time() < end:
        if what():
            return True
        time.sleep(0.05)
    return False


class Nac:
    """A folder that stands for a NAC that was just started, and beside it the laptop's folders."""

    def __init__(self, top):
        self.top, self.r = top, top/'nac'
        self.ws, self.stub, self.tmp, self.g = top/'ws', top/'stub', self.r/'tmp', self.r/'opt/garage'
        self.s, self.k, self.busy = self.g/'state', self.r/'opt/garage-rescue', self.tmp/'garage-busy'
        self.ui = self.r/'mnt/mmc_ovip/media/datastore/ui/HMIApplications'
        self.live = []

    def fresh(self):
        for f in (self.r, self.stub, self.ws):
            shutil.rmtree(f, ignore_errors=True)
        for f in (self.stub, self.tmp, self.r/'proc', self.r/'etc/systemd/system', self.r/'opt/nac-unchained/features/05-speed-touch', self.ws/'508'):
            f.mkdir(parents=True)
        for place, text, *_ in PAGES:
            (self.ui/place).parent.mkdir(parents=True)
            (self.ui/place).write_text(text, newline='\n')
        (self.r/MARK).parent.mkdir(parents=True)
        (self.r/MARK).write_bytes(b'02:00:00:12:34:56\0')
        (self.ws/'508/backup').mkdir()
        with tarfile.open(self.ws/'508/backup/nac-backup-20260101-000000.tar', 'w') as tar:
            tar.add(self.r/MARK, MARK)
        (self.r/'proc/uptime').write_text('20.33 99.10\n', newline='\n')
        (self.r/'proc/mounts').write_text('/dev/root / ubifs ro,relatime 0 0\n/dev/ubi0_60 /opt ubifs rw,noatime 0 0\n', newline='\n')
        (self.stub/'free').write_text('50000\n', newline='\n')

    def keep(self, name):
        shutil.rmtree(self.top/name, ignore_errors=True)
        for f in ('nac', 'stub', 'ws'):
            shutil.copytree(self.top/f, self.top/name/f)

    def kept(self, name):
        for f in ('nac', 'stub', 'ws'):
            until(lambda: not (shutil.rmtree(self.top/f, ignore_errors=True) or (self.top/f).exists()), 10)
            shutil.copytree(self.top/name/f, self.top/f)

    def env(self, **more):
        path = os.pathsep.join([str(self.top/'bin'), str(HERE/'stubs'), str(BIN), os.environ['PATH']])
        return {**os.environ, 'PATH': path, 'GARAGE_ROOT': self.r.as_posix(), 'GARAGE_PROC': (self.r/'proc').as_posix(), 'STUB': self.stub.as_posix(),
                'GARAGE_RESTART': (HERE/'stubs/restarted').as_posix(), 'GARAGE_TEST_WS': str(self.ws), 'GARAGE_TEST_SSH': str(self.top/'fake.py'),
                'FAKE_SHELL': SHELL, 'FAKE_DIR': str(self.top/'sent'), 'FAKE_TMP': str(self.tmp), **more}

    def start(self, *words, **more):
        (self.r/'etc/machine-id').write_text(os.urandom(16).hex()+'\n', newline='\n')      # the NAC makes a new one at every start
        return subprocess.Popen([sys.executable, '-X', 'utf8', str(self.top/'garage/tools/garage.py'), '508', *words, '--yes'], stdin=subprocess.DEVNULL,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=self.env(**more))

    def end(self, p):
        said = p.communicate()[0].decode('utf-8', 'replace').replace('\r\n', '\n')
        return p.returncode, said

    def say(self, *words, **more):
        """(exit code, what the laptop shows)"""
        return self.end(self.start(*words, **more))

    def process(self):
        """A living process with a number that the shell's /proc knows."""
        f = self.top/f'live{len(self.live)}'
        f.unlink(missing_ok=True)
        p = subprocess.Popen([SHELL, '-c', f"echo $$ >'{f.as_posix()}'; exec /usr/bin/sleep 300"])
        self.live.append((p, f))
        until(lambda: f.exists() and f.read_text().strip())
        return f.read_text().strip()

    def end_processes(self):
        for p, f in self.live:
            p.kill()
            p.wait()
        self.live = []

    def held_by(self, pid, seconds, what='install'):
        up = int(subprocess.run([SHELL, '-c', 'read -r up rest </proc/uptime; echo ${up%%.*}'], capture_output=True).stdout)
        self.busy.mkdir(exist_ok=True)
        (self.busy/'who').write_text(f'{pid} {up-seconds} {what}\n', newline='\n')

    def text(self, f):
        return f.read_text(encoding='utf-8').strip() if f.exists() else None

    def pages(self):
        return ''.join('own ' if (self.ui/place).read_text().startswith('own') else 'stock ' for place, *_ in PAGES).strip()

    def units(self):
        return len(list((self.r/'etc/systemd/system').glob('garage*')))

    def left(self):
        """What a command must not leave behind in the NAC's memory."""
        return sorted(f.name for f in self.tmp.iterdir() if f.name not in ('garage', 'nacprobe', 'garage-try') and not re.fullmatch(r'garage-run\..*\.(log|new|end)', f.name))


def part1(nac):
    # ---- install: sent whole, checked, run, nothing left behind
    nac.fresh()
    code, said = nac.say('install', CUT='70000')
    ok('install, cut off on the way', (code, (nac.g).exists(), nac.units(), nac.left()), (1, False, 0, []))
    has('install, cut off on the way: said', said, 'the files did not arrive complete, nothing was changed', 'NOT INSTALLED')
    code, said = nac.say('install')
    ok('install', (code, nac.units(), nac.text(nac.s/'off'), nac.text(nac.s/'once'), nac.left()), (0, 5, 'only trial starts so far', 'yes', []))
    has('install: said', said, 'the next start is a trial start', 'Leave the NAC on for two minutes', 'It only counts and writes down')
    ok('install: the installer itself is no part of it', ((nac.g/'installer.sh').exists(), 'installer.sh' in nac.text(nac.g/'installed')), (False, False))
    ok('install: the recovery only watches', nac.text(nac.k/'mode'), 'watch')
    ok('install: noted on the PC', re.sub(r'^.*? install [\d.]+ \(\w{8}\)', 'install', nac.text(nac.ws/'508/garage-log.txt').splitlines()[-1]), 'install: exit code 0')
    ok('install: the stock pages were fetched and kept', (nac.ws/'508/stock-pages/INTERNET_0006SkinLogic.qml').read_text(), 'stock applications\n')
    nac.keep('installed')
    # ---- on: only after a good start
    code, said = nac.say('on')
    ok('on, before the trial start', (code, nac.text(nac.s/'off')), (1, 'only trial starts so far'))
    has('on, before the trial start: said', said, 'not switched on: the trial start is still to come', 'NOT DONE.')
    (nac.s/'good').write_text(nac.text(nac.g/'run/version')+'\n', newline='\n')
    code, said = nac.say('on')
    ok('on, after a good start', (code, (nac.s/'off').exists()), (0, False))
    nac.keep('on')
    # ---- an update from a new folder on this PC, while Garage is switched on: it has no copy of the stock pages, and its pages lie over them
    shutil.rmtree(nac.ws/'508/stock-pages')
    for place, *_ in PAGES:
        os.replace(nac.ui/place, str(nac.ui/place)+'.under')
        (nac.ui/place).write_bytes(b'own '+Path(str(nac.ui/place)+'.under').read_bytes())
    code, said = nac.say('install')
    ok('update from a new folder, Garage on', (code, (nac.ws/'508/stock-pages/INTERNET_0006SkinLogic.qml').read_text(), nac.left()), (0, 'stock applications\n', []))
    ok('... and the folder used to read underneath is gone', [f.name for f in nac.tmp.glob('garage-under*')], [])
    nac.kept('on')
    code, said = nac.say('status')
    has('status', said, 'switched on', 'version ', 'recovery: only watches')
    ok('status leaves nothing behind', (code, nac.left()), (0, []))
    code, said = nac.say('off')
    ok('off', (code, nac.text(nac.s/'off')), (0, 'from the laptop'))
    code, said = nac.say('once')
    ok('once', (code, nac.text(nac.s/'once'), nac.text(nac.s/'off')), (0, 'yes', 'from the laptop'))
    # ---- an installation that was cut off in the middle: run is gone
    shutil.rmtree(nac.g/'run')
    (nac.s/'off').write_text('the last installation was not finished. Run install again\n', newline='\n')
    for w in ('status', 'on', 'off', 'once'):
        code, said = nac.say(w)
        has(f'{w}, after an installation that was cut off', said, 'Garage is switched OFF: the last installation was not finished. Run install again')
    code, said = nac.say('install')
    ok('install again', (code, nac.text(nac.s/'off'), (nac.g/'run/garage.sh').exists()), (0, 'only trial starts so far', True))
    mark = nac.r/MARK
    for name, there in (('another NAC', b'02:00:00:12:34:57\0'), ('a NAC without the mark', None)):
        mark.unlink()
        if there:
            mark.write_bytes(there)
        for w in ('status', 'off', 'install', 'uninstall'):
            code, said = nac.say(w)
            ok(f'{name}: {w}', (code, 'THIS IS NOT THE NAC OF THE 508' in said, nac.text(nac.s/'off')), (1, True, 'only trial starts so far'))
    mark.write_bytes(b'02:00:00:12:34:56\0')
    old = nac.ws/'508/backup/nac-backup-20260101-000000.tar'
    old.rename(old.with_suffix('.away'))
    code, said = nac.say('status')
    ok('without a backup', (code, 'There is no backup of the 508' in said), (1, True))
    mark.write_bytes(b'00:00:00:00:00:00\0')
    with tarfile.open(old, 'w') as tar:
        tar.add(mark, MARK)
    code, said = nac.say('status')
    ok('an address of zeros is no address: another NAC could say the same', (code, 'There is no backup of the 508' in said), (1, True))
    mark.write_bytes(b'02:00:00:12:34:56\0')
    old.unlink()
    old.with_suffix('.away').rename(old)
    nac.tmp.joinpath('nacprobe/out').mkdir(parents=True)
    (nac.tmp/'nacprobe/out/pid').write_text(nac.process()+'\n', newline='\n')
    code, said = nac.say('install')
    ok('the probe kit is recording, and what to do', (code, 'the probe kit is recording: first end that with probe.cmd 508 fetch' in said, nac.left()), (1, True, []))


def part2(nac):
    # ---- one command at a time
    nac.fresh()
    nac.say('install')
    nac.keep('installed')
    alive = nac.process()
    nac.held_by(alive, 42)
    for w in (('off',), ('settings',), ('uninstall',), ('rescue', 'watch'), ('install',), ('try',), ('back',)):
        if w == ('back',):
            (nac.s/'previous').write_text('1.8 (x)\n', newline='\n')
        code, said = nac.say(*w)
        ok(f'{w[0]}, while another command is at work', (code, bool(re.search(r'Another command is still running on the NAC: install, for (4[2-9]|[5-9]\d|\d{3}) seconds\. .*Nothing was done\.', said))), (1, True))
    ok('nothing was done, and the other one still holds it', (nac.text(nac.s/'off'), nac.units(), nac.text(nac.busy/'who').split()[0]), ('only trial starts so far', 5, alive))
    code, said = nac.say('status')
    ok('status is always possible', (code, 'version ' in said), (0, True))
    nac.held_by(alive, 901)
    code, said = nac.say('off')
    ok('held for more than 15 minutes: taken over', (code, nac.text(nac.s/'off'), nac.left()), (0, 'from the laptop', []))
    nac.held_by('999999999', 5)
    code, said = nac.say('once')
    ok('held by nobody any more: taken over', (code, nac.text(nac.s/'once'), nac.left()), (0, 'yes', []))
    nac.busy.mkdir()
    code, said = nac.say('off')
    ok('held without a name: taken over after a moment', (code, nac.left()), (0, []))
    # ---- a command that takes longer than the laptop waits
    nac.kept('installed')
    code, said = nac.say('install', WAIT='1')
    ok('longer than expected: no failure', (code, 'STILL WORKING. The NAC goes on by itself.' in said), (1, True))
    who = (nac.text(nac.busy/'who') or '? ? ?').split()
    code, said = nac.say('off')
    ok('until it is done nothing else is possible', (who[2], code, 'Another command is still running on the NAC: install' in said), ('install', 1, True))
    ok('then it is done', until(lambda: not nac.busy.exists()), True)
    ok('and all is there', (nac.text(nac.s/'off'), nac.text(nac.s/'once'), nac.left()), ('only trial starts so far', 'yes', []))
    code, said = nac.say('off')
    ok('and the next one works', code, 0)
    # ---- two at the same moment: one of them, never both
    for i in range(3):
        nac.kept('installed')
        both = [nac.end(p) for p in [nac.start('install'), nac.start('uninstall')]]
        done, refused = [w for w, (code, said) in zip(('install', 'uninstall'), both) if code == 0], [said for code, said in both if 'Another command is still running' in said]
        ok(f'two at the same moment, {i+1}', (len(done), len(refused), nac.left()), (1, 1, []))
        ok(f'two at the same moment, {i+1}: the state is that of the one that ran', (nac.units(), (nac.g/'run/garage.sh').exists()), (5, True) if done == ['install'] else (0, False))


def part3(nac):
    # ---- the connection breaks off when the work has begun: the NAC finishes it
    for kind in ('hup', 'pipe'):
        nac.fresh()
        code, said = nac.say('install', BREAK=kind)
        ok(f'broken off ({kind}): said', (code, 'THE CONNECTION BROKE OFF in the middle.' in said), (1, True))
        ok(f'broken off ({kind}): the NAC finishes it', until(lambda: not nac.busy.exists() and (nac.s/'once').exists()), True)
        ok(f'broken off ({kind}): complete', (nac.units(), nac.text(nac.s/'off'), nac.text(nac.s/'once'), (nac.tmp/'garage-new').exists()), (5, 'only trial starts so far', 'yes', False))
        code, said = nac.say('uninstall', BREAK=kind)
        ok(f'uninstall broken off ({kind}): the NAC finishes it', until(lambda: not nac.busy.exists() and not (nac.g/'run').exists()) and nac.units(), 0)
    # ---- settings
    nac.fresh()
    nac.say('install')
    conf = nac.ws/'508/garage.conf'
    conf.write_text(conf.read_text(encoding='utf-8').replace('sport=off', 'sport=on'), encoding='utf-8', newline='\n')
    before = nac.text(nac.g/'garage.conf')
    code, said = nac.say('settings', CUT='900')
    ok('settings, cut off on the way', (code, nac.text(nac.g/'garage.conf') == before, (nac.g/'garage.conf.new').exists(), nac.left()), (1, True, False, []))
    has('settings, cut off on the way: said', said, 'The settings did not arrive complete. The old ones stay.', 'were not sent')
    code, said = nac.say('settings')
    ok('settings', (code, nac.text(nac.g/'garage.conf') == conf.read_text(encoding='utf-8').replace('\nrear=auto\n', '\nrear=off\n').strip(), 'sport=on' in nac.text(nac.g/'garage.conf')), (0, True, True))
    # ---- the recovery
    for words, mode in ((('rescue', 'on'), 'on'), (('rescue', 'off'), 'off'), (('rescue', 'watch'), 'watch')):
        code, said = nac.say(*words)
        ok(' '.join(words), (code, nac.text(nac.k/'mode')), (0, mode))
    code, said = nac.say('rescue', 'test', '3')
    ok('rescue test 3', (code, nac.text(nac.k/'test')), (0, '3'))
    code, said = nac.say('rescue')
    has('rescue', said, 'recovery: only watches', 'the next 3 starts will count as failed')
    code, said = nac.say('rescue', 'reset')
    ok('rescue reset', (code, (nac.k/'test').exists()), (0, False))
    code, said = nac.say('rescue', 'undo')
    ok('rescue undo, nothing to do', (code, 'the recovery has switched nothing off' in said, 'Restart' in said), (0, True, False))
    mods = nac.r/'opt/nac-unchained/features'
    for m, by in (('01-aa-autostart', 'recovery\n'), ('05-speed-touch', 'recovery\n'), ('09-themes-menus', '')):
        (mods/m).mkdir(exist_ok=True)
        (mods/m/'DISABLED').write_text(by, newline='\n')
    (nac.s/'off').write_text('recovery: 3 failed starts in a row, 0 torn off\n', newline='\n')
    (nac.s/'once').unlink()
    code, said = nac.say('rescue', 'undo')
    ok('rescue undo: what the recovery switched off, and nothing else', (code, sorted(f.parent.name for f in mods.glob('*/DISABLED')), (nac.s/'once').exists()), (0, ['09-themes-menus'], True))
    has('rescue undo: said', said, 'on again: the mods 01 05, and Garage', 'the next start is a trial start', 'Restart the NAC now')


def part4(nac):
    # ---- uninstall, also a second time
    nac.fresh()
    code, said = nac.say('uninstall')
    ok('uninstall, nothing there', (code, 'Garage is not on this NAC' in said), (0, True))
    nac.say('install')
    (nac.g/'data/months.csv').write_text('1;2;3\n', newline='\n')
    nac.keep('drives')
    code, said = nac.say('uninstall', CUT='3000')
    ok('uninstall, its script was cut off on the way', (code, nac.units(), nac.text(nac.s/'off'), nac.left()), (1, 5, 'only trial starts so far', []))
    has('uninstall, its script was cut off on the way: said', said, 'the script did not arrive complete, nothing was changed')
    (nac.stub/'ro').write_text('')
    code, said = nac.say('uninstall')
    ok('uninstall, the start entries stay', (code, nac.text(nac.s/'off'), (nac.g/'run/garage.sh').exists(), nac.left()), (1, 'it is being removed', True, []))
    has('uninstall, the start entries stay: said', said, 'The start entries could not be removed. Garage is off and does nothing. Restart the NAC, then uninstall again', 'NOT REMOVED completely')
    (nac.stub/'ro').unlink()
    code, said = nac.say('uninstall')
    ok('uninstall, the second time', (code, nac.units(), sorted(f.name for f in nac.g.iterdir()), nac.text(nac.g/'data/months.csv'), nac.k.exists()), (0, 0, ['data', 'garage.conf'], '1;2;3', False))
    nac.kept('drives')
    shutil.rmtree(nac.g/'run')                                  # an older attempt that was cut off: it goes away with the script that is sent along
    code, said = nac.say('uninstall')
    ok('uninstall, without its own scripts there', (code, nac.units(), sorted(f.name for f in nac.g.iterdir())), (0, 0, ['data', 'garage.conf']))
    nac.kept('drives')
    code, said = nac.say('uninstall', 'all')
    ok('uninstall all', (code, nac.units(), sorted(f.name for f in (nac.r/'opt').iterdir())), (0, 0, ['nac-unchained']))
    nac.kept('drives')
    mark = nac.r/'opt/nac-unchained/features/05-speed-touch/DISABLED'
    mark.write_text('recovery\n', newline='\n')
    code, said = nac.say('uninstall', 'all')
    ok('uninstall all, after the recovery has acted', (code, 'has switched off the mods 05, and they stay off. On again, also later: garage.cmd 508 rescue undo' in said, mark.exists()), (0, True, True))
    code, said = nac.say('rescue', 'undo')
    ok('rescue undo, without Garage and without the recovery', (code, 'on again: the mods 05' in said and 'Restart the NAC now' in said, mark.exists()), (0, True, False))
    # ---- from memory only
    nac.fresh()
    code, said = nac.say('try')
    ok('try', (code, nac.pages(), nac.units(), nac.left()), (0, 'own own', 0, []))
    has('try: said', said, 'gone after a restart of the NAC', 'the last tile of Vehicle Apps')
    code, said = nac.say('try')
    ok('try twice', (code, 'being tried already' in said, nac.pages()), (1, True, 'own own'))
    code, said = nac.say('try-end')
    ok('try-end', (code, nac.pages(), nac.g.exists(), (nac.tmp/'garage-try').exists(), nac.left()), (0, 'stock stock', False, False, []))
    code, said = nac.say('try-end')
    ok('try-end twice', (code, 'nothing is being tried' in said), (0, True))


def part5(nac):
    # ---- back to the version that was there before
    def now():
        return (nac.text(nac.g/'run/version') or '?').split()[0]
    present = (APP/'VERSION').read_text().strip()
    new = '9.9' if present == '1.8' else present                # as long as the present version still has the number of the kept one
    (nac.top/'garage/VERSION').write_text(new+'\n')
    nac.fresh()
    code, said = nac.say('back')
    ok('back, nothing there', (code, 'Garage is not installed on this NAC' in said and 'NOT DONE.' in said), (1, True))
    nac.say('install', '1.8')
    ok('a kept version', (now(), (nac.k/'rescue.sh').exists(), nac.units()), ('1.8', True, 5))
    old = nac.text(nac.g/'run/version')
    nac.say('install')
    ok('the present one over it', (now(), nac.text(nac.s/'previous').split()[0], nac.units(), nac.text(nac.k/'mode')), (new, '1.8', 5, 'watch'))
    (nac.g/'data/months.csv').write_text('1;2;3\n', newline='\n')
    (nac.s/'good').write_text(old+'\n'+nac.text(nac.g/'run/version')+'\n', newline='\n')
    nac.say('on')
    nac.keep('two')
    code, said = nac.say('back')
    ok('back', (code, now(), (nac.s/'off').exists(), nac.text(nac.g/'data/months.csv')), (0, '1.8', False, '1;2;3'))
    has('back: said', said, 'This puts Garage 1.8', f'over version {new}', 'the older version is there')
    ok('back: the recovery stays, for the mods', ((nac.k/'rescue.sh').exists(), nac.units()), (True, 5))
    nac.kept('two')
    nac.say('off')
    code, said = nac.say('back')
    ok('back, while it is off: it stays off', (code, now(), (nac.s/'off').exists()), (0, '1.8', True))
    code, said = nac.say('back')
    ok('back twice: the present one again', (code, now()), (0, new))
    nac.kept('two')
    nac.say('back')
    (nac.s/'good').unlink()                                     # the present one never had a good start in this form
    code, said = nac.say('back')
    ok('back, but it has to prove itself anew: that is no "Done"', (code, now(), (nac.s/'off').exists(), (nac.s/'once').exists(), 'Done.' in said, 'prove itself once more' in said), (1, new, True, True, False, True))
    nac.kept('two')
    (nac.s/'previous').unlink()
    code, said = nac.say('back')
    ok('back, nothing noted: the newest kept one', (code, now(), 'The NAC has not noted which version was there before. This is the newest one kept on this PC.' in said, 'prove itself once more' in said), (1, KEPT.split(', ')[-1], True, True))      # since 1.3 a version needs a good start before it is switched on
    nac.kept('two')
    (nac.s/'previous').write_text('0.7 (x)\n', newline='\n')
    code, said = nac.say('back')
    ok('back, to one that is not on this PC', (code, now()), (1, new))
    has('back, to one that is not on this PC: said', said, f'Version 0.7 was there before, but it is not on this PC. Kept versions: {KEPT}. Choose one with: .\\garage.cmd 508 install VERSION')
    code, said = nac.say('install', '0.7')
    ok('install of a version that is not there', (code, f'There is no version 0.7 on this PC. Kept versions: {KEPT}' in said, now()), (1, True, new))


def part6(nac):
    # ---- the kept drives: to the PC and back
    def drive(start, km):
        return f'{start};1800;1500;{km:.2f};3.100;0.500;0.100;1.200;600;12.50;2;0;80;70;10.0;40;-20;;0.0;0.000;0.000;1:1800/20.0;60;1,2;0,1;0,0;3,4'
    head, day = '# start;seconds;...', {'2026-11': 1795000000, '2026-12': 1797000000}
    def put(folder, month, *numbers):
        (folder/f'drives-{month}.csv').write_text('\n'.join([head]+[drive(day[month]+n*10000, 20+n) for n in numbers])+'\n', newline='\n')
    def starts(folder, month):
        return [(int(x.split(';')[0])-day[month])//10000 for x in (nac.text(folder/f'drives-{month}.csv') or '').splitlines() if x[0] != '#']
    nac.fresh()
    code, said = nac.say('data')
    ok('data, nothing there', (code, 'Garage is not on this NAC, there are no drives to copy.' in said), (1, True))
    nac.say('install')
    on, pc = nac.g/'data', nac.ws/'508/garage-data'
    put(on, '2026-11', 1, 2, 3)
    put(on, '2026-12', 1, 2)
    (on/'months.csv').write_text('# month\n2026-10;9;900.00;1.000;1.000;1.000;1.000;1.00;1\n2026-11;3;66.00;9.300;1.500;0.300;3.600;37.50;5400\n2026-12;2;43.00;6.200;1.000;0.200;2.400;25.00;3600\n', newline='\n')
    (on/'prices.csv').write_text('# from\n2026-11-01;1.10;7.10;12;lei\n', newline='\n')
    cable = '1795500000;3600;40;60;10.0;;0:40,1800:50,3600:60'
    (on/'charges.csv').write_text(f'# start\n{cable}\n', newline='\n')
    (on/'months.csv.new').write_text('half')
    for cut in ('700', '2560', '6000'):       # the second one exactly between two files
        code, said = nac.say('data', CUT_OUT=cut)
        ok(f'data, cut off after {cut} bytes', (code, 'The copy is not complete. Nothing on this PC was changed. Please try again.' in said, pc.exists(), 'Traceback' in said), (1, True, False, False))
    code, said = nac.say('data')
    ok('data', (code, '5 drives, saved in' in said, sorted(f.name for f in pc.iterdir())), (0, True, ['charges.csv', 'drives-2026-11.csv', 'drives-2026-12.csv', 'log', 'months.csv', 'prices.csv']))
    all_months = nac.text(on/'months.csv')
    code, said = nac.say('data', 'back')
    ok('data back, nothing is missing', (code, 'Everything that is on this PC is on the NAC already.' in said), (0, True))
    nac.keep('drives')
    # the NAC was emptied, then two new drives came
    for f in on.iterdir():
        f.unlink()
    put(on, '2026-12', 5, 6)
    (on/'months.csv').write_text('# month\n2026-12;2;51.00;6.200;1.000;0.200;2.400;25.00;3600\n', newline='\n')
    (on/'prices.csv').write_text('# from\n2026-12-20;1.40;7.90;12;lei\n', newline='\n')
    later = cable.replace('1795500000', '1797500000')
    (on/'charges.csv').write_text(f'# start\n{later}\n1797600000;60;4', newline='\n')           # the last one was cut off by a power cut
    nac.keep('emptied')
    code, said = nac.say('data', 'back', CUT='900')
    ok('data back, cut off on the way', (code, starts(on, '2026-12'), starts(on, '2026-11'), nac.left()), (1, [5, 6], [], []))
    code, said = nac.say('data', 'back')
    ok('data back: all drives, in their order', (code, starts(on, '2026-11'), starts(on, '2026-12'), nac.left()), (0, [1, 2, 3], [1, 2, 5, 6], []))
    has('data back: said', said, 'This puts 5 drives of this PC on the NAC of the 508 again', 'the drives are there')
    ok('data back: the sums of the months', nac.text(on/'months.csv').splitlines()[1:], all_months.splitlines()[1:3]+['2026-12;4;94.00;12.400;2.000;0.400;4.800;50.00;7200'])
    ok('data back: the prices of both', nac.text(on/'prices.csv').splitlines()[1:], ['2026-11-01;1.10;7.10;12;lei', '2026-12-20;1.40;7.90;12;lei'])
    ok('data back: the charges of both, no half line', nac.text(on/'charges.csv').splitlines()[1:], [cable, later])
    code, said = nac.say('data', 'back')
    ok('data back twice: nothing more to do', (code, 'is on the NAC already' in said), (0, True))
    # a drive ends while the laptop works out what is missing
    nac.kept('emptied')
    code, said = nac.say('data', 'back', APPEND=(on/'drives-2026-12.csv').as_posix())
    ok('data back, a drive was saved in between: nothing is changed', (code, 'a drive was saved in between, nothing was changed' in said, starts(on, '2026-11'), len(starts(on, '2026-12')), nac.left()), (1, True, [], 3, []))
    code, said = nac.say('data', 'back')
    ok('data back, the next time it works', (code, starts(on, '2026-11'), len(starts(on, '2026-12'))), (0, [1, 2, 3], 5))
    nac.kept('emptied')
    (on/'drives-2026-11.csv.new').mkdir()
    code, said = nac.say('data', 'back')
    ok('data back, one file cannot be written: said', (code, 'not everything could be written' in said, starts(on, '2026-12')), (1, True, [1, 2, 5, 6]))
    # somebody copies the emptied NAC first: the PC puts its longer files aside, and still finds them
    nac.kept('emptied')
    code, said = nac.say('data')
    ok('data of an emptied NAC: the longer files stay on the PC', (code, starts(pc, '2026-12'), len(list(pc.glob('*-before-*.csv'))) > 0), (0, [5, 6], True))
    code, said = nac.say('data', 'back')
    ok('data back after that: all drives', (code, starts(on, '2026-11'), starts(on, '2026-12')), (0, [1, 2, 3], [1, 2, 5, 6]))
    nac.kept('emptied')
    (on/'removed.txt').write_text('2026-11\n', newline='\n')
    code, said = nac.say('data', 'back')
    ok('data back: a month that the NAC removed for room stays away', (code, starts(on, '2026-11'), starts(on, '2026-12'), 'stay on this PC only' in said), (0, [], [1, 2, 5, 6], True))
    # damaged files, on both sides: half a line, zeros, an empty file. No whole line is lost, nothing of the rest comes along
    nac.kept('drives')
    whole = {f.name: f.read_bytes() for f in pc.glob('*.csv')}
    (on/'drives-2026-12.csv').write_bytes(whole['drives-2026-12.csv']+bytes(60)+b'\n'+drive(day['2026-12']+70000, 5).encode()[:60])
    (on/'drives-2026-11.csv').write_bytes(b'')
    (on/'months.csv').write_bytes(b'')
    code, said = nac.say('data')
    ok('data, damaged files on the NAC', (code, 'Traceback' in said, '2 drives, saved in' in said, len(list(pc.glob('drives-2026-11-before-*.csv')))), (0, False, True, 1))
    code, said = nac.say('data', 'back')
    ok('data back over damaged files: every whole drive, no rubbish', (code, 'Traceback' in said, starts(on, '2026-11'), (on/'drives-2026-12.csv').read_bytes() == whole['drives-2026-12.csv']), (0, False, [1, 2, 3], True))
    ok('data back over damaged files: the sums', [x.split(';')[:2] for x in nac.text(on/'months.csv').splitlines()[1:]], [['2026-10', '9'], ['2026-11', '3'], ['2026-12', '2']])
    shutil.rmtree(pc)
    code, said = nac.say('data', 'back')
    ok('data back, nothing on this PC', (code, 'There are no drives of the 508 on this PC' in said), (1, True))
    code, said = nac.say('data', 'forward')
    ok('data and another word', (code, 'data, or data back' in said), (1, True))
    two = ['1;itp;;2026-01-01;2027-01-01;;;;', '2;rca;;2026-01-01;2026-12-31;;;;']
    (on/'papers.txt').write_text('\n'.join(two)+'\n', newline='\n')
    nac.say('data')
    (on/'papers.txt').write_text(two[1]+'\n', newline='\n')
    code, said = nac.say('data')
    ok('data: a paper that is not on the NAC any more stays beside', (code, [f.read_text().splitlines() for f in pc.glob('papers-before-*.txt')], (pc/'papers.txt').read_text().splitlines()), (0, [two], two[1:]))

    # charges and refuellings (3.0): a list, kept and put back line by line, in the order of their time; since.txt and ignition.txt are only how things were a moment ago
    head_m = '# kind;time of the stop'
    mark = lambda kind, when: f'{kind};{when};{when+100};12.0;10;60;{when-500};4.00;500;400;0.500;0.100;0.000;0.000;0;0;0.00;4.00;0;0;0;0;0.000'
    (on/'marks.csv').write_text('\n'.join([head_m, mark('fuel', 1795600000), mark('charge', 1795700000)])+'\n', newline='\n')
    (on/'since.txt').write_text('one\n', newline='\n'); (on/'ignition.txt').write_text('one\n', newline='\n'); nac.say('data')
    (on/'since.txt').write_text('two\n', newline='\n'); (on/'ignition.txt').write_text('two\n', newline='\n'); nac.say('data')
    ok('since.txt and ignition.txt: no copies from before', sorted(f.name for f in pc.glob('*ignition*'))+sorted(f.name for f in pc.glob('since*')), ['ignition.txt', 'since.txt'])
    (on/'marks.csv').write_text('\n'.join([head_m, mark('charge', 1795800000)])+'\n', newline='\n')
    nac.say('data')
    ok('marks: the older ones stay on the PC beside', [f.read_text().splitlines()[1:] for f in pc.glob('marks-before-*.csv')], [[mark('fuel', 1795600000), mark('charge', 1795700000)]])
    code, said = nac.say('data', 'back')
    ok('marks: put back, in the order of their time', (code, nac.text(on/'marks.csv').splitlines()), (0, [head_m, mark('fuel', 1795600000), mark('charge', 1795700000), mark('charge', 1795800000)]))

    # what the reader has learned is not a list: any change keeps the copy from before (2.8)
    (on/'energy.txt').write_text('learned one\n', newline='\n'); nac.say('data')
    nac.say('data')
    ok('learned, unchanged: no second copy', [f.name for f in pc.glob('energy*')], ['energy.txt'])
    (on/'energy.txt').write_text('two\n', newline='\n'); nac.say('data')
    ok('learned, changed: the one from before is kept', sorted(nac.text(f) for f in pc.glob('energy*')), ['learned one', 'two'])


def part_snapshot(nac):
    """everything the car has said: a script stands for garage-look, which says 5 of each number, 0 of 0, and nothing of 344"""
    nac.fresh()
    look, folder, version = nac.top/'garage/tools/garage-look', nac.ws/'508/garage-data/snapshots', nac.r/'etc/os-release'
    good = """#!/bin/sh
k=0; for x; do a=${x%-*}; b=${x#*-}; while [ $a -le $b ]; do case $a in 344) echo "$a -" ;; 346) echo "$a 511 1" ;; 744) echo "$a 80 1" ;; 660) echo "$a 16 1" ;; *) echo "$a 5 1" ;; esac; a=$((a+1)); k=$((k+1)); done; done; echo "end $k"
"""
    os_release = 'NAME="NAC"\nBUILD_ID="NAC_SOC_SYS_%s_NAC#1-230821"\n'
    look.write_text(good, newline='\n')
    kept = lambda: sorted(folder.glob('*')) if folder.exists() else []       # noqa: E731
    version.write_text(os_release % '44.05.10.01', newline='\n')
    code, said = nac.say('snapshot')
    ok('snapshot, another firmware', (code, 'only for 44.07.33.32 and 44.06.44.22: nothing was asked' in said, kept(), nac.left()), (1, True, [], []))
    version.write_text(os_release % '44.07.33.32', newline='\n')
    for name, text in (('breaks off', good.replace('; echo "end $k"', '; exit 1')), ('is cut short', good.replace('end $k', 'end 3'))):
        look.write_text(text, newline='\n')
        code, said = nac.say('snapshot')
        ok(f'snapshot, {name}', (code, 'Nothing was kept' in said, kept(), nac.left()), (1, True, [], []))
    look.write_text('#!/bin/sh\n'+'k=0; for x; do a=${x%-*}; b=${x#*-}; while [ $a -le $b ]; do echo "$a -"; a=$((a+1)); k=$((k+1)); done; done; echo "end $k"\n', newline='\n')
    code, said = nac.say('snapshot')
    ok('snapshot, the car has said nothing yet', (code, 'has not heard anything' in said, kept()), (1, True, []))
    look.write_text(good, newline='\n')
    code, said = nac.say('snapshot')
    ok('snapshot', (code, '565 signals asked for, 564 have a value' in said, len(kept()), nac.left()), (0, True, 1, []))
    whole = json.loads(kept()[0].read_text(encoding='utf-8'))
    by = {r['number']: r for r in whole['signals']}
    ok('snapshot: what is in it', (whole['firmware'], by[744]['can'], by[744]['name'], by[744]['means'], by[346]['means'], by[660]['means'], by[573]['name']),
       ('44.07.33.32', '3E0', 'Traction battery level', '80 %', 'not valid', 'OK', 'Distance unit'))
    ok('snapshot: not the VIN', [r for r in whole['signals'] if r['can'] in ('336', '3B6', '2B6', '7FF')], [])
    kept()[0].unlink()
    version.write_text(os_release % '44.06.44.22', newline='\n')
    code, said = nac.say('snapshot')
    there = {(r['can'], r['start'], r['bits']): r for r in json.loads(kept()[0].read_text(encoding='utf-8'))['signals']}
    ok('snapshot, 44.06.44.22: its own numbers, the same names', (code, there['3E0', 0, 8]['number'], there['3E0', 0, 8]['name'], there['260', 6, 1]['number']), (0, 729, 'Traction battery level', 560))


def table_of(rows):
    """a resource-table-cfg.itz: {setting: (owner, store, number, size)}"""
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        c = sqlite3.connect(Path(folder)/'x')
        c.execute('CREATE TABLE LocalDB (ResourceID TEXT PRIMARY KEY, DataSize INTEGER, Data BLOB)')
        for name, (owner, store, number, size) in rows.items():
            c.execute('INSERT INTO LocalDB VALUES (?, 212, ?)', (name, b'\0\0\0\0\2'+bytes(11)+size.to_bytes(4, 'little')+b''.join(x.encode().ljust(64, b'\0') for x in (owner, store, number))))
        c.commit()
        c.close()
        return (Path(folder)/'x').read_bytes()


def part_massage(nac):
    """which seats have massage, and the test that opens the car's own massage screen: scripts stand for the two little programs"""
    sys.path.insert(0, str(APP/'tools'))
    import which_car as W
    nac.fresh()
    tools, store = nac.top/'garage/tools', nac.r/'Data/mnt-wt'
    log = nac.stub/'seat'
    coded = lambda has, which: (tools/'garage-coding').write_text(f'#!/bin/sh\nfor x; do case $x in ca81) echo "$x {has}" ;; ca90) echo "$x {which}" ;; esac; done; echo "end $#"\n', newline='\n')      # noqa: E731
    seat = lambda text: (nac.top/'garage/car/bin/garage-seat').write_text(f"#!/bin/sh\necho \"$*\" >>'{log.as_posix()}'\n{text}\n", newline='\n')      # noqa: E731
    seat('echo passed on')
    tiles, line = [], lambda: [dict(x.split('=', 1) for x in (nac.ws/'508/garage.conf').read_text(encoding='utf-8').splitlines() if x[:1] != '#' and '=' in x)[k] for k in ('massage_coded', 'massage_seats')]      # noqa: E731
    coded('01', '02')
    code, said = nac.say('massage')
    ok('massage, a NAC without the tables', (code, 'the NAC does not say' in said, nac.left()), (0, True, []))
    (store/W.CODERS[0]).mkdir()
    (store/W.CODERS[0]/'resource-table-cfg.itz').write_bytes(table_of({W.SEATS: (W.CODERS[0], 'secure', '0x0100ca81', 1), W.SEATS_OF: (W.CODERS[0], 'secure', '0x0100ca90', 1)}))
    for has, which, words in (('01', '02', 'driver and passenger.'), ('01', '00', 'coding: driver.'), ('01', '01', 'coding: passenger.'), ('00', '02', 'none of the front seats'), ('01', '-', 'does not say'), ('-', '02', 'does not say'), ('01', '07', 'does not say')):
        coded(has, which)
        code, said = nac.say('massage')
        ok(f'massage, coded {has} {which}', (code, words in said, nac.text(log), nac.left()), (0, True, None, []))
        tiles.append(line())
    ok('massage: the tiles go by it; not said, what is there stays', tiles, [['on', 'both'], ['on', 'driver'], ['on', 'passenger'], ['off', 'passenger'], *[['off', 'passenger']]*3])
    coded('01', '00')
    code, said = nac.say('massage', 'passenger')
    ok('massage passenger, but only the driver has it: nothing is sent', (code, 'Nothing was sent' in said, nac.text(log)), (1, True, None))
    code, said = nac.say('massage', 'back')
    ok('massage, not a seat', (code, 'massage driver or massage passenger' in said, nac.text(log)), (1, True, None))
    code, said = nac.say('massage', 'driver')
    ok('massage driver', (code, 'has passed it on' in said, 'Only while the car is parked' in said, nac.text(log), nac.left()), (0, True, True, 'driver', []))
    for text, words in (('echo nobody took it; exit 1', 'did not pass it on'), ('exit 3', 'was not there'), ('exit 4', 'broke off'), ('exit 1', 'broke off'), (':', 'broke off')):
        seat(text)
        code, said = nac.say('massage', 'driver')
        ok(f'massage driver, {text}', (code, words in said, 'has passed it on' in said, nac.left()), (1, True, False, []))
    log.unlink()
    kept = nac.ws/'508/garage-data/coding'                     # the same out of a whole list, when the NAC itself says nothing
    kept.mkdir(parents=True)
    (kept/'508-20270101-000000.json').write_text(json.dumps({'settings': [{'name': W.SEATS, 'value': 1}, {'name': W.SEATS_OF, 'value': 1}]}))
    code, said = nac.say('try')
    ok('... and out of the list that coding has kept', (line(), 'only the passenger' in said), (['on', 'passenger'], True))
    (nac.r/MARK).write_bytes(b'02:00:00:99:99:99\0')
    code, said = nac.say('massage', 'driver')
    ok('massage, another NAC', (code, 'THIS IS NOT THE NAC' in said, nac.text(log)), (1, True, None))


def part_coding(nac):
    """how the car is coded: a script stands for garage-coding, which keeps what it was asked and says 01 to all but a few"""
    sys.path.insert(0, str(APP/'tools'))
    import which_car as W
    nac.fresh()
    reader, folder, conf, store = nac.top/'garage/tools/garage-coding', nac.ws/'508/garage-data/coding', nac.ws/'508/garage.conf', nac.r/'Data/mnt-wt'
    good = f"""#!/bin/sh
echo "$*" >'{(nac.stub/"asked").as_posix()}'
for x; do case $x in 88a0) echo "$x 00" ;; 88b2) echo "$x 1d" ;; 889a) echo "$x 04" ;; ca81) echo "$x MASSAGE" ;; 0002) echo "$x 1234" ;; 0003) echo "$x -" ;; 0004) echo "$x ?" ;; 0005) echo "$x long" ;; *) echo "$x 01" ;; esac; done; echo "end $#"
"""
    kept = lambda: sorted(folder.glob('*.json')) if folder.exists() else []       # noqa: E731
    line = lambda name: next((x for x in conf.read_text(encoding='utf-8').splitlines() if x.startswith(name+'=')), None) if conf.exists() else None       # noqa: E731
    asked = lambda: nac.text(nac.stub/'asked')                 # noqa: E731
    reader.write_text(good.replace('MASSAGE', '01'), newline='\n')
    code, said = nac.say('coding')
    ok('coding, a NAC without the tables', (code, 'Nothing was asked' in said, asked(), kept(), nac.left()), (1, True, None, [], []))
    tele, drive = W.CODERS
    rows = {W.KEYS['brand']: (tele, 'secure', '0x010088a0', 1), W.KEYS['energy']: (tele, 'secure', '0x0100889a', 1), W.SEATS: (tele, 'secure', '0x0100CA81', 1), W.REAR: (tele, 'secure', '0x0100e581', 1),
            'ERG_TWO': (tele, 'secure', '0x01000002', 2), 'ERG_NONE': (tele, 'secure', '0x01000003', 1), 'ERG_NO': (tele, 'secure', '0x01000004', 1), 'ERG_LONG': (tele, 'secure', '0x01000005', 2),
            'ERG_VIN': (tele, 'secure', '0x01000006', 17), 'ERG_KEY': ('keyprovider', 'secure', '0x01000007', 1), 'ERG_FILE': (tele, '', '', 1), 'ERG_EVIL': (tele, 'secure', '$(reboot)', 1), 'ERG; reboot': (tele, 'secure', '0x01000008', 1),
            'ERG_TWICE': (tele, 'secure', '0x01000009', 1)}
    for owner, more in ((tele, rows), (drive, {W.KEYS['carline']: (drive, 'secure', '0x010088b2', 1), 'ERG_TWICE': (drive, 'secure', '0x0100000a', 1)})):
        (store/owner).mkdir()
        (store/owner/'resource-table-cfg.itz').write_bytes(table_of(more))
    only = 'ca81 889a 88a0 88b2 e581 0002 0003 0004 0005'
    for name, text, exits in (('breaks off', good.replace('; echo "end $#"', '; exit 1'), 'did not say everything'), ('is cut short', good.replace('*) echo "$x 01"', '*) :'), 'did not say everything'), ('has no such service', '#!/bin/sh\nexit 3\n', 'does not run on this NAC'),
                              ('has nothing stored', '#!/bin/sh\nfor x; do echo "$x -"; done; echo "end $#"\n', 'keeps no coding')):
        reader.write_text(text, newline='\n')
        code, said = nac.say('coding')
        ok(f'coding, the NAC {name}', (code, exits in said, kept(), nac.left()), (1, True, [], []))
    reader.write_text(good.replace('MASSAGE', '00'), newline='\n')
    code, said = nac.say('coding')
    ok('coding', (code, 'Massage in the front seats: no' in said, 'Electric motor at the rear: yes' in said, 'The car: Peugeot 508, hybrid' in said, '9 settings asked for, 6 have a value' in said, len(kept()), nac.left()), (0, True, True, True, True, 1, []))
    ok('coding: asks only for settings of the equipment', sorted(asked().split()), sorted(only.split()))
    by = {r['name']: r for r in json.loads(kept()[0].read_text(encoding='utf-8'))['settings']}
    ok('coding: what is kept', ([by[k]['value'] for k in (W.SEATS, W.KEYS['carline'], 'ERG_TWO', 'ERG_NONE')], [by[k].get('said') for k in ('ERG_TWO', 'ERG_NONE', 'ERG_NO', 'ERG_LONG')]), ([0, 29, None, None], ['1234', 'nothing stored', 'refused', 'too long']))
    ok('coding: Garage goes by it. The motor of the 508 is known by its name', (line('massage_coded'), line('rear_coded'), 'settings sends it' in said), ('massage_coded=off', 'rear_coded=', True))
    table = [x.split(';') for x in (APP/'tools/coding.csv').read_text(encoding='utf-8').splitlines() if x[:1] != '#'][1:]
    ok('coding.csv: whole, each setting once, each group in one piece', ({len(x) for x in table}, len({x[0] for x in table}), len([1 for a, b in zip(table, table[1:]) if a[1] != b[1]])+1), ({5}, len(table), len({x[1] for x in table})))
    ok('coding.csv: has the settings that Garage goes by', set(W.STORED.values())-{x[0] for x in table if x[4] == '1'}, set())
    text = kept()[0].with_suffix('.txt').read_text(encoding='utf-8')
    has('coding: the list to read', text, 'How the 508 Hybrid is coded', '\n\nThe car and general\n  Brand: Peugeot\n  Carline: 29\n  What drives the car: hybrid\n', '\n  Massage in the front seats: no\n',
        '\n\nOthers\n', '\n  ERG_TWO: 0x1234\n', '\n  ERG_NONE: nothing stored\n', '\n  ERG_NO: refused\n', '\n  ERG_LONG: too long\n')
    ok('coding: only what is known is shown at once', ('What drives the car: hybrid' in said, 'ERG_' in said, 'To read: ' in said), (True, False, True))
    code, said = nac.say('coding')
    ok('coding, once more: nothing new to say', (code, 'settings sends it' in said, line('massage_coded')), (0, False, 'massage_coded=off'))
    code, said = nac.say('try')
    ok('coding, and the NAC does not say which car it is', (code, 'does not say clearly' in said, 'Traceback' in said, line('massage_coded'), line('mass_coded')), (0, True, False, 'massage_coded=off', 'mass_coded='))
    c = sqlite3.connect(store/'wt.itz')
    c.execute('CREATE TABLE LocalDB (ResourceID TEXT PRIMARY KEY, DataSize INTEGER, Data BLOB)')
    c.execute('INSERT INTO LocalDB VALUES (?, 17, ?)', ('/node/'+W.CALLED, b'Peugeot R83 PHEV'))
    c.commit()
    c.close()
    code, said = nac.say('try')
    ok('AN OFF THAT THE STORE HAS SAID STAYS, also when the car is known by its name', ('The coding fits' in said, line('massage_coded')), (True, 'massage_coded=off'))
    for f in kept():
        f.unlink()
    nac.say('try')
    ok('... without the list it is cleared, as before', line('massage_coded'), 'massage_coded=')
    (nac.r/MARK).write_bytes(b'02:00:00:99:99:99\0')
    (nac.stub/'asked').unlink()
    code, said = nac.say('coding')
    ok('coding, another NAC', (code, 'THIS IS NOT THE NAC' in said, asked(), kept()), (1, True, None, []))


def part7(nac):
    # ---- designs for the whole screen
    here, there = nac.top/'garage/car/designs', nac.g/'designs'
    def names():
        return sorted(f.name for f in there.iterdir()) if there.is_dir() else []
    nac.fresh()
    nac.say('install')
    ok('design: all of this PC come with the installation', names(), sorted(f.name for f in here.iterdir()))
    for f in list(here.iterdir()):                              # the rest of this part looks at one of them
        if f.name != 'horizon':
            shutil.rmtree(f)
    nac.fresh()
    code, said = nac.say('design')
    ok('design, no Garage there', (code, 'Garage is not on this NAC' in said and '  horizon' in said), (0, True))
    nac.say('install')
    version = nac.text(nac.g/'run/version')
    ok('design: comes with the installation, whole', (names(), sorted(f.name for f in (there/'horizon').iterdir()) == sorted([f.name for f in (here/'horizon').iterdir()]+['files.md5'])), (['horizon'], True))
    ok('design: not on the list of what has to be whole', 'designs/' in nac.text(nac.g/'installed'), False)
    shutil.copytree(here/'horizon', here/'aurora')
    about = (here/'aurora/about.json').read_text(encoding='utf-8').replace('Horizon', 'Aurora')
    (here/'aurora/about.json').write_text(about, encoding='utf-8', newline='\n')
    code, said = nac.say('design', 'add', 'aurora', CUT='90000')
    ok('design add, cut off on the way', (code, names(), nac.left(), 'the files did not arrive complete, nothing was changed' in said), (1, ['horizon'], [], True))
    code, said = nac.say('design', 'add', 'aurora')
    ok('design add', (code, names(), nac.text(there/'aurora/about.json') == about.strip(), nac.left()), (0, ['aurora', 'horizon'], True, []))
    has('design add: said', said, 'Nothing restarts', 'designs on this NAC: aurora horizon', 'when Garage is opened the next time')
    code, said = nac.say('design')
    has('design: both lists', said, 'On this PC:\n  aurora\n  horizon', 'aurora\n  horizon\n  the page Designs is not switched on')
    code, said = nac.say('design', 'remove', 'aurora')
    ok('design remove', (code, names(), (here/'aurora').is_dir()), (0, ['horizon'], True))
    code, said = nac.say('design', 'remove', 'aurora')
    ok('design remove twice', (code, 'there is no design aurora on this NAC' in said), (1, True))
    nac.say('design', 'add', 'aurora', BREAK='hup')
    ok('design add, the connection breaks off: the NAC finishes it', until(lambda: not nac.busy.exists() and names() == ['aurora', 'horizon']), True)
    nac.say('install')
    ok('a new design is no other version of Garage', nac.text(nac.g/'run/version'), version)
    (here/'aurora/Main.qml').write_text('import QtQuick 2.0\nItem { function f() { var r = new XMLHttpRequest() } }\n')
    nac.say('design', 'remove', 'aurora')
    code, said = nac.say('design', 'add', 'aurora')
    ok('a design that may not go to a car stays here', (code, names(), 'can not go to a car' in said and 'reads or sends something by itself: XMLHttpRequest' in said), (1, ['horizon'], True))
    code, said = nac.say('install')
    ok('and Garage is installed without it', (code, names(), 'The design aurora stays here' in said), (0, ['horizon'], True))
    for words in (('add',), ('add', '../qml'), ('add', 'horizon;reboot'), ('remove', '.'), ('remove', '..'), ('move', 'horizon'), ('add', 'nothing-here')):
        code, said = nac.say('design', *words)
        ok(f'design {words}: refused', (code, names()), (1, ['horizon']))
    nac.fresh()
    nac.say('install', '1.8')
    code, said = nac.say('design', 'add', 'horizon')
    ok('design add over a version that has none', (code, names(), 'This version of Garage has no designs yet' in said, nac.left()), (1, [], True, []))


def main():
    parts = {'1': part1, '2': part2, '3': part3, '4': part4, '5': part5, '6': part6, '7': part7, '8': part_snapshot, '9': part_coding, '10': part_massage}
    chosen = sys.argv[1:] or list(parts)
    if len(chosen) > 1:                                         # side by side: they wait most of the time
        running = [subprocess.Popen([sys.executable, '-X', 'utf8', __file__, p], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for p in chosen]
        said = [p.communicate()[0].decode('utf-8', 'replace') for p in running]
        print(''.join(said), end='')
        return any(p.returncode for p in running)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        top = Path(folder).resolve()
        for f in ('bin', 'sent'):
            (top/f).mkdir()
        (top/'fake.py').write_text(FAKE, encoding='utf-8')
        (top/'bin/sleep').write_text('#!/bin/sh\n# seconds are a twentieth here\nexec /usr/bin/sleep $(case $1 in 1) echo 0.05 ;; 2) echo 0.1 ;; 3) echo 0.15 ;; 60) echo 0.5 ;; *) echo "$1" ;; esac)\n', newline='\n')
        for f in ('car', 'tools', 'VERSION'):                   # a copy of Garage, with invented pages
            (shutil.copytree if (APP/f).is_dir() else shutil.copy)(APP/f, top/'garage'/f)
        (top/'garage/tools/make_pages.py').write_text(MAKER)
        for v in sorted((APP/'versions').iterdir()):
            shutil.copytree(v, top/'garage/versions'/v.name)
            (top/'garage/versions'/v.name/'make_pages.py').write_text(MAKER)
        nac = Nac(top)
        try:
            parts[chosen[0]](nac)
        finally:
            nac.end_processes()
    print(f'laptop, really run, part {chosen[0]}: {checks} checks, '+(f'{failed} FAILED' if failed else 'ALL PASSED'))
    return failed > 0


if __name__ == '__main__':
    sys.exit(main())
