"""macOS installer connection checks without a display, network or car."""
import sys
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'tools'))
with patch.dict(sys.modules, {'tkinter': Mock()}):  # no Tk installation needed for networking tests
    import window


@unittest.skipUnless(sys.platform == 'darwin', 'macOS')
class MacWifiTest(unittest.TestCase):
    @patch.object(window, 'quiet', return_value=(0, 'lo0:\n\tinet 127.0.0.1\nen0:\n\tinet6 ::1\n\tinet 192.168.4.7 netmask 0xffffff00'))
    def test_wifi_without_dns_or_default_route(self, quiet):
        with patch.object(window.socket, 'getaddrinfo', side_effect=AssertionError), \
             patch.object(window.socket, 'socket', side_effect=OSError):
            self.assertEqual(window.networks(), (['127.0.0.1', '192.168.4.7'], ['192.168.4.7']))
        quiet.assert_called_once_with('/sbin/ifconfig', '-a')

    @patch.object(window, 'quiet')
    def test_subnet_masks(self, quiet):
        quiet.return_value = (0, """
    inet 172.31.254.2 netmask 0xffffff00 broadcast 172.31.254.255
    inet 10.18.108.5 netmask 0xfffffc00
    inet 172.20.10.11 netmask 255.255.255.240
    inet 10.0.0.1 netmask 0xff00ff00
    inet6 ::1 prefixlen 128
""")
        bits = window.sizes()
        quiet.assert_called_once_with('/sbin/ifconfig', '-a')
        self.assertEqual(bits, {'172.31.254.2': 24, '10.18.108.5': 22, '172.20.10.11': 28})
        near, far = window.rounds(list(bits), ['10.18.108.5'], bits)
        self.assertNotIn('10.18.108.5', near)
        self.assertIn('10.18.110.7', far)

    @patch.object(window, 'quiet', return_value=(1, ''))
    def test_missing_masks(self, quiet):
        self.assertEqual(window.sizes(), {})

    @patch.object(window.subprocess, 'run')
    def test_wifi_probe_does_not_write_known_hosts(self, run):
        run.return_value.stdout = b'garage-connected\nBUILD_ID=NAC_SOC_SYS_44.07.33.32\n'
        self.assertEqual(window.ask_nac('', '192.0.2.2'), 'nac')
        self.assertIn('UserKnownHostsFile=/dev/null', run.call_args.args[0])


if __name__ == '__main__':
    unittest.main()
