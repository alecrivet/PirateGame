"""Tests for the relay that adds delay and loss between players and the host."""
import pathlib
import socket
import subprocess
import sys
import time
import unittest

RELAY = 27966
HOST = 27965


def udp():
    ends = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    ends.settimeout(1)
    return ends


class LagProxyTest(unittest.TestCase):
    def setUp(self):
        script = pathlib.Path(__file__).with_name("lag_proxy.py")
        self.relay = subprocess.Popen([sys.executable, str(script), "--listen", str(RELAY), "--to", f"127.0.0.1:{HOST}",
                                       "--delay-ms", "10", "--loss", "0"], stdout=subprocess.PIPE)
        self.addCleanup(self.relay.stdout.close)
        self.addCleanup(self.relay.wait)
        self.addCleanup(self.relay.kill)
        self.relay.stdout.readline()  # It says when it's listening.
        self.player = udp()
        self.addCleanup(self.player.close)

    def start_host(self):
        self.host = udp()
        self.addCleanup(self.host.close)
        self.host.bind(("127.0.0.1", HOST))

    def ask(self):
        self.player.sendto(b"hello", ("127.0.0.1", RELAY))
        message, sender = self.host.recvfrom(99)
        self.host.sendto(b"welcome", sender)
        return message, self.player.recvfrom(99)[0]

    def test_carries_messages_both_ways(self):
        self.start_host()
        self.assertEqual(self.ask(), (b"hello", b"welcome"))

    def test_a_player_who_starts_before_the_host_still_gets_through(self):
        self.player.sendto(b"too early", ("127.0.0.1", RELAY))
        time.sleep(0.3)
        self.start_host()
        self.assertEqual(self.ask(), (b"hello", b"welcome"))


if __name__ == "__main__":
    unittest.main()
