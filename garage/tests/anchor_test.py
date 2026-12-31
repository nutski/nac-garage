"""anchor_test.py - firmware 44.06.44.22: pages not known by checksum are taken by their anchors (make_pages.make by_anchor, garage.stock_pages).
Synthetic pages with only the places Garage looks for; no Peugeot file is used. python anchor_test.py"""
import hashlib, importlib.util, io, os, sys, tarfile, tempfile
from pathlib import Path
sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
def load(name, path):
    s = importlib.util.spec_from_file_location(name, path); m = importlib.util.module_from_spec(s); s.loader.exec_module(m); return m
MP = load('mp', HERE.parent/'tools/make_pages.py')
bad = n = 0
def ok(name, got, want):
    global bad, n
    n += 1
    if got != want:
        bad += 1; print('FAIL', name, '\n  got ', got, '\n  want', want)

APP = 'head\n' + MP.LAST_TILE['vehicle'] + '    }\n\n    onTabStateChanged: helper.selectActiveTab()\nend\n'
AMP = 'head\n    context: "MULTIDRIVE_0017"\nend\n'
old = {'INTERNET_0006SkinLogic.qml': APP.encode(), 'MULTIDRIVE_0017SkinLogic.qml': AMP.encode()}

def stops(**kw):
    try: MP.make(old if 'o' not in kw else kw.pop('o'), '508', 10000, 'vehicle', None, **kw)
    except SystemExit as e: return str(e)
    return ''
ok('another firmware without the anchor way: refused', 'not the file of firmware 44.07.33.32' in stops(), True)
made, listing, said = MP.make(old, '508', 10000, 'vehicle', None, by_anchor=True)
ok('by anchor: both pages made', sorted(made), sorted(old))
ok('by anchor: a 508 without massage seats gets one page', sorted(MP.make(old, '508', 10000, 'vehicle', False, by_anchor=True)[0]), ['INTERNET_0006SkinLogic.qml'])
ok('by anchor: only lines added', all('0 removed' in s for s in said), True)
ok('by anchor: the Garage tile is in', b'GARAGE 1 of 2' in made['INTERNET_0006SkinLogic.qml'] and b'garageMassage' in made['MULTIDRIVE_0017SkinLogic.qml'], True)
ok('by anchor: stock checksum in pages.txt is the real one', listing.split()[0], hashlib.md5(old['INTERNET_0006SkinLogic.qml']).hexdigest())
ok('by anchor: Garage there already: refused', 'Garage lines' in stops(by_anchor=True, o={**old, 'INTERNET_0006SkinLogic.qml': made['INTERNET_0006SkinLogic.qml']}), True)
ok('by anchor: the place is missing: refused', 'anchor not found exactly once' in stops(by_anchor=True, o={**old, 'MULTIDRIVE_0017SkinLogic.qml': b'nothing\n'}), True)
ok('by anchor: the place twice: refused', 'anchor not found exactly once' in stops(by_anchor=True, o={**old, 'MULTIDRIVE_0017SkinLogic.qml': AMP.encode()*2}), True)

# stock_pages: the NAC says its firmware
G = load('g', HERE.parent/'tools/garage.py')
def tarball(files):
    b = io.BytesIO()
    with tarfile.open(fileobj=b, mode='w') as t:
        for place, data in files.items():
            i = tarfile.TarInfo(place); i.size = len(data); t.addfile(i, io.BytesIO(data))
    return b.getvalue()
places = {p: old[p.rsplit('/', 1)[1]] for _, p, *_ in MP.PAGES}
for firm, want in (('44.06.44.22', True), ('44.07.05.22', False), ('', False)):
    with tempfile.TemporaryDirectory() as d:
        G.WS = Path(d); (G.WS/'508').mkdir()
        G.ssh = lambda car, cmd, data=b'': (0, tarball(places) if 'tar -cf' in cmd else f'NAC_SOC_SYS_{firm}_NAC#1-221214\n'.encode() if firm else b'')
        G.right_nac = lambda car: ''
        G.told = lambda *a: None
        try: got, anchor = G.stock_pages('508', MP); res = (True, anchor)
        except SystemExit: res = (False, None)
        ok(f'firmware {firm or "unknown"}', res, (True, True) if want else (False, None))
        if want:
            ok('kept apart from the 44.07 pages', (G.WS/'508/stock-pages/44.06.44.22/INTERNET_0006SkinLogic.qml').exists() and not (G.WS/'508/stock-pages/INTERNET_0006SkinLogic.qml').exists(), True)
            G.ssh = lambda *a, **k: (_ for _ in ()).throw(AssertionError('went to the NAC again'))
            got, anchor = G.stock_pages('508', MP); ok('second time from this PC', anchor, True)
print(f'{n} checks, {bad} failed')
sys.exit(1 if bad else 0)
