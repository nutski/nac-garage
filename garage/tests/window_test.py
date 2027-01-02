"""window_test.py [--headless] [a|b|c|d] [FOLDER FOR PICTURES] - a: car, connection, backup, try; b: install, trial starts, keep; c: what it shows, the drives, off and on; d: back, the wrong car, no answer, take it off. Clicks through the installer's window (tools/window.py). Its commands are really run, against the folder that stands for a NAC
(laptop_run_test.py). No NAC, no car, no network; the window is invisible.
--headless exercises actions without rendering or checking layout. Screenshots require Windows."""
import importlib.util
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
import traceback
from pathlib import Path

MAC = sys.platform == 'darwin'
HERE = Path(__file__).resolve().parent
APP = HERE.parent
_spec = importlib.util.spec_from_file_location('run', HERE/'laptop_run_test.py')
L = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(L)
has = L.has


def ok(name, is_, should=True):
    L.ok(name, is_, should)

HEADLESS = '--headless' in sys.argv[1:]
words = [arg for arg in sys.argv[1:] if arg != '--headless']
PART = words.pop(0) if words and words[0] in ('a', 'b', 'c', 'd') else ''
OUT = Path(words[0]) if words else None
seen = []                                                        # every sentence that was on the window


def picture(w, name):
    """the window as Windows draws it, also outside the screen"""
    if not OUT:
        return
    import ctypes
    from ctypes import wintypes as t
    from PIL import Image
    u, g = ctypes.windll.user32, ctypes.windll.gdi32
    for f in (u.GetParent, u.GetDC, g.CreateCompatibleDC, g.CreateCompatibleBitmap, g.SelectObject):
        f.restype = t.HANDLE
    h = t.HWND(u.GetParent(t.HWND(w.root.winfo_id())))
    r = t.RECT(); u.GetWindowRect(h, ctypes.byref(r)); wide, high = r.right-r.left, r.bottom-r.top
    dc = t.HANDLE(u.GetDC(h)); m = t.HANDLE(g.CreateCompatibleDC(dc)); b = t.HANDLE(g.CreateCompatibleBitmap(dc, wide, high)); g.SelectObject(m, b)
    u.PrintWindow(h, m, 2)
    head = (ctypes.c_int32*10)(40, wide, -high, 1 | 32 << 16)
    data = ctypes.create_string_buffer(wide*high*4); g.GetDIBits(m, b, 0, high, data, head, 0)
    Image.frombuffer('RGB', (wide, high), data, 'raw', 'BGRX', 0, 1).save(OUT/f'{name}.png')


def widgets(w):
    for c in w.winfo_children():
        yield c
        yield from widgets(c)


def mac_tools(top, nac):
    # Keep executable stubs local to this test. Never call the host's mount or SSH.
    for src in (HERE/'stubs').iterdir():
        if src.is_file() and src.name != 'sleep':
            dst = top/'bin'/src.name
            shutil.copyfile(src, dst)
            dst.chmod(0o700)
    # BSD md5sum needs an explicit "-" to verify a manifest from stdin.
    md5 = top/'bin/md5sum'
    md5.write_text("""#!/bin/sh
[ "$*" != "-c" ] || set -- -c -
exec /sbin/md5sum "$@"
""")
    md5.chmod(0o700)
    # Apple's /bin/sh cannot parse nested case expressions in the NAC scripts.
    (top/'bin/sh').symlink_to('/bin/dash')
    os.environ['FAKE_SHELL'] = '/bin/dash'
    os.environ['GARAGE_RESTART'] = str(top/'bin/restarted')
    os.environ['COPYFILE_DISABLE'] = '1'
    (nac.r/'proc/self').mkdir()
    (nac.r/'proc/self/stat').write_text('123 test\n')
    ssh = top/'bin/ssh'
    ssh.write_text("""#!/bin/sh
set -eu
[ ! -e "$GARAGE_ROOT/../broken" ] || exit 255
echo "$*" > "$GARAGE_ROOT/../line.txt"
cd "$GARAGE_ROOT"
exec tar -cf - etc Data opt
""")
    ssh.chmod(0o700)
    os.environ['NACPROBE_TEST_SSH'] = str(ssh)
    return APP.parent/'tools/nac-probe-kit/probe.sh'


def mods_fixture(top, tool):
    # Only the release metadata and directory names are needed for the Mods page.
    known = json.loads(tool.with_name('known.json').read_text(encoding='utf-8'))
    release = top/'releases'/known['release']
    for number in known['scripts']:
        (release/(number+'_test')).mkdir(parents=True)
    (release/'RELEASE').write_text("{release} {when} {tag}\n".format(**known))
    (release/'_framework').mkdir()
    (release/'_framework/fw-detect.sh').touch()
    (top/'own/28_camera/payload/libs').mkdir(parents=True)
    os.environ.update(MODS_TEST_RELEASES=str(release.parent), MODS_TEST_OWN=str(top/'own'))


def mac_python():
    # The first python3 on PATH may be Homebrew's Python without python-tk.
    try:
        import tkinter
    except ImportError:
        versions = Path('/Library/Frameworks/Python.framework/Versions')
        for python in sorted(versions.glob('*/bin/python3'), reverse=True):
            check = 'import tkinter, sys; sys.exit(sys.version_info < (3, 10))'
            if subprocess.run([python, '-I', '-c', check], capture_output=True).returncode == 0:
                os.execv(python, [str(python), '-B', *sys.argv])
        raise SystemExit('Use Python 3.10+ with Tkinter, as for Garage Installer.')


