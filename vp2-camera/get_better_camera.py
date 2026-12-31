"""get_better_camera.py - completes mod 28 on your PC. Run it once, before you copy the folder 28_VP2_Camera to the NAC.

The picture itself is the work of smeukinou: three libraries and five camera pages of better_camera (one page twice: 44.06.44.22 has its own). They have no licence, so they are not
part of this repository. This script downloads the author's own installer from the author's repository, always the same version, takes the
nine files out of it and compares every file of the mod with its checksum. It runs nothing of what it downloads.

  python get_better_camera.py                 downloads and completes the mod
  python get_better_camera.py FILE            the same with an installer you have downloaded yourself (02_apply_better_camera.sh)
"""
import base64
import gzip
import hashlib
import re
import sys
import urllib.request
import zlib
from pathlib import Path

VERSION = '490222aad548278686f7fe1e206a58092f2424c3'                 # 29 December 2026
URL = f'https://raw.githubusercontent.com/smeukinou/AugmentedNacWave4/{VERSION}/better_camera/scripts/02_apply_better_camera.sh'
PAYLOAD = Path(__file__).resolve().parent/'28_VP2_Camera/payload'
NAMES = {'EOF_BC': 'libs/libbetter_camera.so', 'EOF_HMI': 'libs/libbetter_camera_hmi.so', 'EOF_DRIVE': 'libs/libbetter_camera_drive.so', 'EOF_QML': 'pages/DRIVE_0158SkinLogic.qml',
         'EOF_QML_4406': 'pages-44.06.44.22/DRIVE_0158SkinLogic.qml'}


def main():
    if sys.argv[1:]:
        raw = Path(sys.argv[1]).read_bytes()
    else:
        print('Downloading', URL)
        with urllib.request.urlopen(URL, timeout=60) as answer:
            raw = answer.read()
    found = {}
    try:
        text = raw.decode('utf-8').replace('\r\n', '\n')
        for mark, body in re.findall(r"<<'(EOF_\w+)' \| gunzip > \"[^\"]+\"\n(.*?)\n\1\n", text, re.S):
            if mark in NAMES:
                found[NAMES[mark]] = gzip.decompress(base64.b64decode(body))
        for name, _, body in re.findall(r"deploy_pa_qml \"([^\"]+)\" \"\$\w+\" <<'(\w+)'\n(.*?)\n\2\n", text, re.S):
            found['pages/'+name] = gzip.decompress(base64.b64decode(body))
    except (ValueError, OSError, EOFError, zlib.error):
        sys.exit('STOP. The download is damaged. Nothing was written. Try again.')

    sums = dict(reversed(line.split(None, 1)) for line in (PAYLOAD/'payload.md5').read_text(encoding='ascii').splitlines())
    wanted = [name for name in sums if name.startswith(('libs/', 'pages')) and '/' in name]
    wrong = [n for n in wanted if n not in found or hashlib.md5(found[n]).hexdigest() != sums[n]]
    if wrong:
        sys.exit(f'STOP. Missing, or not the version this mod was tested with: {", ".join(wrong)}. Nothing was written.')
    for name in wanted:
        (PAYLOAD/name).parent.mkdir(exist_ok=True)
        (PAYLOAD/name).write_bytes(found[name])

    bad = [n for n, s in sums.items() if not (PAYLOAD/n).is_file() or hashlib.md5((PAYLOAD/n).read_bytes()).hexdigest() != s]
    if bad:
        sys.exit(f'STOP. Not as built: {", ".join(bad)}. Download this repository again. If Git changed the line ends: git config core.autocrlf false')
    print(f'Complete: {len(wanted)} files of better_camera, and all {len(sums)} checksums are right. Now copy the folder 28_VP2_Camera to the NAC.')


main()
