# Step 1 results

Measured on Brandon's PC on 2026-12-21. "Done when" is the list in the [step 1 design](../superpowers/specs/2026-12-21-step-1-sail-design.md).

| Done when | Result |
|-|-|
| 1. A friend in another home joins and plays, for free | **Not tested yet.** Needs two people: [connecting.md](../connecting.md) |
| 2. Both sail to the other island while walking, jumping and climbing on deck | **Not tested yet.** Needs the same two people |
| 3. Smooth on deck with 100 ms added delay and 2% packet loss | Passed, with robots |
| 4. Ten players for 10 minutes, host at 60 fps or better | **Not proven yet on the real islands.** Passed on the flat test ground; see below |
| 5. Two groups at different islands at once | Passed for 60 s, with robots: one on each island while the rest sail |
| 6. 1,000 voyages in about a minute | Passed: 1,000 of 1,000 arrive, in 19 s |

## Ten players

`python tools/robots.py --players 10 --seconds 600 --window`: one host and nine others on one PC, with 100 ms of delay each way and 2% of messages lost. The host draws at 2560 x 1440 without vsync.

| | Limit | Flat test ground | Real islands and ocean |
|-|-|-|-|
| Worst drift standing still on deck | 2 cm | 0.00 cm | 0.00 cm |
| Fastest a 4 m/s walker appears to move | 8 m/s | 6.9 m/s | 6.3 m/s |
| Host frame rate, average | 60 fps | 144 fps | 144 fps |
| 99% of the host's frames take under | 25 ms | 7.0 ms | 6.9 ms |
| Disconnects | 0 | 0 | 0, but one robot never joined |

On the real islands, nine players stayed connected for the full 10 minutes and the tenth never got in. The delay relay used by the test
stopped listening when that robot started before the host was ready. That is fixed (`tools/test_lag_proxy.py`), but the 10-minute run hasn't
been repeated since. A 60 s run on the islands with all ten passed. Both came before items were added to the game.

A walker can briefly look faster than they walk, because a wrong guess after lost messages is put right at up to 3 m/s extra.

## Voyages

`python tools/simulate.py voyage --runs 1000`, seeds 1 to 1000, each a different world.

| | Normal | `--set ship.max_speed=5` |
|-|-|-|
| Arrived | 1,000 | 1,000 |
| Ran aground | 0 | 0 |
| Median time | 36.4 s | 62.5 s |
| 5% to 95% | 34.6 to 38.3 s | 58.7 to 66.2 s |

The dock always faces island two, so the way there is open water. Steering around land is covered by `test_helmsman.gd` instead.

## Still needs a person

- Does walking on a moving deck feel good?
- Do the sounds fit, and are they a good loudness?