def main():
    if MAC:
        mac_python()
    if OUT and (MAC or HEADLESS):
        raise SystemExit('Screenshots require Windows with a display. Run without a pictures folder.')
    if not PART:
        if MAC and not HEADLESS:
            # Cocoa can abort before Tk raises an exception outside a desktop session.
            check = subprocess.run([sys.executable, '-c', 'import tkinter; tkinter.Tk().destroy()'])
            if check.returncode:
                raise SystemExit(f'Tk could not open a window ({check.returncode}). Run in Terminal or use --headless for logic only.')
        if HEADLESS:
            print('Headless controls: no rendering or layout checks.', flush=True)
            words.append('--headless')
        run = [subprocess.Popen([sys.executable, '-B', '-X', 'utf8', __file__, p, *words], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for p in 'abcd']
        for part, child in zip('abcd', run):
            print(child.communicate()[0].decode('utf-8', 'replace'), end='')
            if child.returncode < 0:
                print(f'Part {part} stopped by signal {-child.returncode}. Tk needs a desktop session. For logic only use --headless.')
        return any(r.returncode for r in run)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        top = Path(folder).resolve()
        for f in ('bin', 'sent'):
            (top/f).mkdir()
        (top/'fake.py').write_text(L.FAKE, encoding='utf-8')
        sleep = top/'bin/sleep'
        sleep.write_text("""#!/bin/sh
case "$1" in 1) set -- 0.05 ;; 2) set -- 0.1 ;; 3) set -- 0.15 ;; 60) set -- 0.5 ;; esac
exec /bin/sleep "$1"
""", newline='\n')
        sleep.chmod(0o700)
        for f in ('car', 'tools', 'VERSION'):
            (shutil.copytree if (APP/f).is_dir() else shutil.copy)(APP/f, top/'garage'/f)
        (top/'garage/tools/make_pages.py').write_text(L.MAKER)
        old = APP/'versions'/L.KEPT.split(', ')[-1]
        shutil.copytree(old, top/'garage/versions'/old.name); (top/'garage/versions'/old.name/'make_pages.py').write_text(L.MAKER)
        nac = L.Nac(top); nac.fresh(); shutil.rmtree(nac.ws); nac.ws.mkdir()
        os.environ.update(nac.env())
        (top/'saved.py').write_text(f'import sys, tarfile\nfrom pathlib import Path\nd = Path(r"{nac.ws}")/sys.argv[1]/"backup"; d.mkdir(parents=True, exist_ok=True)\n'
                                   f'print("Connecting to the NAC of the", sys.argv[1], "and copying its settings to this PC.")\n'
                                   f'with tarfile.open(d/"nac-backup-1.tar", "w") as t: t.add(r"{nac.r/L.MARK}", "{L.MARK}")\nprint("Saved")\n')
        (top/'probe.cmd').write_text(f'@if exist "{top/"broken"}" (echo THE COPY IS NOT COMPLETE. Is the laptop on the board\'s Wi-Fi?& exit /b 1)\n@"{sys.executable}" "{top/"saved.py"}" %1 %2 || exit /b 1\n')
        spec = importlib.util.spec_from_file_location('window', top/'garage/tools/window.py')
        W = importlib.util.module_from_spec(spec); spec.loader.exec_module(W)
        if HEADLESS:
            from window_headless import controls
            W.tk = controls()
        W.G.PROBE = mac_tools(top, nac) if MAC else top/'probe.cmd'
        probe_cmd = ['/bin/bash', str(W.G.PROBE)] if MAC else ['cmd', '/c', str(W.G.PROBE)]
        garage = lambda *more: subprocess.run([sys.executable, '-X', 'utf8', str(top/'garage/tools/garage.py'), 'ds-3', *more, '--yes'], stdin=subprocess.DEVNULL, capture_output=True).returncode
        conf = nac.ws/'ds-3/garage.conf'
        if PART != 'a':
            ok('before this part: a car and its backup', (garage('new', 'electric'), subprocess.run([*probe_cmd, 'ds-3', 'backup'], capture_output=True).returncode), (0, 0))
            conf.write_text(conf.read_text(encoding='utf-8').replace('\nlike=\n', '\nlike=e2008\n'), encoding='utf-8', newline='\n')
        if PART in 'cd':
            ok('... and Garage', garage('install'), 0); (nac.s/'good').write_text(nac.text(nac.g/'run/version')+'\n', newline='\n'); ok('... switched on', garage('on'), 0)
        w = W.Window(place='+20+20'); w.root.attributes('-alpha', 0); w.root.lower()        # outside the screen Windows would not paint it
        w.root.report_callback_exception = lambda *e: ok('a click that went wrong: '+''.join(traceback.format_exception(*e))[-900:], False)
        texts = lambda: [str(c.cget('text')) for c in widgets(w.root) if c.winfo_class() in ('Label', 'Button', 'Checkbutton', 'Radiobutton') and str(c.cget('text'))]
        said = lambda: ' | '.join(texts())

        def wait(seconds=40):
            end = time.time()+seconds
            while time.time() < end:
                w.root.update(); time.sleep(.02)
                seen.extend(texts())
                if not w.job or getattr(w, 'yes', None) and w.yes.winfo_exists():
                    w.root.update(); seen.extend(texts())
                    return
            raise SystemExit(f'the window hangs: {w.page} {said()} {w.said}')

        def press(words, then=True):
            b = [c for c in widgets(w.root) if c.winfo_class() in ('Button', 'Checkbutton', 'Radiobutton') and str(c.cget('text')) == words]
            ok(f'"{words}" is there on {w.page}', len(b), 1)
            if not b:
                raise SystemExit(said()+'\n----\n'+w.said)
            b[0].invoke()
            if then:
                wait()
        fits = lambda: max((c.winfo_rooty()+c.winfo_height() for c in widgets(w.body)), default=0) <= w.foot.winfo_rooty() and max((c.winfo_rootx()+c.winfo_width() for c in widgets(w.main)), default=0) <= w.root.winfo_rootx()+w.root.winfo_width()

        def shot(name):
            w.root.update()
            if HEADLESS:
                return
            w.root.update_idletasks(); ok(f'{name}: nothing is cut off', fits() and (name[:2] != '1-' or all(c.winfo_height() >= c.winfo_reqheight() for c in widgets(w.foot)))); picture(w, name)
        where = lambda: (w.page, ''.join(w.marks.values()))
        broken = top/'fake.py'; whole = broken.read_text(encoding='utf-8')
        ok('it looks for the car by itself', bool(w.job)); wait(); has('... and says so if the coding is not there', said(), 'does not say clearly', 'Please choose it yourself'); ok('... nothing is chosen then', (w.car, w.page), ('', 'car'))

        if PART == 'a':
            older = nac.ws/'older/garage.conf'; older.parent.mkdir(); older.write_text('car=older\npowertrain=petrol\nsport=on\n', encoding='utf-8')
            ok('an older settings file: a switch it does not have is as in the template', [W.parts_of('older')[k] for k in ('sport', 'papers', 'break')] + ['settings' in W.parts_of('older')], [True, True, False, False]); shutil.rmtree(older.parent)
            ok('pictures to choose: hybrids and electric cars, none for a diesel', [len(W.pictures(c)) for c in ('508', 'e2008', '508-diesel')], [6, 2, 0])
            older.parent.mkdir(); older.write_text('car=older\npowertrain=hybrid\nscreen=7\n', encoding='utf-8'); ok('and none on the small screen', W.pictures('older'), []); shutil.rmtree(older.parent)
            # ---- the car
            shot('1-car'); ok('without an answer: which car?', where(), ('car', '1\u271334567')); has('the three that Garage knows', said(), 'Peugeot 508 Hybrid \u00b7 225 hp', 'Peugeot 508 PSE \u00b7 360 hp', 'Peugeot e-2008', 'Another car')
            # ---- the car's screen says which car it is: the same command, really run by a shell
            db = nac.r/'Data/mnt-wt/shared/public/cached.itz'; db.parent.mkdir(parents=True)
            def coding(*numbers, massage=None, rear=None):
                db.unlink(missing_ok=True); c = sqlite3.connect(db); c.execute('CREATE TABLE LocalDB (ResourceID TEXT PRIMARY KEY, DataSize INTEGER, Data BLOB)')
                c.executemany('INSERT INTO LocalDB VALUES (?, 1, ?)', [('/node/'+W.G.which_car.KEYS[k], bytes([n])) for k, n in zip(('brand', 'carline', 'energy'), numbers)]+[('/node/'+key, bytes([v])) for key, v in ((W.G.which_car.SEATS, massage), (W.G.which_car.REAR, rear)) if v is not None]); c.commit(); c.close()
            press('Find my car'); has('no coding there', said(), 'does not say clearly', 'Please choose it yourself'); ok('... still which car, nothing was made', (w.page, w.car, list(nac.ws.iterdir())), ('car', '', [])); shot('1-not-found')
            coding(0, 0, 0); press('Find my car'); has('a car it does not know', said(), 'Garage does not know the car', 'Please choose it yourself'); ok('... nothing was made', list(nac.ws.iterdir()), [])
            coding(0, 26, 4); press('Find my car'); has('another car', said(), 'This is a Peugeot 3008, hybrid.', '(like=)', 'Is that your car?'); shot('1-found-other'); press('No, I choose it'); ok('NO: nothing is chosen', (w.car, w.page), ('', 'car')); press('Find my car'); press('Yes, that is my car'); ok('yes: next is the backup', (w.car, w.page, bool(w.nac)), ('3008-hybrid', 'backup', True))
            coding(0, 34, 4); w.go('car'); press('Find my car'); has('the PSE', said(), 'This is a Peugeot 508 PSE, hybrid.'); shot('1-found'); press('Yes, that is my car'); ok('... its pictures', (w.car, w.page, 'carline=35' in (nac.ws/'508-pse/garage.conf').read_text(encoding='utf-8').splitlines()), ('508-pse', 'backup', True))
            real, W.find_nac, W.quiet = W.find_nac, lambda: None, lambda *a, **k: (1, '')
            w.go('car'); press('Find my car'); has('not connected', said(), 'Join OPEN-MY-NAC in Wi-Fi settings' if MAC else 'This laptop is not on the Wi-Fi'); ok('... the car from before stays', (w.car, w.page, w.finding), ('508-pse', 'car', False))
            v = W.Window(place='+20+20'); v.root.attributes('-alpha', 0); end = time.time()+20
            while v.job and time.time() < end: v.root.update(); time.sleep(.02)
            shown = ' | '.join(str(c.cget('text')) for c in widgets(v.root) if c.winfo_class() == 'Label'); has('opened without the car', shown, 'Not connected to the car yet'); ok('... no warning, and the list is there', (v.good, v.car, v.page), (True, '', 'car')); v.root.destroy(); W.find_nac = real
            # ---- opened for a car that has its backup: straight to how it is
            shutil.copytree(nac.ws/'508-pse', nac.ws/'keep'); subprocess.run([*probe_cmd, '508-pse', 'backup'], capture_output=True); w.car = ''; w.go('car'); press('Find my car'); ok('a car with a backup is not asked about again', (w.car, w.page, bool(w.state)), ('508-pse', 'settings', True))
            asked = lambda: 'Front seat massage' in [c[1] for c in W.offered('508-pse')]
            ok('massage: offered as long as nothing is known', asked()); coding(0, 34, 4, massage=1); w.go('car'); press('Find my car'); w.form = None; w.side_of_settings = 'values'; w.go('settings'); has('with massage seats: offered', said(), 'Front seat massage', 'as the car says'); shot('1-massage')
            coding(0, 34, 4, massage=0); w.go('car'); press('Find my car'); w.go('settings'); ok('NO MASSAGE SEATS: NOT OFFERED', ('Front seat massage' in said(), asked()), (False, False)); press('Keep these settings'); ok('... and kept so', W.values_of('508-pse')['massage_coded'], 'off')
            W.keep_parts('508-pse', {}, [('massage', 'on')]); ok('the owner\'s own word: offered again', asked()); W.keep_parts('508-pse', {}, [('massage', 'auto')]); w.form = None; w.side_of_settings = 'pages'
            subprocess.run([sys.executable, '-X', 'utf8', str(top/'garage/tools/garage.py'), 'suv', 'new', 'hybrid'], capture_output=True, stdin=subprocess.DEVNULL); here = w.car, w.state
            hint = lambda: 'Rear electric motor' in said(); w.car = 'suv'; w.form = None; w.side_of_settings = 'values'; w.go('settings'); ok('a hybrid: rear motor and massage are offered', (hint(), 'Front seat massage' in said()), (True, True)); shot('1-rear'); w.go('settings', 'The price of a kWh is a number like 1.30, up to 99.99. Nothing was saved.', False); shot('1-rear-said'); ok('the longest page, with a message: the buttons below are whole', all(c.winfo_height() >= c.winfo_reqheight() for c in widgets(w.foot)))
            W.keep_parts('suv', {}, [('rear_coded', 'off')]); w.form = None; w.go('settings'); ok('no rear motor: not offered', hint(), False); w.car, w.state = here; w.form = None; w.go('settings'); ok('the PSE has it by its name', hint(), False); w.side_of_settings = 'pages'
            # ---- another car chosen than the coding says: asked before an install
            subprocess.run([*probe_cmd, 'e2008', 'backup'], capture_output=True); w.car = 'e2008'; w.state = w.form = None; w.go('install'); press('Install'); has('THE WRONG CAR IS NOTICED', said(), 'THE CODING DOES NOT FIT', 'Peugeot 508 PSE, hybrid', 'e-2008, electric', 'Go on with your choice?'); shot('1-other-car'); press('No'); ok('no: nothing was installed', (nac.g.exists(), nac.units(), w.page), (False, 0, 'install')); has('... and said', said(), 'Nothing was done.')
            press('Install'); press('Yes, go on'); has('yes: then the usual question', said(), 'This keeps Garage'); press('No'); ok('... and still nothing', nac.g.exists(), False)
            shutil.rmtree(nac.ws); nac.ws.mkdir(); shutil.rmtree(db.parent.parent); w.nac = w.state = w.form = None; w.car = ''; w.go('car')
            w.car = 'e2008'; w.another(); w.name.set('508'); press('Go on'); ok('a name that is refused: THE CAR FROM BEFORE STAYS', (w.car, w.page, (nac.ws/'508').exists()), ('e2008', 'car', False)); w.choose(''); w.go('car')
            press('Another car \u2026'); shot('2-new'); w.name.set('My car!'); press('Go on'); has('a name that is no name', said(), 'Only small letters'); ok('nothing was made', list(nac.ws.iterdir()), [])
            w.name.set('DS 3'); press('Electric'); ok('the sister cars are offered', w.twin.winfo_manager(), 'pack'); press('50 kWh battery and 100 kW motor: e-208, DS 3, Corsa-e, Mokka-e (up to 2023)'); press('Go on')
            ok('its folder, its drive and its sister', [x in conf.read_text(encoding='utf-8').splitlines() for x in ('car=ds-3', 'powertrain=electric', 'like=e2008')], [True]*3)
            ok('next: connect', where(), ('connect', '\u2713234567')); shot('3-connect')
            # ---- the connection and the backup
            real, W.find_nac, W.quiet = W.find_nac, lambda: None, lambda *a, **k: (1, '')
            press('Connect'); has('not on the board\'s Wi-Fi', said(), 'Join OPEN-MY-NAC in Wi-Fi settings' if MAC else 'This laptop is not on the Wi-Fi OPEN-MY-NAC'); ok('still not connected', where()[0], 'connect'); shot('4-no-wifi')
            W.find_nac = real; press('Connect'); ok('connected, and no backup yet', where(), ('backup', '\u2713\u271334567')); shot('5-backup')
            (top/'broken').write_text(''); press('Back up'); has('a backup that broke off', said(), 'THE COPY IS NOT COMPLETE'); (top/'broken').unlink()
            press('Back up'); ok('the backup, then the settings', where(), ('settings', '\u2713\u2713\u27134567')); has('no Garage there', said(), 'No Garage on it yet', 'They go to the car with Garage'); shot('6-settings')
            ok('no old button', 'What it shows' in said(), False); press('Values'); shot('6-values'); w.form[2]['price_kwh'].set('abc'); press('Keep these settings')
            has('a price that is none', said(), 'is a number like 1.30'); ok('nothing was saved', (W.chosen('ds-3'), 'abc' in conf.read_text(encoding='utf-8')), (False, False))
            ok('an electric car has no litre', ('a kWh' in said(), 'a litre' in said(), 'Engine "cold"' in said()), (True, False, False)); w.form[2]['price_kwh'].set('1,30')
            has('the weight Garage takes, of the sister car', said(), 'empty: about 1640'); w.form[2]['mass_kg'].set('700'); press('Keep these settings')
            has('a weight that is none', said(), 'a whole number of kg from 800 to 3500'); ok('nothing was saved', (W.chosen('ds-3'), 'mass_kg=700' in conf.read_text(encoding='utf-8')), (False, False))
            w.form[2]['mass_kg'].set(' 1780 '); press('lei'); press('Connectivity')
            press('Car picture'); shot('6-picture'); ok('the electric ones only', [x in said() for x in ('Automatic', 'e-208', 'PSE')], [True, True, False]); press('e-208')
            press('Keep these settings'); ok('saved, then install', where(), ('install', '\u2713\u2713\u2713\u2713567'))
            ok('in the file', [x in conf.read_text(encoding='utf-8').splitlines() for x in ('price_kwh=1.30', 'money=lei', 'tile=connectivity', 'settings=on', 'papers=on', 'sport=off', 'picture=26', 'mass_kg=1780')], [True]*8); shot('6-install')
            # ---- try, install, and the first start
            press('Only try it'); has('the question, in garage.py\'s own words', said(), 'Shall I go on?', "out of the NAC's memory", 'Only with the car parked'); press('Yes, go on'); ok('it is shown out of the memory', (nac.pages(), w.state['trying']), ('own own', True)); press('End the trial'); ok('and gone again', nac.pages(), 'stock stock')
            press('Install'); shot('7-question'); press('No'); ok('NO: NOTHING IS DONE', (nac.g.exists(), nac.units(), where()), (False, 0, ('install', '\u2713\u2713\u2713\u2713567'))); has('and said', said(), 'Nothing was done.')
        else:
            press('Peugeot e-2008'); ok('a known car: next is the connection', where()[0], 'connect'); w.go('car'); press('ds-3 · Electric'); press('Connect')
            ok('the settings are asked once, also for a car that has Garage', w.page, 'settings'); press('Keep these settings' if PART == 'b' else 'Send to the car'); w.go(w.next())
        if PART == 'b':
            press('Install'); press('Yes, go on'); ok('installed', (nac.units(), nac.text(nac.s/'once'), where()), (5, 'yes', ('restart', '\u2713\u2713\u2713\u2713\u271367'))); shot('8-restart')
            press('It is on again'); ok('not restarted yet: it stays here', where()[0], 'restart')
            (nac.s/'once').unlink(); press('It is on again'); ok('restarted: does everything work?', where(), ('keep', '\u2713\u2713\u2713\u2713\u2713\u27137')); shot('9-keep')
            press('Keep it'); ok('less than two minutes: one more trial start', (w.page, nac.text(nac.s/'off')), ('again', 'only trial starts so far')); shot('10-again'); press('Another trial start'); ok('it is prepared', (w.page, nac.text(nac.s/'once')), ('restart', 'yes'))
            (nac.s/'once').unlink(); (nac.s/'good').write_text(nac.text(nac.g/'run/version')+'\n', newline='\n'); press('It is on again'); press('Keep it'); ok('SWITCHED ON', ((nac.s/'off').exists(), where()), (False, ('done', '\u2713'*7))); shot('11-done')
            opened, real_open = [], W.webbrowser.open; W.webbrowser.open = opened.append; press('\u2615 Buy me a coffee', False); W.webbrowser.open = real_open; ok('the coffee, only when asked for', opened, ['https://revolut.me/bogdanp4w'])
            mods_tool = APP.parent/'tools/nac-mods/mods.py'
            if mods_tool.exists():                                # the page Mods: what the car says of its cameras decides what can be chosen
                mods_fixture(top, mods_tool)
                spec = importlib.util.spec_from_file_location('mods', mods_tool); W.M = importlib.util.module_from_spec(spec); spec.loader.exec_module(W.M)
                sent, w.mods_ok = [], lambda: True
                w.mods_do = lambda words, *a: sent.append(words)

                def looked(car, on='', kept='', cameras='?', screen='?', firmware='?'):
                    w.car, w.wanted, w.mods_seen = car, None, None
                    w.command = lambda words, doing, then, **more: then(0, f'ON {on}\nOF {W.M.releases()[0][0]}\nKEPT {kept}\nCAMERAS {cameras}\nSCREEN {screen}\nFIRMWARE {firmware}\n')
                    w.mods_look(); w.root.update(); seen.extend(texts())
                    return [x for x in texts() if x == 'none' or x.startswith(('08 (', '28 (', '30 ('))]
                real = w.command
                ok('two cameras: 08 or 28, never a tick for each', looked('508', cameras='2', screen='1920', firmware=W.M.CAMERA_FW), ['none', '08 (VP1 and VP2)', '28 (other choice for VP2)']); shot('16-mods-two')
                has('and said', said(), 'front and a rear camera (VisioPark 2)', 'tried in a 508', '10 with 08 on two cameras')
                ok('one camera: 08, and the e-2008 has 30', looked('e2008', cameras='1', screen='1920', firmware=W.M.CAMERA_FW), ['none', '08 (VP1 and VP2)']+(['30 (e-2008)'] if W.M.own('30') else [])); shot('16-mods-one')
                has('and said', said(), 'one rear camera (VisioPark 1)')
                ok('a car that does not say: both', looked('3008'), ['none', '08 (VP1 and VP2)', '28 (other choice for VP2)']); shot('16-mods-unknown'); has('and said', said(), 'and, new, for two (VisioPark 2)')
                ok('a narrow screen with two cameras: 28 only', looked('3008', cameras='2', screen='1280'), ['none', '28 (other choice for VP2)'])
                ok('another firmware: 08 only', looked('3008', cameras='2', screen='1920', firmware='44.06.44.22'), ['none', '08 (VP1 and VP2)'])
                ok('a 508 that does not say has two', looked('508'), ['none', '08 (VP1 and VP2)', '28 (other choice for VP2)'])
                press('28 (other choice for VP2)'); press('10  Navi key and music extras'); w.mods_install()
                ok('the choice and the ticks go to the tool', sent[-1:], [['install', '+10', '+28']])
                looked('e2008', kept='01 08', cameras='1'); ok('what was there is chosen', w.camera.get(), '08')
                press('none'); w.mods_install(); ok('none: the camera is left out', sent[-1:], [['install', '+01', '-08']])
                has('both camera mods by hand: said, and only the way out', (looked('508', on='08 28', cameras='2'), said())[1], 'Two camera mods are on this car (08 and 28)', 'Remove the old mods')
                ok('nothing to install then', 'Install the ticked mods' in said(), False); shot('16-mods-both')
                w.command = real
        if PART == 'c':
            ok('all steps are done', where(), ('done', '\u2713'*7))
            # ---- what it shows, and the rest
            w.go('settings'); shot('12-parts'); press('Break'); press('Designs'); press('Send to the car')
            ok('the parts are on the car', re.findall(r'^(break|designs|sport)=(\w+)', nac.text(nac.g/'garage.conf'), re.M), [('sport', 'off'), ('designs', 'on'), ('break', 'on')]); ok('and like= is still there', 'like=e2008' in nac.text(nac.g/'garage.conf'))
            press('More'); shot('13-more'); press('Look again'); has('look again', said(), f'Garage {w.new}, switched on'); press('Details'); has('the whole answer', w.said, 'installed in /opt/garage'); shot('14-details'); press('Back'); ok('and back', w.page, 'more')
            press('Copy my drives'); has('the drives', said(), 'Your drives are on this PC'); ok('really', (nac.ws/'ds-3/garage-data').is_dir())
            press('Safety net on'); has('the question', said(), 'After 2 starts of the NAC in a row that failed'); press('Yes, go on'); ok('the recovery is on', nac.text(nac.k/'mode'), 'on'); press('Safety net off'); ok('and only watches again', nac.text(nac.k/'mode'), 'watch')
            (nac.s/'off').write_text('the last installation was not finished. Run install again\n', newline='\n'); press('Look again'); ok('NOT FINISHED: it can be installed once more', (w.done('install'), w.done('keep')), (False, False)); w.go(w.next()); shot('15-not-whole'); has('and why', said(), 'Install Garage', 'once more', 'the last installation was not finished')
            (nac.g/'garage.conf').write_text(nac.text(nac.g/'garage.conf').replace('designs=on', 'designs=off')+'\n', newline='\n'); press('Install'); press('Yes, go on'); ok('AN INSTALL SENDS THE SETTINGS TOO', 'designs=on' in nac.text(nac.g/'garage.conf')); ok('whole again', (w.done('install'), w.page, nac.text(nac.s/'off')), (True, 'restart', 'only trial starts so far')); (nac.s/'once').unlink(); (nac.s/'good').write_text(nac.text(nac.g/'run/version')+'\n', newline='\n'); press('It is on again'); press('Keep it'); press('More')
            press('Switch off'); ok('off', (nac.s/'off').exists()); has('and said', said(), 'switched off'); press('Switch on'); ok('on again', (nac.s/'off').exists(), False)
            # ---- who answers in the same Wi-Fi: only a NAC, and this car's one (the real questions, the stand-in answers)
            release = nac.r/'etc/os-release'; release.write_bytes(b'BUILD_ID=NAC_SOC_SYS_44.07.33.32_0123\n'); ok('this car\'s NAC', W.ask_nac('ds-3', '192.168.1.30'), 'mine')
            (nac.r/L.MARK).write_bytes(b'02:00:00:12:34:57\0'); ok('another NAC', W.ask_nac('ds-3', '192.168.1.30'), 'other'); (nac.r/L.MARK).write_bytes(b'02:00:00:12:34:56\0')
            ok('a car without a backup: a NAC', W.ask_nac('newcar', '192.168.1.30'), 'nac'); release.write_bytes(b'BUILD_ID=HAOS_14\n'); ok('a Home Assistant is none', W.ask_nac('ds-3', '192.168.1.30'), ''); release.unlink(); ok('nor anything that says nothing', W.ask_nac('ds-3', '192.168.1.30'), '')
            lines_, real_run = [], W.subprocess.run
            W.subprocess.run = lambda line, **more: (lines_.append(line), real_run(line, **more))[1]
            W.ask_nac('newcar', '192.168.1.30'); W.subprocess.run = real_run
            ok('nothing of the owner\'s own goes to an unknown device: no ssh settings, no key, no agent', [lines_[0][lines_[0].index('-F') + 1] == 'none'] + [x in lines_[0] for x in ('PubkeyAuthentication=no', 'IdentityAgent=none', 'ForwardAgent=no')], [True]*4)
            # ---- the page, with a pretended network
            real = W.find_nac, W.networks, W.banner, W.ask_nac, W.weak
            asked, there = [], {'192.168.1.20': '', '192.168.1.30': 'mine'}
            W.networks = lambda: (['192.168.1.5'], ['192.168.1.5'])
            W.banner = lambda a, seconds=1.0: (asked.append(a), a in there)[1]
            W.ask_nac = lambda car, a: there.get(a, '')
            w.nac = None; w.go('connect'); has('with the board, as before', said(), 'With the board', 'Same Wi-Fi', 'OPEN-MY-NAC')
            press('Same Wi-Fi'); ok('NOTHING IS SEARCHED BEFORE THE PRESS', asked, []); has('and said', said(), 'join your Wi-Fi', 'never a public one', 'Android Auto (mod 02)', 'VPN', '(192.168.1.1 to .254)'); ok('the other way is not on the page', 'OPEN-MY-NAC' in said(), False); shot('17-wifi')
            press('Connect'); ok('the NAC is found, the NAS is not taken', (w.nac, (nac.ws/'ds-3/address.txt').read_text().strip()), ('192.168.1.30', '192.168.1.30')); ok('only this network, only its 254 addresses', [a for a in set(asked) if not a.startswith('192.168.1.')] + (['too many'] if len(set(asked)) > 254 else []), [])
            asked.clear(); w.nac = None; w.go('connect'); press('Connect'); ok('the address of last time comes first, and is enough', (w.nac, asked), ('192.168.1.30', ['192.168.1.30']))
            real_sizes = W.sizes
            W.sizes = lambda: {'10.18.108.5': 22}; W.networks = lambda: (['10.18.108.5'], ['10.18.108.5']); there = {'10.18.110.7': 'mine'}; asked.clear()
            ok('a larger network: the rest of it is looked at too', W.find_wifi('ds-3'), [('10.18.110.7', 'mine')]); ok('... nearest first, and only that network', (asked[0].startswith('10.18.108.'), [a for a in asked if not a.startswith(('10.18.108.', '10.18.109.', '10.18.110.', '10.18.111.'))]), (True, []))
            W.sizes = real_sizes; W.networks = lambda: (['192.168.1.5'], ['192.168.1.5'])
            there = {'172.20.5.9': 'mine'}; w.go('connect'); w.connect(at=' 172.20.5.9 '); wait(); ok('a typed address is used', w.nac, '172.20.5.9')
            w.nac = None; w.go('connect'); w.connect(at='8.8.8.8'); ok('... never one outside a home network', (w.nac, w.job), (None, None)); has('and said', said(), 'not an address of a home'); (nac.ws/'ds-3/address.txt').write_text('192.168.1.30\n')
            there = {'192.168.1.30': 'other'}; w.nac = None; w.go('connect'); press('Connect'); ok('another car\'s NAC: not taken', w.nac, None); has('and said', said(), 'not the one of this car')
            there = {}; w.go('connect'); press('Connect'); has('nobody', said(), 'Nobody found', 'guest networks'); ok('not connected', w.nac, None)
            there = {'192.168.1.30': 'mine', '192.168.1.31': 'mine'}; (nac.ws/'ds-3/address.txt').unlink(); w.go('connect'); press('Connect'); ok('two: asked which', w.nac, None); has('asked', said(), 'Two NACs answer'); shot('18-two'); press('192.168.1.31'); ok('taken', w.nac, '192.168.1.31')
            (nac.s/'off').unlink() if (nac.s/'off').exists() else None
            W.weak = lambda car, a: 'The connection to the car is slow. Nothing was begun. Use the board, or bring the car closer to the router.'
            w.go('install'); press('Install again'); ok('a weak connection: nothing is begun', (w.page, w.job), ('install', None)); has('said', said(), 'Nothing was begun'); shot('19-weak')
            W.weak = lambda car, a: ''; press('Install again'); has('a good one: the question as always', said(), 'Shall I go on?'); press('No')
            W.find_nac, W.networks, W.banner, W.ask_nac, W.weak = real
            ok('the look at the connection: slow and dropped are told apart', [W.weak('ds-3', '192.168.1.30', 2) == '' for _ in [0]], [False])
            w.go('connect'); press('With the board'); has('back to the board', said(), 'OPEN-MY-NAC'); ok('and remembered', (nac.ws/'ds-3/link.txt').read_text().strip(), 'board')
        if PART == 'd':
            ok('all steps are done', where()[0], 'done')
            press('More'); press('Go back'); press('Yes, go on'); ok('the version before', nac.text(nac.g/'run/version').split()[0], old.name)
            ok('it has to prove itself again: restart', (w.page, w.aim), ('restart', old.name)); (nac.s/'once').unlink(); (nac.s/'good').write_text(nac.text(nac.g/'run/version')+'\n', newline='\n'); press('It is on again'); press('Keep it'); ok('THE OLDER VERSION IS SWITCHED ON', ((nac.s/'off').exists(), where()), (False, ('done', '\u2713'*7)))
            w.go('install'); has('and the newer one is offered', said(), f'Garage {old.name} is on the car', f'Update to {w.new}'); w.aim = ''; ok('also when the window is opened anew', (w.next(), w.done('install')), ('install', False)); w.aim = old.name; w.go('more')
            # ---- the wrong car, no answer, and the X in the middle of a command
            (nac.r/L.MARK).write_bytes(b'02:00:00:12:34:57\0'); press('Look again'); has('another car: said', said(), 'THIS IS NOT THE NAC OF THE DS-3'); (nac.r/L.MARK).write_bytes(b'02:00:00:12:34:56\0')
            broken.write_text('import sys; sys.exit(255)'); press('Look again'); has('no answer', said(), 'NO CONNECTION'); ok('it is not connected any more', w.nac, None); broken.write_text(whole, encoding='utf-8')
            press('More'); press('Take it off'); ok('not connected: first that', where()[0], 'connect'); press('Connect'); press('More')
            press('Take it off', False); w.close(); ok('X while something runs: it stays, and says so', bool(w.root.winfo_exists())); wait(); w.close(); has('X on the question: it says so', said(), 'Please say yes or no first'); ok('and is still there', bool(w.root.winfo_exists())); press('No'); has('no: nothing was done', said(), 'Nothing was done.'); ok('THE WINDOW IS ALIVE', (w.page, w.closing, w.job), ('more', False, None))
            w.command(['status'], 'x', lambda *a: 1/0); wait(); has('a fault in the window itself: said', said(), 'Something went wrong in this window'); ok('... and it goes on', w.job, None); press('Connect'); press('More')
            press('Take it off'); press('Yes, go on'); ok('GARAGE IS OFF, THE DRIVES STAY', (nac.units(), len(list((nac.r/'etc/systemd/system').glob('garage-rescue*'))), (nac.g/'run').exists(), (nac.g/'data').is_dir()), (0, 0, False, True)); shot('15-off')
        ok('nobody has to know a command', sorted({x for x in seen if re.search(r'\.cmd|Traceback|CAR\b', x)}), []); ok('no sentence left empty', [x for x in seen if re.search(r'\u201c\u201d|  $', x)], [])
        w.job = None; w.root.destroy()
        if PART == 'a':
            # ---- the real probe.cmd (both of them), from a folder as a second download gets it, for a car of any name
            (top/'send.py').write_text('import io, sys, tarfile\no = io.BytesIO()\nwith tarfile.open(fileobj=o, mode="w") as t:\n    for n in ("etc/systemd/system", "Data/mnt-wt", "opt"):\n        i = tarfile.TarInfo(n); i.type = tarfile.DIRTYPE; t.addfile(i)\n'
                                       f'open(r"{top/"line.txt"}", "w").write(" ".join(sys.argv[1:])); sys.stdout.buffer.write(o.getvalue())\n')
            (top/'ssh.cmd').write_text(f'@"{sys.executable}" "{top/"send.py"}" %*\n')
            probes = [W.G.PROBE] if MAC else [APP.parent/'tools/nac-probe-kit/probe.cmd', APP.parent/'publish/parts/probe.cmd']
            for one in probes:
                if not one.exists():
                    continue
                place = top/'nac-garage-main (1)'; shutil.rmtree(place, ignore_errors=True); (place/'tools/nac-probe-kit').mkdir(parents=True); shutil.copy(one, place/'tools/nac-probe-kit')
                def probe(car):
                    env = {**os.environ, 'GARAGE_WINDOW': '1'}
                    if MAC:
                        env.pop('GARAGE_TEST_WS', None)
                        env['NACPROBE_TEST_SSH'] = str(top/'bin/ssh')
                        line = ['/bin/bash', str(place/'tools/nac-probe-kit/probe.sh'), car, 'backup']
                    else:
                        env['NACPROBE_TEST_SSH'] = str(top/'ssh.cmd')
                        line = f'cmd /d /s /c ""{place/"tools/nac-probe-kit/probe.cmd"}" "{car}" backup"'
                    return subprocess.run(line, capture_output=True, stdin=subprocess.DEVNULL, env=env)
                ok(f'{one.parent.name}: a car nobody has told of', (probe('ds-3').returncode, (place/'ds-3').exists()), (2, False))
                (place/'ds-3').mkdir(); (place/'ds-3/garage.conf').write_text('car=ds-3\n'); done = probe('ds-3')
                ok(f'{one.parent.name}: ITS BACKUP', (done.returncode, len(list((place/'ds-3/backup').glob('*.tar')))), (0, 1)); has('no hidden question for a password', (top/'line.txt').read_text(), 'BatchMode=yes', 'HostKeyAlias=nac-ds-3')
                if done.returncode: print(done.stdout, done.stderr)
                ok(f'{one.parent.name}: no such name', probe('DS 3').returncode, 2)
            for name, age, want in (('ten days', 10, True), ('fifteen days', 15, False)):
                f = next((nac.ws/'ds-3/backup').glob('*.tar')); then = time.time()-age*86400; os.utime(f, (then, then)); w = W.Window('ds-3', '+6000+200'); w.go('backup'); ok(f'a backup of {name}', (w.done('backup'), 'please make a new one' in ' '.join(str(c.cget('text')) for c in widgets(w.root) if c.winfo_class() == 'Label')), (want, not want)); w.root.destroy()
            for text, want in (('Garage is not on this NAC', ('none', '')), ('switched OFF: from the laptop - but the next start is a trial start\ninstalled in /opt/garage (9 kB)\nversion 2.2 (a1b2c3d4), before it 2.0 (99999999); parts that are switched on: sport', ('there', '2.0')), ('Garage is switched OFF: recovery 2', ('off', ''))):
                s = W.state_of(text); ok('state: '+text[:40], (bool(s[want[0]]), s['before'], s['known']), (True, want[1], True))
        nac.end_processes()
    mode = 'headless' if HEADLESS else 'window'
    print(f'{mode}, part {PART}: {L.checks} checks, '+(f'{L.failed} FAILED' if L.failed else 'ALL PASSED'))
    return L.failed > 0


if __name__ == '__main__':
    sys.exit(main())
