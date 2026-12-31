"""coding_test.py PROGRAM - Linux only (WSL will do): garage-coding, built for this PC, asks a stand-in for the service that keeps the NAC's secure store.
Build it with: zig cc -target x86_64-linux-musl -static -std=gnu11 -o PROGRAM reader/coding.c"""
import ctypes
import fcntl
import os
import struct
import subprocess
import sys
import threading
import time

LOCK, READ, REPLY = b'/ssw_pccl_secured_sync_obj', b'/ssw_pccl_secured_read', b'/ssw_pccl_secured_reply'
OTHERS = b'/ssw_pccl_secured_update', b'/ssw_pccl_secured_ctrl'          # there on the NAC too: nothing may ever arrive in them
VALUES = {0xca81: b'\x01', 0xe581: b'\x00', 0x1234: b'\x12\x34', 0x0011: b'SECRETVIN12345678', 0x0012: b'abc'}
c = ctypes.CDLL(None, use_errno=True)
c.mq_receive.restype = ctypes.c_ssize_t


class Attr(ctypes.Structure):
    _fields_ = [(x, ctypes.c_long) for x in ('flags', 'maxmsg', 'msgsize', 'curmsgs')]+[('pad', ctypes.c_long*4)]


def queue(name, size=8192):
    c.mq_unlink(name)
    q = c.mq_open(name, os.O_RDWR | os.O_CREAT | os.O_EXCL, 0o600, ctypes.byref(Attr(0, 4, size)))
    assert q >= 0, (name, os.strerror(ctypes.get_errno()))
    return q


def waiting(q):
    a = Attr()
    c.mq_getattr(q, ctypes.byref(a))
    return a.curmsgs


asked, unlocked, silent = [], [], set()


def serve():
    b = ctypes.create_string_buffer(8192)
    while (n := c.mq_receive(read, b, 8192, None)) >= 0:
        assert n == 20, n
        what, number, key, none, unused, size = struct.unpack('<IIHHII', b.raw[:20])
        assert (what, none, unused, size) == (3, 0, 0, 0)
        asked.append(key)
        try:
            fcntl.flock(look, fcntl.LOCK_EX | fcntl.LOCK_NB)      # the one who asks must hold the lock
            unlocked.append(key)
            fcntl.flock(look, fcntl.LOCK_UN)
        except BlockingIOError:
            pass
        if key in silent:
            continue
        result = len(VALUES[key]) if key in VALUES else -12 if key == 0x0bad else -7
        data = VALUES.get(key, b'')
        if key == 0xca81:                                         # an answer to somebody else first
            c.mq_send(reply, struct.pack('<IIiI', 3, number+99, 1, 1)+b'\x77', 17, 0)
        m = struct.pack('<IIiI', 3, number, result, len(data))+data
        c.mq_send(reply, m, len(m), 0)


def run(*ids, wait=60):
    return subprocess.run([sys.argv[1], *ids], capture_output=True, text=True, timeout=wait)


bad = []


def check(what, good):
    if not good:
        bad.append(what)
        print('FAILED:', what)


for q in (LOCK, READ, REPLY, *OTHERS):
    c.mq_unlink(q)
none = run('ca81')
check('no store there', none.returncode == 3 and not none.stdout)
lock, read, reply, *others = [queue(q) for q in (LOCK, READ, REPLY, *OTHERS)]
look = c.mq_open(LOCK, os.O_RDONLY)
threading.Thread(target=serve, daemon=True).start()
try:
    c.mq_send(reply, b'left behind by another program', 30, 0)
    r = run('ca81', 'e581', '1234', '0011', '0012', '7777', '0bad')
    check('the answers', (r.returncode, r.stdout) == (0, 'ca81 01\ne581 00\n1234 1234\n0011 long\n0012 long\n7777 -\n0bad ?\nend 7\n'))
    check('a long value is not said', 'SECRET' not in r.stdout+r.stderr and b'SECRET'.hex() not in r.stdout+r.stderr)
    check('asked once each, under the lock', asked == [0xca81, 0xe581, 0x1234, 0x0011, 0x0012, 0x7777, 0x0bad] and not unlocked)
    check('nothing is left behind', not waiting(reply) and not waiting(read))
    n = len(asked)
    check('only an ID', all(run(*x).returncode == 2 for x in ([], ['0x0100ca81'], ['CA81'], ['ca8'], ['ca81', '-1'])) and len(asked) == n)
    fcntl.flock(lock, fcntl.LOCK_EX)                              # another program of the NAC is asking: this one waits for it
    p = subprocess.Popen([sys.argv[1], 'e581'], stdout=subprocess.PIPE, text=True)
    time.sleep(1)
    check('it waits for the lock', p.poll() is None and len(asked) == n)
    fcntl.flock(lock, fcntl.LOCK_UN)
    check('and then asks', p.communicate(timeout=20)[0] == 'e581 00\nend 1\n')
    silent.add(0x5555)
    p = subprocess.Popen([sys.argv[1], 'e581', '5555', 'ca81'], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    time.sleep(1)
    p.terminate()                                                 # stopped in the middle of a question: it waits for the answer before it ends
    time.sleep(.5)
    check('not ended between question and answer', p.poll() is None)
    t = time.time()
    p.communicate(timeout=40)
    check('no answer: it gives up', p.returncode != 0 and time.time()-t < 20 and asked[-1] == 0x5555)
    fcntl.flock(look, fcntl.LOCK_EX | fcntl.LOCK_NB)              # raises if the lock was kept
    fcntl.flock(look, fcntl.LOCK_UN)
    r = run('5555', 'ca81')
    check('no answer: said, and nothing more is asked', r.returncode == 1 and 'no answer to 5555' in r.stderr and 'end' not in r.stdout and asked[-1] == 0x5555)
    check('nothing was written or controlled', not any(waiting(q) for q in others))
finally:
    for q in (LOCK, READ, REPLY, *OTHERS):
        c.mq_unlink(q)
print('coding: ALL PASSED' if not bad else f'coding: {len(bad)} FAILED\n{r}\n{[hex(x) for x in asked]}')
sys.exit(bool(bad))
