"""laptop_test.py - what garage.cmd (tools/garage.py) refuses and sends. A stand-in takes the place of ssh: no NAC, no car, no network."""
import io
import os
import re
import sqlite3
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOL = HERE.parent/'tools/garage.py'
FAKE = '''import os, sys
from pathlib import Path
log = Path(os.environ["FAKE_LOG"])
sent = sys.stdin.buffer.read()
log.write_bytes((log.read_bytes() if log.exists() else b"") + sys.argv[-1].encode() + b"\\n---\\n" + sent[:4000] + b"\\n===\\n")
sys.stdout.buffer.write(("garage-connected\\n" + os.environ.get("FAKE_SAYS", "")).encode() + (Path(os.environ["FAKE_FILE"]).read_bytes() if "FAKE_FILE" in os.environ else b"")); sys.stdout.flush(); sys.exit(int(os.environ.get("FAKE_CODE", "0")))
'''
sys.path.insert(0, str(TOOL.parent))
sys.dont_write_bytecode = True
import which_car as W                                            # noqa: E402
checks = failed = 0


def settings(brand, carline, energy, massage=None, rear=None):
    """a settings file as the NAC's libpers_common.so makes it"""
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        c = sqlite3.connect(Path(folder)/'x')
        c.execute('CREATE TABLE IF NOT EXISTS LocalDB (ResourceID TEXT PRIMARY KEY, DataSize INTEGER, Data BLOB)')
        for key, value in {**{f'ERG_OTHER_{n}': n for n in range(200)}, W.KEYS['brand']: brand, W.KEYS['carline']: carline, W.KEYS['energy']: energy, W.SEATS: massage, W.REAR: rear}.items():
            if value is not None:
                c.execute('INSERT OR REPLACE INTO LocalDB (ResourceID, DataSize, Data) VALUES(?, 1, ?)', ('/node/'+key, bytes([value])))
        c.commit()
        c.close()
        return (Path(folder)/'x').read_bytes()


def files_of_a_nac(name, own=None):
    """as in the 508 PSE of 31 December 2026: the maker's own values say 0 to everything, a table names every setting, and only the name is of this car"""
    def file(rows):
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
            c = sqlite3.connect(Path(folder)/'x')
            c.execute('CREATE TABLE LocalDB (ResourceID TEXT PRIMARY KEY, DataSize INTEGER, Data BLOB)')
            c.executemany('INSERT INTO LocalDB VALUES (?, ?, ?)', [(k, len(v), v) for k, v in rows.items()])
            c.commit()
            c.close()
            return (Path(folder)/'x').read_bytes()
    keys = [*W.KEYS.values(), W.SEATS, W.REAR]
    return {'shared/public/default-data.itz': file({k: b'\0' for k in keys}), 'shared/public/configurable-default-data.itz': file({'/node/'+k: b'\0' for k in keys}), 'shared/public/resource-table-cfg.itz': file({k: b'\0'*212 for k in [*keys, W.CALLED]}),
            'shared/public/wt.itz': file({'/node/ERG_OTHER': b'\1', **({'/node/'+W.CALLED: name.encode()} if name else {})}), **({'x/cached.itz': own} if own else {})}


def packed(files, mark, top='./'):
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode='w') as tar:
        for name, d in {('wifi/node/mac.txt' if top else 'Data/mnt-wt/wifi/node/mac.txt'): mark, **{top+n: d for n, d in files.items()}}.items():
            i = tarfile.TarInfo(name)
            i.size = len(d)
            tar.addfile(i, io.BytesIO(d))
    return out.getvalue()


def ok(name, is_, should):
    global checks, failed
    checks += 1
    if is_ != should:
        failed += 1
        print(f'FAIL  {name}: {is_!r} instead of {should!r}')


def run(ws, *words, **env):
    """(exit code, what it says, what reached the NAC)"""
    log = ws/'sent.log'
    log.unlink(missing_ok=True)
    done = subprocess.run([sys.executable, '-X', 'utf8', str(TOOL), *words, '--yes'], capture_output=True, stdin=subprocess.DEVNULL,
                          env={**os.environ, 'GARAGE_TEST_WS': str(ws), 'GARAGE_TEST_SSH': str(ws/'fake.py'), 'FAKE_LOG': str(log), **env})
    return done.returncode, (done.stdout+done.stderr).decode('utf-8', 'replace'), log.read_text(encoding='utf-8') if log.exists() else ''


