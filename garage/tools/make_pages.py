"""make_pages.py STOCK-FOLDER OUT-FOLDER [CAR [ms [TILE]]]  - makes the two changed pages out of the NAC's own files.

  INTERNET_0006SkinLogic.qml   Applications page: one more tile, "Garage", and the room its pages are shown in. TILE says where:
                               vehicle = last tile of Vehicle Apps (as it comes), connectivity = last tile of Connectivity
  MULTIDRIVE_0017SkinLogic.qml i-Cockpit Amplify: goes on to the car's own massage screen if a Garage tile asked for it

Only lines are added, nothing of Peugeot's is changed or removed. Any other stock file than the one of firmware 44.07.33.32 is (except with by_anchor, for 44.06.44.22)
refused (checksum). The project itself holds no Peugeot file: the pages are made on the PC from the files of the same NAC.
OUT-FOLDER also gets pages.txt, one line per page, for the start script:
"<md5 stock> <md5 changed> <place> <file> <program> <unit>". Only a car with massage seats gets the Amplify page; if nothing is said (massage=None), that is the 508.
"""
import difflib
import hashlib
import sys
from pathlib import Path


def add(text, anchor, new, after=True):
    if text.count(anchor) != 1:
        raise SystemExit(f'anchor not found exactly once, nothing written: {anchor.strip()[:60]!r}')
    return text.replace(anchor, anchor+new if after else new+anchor)


LAST_TILE = {'vehicle': '''                                    onClicked: {
                                        InternetApi.requestVehicleScreen(InternetApiTypes.PanelLaunch_EcoCoaching)
                                    }
                                }
''', 'connectivity': '''                                    onClicked: InternetApi.requestBaiduScreen()
                                }
'''}


# Peugeot shows the tab Vehicle Apps only if the car has something for it (a trip computer, a hybrid drive, eco coaching ...). A 508 diesel had none of
# them, and Garage's tile could not be reached (30 December 2026). With the tile there, the tab shows.
TAB = '                                        InternetApi.features.ecoCoaching.available)\n'


def applications(text, _, tile):
    if tile == 'vehicle' and text.count(TAB) == 1:           # not found: the tile still goes in, as before
        text = add(text, TAB, '                                        || true    // GARAGE: the tab also on a car that has nothing else for it\n')
    text = add(text, LAST_TILE[tile], '''
                                // GARAGE 1 of 2: own tile
                                TwoToneButton {
                                    directSource: "file:///opt/garage/icons/garage"
                                    text: "Garage"
                                    onClicked: garageLoader.active = true
                                }
''')
    return add(text, '''    }

    onTabStateChanged: helper.selectActiveTab()''', '''
        // GARAGE 2 of 2: own pages, loaded on tap, unloaded on close, asleep while another screen is shown
        Loader {
            id: garageLoader
            anchors.fill: parent
            active: false
            source: "file:///opt/garage/qml/Home.qml"
            onStatusChanged: if (status === Loader.Error) {
                active = false
                var note = new XMLHttpRequest(); note.open("PUT", "file:///tmp/garage/broken"); note.send("Home.qml")
            }
        }
        Connections {
            target: garageLoader.item
            ignoreUnknownSignals: true
            onCloseRequested: garageLoader.active = false
        }
        Connections {
            target: screenManager
            ignoreUnknownSignals: true
            onSgnShowing: if (garageLoader.item) garageLoader.item.shown = true
            onSgnHiding: if (garageLoader.item) garageLoader.item.shown = false
        }
''', after=False)


def amplify(text, valid, _):
    return add(text, '    context: "MULTIDRIVE_0017"\n', '''
    // GARAGE: a massage tile leaves a mark ("driver <time>") and opens this page. Only addition.
    QtObject {
        id: garageMassage
        readonly property string mark: "file:///tmp/garage/open-massage"
        readonly property int validFor: %d      // ms; an older mark is ignored
        function look() {
            var request = new XMLHttpRequest()
            request.onreadystatechange = function() {
                if (request.readyState !== XMLHttpRequest.DONE) return
                var word = request.responseText.trim().split(" ")
                if (word.length !== 2) return
                var clear = new XMLHttpRequest(); clear.open("PUT", garageMassage.mark); clear.send("")
                if (Math.abs(Date.now() - Number(word[1])) > garageMassage.validFor) return
                if (word[0] === "driver") MultiDriveApi.showScreen(MultiDriveApiTypes.ScreenIdType_MassageDriver)
                else if (word[0] === "passenger") MultiDriveApi.showScreen(MultiDriveApiTypes.ScreenIdType_MassagePassenger)
            }
            request.open("GET", garageMassage.mark)
            request.send()
        }
    }
    Connections {
        target: screenManager
        ignoreUnknownSignals: true
        onSgnShowing: garageMassage.look()
        onSgnFocusGained: garageMassage.look()
    }
''' % valid)


