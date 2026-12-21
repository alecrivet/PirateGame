# Step 1: Sail

Status: approved 2026-12-21
Date: 2026-12-21
Parent: [Overall Design](2026-12-21-overall-game-design.md)

Items marked **(call)** are Claude's decisions, not Brandon's.

## Intent

Prove the riskiest part first: several people walking around on a moving ship, over the real internet, without it feeling bad. Everything later depends on this.

## Done when

1. Brandon hosts, and a friend in another home joins and plays, at no cost.
2. Both sail from one island to another about 400 m away while walking, jumping and climbing on deck.
3. With 100 ms of added delay and 2% packet loss, a player standing still on deck stays still relative to the deck on every screen, and walkers move smoothly.
4. Ten players (one host, nine automated) stay connected for 10 minutes with the host at 60 fps or better on Brandon's PC.
5. Two groups can be at different islands at the same time, and both work normally.
6. One command simulates 1,000 voyages across different worlds in about a minute, and reports any ship that gets stuck or never arrives.

## Included

- Main menu: name, host, join, quit.
- Third-person blocky pirate: walk, run, jump, swim, climb a ladder. Each player gets a different color, and names show above heads.
- One sloop: steer, raise and lower the sail, drop and lift the anchor.
- Ocean with gentle waves that the ship rides.
- Two islands generated from a seed, with sand, grass, rock, palm trees and a dock at the first.
- Day and night cycle, shared by everyone.
- Join and leave at any time.

## Not included

Combat, health, items, crafting, building, terraforming tools, saves, enemies, wind, more ships, or sound beyond waves and sail.

## Approaches for walking on a moving ship

| Approach | Trade-off |
|-|-|
| Let the physics engine carry players on the moving deck | Least code, but each PC sees the ship in a slightly different place, which causes jitter |
| Attach players to the ship and correct their positions | Moderate code, but collisions against a tilting, moving hull stay unreliable |
| **Private still copy of the ship for movement (picked)** | More setup, and boarding needs care, but the deck never moves under the player |

This choice is a **(call)**. It directly targets the main anti-goal.

## How it works

### Walking on deck

- Each ship has an invisible, motionless copy of its collision shape, parked far below the world where nothing else can touch it.
- A player aboard moves inside that still copy. The game then draws them at the matching spot on the real ship.
- The network sends "on ship 3, at this spot on the deck", so the delay in the ship's position never affects where someone stands on it.
- The camera follows the ship's heading, and only part of its rocking, to limit motion sickness.

### Getting on and off

- Landing on the deck or grabbing the ladder makes a player "aboard" and switches them to ship-relative movement.
- Landing on a dock or land, entering the water, or moving well clear of the ship switches them back. A jump on deck doesn't count as leaving.
- Near a dock or shore, the game checks for both deck and land under the player, so nobody falls through a dock beside the ship.
- Switching keeps the player's visible position and speed. Jumping off a moving ship carries its momentum.
- Swimmers get back on with a ladder at the stern.
- Boarding from the dock works by stepping or jumping across.

### Ships

- The host runs each ship: heading, speed, sail, anchor, wave motion and collisions with land.
- Ships follow simple sailing rules rather than full physics **(call)**. Speed and turning ease toward targets, and height and tilt come from sampling the waves at several hull points.
- Running aground stops the ship. It can back off slowly, so it can't get stuck for good.
- One player at a time holds the wheel. If they leave or disconnect, it's released and the rudder centers.
- The host sends ship positions 20 times a second. Other PCs draw ships about 100 ms in the past so motion is smooth.
- If everyone falls off, the ship lowers its sail and stops after 30 seconds.
- The pause menu can return you to the starting dock. At the dock, a bell calls the sloop back if nobody is aboard, so nobody gets stranded.

### Ocean

- Wave height is a formula using position and shared game time. The graphics and the ship code use the same formula and settings.
- The host's clock is the reference, and other PCs adjust to it gradually.
- The water is drawn with a stepped, blocky look.

### Islands and terrain

- The world is split into 32 x 32 m chunks of 1 m columns. Each column has a whole-block height and a surface material.
- Chunks are built in the background around each player.
- The host also keeps terrain collision loaded around every player and every ship, wherever they are.
- Terrain can already accept a list of changed columns on top of the generated ones. Step 2 adds the tools that use it.

### Players

- Each PC controls its own player and sends position, facing and animation state 20 times a second.
- Others see remote players about 100 ms in the past, smoothed. When someone boards or leaves a ship, their recent positions are converted too, so they don't appear to jump.

### Connecting

The first task of this step is a short trial, because this decides how friends join:

1. Try Steam with its public test app ID (480), using a direct invite or host ID instead of the lobby list, which some developers report as unreliable.
2. If that fails, join by address over a free private network such as Tailscale, or an opened router port.

Joining by address is built either way, for testing on one PC. If the versions of the game differ, joining is refused with a clear message.

### When things go wrong

| Situation | What happens |
|-|-|
| Can't reach the host | Message with the reason, back to the menu |
| Host quits or drops | Everyone returns to the menu with a message |
| A player drops | Their character disappears, and any wheel they held is released |
| A player falls through the world | They are put back on their ship or the dock |
| Joining mid-voyage | They receive the current time, ships and players, then choose to start at the dock or aboard the sloop |

## Project layout

```
game/              Godot project
  net/             connecting, clock, smoothing
  world/           terrain, islands, ocean, day and night
  ships/           ship rules, deck space, wheel, sail, anchor
  player/          movement, camera, animation
  ui/              menus, on-screen prompts
  tests/           automated tests and robot players
art/               Python model generators and preview images
docs/              designs and plans
```

## Simulating voyages

Step 1 has no damage or gear to balance, but it sets up the simulator that later steps use for that. Its first job is sailing: an automatic helmsman takes the sloop from the dock to the second island in 1,000 seeded worlds, using the real ship rules, without graphics. The report covers arrival rate, travel time and groundings, and names the seeds that failed so they can be replayed.

Ship and player numbers live in `game/data/`, as the overall design requires.

## Models to make

Pirate character, sloop with moving wheel, sail and anchor, palm tree, rocks, dock, barrel and crate.

## Testing

- **Automated rules tests, no graphics:** wave formula, chunk generation from a seed, terrain changes, boarding switch (including beside a dock), conversion between deck and world positions, wheel ownership.
- **Automated multiplayer test:** a host and nine robot players on one PC, with added delay and packet loss. It measures how far a still player drifts relative to the deck; the limit is 2 cm.
- **Simulation:** 1,000 voyages. At least 99% arrive, and none stay stuck.
- **Visual checks:** screenshots of models, islands, ocean and ship.
- **By hand:** Brandon plays solo, then with one friend over the internet. Only this test can confirm "done when" items 1 and 2.

## Main risks

| Risk | Response |
|-|-|
| Free Steam connection doesn't work | Trial it first; fall back to joining by address |
| Getting on and off feels rough | Build it with a plain box ship before any art |
| Terrain generation causes stutter | Build in the background, and measure with ten players spread out |
| Rocking causes motion sickness | Slider for how much the camera follows the ship |

## Left to the builder

Exact speeds, wave settings, key bindings, island shapes, colors, and code structure within the folders above. Use the latest stable Godot 4 release when work starts, and stay on it for the whole step.
