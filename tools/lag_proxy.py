"""Relay UDP between players and the host while adding delay and dropping packets.

    python tools/lag_proxy.py --listen 27778 --to 127.0.0.1:27777 --delay-ms 100 --loss 0.02

The delay is added in each direction, so 100 means 200 ms extra for a round trip.
"""
import argparse
import asyncio
import random


class Upstream(asyncio.DatagramProtocol):
    """Carries one player's traffic to the host and back."""

    def __init__(self, proxy, player):
        self.proxy, self.player, self.waiting, self.transport = proxy, player, [], None

    def connection_made(self, transport):
        self.transport = transport
        for data in self.waiting:
            transport.sendto(data)

    def send(self, data):
        self.transport.sendto(data) if self.transport else self.waiting.append(data)

    def datagram_received(self, data, _):
        self.proxy.later(lambda: self.proxy.transport.sendto(data, self.player))

    def error_received(self, _):
        pass


class Proxy(asyncio.DatagramProtocol):
    def __init__(self, target, delay, loss, seed):
        self.target, self.delay, self.loss = target, delay, loss
        self.random = random.Random(seed)
        self.players = {}

    def connection_made(self, transport):
        self.transport = transport

    def later(self, action):
        if self.random.random() >= self.loss:
            asyncio.get_running_loop().call_later(self.delay, action)

    def datagram_received(self, data, player):
        if player not in self.players:
            upstream = self.players[player] = Upstream(self, player)
            asyncio.ensure_future(asyncio.get_running_loop().create_datagram_endpoint(
                lambda: upstream, remote_addr=self.target))
        self.later(lambda: self.players[player].send(data))

    def error_received(self, _):
        pass


async def serve(listen, target, delay_ms, loss, seed=1):
    await asyncio.get_running_loop().create_datagram_endpoint(
        lambda: Proxy(target, delay_ms / 1000, loss, seed), local_addr=("127.0.0.1", listen))
    print(f"Relaying 127.0.0.1:{listen} to {target[0]}:{target[1]}", flush=True)
    await asyncio.Event().wait()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("--listen", type=int, default=27778)
    parser.add_argument("--to", default="127.0.0.1:27777")
    parser.add_argument("--delay-ms", type=float, default=100)
    parser.add_argument("--loss", type=float, default=0.02)
    args = parser.parse_args()
    address, port = args.to.rsplit(":", 1)
    try:
        # Not asyncio.run: on Windows its sockets stop receiving for good after one message to a host that
        # isn't listening yet.
        asyncio.SelectorEventLoop().run_until_complete(
            serve(args.listen, (address, int(port)), args.delay_ms, args.loss))
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