with tempfile.TemporaryDirectory() as folder:
    ws = Path(folder)
    (ws/'fake.py').write_text(FAKE)
    template = (HERE.parent/'car/garage.conf').read_text(encoding='utf-8')
    # ---- the settings file belongs to the car: what drives it is taken from there
    for car, other in (('508', 'e2008'), ('e2008', '508')):
        (ws/car/'backup').mkdir(parents=True)
        (ws/'mark').write_bytes(b'02:00:00:12:34:56\0')
        with tarfile.open(ws/car/'backup/nac-backup-20260101-000000.tar', 'w') as tar:
            tar.add(ws/'mark', 'Data/mnt-wt/wifi/node/mac.txt')
        conf = ws/car/'garage.conf'
        code, said, sent = run(ws, car, 'settings')
        ok(f'{car}: made from the template and sent', (code, f'\ncar={car}\n' in sent, 'powertrain=' in re.sub('#.*', '', sent)), (0, True, False))
        kinds = {'508': 'hybrid', 'e2008': 'electric'}
        for name, text, good in (
                ('the other car', template.replace('\ncar=508\n', f'\ncar={other}\n'), False),
                ('no car', template.replace('\ncar=508\n', '\ncar=\n'), False),
                ('the powertrain of the other car', template.replace('\ncar=508\n', f'\ncar={car}\npowertrain={kinds[other]}\n'), False),
                ('petrol', template.replace('\ncar=508\n', f'\ncar={car}\npowertrain=petrol\n'), False),
                ('a word nobody knows', template.replace('\ncar=508\n', f'\ncar={car}\npowertrain=diesel\n'), False),
                ('its own powertrain', template.replace('\ncar=508\n', f'\ncar={car}\npowertrain={kinds[car]}\n'), True),
                ('Windows line ends', template.replace('\ncar=508\n', f'\ncar={car}\n').replace('\n', '\r\n'), True)):
            conf.write_bytes(text.encode('utf-8'))
            code, said, sent = run(ws, car, 'settings')
            ok(f'{car}, {name}', (code, bool(sent), f'does not fit the {car}' in said), (0, True, False) if good else (1, False, True))
        conf.unlink()

    # ---- any other car: a name of its own, and what drives it
    code, said, sent = run(ws, '3008', 'status')
    ok('a car nobody has told of', (code, sent, '3008 new petrol' in said), (1, '', True))
    for kind in ('petrol', 'diesel', 'hybrid', 'electric'):
        name = f'208-{kind}'
        code, said, sent = run(ws, name, 'new', kind)
        text = (ws/name/'garage.conf').read_text(encoding='utf-8')
        lines = [x for x in text.splitlines() if x[:1] != '#']
        ok(f'new {kind}', (code, sent, lines[:2], 'screen=10' in lines, 'like=' in lines, 'like=' in said, ('probe.sh' if sys.platform == 'darwin' else 'probe.cmd') in said), (0, '', [f'car={name}', f'powertrain={kind}'], True, True, kind in ('hybrid', 'electric'), True))
        code, said, sent = run(ws, name, 'new', 'petrol')
        ok(f'{kind}, twice', (code, (ws/name/'garage.conf').read_text(encoding='utf-8') == text), (1, True))
        code, said, sent = run(ws, name, 'settings')
        ok(f'{kind}, no backup yet: nothing is sent', (code, sent, 'There is no backup' in said), (1, '', True))
        code, said, sent = run(ws, name, 'install')
        ok(f'{kind}, install without a backup', (code, sent), (1, ''))
        (ws/name/'backup').mkdir()
        with tarfile.open(ws/name/'backup/nac-backup-20260101-000000.tar', 'w') as tar:
            tar.add(ws/'mark', 'Data/mnt-wt/wifi/node/mac.txt')
        code, said, sent = run(ws, name, 'settings')
        ok(f'{kind}, sent', (code, f'\ncar={name}\npowertrain={kind}\n' in sent), (0, True))
        for line in ('car=508', 'car=', 'powertrain=', 'powertrain=gas'):
            (ws/name/'garage.conf').write_text(text.replace({'c': f'\ncar={name}\n', 'p': f'\npowertrain={kind}\n'}[line[0]], f'\n{line}\n'), encoding='utf-8')
            code, said, sent = run(ws, name, 'settings')
            ok(f'{kind}, {line}', (code, sent, f'does not fit the {name}' in said), (1, '', True))
        (ws/name/'garage.conf').write_text(text, encoding='utf-8')
        code, said, sent = run(ws, name, 'install', '2.2')
        ok(f'{kind}, a version that does not know it', (code, sent, 'before 2.3' in said), (1, '', True))
    code, said, sent = run(ws, '208', 'new', 'petrol', '7')
    ok('the small screen', (code, '\nscreen=7\n' in (ws/'208/garage.conf').read_text(encoding='utf-8')), (0, True))
    (ws/'photos').mkdir()
    (ws/'photos/x.txt').write_text('x')
    for words in (('508', 'new', 'diesel'), ('e2008', 'new', 'petrol'), ('508', 'new', 'hybrid'), ('2008', 'new'), ('2008', 'new', 'gas'), ('2008', 'new', 'petrol', '12'), ('photos', 'new', 'petrol')):
        before = sorted(f.as_posix() for f in ws.rglob('*'))
        code, said, sent = run(ws, *words)
        ok(f'{words} is refused', (code, sent, sorted(f.as_posix() for f in ws.rglob('*') if f.name != 'sent.log') == [f for f in before if not f.endswith('sent.log')]), (1, '', True))
    for name in ('../x', 'a b', '-x', 'x'*24, '3008;reboot', 'c:'):
        ok(f'{name!r} is no name', (run(ws, name, 'new', 'petrol')[0], (ws/name).exists() if name not in ('c:', '../x') else False), (2, False))

    # ---- which car is it: the NAC's coding says it
    for coding, should in (((0, 29, 4), ('508', 'hybrid', 30)), ((0, 28, 4), ('508', 'hybrid', 29)), ((0, 34, 4), ('508-pse', 'hybrid', 35)), ((0, 35, 4), ('508-pse', 'hybrid', 36)), ((0, 24, 7), ('e2008', 'electric', 25)),
                           ((0, 20, 3), ('508-diesel', 'diesel', 21)), ((0, 20, 0), ('508-petrol', 'petrol', 21)), ((0, 25, 7), ('e-208', 'electric', 26)), ((0, 26, 4), ('3008-hybrid', 'hybrid', 27)), ((0, 6, 3), ('3008-diesel', 'diesel', 7)),
                           ((5, 7, 7), ('corsa-electric', 'electric', 0)), ((2, 10, 4), ('ds-7-hybrid', 'hybrid', 0)),
                           ((0, 29, 0), ('', 'petrol', 30)), ((0, 29, 6), ('', '', 30)), ((0, 24, 0), ('', 'petrol', 25)), ((0, 0, 0), ('', 'petrol', 1)), ((0, 200, 4), ('', 'hybrid', 0)), ((9, 29, 4), ('', 'hybrid', 0)), ((1, 29, 4), ('', 'hybrid', 0)), ((0, 12, 0), ('', 'petrol', 15))):
        c = W.car_of(dict(zip(('brand', 'carline', 'energy'), coding)))
        ok(f'coding {coding}', (c['name'], c['kind'], c['pictures']), should)
    ok('every name can be a folder, and fits what Garage knows of it', [n for (b, l), (m, kinds) in W.CARS.items() for k in kinds for n in [W.car_of({'brand': W.BRANDS.index(b), 'carline': l, 'energy': {v: e for e, v in W.KIND.items()}[k]})['name']]
        if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,22}', n) or {'508': 'hybrid', '508-pse': 'hybrid', '508-diesel': 'diesel', 'e2008': 'electric'}.get(n, k) != k], [])
    new = ws/'auto'
    new.mkdir()

    def auto(files, mark=b'02:00:00:12:34:99\0', at=new, code='0'):
        (ws/'sent.tar').write_bytes(packed(files, mark))
        return run(at, 'auto', GARAGE_TEST_SSH=str(ws/'fake.py'), FAKE_FILE=str(ws/'sent.tar'), FAKE_CODE=code)
    line = lambda name, at=new: [x for x in (at/name/'garage.conf').read_text(encoding='utf-8').splitlines() if re.match('(car|powertrain|carline|like)=', x)]
    code, said, sent = auto({'shared/public/cached.itz': settings(0, 35, 4)})
    ok('auto: the PSE SW, with its own pictures', (code, 'Its name here: 508-pse' in said, line('508-pse')), (0, True, ['car=508-pse', 'powertrain=hybrid', 'like=', 'carline=36']))
    ok('auto: it only reads', (bool(re.search(r'\b(rm|mv|cp|mount|systemctl|dd|sed|kill)\b|>(?!/dev/null)', sent.split('---')[0])), sent.count('===')), (False, 1))
    code, said, sent = auto({'shared/public/cached.itz': settings(0, 26, 4)})
    ok('auto: another car', (code, 'Its name here: 3008-hybrid' in said, 'like=508' in said, line('3008-hybrid')), (0, True, True, ['car=3008-hybrid', 'powertrain=hybrid', 'like=', 'carline=27']))
    f = new/'3008-hybrid/garage.conf'
    f.write_text(f.read_text(encoding='utf-8').replace('\nlike=\n', '\nlike=508\n').replace('\nstand_minutes=10\n', '\nstand_minutes=15\n'), encoding='utf-8')
    code, said, sent = auto({'shared/public/cached.itz': settings(0, 26, 4)})
    ok('auto, once more: the owner\'s settings stay', (code, 'Its name here: 3008-hybrid' in said, line('3008-hybrid')[2], '\nstand_minutes=15\n' in f.read_text(encoding='utf-8')), (0, True, 'like=508', True))
    (new/'3008-hybrid/backup').mkdir()
    (new/'3008-hybrid/backup/nac-backup-1.tar').write_bytes(packed({}, b'02:00:00:12:34:11\0', ''))
    code, said, sent = auto({'shared/public/cached.itz': settings(0, 26, 4)})
    ok('auto: a second car of the same model', (code, 'Its name here: 3008-hybrid-2' in said, line('3008-hybrid')[2]), (0, True, 'like=508'))
    run(new, 'ours', 'new', 'hybrid'); (new/'ours/backup').mkdir()
    (new/'ours/backup/nac-backup-1.tar').write_bytes(packed({}, b'02:00:00:12:34:22\0', ''))
    code, said, sent = auto({'shared/public/cached.itz': settings(0, 26, 4)}, b'02:00:00:12:34:22\0')
    ok('auto: a name that the owner gave it stays', (code, 'Its name here: ours' in said, line('ours')[-1]), (0, True, 'carline=27'))
    (new/'508-pse/backup').mkdir()
    (new/'508-pse/backup/nac-backup-1.tar').write_bytes(packed({}, b'02:00:00:12:34:11\0', ''))
    code, said, sent = auto({'shared/public/cached.itz': settings(0, 34, 4)})
    ok('auto: the backup is of another PSE', (code, 'is of another NAC' in said, line('508-pse')[-1]), (1, True, 'carline=36'))
    good = settings(0, 24, 7)
    code, said, sent = auto({'a/cached.itz': good, 'b/wt.itz': good})
    ok('auto: two files that say the same', (code, 'Its name here: e2008' in said, line('e2008')), (0, True, ['car=e2008', 'like=', 'carline=25']))
    before = sorted(f.as_posix() for f in new.rglob('*'))
    for name, files in (('two files that do not agree', {'a/cached.itz': good, 'b/wt.itz': settings(0, 29, 4)}), ('one number is missing', {'a/cached.itz': settings(0, 24, None)}), ('damaged', {'a/cached.itz': good[:3000]}),
                        ('no database', {'a/cached.itz': b'x'*5000}), ('nothing', {}), ('a car that is not in the list', {'a/cached.itz': settings(0, 0, 0)}), ('carline and drive do not fit', {'a/cached.itz': settings(0, 24, 3)})):
        code, said, sent = auto(files)
        ok(f'auto, {name}: nothing is guessed', (code, 'Nothing was changed' in said, 'Say it yourself' in said, 'Traceback' in said), (1, True, True, False))
    code, said, sent = run(new, 'auto', GARAGE_TEST_SSH=str(ws/'fake.py'), FAKE_CODE='78')
    ok('auto: the NAC has no such settings', (code, 'does not say clearly' in said), (1, True))
    ok('... and nothing was written', sorted(f.as_posix() for f in new.rglob('*') if f.name != 'sent.log') == [f for f in before if not f.endswith('sent.log')], True)
    ok('"auto" is no name for a car', (run(new, 'auto', 'new', 'petrol')[0], (new/'auto').exists()), (2, False))

    # ---- the name that the NAC has for the car
    for name, should in (('Peugeot R83 PHEV Perfo', ('508-pse', 'hybrid', 35)), ('Peugeot R82 PHEV Perfo', ('508-pse', 'hybrid', 36)), ('Peugeot R83 PHEV', ('508', 'hybrid', 30)), ('Peugeot P24 Elec', ('e2008', 'electric', 25)), ('Peugeot R83', ('', W.EITHER, 21)),
                         ('Citroen C41 Elec', ('e-c4', 'electric', 0)), ('Citro\u00ebn C84 PHEV', ('c5-aircross-hybrid', 'hybrid', 0)), ('DS X74 PHEV', ('ds-7-hybrid', 'hybrid', 0)), ('Vauxhall P2JO Elec', ('corsa-electric', 'electric', 0))):
        numbers = W.by_name(name)
        c = W.car_of(numbers)
        ok(f'name {name}', (c['name'], c['kind'], c['pictures']), should)
    ok('no known name', [W.by_name(n) for n in ('', 'Peugeot', 'Peugeot Carline 1', 'Peugeot R83 PHEV Perfo 2', 'R83 PHEV Perfo', 'Toyota R83', 'PeugeotR83')], [None]*7)
    ok('every name is of a car in the list, and every car has one', {(b, n) for b, x in W.NAMED.items() for n in x.values()}, set(W.CARS))
    ok('... and drives fit', [n for b, x in W.NAMED.items() for n in x if not W.car_of(W.by_name(f'{b} {n}'))['model']], [])
    here = ws/'named'
    here.mkdir()
    code, said, sent = auto(files_of_a_nac('Peugeot R83 PHEV Perfo'), at=here)
    ok('auto by the name', (code, 'The NAC calls this car: Peugeot R83 PHEV Perfo' in said, 'Its name here: 508-pse' in said, 'Massage' in said, line('508-pse', here)), (0, True, True, False, ['car=508-pse', 'powertrain=hybrid', 'like=', 'carline=35']))
    conf = lambda: {k: v for k, _, v in (x.partition('=') for x in (here/'508-pse/garage.conf').read_text(encoding='utf-8').splitlines())}
    ok('... the equipment is not known', [conf()[k] for k in ('massage', 'massage_coded', 'rear_coded', 'mass_coded')], ['auto', '', '', '1940'])
    f = here/'508-pse/garage.conf'
    f.write_text(f.read_text(encoding='utf-8').replace('massage_coded=\n', 'massage_coded=off\n').replace('rear_coded=\n', 'rear_coded=off\n').replace('massage=auto', 'massage=on'), encoding='utf-8')
    auto(files_of_a_nac('Peugeot R83 PHEV Perfo'), at=here)
    ok('AN OFF THAT WAS THE MAKER\'S 0 IS CLEARED, the owner\'s word stays', [conf()[k] for k in ('massage', 'massage_coded', 'rear_coded')], ['on', '', ''])
    for name, files in (('only the maker\'s own values', files_of_a_nac('')), ('a name that is not in the list', files_of_a_nac('Peugeot Carline 1')), ('name and numbers of two cars', files_of_a_nac('Peugeot R83 PHEV Perfo', settings(0, 24, 7)))):
        code, said, sent = auto(files, at=here)
        ok(f'auto, {name}: nothing is guessed', (code, 'does not say clearly' in said, 'Traceback' in said), (1, True, False))
    code, said, sent = auto(files_of_a_nac('Peugeot R83'), at=here)
    ok('auto: petrol or diesel is for the owner to say', (code, 'does not say petrol or diesel' in said, 'Say it yourself' in said, sorted(x.name for x in here.iterdir() if x.is_dir())), (1, True, True, ['508-pse']))
    ok('auto: name and numbers of the same car', 'Its name here: 508-pse' in auto(files_of_a_nac('Peugeot R83 PHEV Perfo', settings(0, 34, 4, 1)), at=here)[1], True)
    ok('the maker\'s own values are not even fetched', [x for x in ('default-data.itz', 'resource-table-cfg.itz') if x not in W.ASK], [])

    # ---- before an install the coding is compared with the car that was chosen
    chk = ws/'check'
    chk.mkdir()
    for name, kind in (('mine', 'hybrid'), ('old', 'petrol')):
        run(chk, name, 'new', kind)
    for name in ('508', '508-pse', 'e2008', 'mine', 'old'):
        (chk/name/'backup').mkdir(parents=True)
        (chk/name/'backup/nac-backup-1.tar').write_bytes(packed({}, b'02:00:00:12:34:56\0', ''))

    def check(name, what, coding, code='0'):
        (ws/'sent.tar').write_bytes(packed({'a/cached.itz': settings(*coding)} if coding else {}, b'02:00:00:12:34:56\0'))
        code, said, sent = run(chk, name, what, GARAGE_TEST_SSH=str(ws/'fake.py'), FAKE_FILE=str(ws/'sent.tar'), FAKE_CODE=code)
        return said, int('Nothing was done.' not in said and 'NOT THE NAC' not in said)      # these backups have no pages: past the check it stops there
    fits, other, silent, unknown = 'The coding fits', 'THE CODING DOES NOT FIT', 'does not say clearly', 'does not know the car'
    for name, coding, words, goes in (('508', (0, 29, 4), fits, 1), ('508', (0, 28, 4), fits, 1), ('508', (0, 34, 4), other, 0), ('508-pse', (0, 35, 4), fits, 1), ('508-pse', (0, 24, 7), other, 0), ('e2008', (0, 25, 7), other, 0),
                                      ('mine', (0, 26, 4), fits, 1), ('mine', (0, 6, 3), other, 0), ('mine', (0, 26, 6), other, 0), ('old', (0, 0, 0), unknown, 1), ('508', (2, 10, 4), other, 0), ('508', (0, 50, 4), unknown, 1),
                                      ('508', (0, 24, None), silent, 1), ('508', None, silent, 1)):
        for what in ('install', 'try'):
            said, went = check(name, what, coding)
            ok(f'{what} {name} on coding {coding}', (words in said, went, 'Traceback' in said), (True, goes, False))
    def check_name(name, called):
        (ws/'sent.tar').write_bytes(packed(files_of_a_nac(called), b'02:00:00:12:34:56\0'))
        said = run(chk, name, 'install', GARAGE_TEST_SSH=str(ws/'fake.py'), FAKE_FILE=str(ws/'sent.tar'), FAKE_CODE='0')[1]
        return [w for w in (fits, other, silent, unknown, 'Traceback') if w in said]
    before = {n: (chk/n/'garage.conf').read_bytes() for n in ('508', '508-pse', 'mine', 'old')}
    for name, called, words in (('508-pse', 'Peugeot R83 PHEV Perfo', fits), ('508', 'Peugeot R83 PHEV Perfo', other), ('508-pse', 'Peugeot R83', other), ('old', 'Peugeot P84', fits), ('mine', 'Peugeot P84', other), ('508-pse', '', silent)):
        ok(f'install {name} on a car called {called!r}', check_name(name, called), [words])
    for n, text in before.items():
        (chk/n/'garage.conf').write_bytes(text)
    ok('the pictures are chosen by themselves', [line(n, chk)[-1] for n in ('508', '508-pse', 'mine', 'old')], ['carline=30', 'carline=36', 'carline=27', 'carline='])
    f = chk/'508/garage.conf'
    f.write_text(f.read_text(encoding='utf-8').replace('\ncarline=30\n', '\ncarline=12\n'), encoding='utf-8')
    check('508', 'install', (0, 29, 4))
    ok('... but not over the owner\'s own', line('508', chk)[-1], 'carline=12')
    ok('the wrong NAC is still the wrong NAC', ('THIS IS NOT THE NAC' in check('508', 'install', (0, 29, 4), '71')[0], check('508', 'install', (0, 29, 4), '71')[1]), (True, 0))
    ok('an installed Garage by the owner\'s own name for a known car is found again', (auto({'a/cached.itz': settings(0, 34, 4)}, b'02:00:00:12:34:22\0')[1].count('Its name here: ours')), 1)

    # ---- massage seats: the coding says it, the owner's own word comes first
    def seats(name, coding, *owner):
        run(chk, name, 'settings')
        f = chk/name/'garage.conf'
        for find, put in owner:
            text = f.read_text(encoding='utf-8')
            assert find in text, (name, find)
            f.write_text(text.replace(find, put), encoding='utf-8')
        said, went = check(name, 'install', coding)
        env = {**os.environ, 'GARAGE_TEST_WS': str(chk)}
        pages = subprocess.run([sys.executable, '-X', 'utf8', '-c', f'import sys; sys.path.insert(0, {str(TOOL.parent)!r}); import garage; print(garage.seats({name!r}, garage.version_folder()[1])["massage"], garage.seats({name!r}, garage.version_folder("1.8")[1]))'], capture_output=True, env=env).stdout.decode().split()
        return [x for x in f.read_text(encoding='utf-8').splitlines() if x.startswith(('massage=', 'massage_coded='))], 'Massage in the front seats' in said, pages
    ok('a 508 without massage seats', seats('508', (0, 29, 4, 0)), (['massage=auto', 'massage_coded=off'], True, ['False', '{}']))
    ok('... said only once', seats('508', (0, 29, 4, 0))[1], False)
    ok('a coding that does not say it: what is known stays', seats('508', (0, 29, 4)), (['massage=auto', 'massage_coded=off'], False, ['False', '{}']))
    ok('no 0 and no 1: not known either', seats('508', (0, 29, 4, 32))[0][1], 'massage_coded=off')
    ok('the owner says there are some', seats('508', (0, 29, 4, 0), ('massage=auto', 'massage=on')), (['massage=on', 'massage_coded=off'], False, ['True', '{}']))
    ok('another car with massage seats', seats('mine', (0, 26, 4, 1)), (['massage=auto', 'massage_coded=on'], True, ['True', '{}']))
    ok('the owner does not want them', seats('mine', (0, 26, 4, 1), ('massage=auto', 'massage=off'))[2], ['False', '{}'])
    ok('nothing known: not in the PSE, not in another car', [seats(n, c)[2][0] for n, c in (('508-pse', (0, 35, 4)), ('old', None))], ['False', 'False'])
    seats('508', None, ('massage=on', 'massage=auto'), ('massage_coded=off', 'massage_coded='))
    ok('... and the 508 has them', seats('508', None)[2][0], 'True')
    for name, word, want in (('508', 'off', 'auto'), ('e2008', 'on', 'auto'), ('mine', 'off', 'auto'), ('mine', 'on', 'on')):
        run(chk, name, 'settings')
        f = chk/name/'garage.conf'
        text = f.read_text(encoding='utf-8')
        f.write_text(re.sub(r'(?m)^massage=.*$', 'massage='+word, re.sub(r'(?m)^massage_coded=.*\n', '', text)), encoding='utf-8')
        run(chk, name, 'settings')
        ok(f'a settings file from before, {name} with massage={word}', [x for x in f.read_text(encoding='utf-8').splitlines() if x.startswith(('massage=', 'massage_coded='))], ['massage='+want, 'massage_coded='])
    code, said, sent = auto({'a/cached.itz': settings(1, 18, 4), 'b/pps.itz': settings(None, None, None, 1)}, b'02:00:00:12:34:77\0')
    ok('auto: the seats out of a second file', (code, 'massage_coded=on' in (new/'c5-aircross-hybrid/garage.conf').read_text(encoding='utf-8').splitlines()), (0, True))

    # ---- the weight: only of a car that the coding names
    def weight(name, coding, *owner):
        f = chk/name/'garage.conf'
        run(chk, name, 'settings')
        for find, put in owner:
            text = f.read_text(encoding='utf-8')
            assert find in text, (name, find)
            f.write_text(text.replace(find, put), encoding='utf-8')
        said = check(name, 'install', coding)[0]
        return [x for x in f.read_text(encoding='utf-8').splitlines() if x.startswith('mass_')], 'Weight with one person' in said
    ok('the 508 and the e-2008 have theirs in the list', [weight(n, c) for n, c in (('508', (0, 29, 4)), ('e2008', (0, 24, 7)))], [(['mass_kg=', 'mass_coded='], False)]*2)
    f = chk/'508-pse/garage.conf'
    f.write_text(re.sub(r'(?m)^mass_coded=.*$', 'mass_coded=', f.read_text(encoding='utf-8')), encoding='utf-8')
    ok('the PSE SW', weight('508-pse', (0, 35, 4)), (['mass_kg=', 'mass_coded=1965'], True))
    ok('... said only once', weight('508-pse', (0, 35, 4))[1], False)
    ok('... the owner knows it better', weight('508-pse', (0, 35, 4), ('mass_kg=', 'mass_kg=2000')), (['mass_kg=2000', 'mass_coded=1965'], False))
    ok('one motor or two', [weight('mine', (0, 32, 4, 0, x))[0][1] for x in (0, 1)], ['mass_coded=1835', 'mass_coded=1910'])
    ok('not said which: what is known stays', weight('mine', (0, 32, 4))[0][1], 'mass_coded=1910')
    ok('a coding that does not fit, or none', [weight('mine', c)[0][1] for c in ((0, 24, 7), (0, 0, 4), None)], ['mass_coded=1910']*3)
    f = chk/'mine/garage.conf'
    f.write_text(re.sub(r'(?m)^(mass|rear)_coded=.*$', r'\1_coded=', f.read_text(encoding='utf-8')), encoding='utf-8')

    # ---- a motor at the back: the same way. The car gets on or off, never auto
    def rear(name, coding, *owner):
        f = chk/name/'garage.conf'
        run(chk, name, 'settings')
        for find, put in owner:
            text = f.read_text(encoding='utf-8')
            assert find in text, (name, find)
            f.write_text(text.replace(find, put), encoding='utf-8')
        said = check(name, 'install', coding)[0]
        sent = run(chk, name, 'settings', GARAGE_TEST_SSH=str(ws/'fake.py'))[2]
        return [x for x in f.read_text(encoding='utf-8').splitlines() if x.startswith('rear')], 'Electric motor at the rear' in said, re.findall(r'(?m)^rear=.*$', sent)
    ok('a hybrid with a motor at the back', rear('mine', (0, 32, 4, 0, 1)), (['rear=auto', 'rear_coded=on'], True, ['rear=on']))
    ok('... said only once', rear('mine', (0, 32, 4, 0, 1))[1], False)
    ok('the owner says no', rear('mine', (0, 32, 4, 0, 1), ('rear=auto', 'rear=off'))[2], ['rear=off'])
    ok('... or that it is like the 508, in front only', rear('mine', (0, 32, 4, 0, 1), ('rear=off', 'rear=auto'), ('\nlike=\n', '\nlike=508\n'))[2], ['rear=off'])
    ok('without one', rear('mine', (0, 32, 4, 0, 0), ('like=508', 'like=')), (['rear=auto', 'rear_coded=off'], True, ['rear=off']))
    ok('... the owner says yes', rear('mine', (0, 32, 4, 0, 0), ('rear=auto', 'rear=on'))[2], ['rear=on'])
    ok('not said: what is known stays', rear('mine', (0, 32, 4), ('rear=on', 'rear=auto'))[0], ['rear=auto', 'rear_coded=off'])
    ok('a petrol car and the 508: it does not count there', [rear(n, c)[1:] for n, c in (('old', (0, 0, 0, 0, 1)), ('508', (0, 29, 4, 0, 1)))], [(False, ['rear=off'])]*2)
    for word, want in (('off', 'auto'), ('on', 'on')):
        f = chk/'mine/garage.conf'
        f.write_text(re.sub(r'(?m)^rear=.*$', 'rear='+word, re.sub(r'(?m)^rear_coded=.*\n', '', f.read_text(encoding='utf-8'))), encoding='utf-8')
        ok(f'a settings file from before, rear={word}', (rear('mine', None)[0], 'massage_coded=off' in f.read_text(encoding='utf-8').splitlines()), (['rear='+want, 'rear_coded='], True))
    for value, hint in ((1, False), (0, True)):
        code, said, sent = auto({'a/cached.itz': settings(0, 33, 4, 0, value)}, b'02:00:00:12:34:88\0')
        ok(f'auto: rear {value}, the hint about like=', (code, 'write like=508' in said), (0, hint))

    # ---- the recovery
    for words, reached in ((('rescue',), ('rescue.sh acted; sh /opt/garage-rescue/rescue.sh status',)), (('rescue', 'watch'), ('rescue.sh mode watch',)), (('rescue', 'ON'), ('rescue.sh mode on',)),
                           (('rescue', 'test', '3'), ('rescue.sh test 3',)), (('rescue', 'reset'), ('rescue.sh reset',))):
        code, said, sent = run(ws, '508', *words)
        ok(' '.join(words), (code, [w for w in reached if w not in sent]), (0, []))
    for words in (('rescue', 'maybe'), ('rescue', 'test'), ('rescue', 'test', '0'), ('rescue', 'test', '10'), ('rescue', 'on', '3'), ('rescue', 'test', '3; reboot')):
        code, said, sent = run(ws, '508', *words)
        ok(f'{words} is refused', (code, sent), (1, ''))

# ---- "back" and "install VERSION" need every kept version whole: once 1.8 had no page maker, and no test had noticed
sys.path.insert(0, str(TOOL.parent))
import designs                                                                              # noqa: E402
import garage                                                                               # noqa: E402
for f in sorted((HERE.parent/'versions').iterdir()):
    base, maker = garage.version_folder(f.name)
    ok(f'kept version {f.name}', ((base/'VERSION').read_text().strip().startswith(f.name), callable(maker.make), callable(maker.pages_of), [n for n in garage.FOLDERS if not (base/'car'/n).is_dir()], (base/'car/bin/garaged').read_bytes()[:4] == b'\x7fELF'),
       (True, True, True, [], True))
    for car, how, count in (('508', {}, 2), ('e2008', {}, 1)) + ((('3008', {}, 1), ('3008', {'massage': True}, 2)) if f.name >= '2.3' else ()):
        ok(f'kept version {f.name}, pages of the {car} {how}', len(maker.pages_of(car, **how)), count if f.name != '1.0' else len(maker.pages_of(car)))
now_ = garage.version_folder()[1]
ok('pages of each car', [len(now_.pages_of(c, **h)) for c, h in (('508', {}), ('e2008', {}), ('3008', {}), ('3008', {'massage': True}), ('508', {'massage': False}), ('e2008', {'massage': True}))], [2, 1, 1, 2, 1, 2])
small, every = ({f.name for f in (HERE.parent/'car'/d).iterdir()} for d in ('icons-800x480', 'icons'))
ok('a small picture for each picture that is drawn as it is', small, {n for n in every if not n.startswith('play_')})
# the games draw in a room 720 points high, which is made smaller as a whole: a small picture would come out too small there
ok("and none for those of the games", ([n for n in small if n.startswith('play_')], len([n for n in every if n.startswith('play_')]) > 10), ([], True))
ok('a game that is being taken away draws nothing more', [f.name for f in sorted((HERE.parent/'car/qml').glob('Game*.qml')) if re.search(r'onPlayChanged:(?! if \(play\))', f.read_text(encoding='utf-8'))], [])
ok('each of them belongs to the games', sorted({f.name for f in (HERE.parent/'car/qml').iterdir() if 'icons/play_' in f.read_text(encoding='utf-8')}-{'Break.qml'}-{f.name for f in (HERE.parent/'car/qml').glob('Game*.qml')}), [])
ok('and that room is made smaller', 'scale: k' in (HERE.parent/'car/qml/Play.qml').read_text(encoding='utf-8') and 'play.height / 720' in (HERE.parent/'car/qml/Play.qml').read_text(encoding='utf-8'), True)
ok('the present version is none of them', (HERE.parent/'versions'/(HERE.parent/'VERSION').read_text().strip()).exists(), False)

# ---- what a design may not be (tools/designs.py)
ok('every design of this PC is good', {f.name: designs.check(f) for f in designs.all_of()}, {f.name: [] for f in designs.all_of()})
for n in sorted(designs.OWN):
    text = designs.bare((designs.GARAGE/f'{n}.qml').read_text(encoding='utf-8'))
    others = {x for x in re.findall(r'(?<![\w.])([A-Z]\w*)\s*\{', text) if (designs.GARAGE/f'{x}.qml').exists()}
    ok(f'Garage\'s {n}, which a design may use, only draws', ([why for what, why in designs.NEVER if re.search(what, text)], 'Timer' in text, sorted(others-designs.OWN), sorted(x for x in re.findall(r'^import\s+(\S+)', text, re.M) if not re.fullmatch(r'QtQuick|UiKit|"[A-Z]\w*\.js"', x))), ([], False, [], []))
with tempfile.TemporaryDirectory() as folder:
    good = 'import QtQuick 2.0\nimport UiKit 1.0\nimport "../../qml"\nimport "../../qml/Format.js" as F\nItem { property var stage: null }\n'
    for name, change, word in (
            ('good', {}, None), ('no picture for the list', {'preview.jpg': None}, 'preview.jpg is missing'), ('no page', {'Main.qml': None}, 'Main.qml is missing'),
            ('no name', {'about.json': b'{"line":"x","cars":["hybrid"]}'}, 'about.json'), ('not for any car', {'about.json': b'{"name":"X","line":"x","cars":[]}'}, 'about.json'), ('rubbish', {'about.json': b'['}, 'can not be read'),
            ('a program', {'run.sh': b'reboot'}, 'run.sh'), ('no picture', {'preview.jpg': b'text'}, 'not a picture'), ('a giant picture', {'x.png': b'\x89PNG\r\n\x1a\n\0\0\0\rIHDR'+bytes([0, 0, 40, 0, 0, 0, 40, 0])}, 'too large'),
            ('too much', {'x.js': b'//'+b'x'*5000000}, 'larger than 4 MB'),
            ('reads files', {'Main.qml': good+'// \nItem { source: "file:///etc/passwd" }'}, 'by itself'), ('the car', {'Main.qml': 'import InternetApi 1.0\n'+good}, 'does not need'),
            ('another import', {'Main.qml': 'import QtMultimedia 5.0\n'+good}, 'may not import'), ('a newer Qt', {'x.js': b'var f = x => 1'}, 'newer Qt'),
            ('takes the reader', {'Main.qml': good.replace('null', 'null; function f() { stage.reader.write("/x", "") }')}, 'not meant for a design'),
            ('takes the reader by another name', {'Main.qml': good.replace('null', 'null; function f() { var x = stage; x.reader.ask("mod 07 off", 9, null) }')}, 'not meant for a design'),
            ('takes it in brackets', {'Main.qml': good.replace('null', 'null; function f() { var x = stage; x["reader"].look() }')}, 'not meant for a design'),
            ('a reader of its own', {'Main.qml': good.replace('null', 'null; Reader { id: r }')}, 'uses Reader'), ('Garage\'s curve', {'Main.qml': good.replace('null', 'null; ChargeCurve { }')}, None),
            ('a block of its own', {'Main.qml': good.replace('null', 'null; Reader { id: r }'), 'Reader.qml': 'import QtQuick 2.0\nItem { }\n'}, None),
            ('a quick timer behind a bracket', {'Main.qml': good.replace('null', 'null; Timer { onTriggered: { x = 1 } interval: 16; repeat: true }')}, 'more often than twice'),
            ('a timer that starts itself', {'Main.qml': good.replace('null', 'null; Timer { id: t; interval: 16; onTriggered: t.restart() }')}, 'more often than twice'),
            ('a timer somebody works out', {'Main.qml': good.replace('null', 'null; Timer { interval: 1000 / 60; repeat: true }')}, 'more often than twice'),
            ('a calm timer', {'Main.qml': good.replace('null', 'null; Timer { onTriggered: { x = 1 } interval: 1000; repeat: true }')}, None),
            ('never rests', {'Main.qml': good.replace('null', 'null; NumberAnimation { loops: Animation.Infinite }')}, 'moves all the time'),
            ('a quick timer', {'Main.qml': good.replace('null', 'null; Timer { interval: 16; repeat: true }')}, 'more often than twice'), ('a taken name', {'Main.qml': good.replace('var stage', 'real top: 1; property var stage')}, 'a name of Qt itself'),
            ('only said in a remark', {'Main.qml': good+'// no XMLHttpRequest, no http://x here\n/* loops: 3 */'}, None)):
        f = Path(folder)/'test'
        f.mkdir(exist_ok=True)
        for x in f.iterdir():
            x.unlink()
        picture = (designs.HERE/'horizon/preview.jpg').read_bytes()
        for n, d in {'about.json': b'{"name":"X","line":"x","cars":["hybrid"]}', 'Main.qml': good, 'preview.jpg': picture, **change}.items():
            if d is not None:
                (f/n).write_bytes(d if isinstance(d, bytes) else d.encode())
        said = designs.check(f)
        ok(f'design, {name}', (said == [], word is None or any(word in x for x in said)), (word is None, True))
    ok('design, its folder\'s name', len(designs.check(Path(folder))) > 0, True)

print(f'{checks} checks, '+(f'{failed} FAILED' if failed else 'ALL PASSED'))
sys.exit(failed > 0)
