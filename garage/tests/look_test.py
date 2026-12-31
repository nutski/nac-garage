"""look_test.py PROGRAM - Linux only (WSL will do): garage-look, built for this PC, asks a stand-in for the NAC's message bus and its sensor service.
Build it with: zig cc -target x86_64-linux-musl -static -std=gnu11 -o PROGRAM reader/look.c"""
import os
import socket
import struct
import subprocess
import sys
import tempfile
import threading

VALUES = {0: (1, b'\0'), 1: (1, b'\x05'), 2: (0, b''), 4: (2, b'\xff\xff'), 5: (1, b'\x01\x02\x03')}       # number: (state, bytes). 3 is not known; 6: no entry at all
asked = []


def text(b, s, kind):
    b += bytes(-len(b) % 4)+struct.pack('<I', len(s))+s.encode()+b'\0' if kind != 'g' else bytes([len(s)])+s.encode()+b'\0'
    return b


def reply(serial, kinds, body):
    f = b''
    for code, kind, v in ((5, 'u', serial), (8, 'g', kinds)):
        f += bytes(-len(f) % 8)+bytes([code])+bytes([1])+kind.encode()+b'\0'
        f = f+bytes(-len(f) % 4)+struct.pack('<I', v) if kind == 'u' else text(f, v, kind)
    head = struct.pack('<4BII', 108, 2, 0, 1, len(body), 77)+struct.pack('<I', len(f))+f
    return head+bytes(-len(head) % 8)+body


def refusal(serial):
    f = bytes([5, 1])+b'u\0'+struct.pack('<I', serial)
    f += bytes([4, 1])+b's\0'
    f = text(f, 'x.y', 's')
    head = struct.pack('<4BII', 108, 3, 0, 1, 0, 78)+struct.pack('<I', len(f))+f
    return head+bytes(-len(head) % 8)


def serve(at, answers):
    s = socket.socket(socket.AF_UNIX)
    s.bind(at)
    s.listen()

    def go():
        c, _ = s.accept()
        r = c.makefile('rb')
        assert r.read(1) == b'\0' and r.readline().startswith(b'AUTH EXTERNAL')
        c.sendall(b'OK 1234\r\n')
        assert r.readline() == b'BEGIN\r\n'
        while len(head := r.read(16)) == 16:
            size, serial, fields = struct.unpack('<4xIII', head)
            rest = r.read(fields+(-fields % 8)+size)
            c.sendall(answers(serial, rest[:fields], rest[len(rest)-size:] if size else b''))
    threading.Thread(target=go, daemon=True).start()


def bus(serial, fields, body):
    return reply(serial, 's', text(b'', ':1.9' if b'Hello' in fields else 'unix:path='+own, 's'))


def sensors(serial, fields, body):
    assert b'getSignals' in fields and b'ai\0' in fields
    n = struct.unpack('<II', body)[1]
    asked.append(n)
    if n == 6:
        return reply(serial, 'a(iiay)', struct.pack('<II', 0, 0))
    if n not in VALUES:
        return refusal(serial)
    state, data = VALUES[n]
    entry = struct.pack('<iiI', n, state, len(data))+data
    return reply(serial, 'a(iiay)', struct.pack('<II', len(entry), 0)+entry)


with tempfile.TemporaryDirectory() as d:
    own = d+'/own'
    serve(d+'/bus', bus)
    serve(own, sensors)
    done = subprocess.run([sys.argv[1], '-b', d+'/bus', '0-2', '3', '4-6'], capture_output=True, text=True, timeout=20)
    want = '0 0 1\n1 5 1\n2 0 0\n3 ?\n4 65535 2\n5 66051 1\n6 -\nend 7\n'
    none = subprocess.run([sys.argv[1], '-b', d+'/nobody', '1'], capture_output=True, text=True, timeout=20)
    good = (done.stdout, done.returncode, asked, none.returncode, none.stdout) == (want, 0, list(range(7)), 1, '')
    print('look: ALL PASSED' if good else f'look: FAILED\n{done}\n{none}\n{asked}')
    sys.exit(not good)
