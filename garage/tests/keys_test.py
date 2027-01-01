"""keys_test.py PROGRAM - tests garage-keys against a made-up bus. No car and no D-Bus needed.
Build it with: zig cc -target x86_64-linux-musl -static -std=gnu11 -o PROGRAM reader/keys.c"""
import os
import socket
import struct
import subprocess
import sys
import tempfile
import threading


def pad(data, to):
    return data + b'\0' * (-len(data) % to)


def string(data, s):
    return pad(data, 4) + struct.pack('<I', len(s)) + s.encode() + b'\0'


def sig(data, s):
    return data + bytes([len(s)]) + s.encode() + b'\0'


def message(kind, fields, body=b'', serial=7):
    head = b''
    for code, type_, value in fields:
        head = pad(head, 8) + bytes([code, 1]) + type_.encode() + b'\0'
        if type_ == 'g':
            head = sig(head, value)
        elif type_ == 'u':
            head = pad(head, 4) + struct.pack('<I', value)
        else:
            head = string(head, value)
    return pad(struct.pack('<cBBBIII', b'l', kind, 0, 1, len(body), serial, len(head)) + head, 8) + body


def signal_(member, kinds, body):
    return message(4, [(1, 'o', '/Public/Broker'), (2, 's', 'org.ovip.uifwk.clientbroker'), (3, 's', member), (8, 'g', kinds)], body)


def command():                                  # "vvv": (s), i, (uas)
    body = string(pad(sig(b'', '(s)'), 8), 'garage')
    body = pad(sig(body, 'i'), 4) + struct.pack('<i', 47)
    body = pad(sig(body, '(uas)'), 8) + struct.pack('<I', 5)
    body = pad(body, 4)
    items = string(string(b'', 'a'), 'b')
    return signal_('sgnInputCmdReceived', 'vvv', body + struct.pack('<I', len(items)) + items)


def serve(server):
    link, _ = server.accept()
    got = b''
    while b'\r\n' not in got:
        got += link.recv(200)
    link.sendall(b'OK 1234\r\n')
    link.recv(4096)
    link.sendall(message(2, [(5, 'u', 1), (8, 'g', 's')], string(b'', ':1.9')))
    link.recv(4096)
    link.sendall(message(2, [(5, 'u', 2)]))
    long_one = string(b'', 'x' * 60000)
    link.sendall(command() + signal_('big', 's', long_one) + signal_('numbers', 'ybnd', struct.pack('<BxxxIhxxxxxxd', 9, 1, -3, 1.5)) + signal_('empty', '', b''))
    link.settimeout(20)
    try:
        while link.recv(4096):                  # stays until the program hangs up
            pass
    except OSError:
        pass


def main():
    folder = tempfile.mkdtemp()
    path = os.path.join(folder, 'bus')
    server = socket.socket(socket.AF_UNIX)
    server.bind(path)
    server.listen(1)
    threading.Thread(target=serve, args=(server,), daemon=True).start()
    run = subprocess.run([sys.argv[1], '-b', path, '2'], capture_output=True, text=True, timeout=30)
    wanted = ('signal interface=org.ovip.uifwk.clientbroker; member=sgnInputCmdReceived\n   ("garage") 47 (5 ["a" "b"])\n'
              'signal interface=org.ovip.uifwk.clientbroker; member=numbers\n   9 true -3 1.5\n'
              'signal interface=org.ovip.uifwk.clientbroker; member=empty\n   \n')
    os.remove(path)
    os.rmdir(folder)
    if run.returncode or run.stdout != wanted:
        print('FAILED:', run.returncode, repr(run.stdout), run.stderr)
        return 1
    bad = [subprocess.run([sys.argv[1], x], capture_output=True).returncode for x in ('0', '31')]
    if bad != [2, 2]:
        print('FAILED: seconds', bad)
        return 1
    print('keys: ALL PASSED')
    return 0


sys.exit(main())