# MassagePanel.qml, the car's massage screen of either seat. NAC Companion adds this (44.06.44.22); the installer on a PC does not.
MASSAGE_START = '''
    // GARAGE: a massage tile asked to start ("driver <time>" in start-massage): the screen that opens switches that seat on. Only addition.
    QtObject {
        id: garageStart
        readonly property string mark: "file:///tmp/garage/start-massage"
        function look() {
            var request = new XMLHttpRequest()
            request.onreadystatechange = function() {
                if (request.readyState !== XMLHttpRequest.DONE) return
                var word = request.responseText.trim().split(" ")
                if (word.length !== 2 || word[0] !== (root.isDriverSeat ? "driver" : "passenger")) return
                var clear = new XMLHttpRequest(); clear.open("PUT", garageStart.mark); clear.send("")
                if (Math.abs(Date.now() - Number(word[1])) > 10000) return      // an older mark is ignored
                if (root.isDriverSeat) MultiDriveApi.driverMassageEnabled = true
                else MultiDriveApi.passengerMassageEnabled = true
            }
            request.open("GET", garageStart.mark)
            request.send()
        }
        Component.onCompleted: look()
    }
    Connections {
        target: screenManager
        ignoreUnknownSignals: true
        onSgnShowing: garageStart.look()
        onSgnFocusGained: garageStart.look()
    }
'''


PAGES = (('0a06510926c00a3d4c36e57f58a03e47', 'Conn/Internet/qml/InternetHMILib/INTERNET_0006SkinLogic.qml', applications,
          'InternetApplication', 'ovip-sys-conn-internet-app'),
         ('752aea277668048675ca9023b1f49943', 'Vehicle/Multidrive/qml/MULTIDRIVE_0017SkinLogic.qml', amplify,
          'PpsApplication', 'ovip-sys-veh-polysensorial-app'))


def pages_of(car, massage=None):
    return PAGES if (car == '508' if massage is None else massage) else PAGES[:1]


def make(old, car='508', valid=10000, tile='vehicle', massage=None, by_anchor=False):
    """old = {file name: bytes of the NAC's own page}. Returns ({file name: bytes}, text of pages.txt, [what was added]).
    by_anchor: for a firmware whose pages are not known by their checksum (44.06.44.22). Then the page is taken if it has none of Garage's
    lines yet and every place where a line goes is found exactly once (add() stops otherwise); lines are still only added, never removed."""
    made, lines, said = {}, [], []
    tile = tile or 'vehicle'
    if tile not in LAST_TILE:
        raise SystemExit(f'tile={tile}: it can be vehicle or connectivity, nothing written')
    for md5, place, change, program, unit in pages_of(car, massage):
        name = place.rsplit('/', 1)[1]
        if by_anchor:
            if b'GARAGE' in old[name]:
                raise SystemExit(f'{name}: has Garage lines in it already, nothing written')
        elif hashlib.md5(old[name]).hexdigest() != md5:
            raise SystemExit(f'{name}: not the file of firmware 44.07.33.32, nothing written')
        end = '\r\n' if b'\r\n' in old[name] else '\n'
        text = old[name].decode('utf-8').replace('\r\n', '\n')
        new = change(text, valid, tile)
        diff = [x for x in difflib.unified_diff(text.splitlines(), new.splitlines(), lineterm='', n=0) if x[:3] not in ('+++', '---')]
        gone = sum(x[0] == '-' for x in diff)
        if gone:
            raise SystemExit(f'{name}: {gone} lines would be removed, nothing written')
        made[name] = new.replace('\n', end).encode('utf-8')
        lines.append(f'{hashlib.md5(old[name]).hexdigest()} {hashlib.md5(made[name]).hexdigest()} {place} {name} {program} {unit}\n')
        said.append(f"{name}: {sum(x[0] == '+' for x in diff)} lines added, 0 removed")
    return made, ''.join(lines), said


if __name__ == '__main__':
    stock, out = Path(sys.argv[1]), Path(sys.argv[2])
    car, valid, tile = (sys.argv[3:4] or ['508'])[0], int((sys.argv[4:5] or [10000])[0]), (sys.argv[5:6] or ['vehicle'])[0]
    old = {}
    for _, place, *_ in pages_of(car):
        name = place.rsplit('/', 1)[1]
        old[name] = (stock/name if (stock/name).exists() else stock/place).read_bytes()
    made, listing, said = make(old, car, valid, tile)
    out.mkdir(parents=True, exist_ok=True)
    for name, data in made.items():
        (out/name).write_bytes(data)
    (out/'pages.txt').write_bytes(listing.encode('ascii'))
    print('\n'.join(said))
