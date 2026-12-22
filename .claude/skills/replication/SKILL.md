---
name: replication
description: Multiplayer state, RPCs, packets and late joining. Use when anything must look the same on every PC, when adding an rpc or a field to StateCodec, or when debugging something that differs between host and client.
---

# Replication

The host decides everything except each player's own movement. First choose what kind of thing it is:

| It | Then |
|-|-|
| Can be worked out from the seed and shared time | Don't send it |
| Changes constantly | Unreliable, 20 times a second, blended |
| Changes sometimes and must be right | Reliable on change, **and in full to anyone who joins or comes near** |
| Happens once and leaves nothing behind | Event |
| Is a player asking | Request to the host, which checks it |

- Anything on a ship is sent relative to that ship.
- Draw with `clock.render_time()`, never the PC's clock.
- Who can join is worked out by `Protocol` from rpcs, packed state, content names, world shape and engine. Changed what something means but none of its shape? Raise `Protocol.REVISION`.
- Keep packets under 1,200 bytes.

## Prove it

Test it with someone joining **afterward**, and with delay and loss: `python tools/robots.py --players 4 --seconds 20`.

Read more only if you need it: [current design, sizes and limits](../../../docs/design/architecture.md#replication).
