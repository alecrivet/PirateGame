---
name: feature-flags
description: Switches and dials the host changes while everyone plays. Use when landing something big, risky or half done, when trying a game mechanic with and without it, when a number such as speed, strength or penalty should be tuned during play, or when a feature on main causes trouble.
---

# Switches and dials

The host opens the pause menu, **Rules for everyone**, and changes the game while everyone's in it. That's how we find out what's fun: play with it, without it, and with it turned up far too high.

| | Switch | Dial |
|-|-|-|
| For | A mechanic: on or off | A number: speed, strength, penalty |
| Add one | `"fishing": {"name": "Fishing", "on": true}` in `game/data/features.json` | `"ship.max_speed": {"name": "Ship speed", "least": 1, "most": 40, "step": 1}` in `game/data/dials.json` |
| Use it | `game.net.features.on(&"fishing")` | `Tuning.number("ship.max_speed")` |

It shows up in the menu by itself, reaches everyone, and reaches late joiners.

## Rules

1. **Ask every time. Never keep the answer,** in a variable or at the start. A test catches kept dials.
2. **One switch for each mechanic** you'd want to feel by itself, not one for a whole pull request.
3. **Off means gone:** no key, prompt, look or cost. The host checks too, not only the screen.
4. **Dials go too far on purpose.** Leave room for silly.
5. Half done? Land it with `"on": false`. It isn't done until it's on.
6. Two designs? Give each a switch, play both, delete the loser.
7. Changes last until the game ends. To keep one, change the file.

Broken on `main`? Set `"on": false`, push, say so in the chat, then fix it. From the command line: `-- --host --features=fishing,-conditions`.

New items, models and bug fixes need neither.
