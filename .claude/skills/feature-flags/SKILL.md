---
name: feature-flags
description: Switch features on and off without reverting. Use when landing something big, risky or half done, when splitting a feature over several pull requests, when a feature on main causes trouble, when trying out or removing a flag, or when a pull request is too large to land in one go.
---

# Feature flags

A flag lets work **land early while switched off**, and lets anyone **switch off what's broken** without a revert. Flags are entries in `game/data/features.json`. Everyone in a game uses the host's.

## Do you need one?

| | |
|-|-|
| Big or half-done feature | **Yes, off.** Land it in small pieces, switch it on when it's fun |
| Finished, but it touches how everyone moves, sails or connects | **Yes, on.** It's the emergency switch |
| New item, model, color or number | No. Leave the entry out until it's ready |
| Bug fix, tidying up, tools, tests | No |
| Choosing between two designs | No. Pick one; changing your mind is free |
| Something players choose, such as volume | No, that's a setting |

## Add one

1. An entry in `features.json`: `about`, `on`, `issue`, and `remove_when`, which says what has to be true for the flag to go.
2. Ask where the feature **starts**, in as few places as you can, ideally one:
   `if not game.net.features.on(&"fishing"): return`
3. **The host must check too**, not only the screen or key.
4. Test it on and off: `game.net.features.override(&"fishing", true)`.

**Off means gone:** no key, prompt, message or cost. Don't keep the answer in a variable, because joining a game can change it.

## Use it

- Try one: `-- --host --features=fishing`. A minus switches off: `--features=fishing,-conditions`. Only the host's count.
- Broken on `main`? Set `"on": false`, push, say so in the chat, then fix it. If the game is still broken, revert.

## Finish it

- **A flag that's off isn't done.** Its issue stays open.
- **To finish:** switch it on in its own small pull request, after playing it. When `remove_when` comes true, delete the entry and every check, and keep the code.
- One flag never depends on another. Never reuse an old name.
- The tests refuse flags that nothing uses, and more than 15 in all.
- Once worlds are saved, a flag must not change what's in a save. Switching it off can't lose anyone's things.
