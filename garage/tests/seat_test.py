"""seat_test.py PROGRAM - Linux only (WSL will do; needs dbus-daemon and python3-gi): garage-seat, built for this PC, on a real message bus with the NAC's rules and a
stand-in for the NAC's screen manager, which keeps its book of programs the way libHMIMasterLib.so does.
Build it with: zig cc -target x86_64-linux-musl -static -std=gnu11 -o PROGRAM reader/seat.c"""
import os
import re
import signal
import subprocess
import sys
import tempfile
import threading
import time

from gi.repository import Gio, GLib

RULES = '''<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig><type>system</type><auth>EXTERNAL</auth><listen>unix:path=%s</listen>
<policy context="default"><allow user="*"/><deny own="*"/><deny send_type="method_call"/><allow send_type="signal"/><allow send_requested_reply="true" send_type="method_return"/>
<allow send_requested_reply="true" send_type="error"/><allow receive_type="method_call"/><allow receive_type="method_return"/><allow receive_type="error"/><allow receive_type="signal"/>
<allow send_destination="org.freedesktop.DBus"/><allow send_destination="org.ovip.uifwk"/><allow receive_sender="org.ovip.uifwk"/><allow own="org.ovip.uifwk"/></policy></busconfig>'''
WAYS = {'allocateBroker': 'v', 'sltStartSession': 'vssb', 'sltForceInputNotification': 'vi', 'sltStopSession': 'v', 'deallocateBroker': 'v'}
XML = '<node><interface name="org.ovip.uifwk.clientbroker">'+''.join(f'<method name="{n}">'+''.join(f'<arg type="{k}" direction="in"/>' for k in kinds)+'<annotation name="org.freedesktop.DBus.Method.NoReply" value="true"/></method>'
                                                                    for n, kinds in WAYS.items())+'</interface></node>'
BUTTONS = {76293: 47, 76549: 48}                                 # the number that is sent: the command that comes of it. The numbers were worked out by hand from the firmware
EVERYBODY = '*'


class Screens:
    """who is registered (name: state, name it would be taken away under, address), and whose buttons there are"""
    def __init__(self, address):
        self.book, self.buttons, self.said, self.wrong, self.takes, self.others = {}, {'PPS-1-0'}, [], [], True, False
        self.c = Gio.DBusConnection.new_for_address_sync(address, Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION, None, None)
        self.c.register_object('/Public/Broker', Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0], self.called, None, None)
        self.c.signal_subscribe('org.freedesktop.DBus', 'org.freedesktop.DBus', 'NameOwnerChanged', None, None, 0, self.gone)
        self.name(True)

    def name(self, on):
        self.c.call_sync('org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus', *(('RequestName', GLib.Variant('(su)', ('org.ovip.uifwk', 0))) if on else
                         ('ReleaseName', GLib.Variant('(s)', ('org.ovip.uifwk',)))), None, 0, 5000, None)

    def of(self, who):
        return self.book.setdefault(who, [0, EVERYBODY, ''])      # as QMap[] does it: who is not there is written down, under the name for everybody

    def stop(self, who):
        state, own, _ = self.of(who)
        if state:
            self.buttons = set() if own == EVERYBODY else self.buttons-{own}
            self.book[who][0] = 0

    def gone(self, c, sender, path, iface, what, args, *_):
        name, old, new = args.unpack()
        for who in [w for w, x in self.book.items() if x[2] == name and not new]:
            self.stop(who)
            del self.book[who]
            self.said.append(('gone', who))

    def called(self, c, sender, path, iface, what, args, call, *_):
        first = args.get_child_value(0).get_variant()
        if first.get_type_string() != '(s)' or args.get_type_string() != f'({WAYS[what]})':
            self.wrong.append((what, args.print_(True)))
            return
        who, rest = first.unpack()[0], args.unpack()[1:]
        self.said.append((what, who, *rest))
        if what == 'allocateBroker':
            self.book.setdefault(who, [0, who, ''])
        elif what == 'sltStartSession' and not self.of(who)[0]:
            self.book[who][0], self.book[who][2] = 1, rest[1]
            if rest[1] != sender or rest[2]:
                self.wrong.append((what, rest, sender))
        elif what == 'sltForceInputNotification' and self.of(who)[0] in (1, 2) and rest[0] in BUTTONS:
            if self.others:
                self.tell(99)
            if self.takes and 'PPS-1-0' in self.buttons:
                self.tell(BUTTONS[rest[0]])
        elif what == 'sltStopSession':
            self.stop(who)
        elif what == 'deallocateBroker':
            self.book.pop(who, None)

    def tell(self, command):
        v = GLib.Variant
        self.c.emit_signal(None, '/Public/Broker', 'org.ovip.uifwk.clientbroker', 'sgnInputCmdReceived',
                           v('(vvv)', (v('(s)', ('PPS-1-0',)), v('(iiu)', (command, 0, 5078)), v('(ubu)', (5, False, 1)))))


bad = []


def check(what, *pairs):
    for is_, should in pairs:
        if is_ != should:
            bad.append(what)
            print(f'FAILED: {what}\n   is     {is_}\n   should {should}')


def run(*words):
    return (r := subprocess.run([sys.argv[1], '-b', at, *words], capture_output=True, text=True, timeout=30)).returncode, r.stdout.strip()


with tempfile.TemporaryDirectory() as d:
    at = d+'/bus'
    check('no bus', (run('driver'), (3, '')))
    check('not a seat', (run('back'), (2, '')), (run(), (2, '')), (run('driver', 'passenger'), (2, '')))
    open(d+'/rules', 'w').write(RULES % at)
    daemon = subprocess.Popen(['dbus-daemon', '--config-file='+d+'/rules', '--nofork'])
    try:
        for _ in range(100):
            if os.path.exists(at):
                break
            time.sleep(.05)
        s = Screens('unix:path='+at)
        threading.Thread(target=GLib.MainLoop().run, daemon=True).start()
        before = set(s.buttons)
        for seat, number in (('driver', 76293), ('passenger', 76549)):
            s.said.clear()
            check(f'the {seat}: passed on', (run(seat), (0, 'passed on')))
            time.sleep(.3)
            who = s.said[0][1] if s.said else ''
            check(f'the {seat}: in this order, always under the same name', ([(x[0], x[1] == who) for x in s.said], [(x, True) for x in WAYS]), (bool(re.fullmatch(r'garage-\d+-0', who)), True),
                  (s.said[2][2:], (number,)), (s.said[1][2], 'garage'))
            check(f'the {seat}: nobody else lost a button, nothing is left', (s.buttons, before), (s.book, {}))
        s.others = True
        check('a signal with another command before it', (run('driver'), (0, 'passed on')))
        s.takes = False
        t = time.time()
        check('nobody takes it, another command is no answer', (run('driver'), (1, 'nobody took it')), (time.time()-t < 6, True))
        time.sleep(.3)
        check('nothing is left then, too', (s.buttons, before), (s.book, {}))
        s.others = False
        s.said.clear()
        p = subprocess.Popen([sys.argv[1], '-b', at, 'driver'])
        time.sleep(1)
        check('it is registered while it waits', (len(s.book), 1))
        p.send_signal(signal.SIGKILL)
        p.wait()
        time.sleep(.5)
        check('ended in the middle: the screen manager clears up, nobody else lost a button', (s.buttons, before), (s.book, {}), (s.said[-1][0], 'gone'))
        s.said.clear()
        s.name(False)
        check('no screen manager: nothing is sent', (run('driver'), (3, '')), (s.said, []))
        s.name(True)
        check('all messages had the right shape', (s.wrong, []))
        s.of('x')[0] = 1                                          # the stand-in itself: does it notice what must never happen?
        s.stop('x')
        check('the stand-in: without allocateBroker everybody loses the buttons', (s.buttons, set()))
    finally:
        daemon.terminate()
        daemon.wait()
print('seat: ALL PASSED' if not bad else f'seat: {len(bad)} FAILED')
sys.exit(bool(bad))
