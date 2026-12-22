---
name: game-systems
description: How things affect each other - substances such as rum, sea water, goo or oil, feelings such as cheer, fear or bad luck, conditions such as wet, drunk, burning, cursed or slimed, auras, contagion, stats, buffs, debuffs, food and drink effects, damage over time and emergent behavior. Use when an item, creature, weapon, ship, place, sound or weather should DO something to someone or something. This is the only system for it, so never build a second.
---

# Things that affect each other

**Something fills a thing, and the rest follows.** Rum inside you makes you drunk. A drunk gives off cheer, and cheer in your heart makes you merry. Nobody wrote "drunks cheer up friends", and you shouldn't either: rules read numbers and never name a substance or a thing.

It isn't only for liquids. **Fear, bad luck, cold and songs are substances too,** and ships, creatures and icebergs can be things, not only pirates.

## Add something

All data is in `game/data/`.

| You want | You do |
|-|-|
| **A substance or feeling:** goo, whale oil, dread | An entry in `substances.json` |
| **A condition:** slimed, cursed, seasick | An entry in `conditions.json`, a look in `effects.json`, and a substance that gives it |
| **To affect whoever is near:** stench, song, warmth, fear | `gives_off` on the condition, a list |
| **Something in the sea that takes part:** a berg, a wreck | An entry in `prop_things.json`, naming its kind in `things.json` |
| **A condition you can hear** | `sound` on its look in `effects.json`, made in `art/sounds.py` |
| **It to come from the world by itself** | `"from": {"swimming": "on"}` on the substance. Swimming is the only source so far, and only players soak it up |
| **Food or drink** | `"holds": {"rum": 0.33}` in `items.json`, in liters. F uses what's in hand |
| **To put it on or in a thing** | On the host: `game.conditions.pour(ConditionWorld.player(id), &"on", {&"goo": 0.5})` |
| **To hurt someone** | On the host: `game.conditions.pour(ConditionWorld.player(id), &"body", {&"wounds": 0.3})`. A full body is 1, and past 0.8 they're down |
| **A gun that hurts** | `"hit": {"body": {"wounds": 0.04}}` in `guns.json`, for each pellet or the middle of a burst |
| **To heal or help someone** | On the host: `game.conditions.tend(thing, &"helping", 0.6)` pushes wounds out, and `heal(thing)` clears them |
| **A bottle or jar that smashes** | `"breaks": "smash"` beside `holds`, naming a burst in `effects.json`. It spills on the deck or whoever is there. Throwing it breaks it. To send one flying yourself, call `game.throwing.launch(player, stack, from, velocity)` on the host; whatever else lands hard calls `game.items.break_open(kind, spot, ship_id)` |
| **Two things to rub off on each other** | On the host: `game.conditions.touch(thing, [others])`. Only what's `on` them spreads |
| **To read a stat** | `game.conditions.stat(&"walk")` for this PC's player |
| **A new stat** | One line in `game/things/stats.gd` **and the code that reads it**, together |
| **A new kind of thing** | An entry in `things.json`, then on the host `game.conditions.add(&"slime/7", &"slime", where)`, with `where` returning its position, and `remove` when it's gone. Read it with `game.conditions.on_thing(&"slime/7")` on every PC |

## Worked example: stinking goo

```json
"goo":    {"on": {"lasts": 240, "gives": {"slimed": 2}}, "inside": {"lasts": 60, "gives": {"drunk": 1}}}
"stench": {"heart": {"lasts": 10, "gives": {"queasy": 2}}}
```

and on the condition `slimed`: `"gives_off": [{"substance": "stench", "to": "heart", "liters": 0.15, "reach": 4}]`

- **Places:** `on`, `inside` (stomach or hull), `body` (wounds) and `heart` (feelings).
- `from` on a condition is how much must fill a thing before it happens at all, as with *down*.
- `lasts` is the seconds a thing that's full of it takes to lose it all.
- `gives` is the levels when full. Half full is half of it, rounded up.
- `gives_off` is liters a second for each level, to everything within `reach` meters, but not to itself.
- **Echoes are quieter.** A thing passing on what gave it the condition can only fill others to `echo` (in `matter.json`) of its own fullness, so a choir always ends.
- **You get for free:** a swim washes the goo off a player, friends back away, everyone sees it, late joiners too.

## Rules

1. **Never give a condition directly.** Find what fills them. A curse is 0.2 liters of bad luck.
2. **Real amounts first,** then exaggerate.
3. **It meets at least two other things.** Say which in the pull request. If it meets none, it's a number, not a system.
4. **Everyone can see it,** and its `about` line says what's going on. See the `vfx` skill.
5. **A friend can cure it,** and it never takes away control completely.
6. **Chains end.** The echo rule sees to a substance passing itself on. Two that make each other are refused at launch. `test_anything_at_all_settles` tries all shipped data.
7. Shares multiply (1 is normal), amounts add up (0 is normal). Multiply with what's there, never overwrite `motor.pace`.
8. **Need a rule that isn't there?** Write it for everything, in `Things` or `Matter`, and have it use something up.

**Every ship's deck is already things,** one per section, with ids such as `ship/1/deck/3`. `game.decks.at(ship_id, spot)` finds one. A player touches the section they stand on, and every PC draws what's on it, in the colors of each condition's look.

Fire comes next, so don't build your own.

Test rules in `test_conditions.gd` and `test_contact.gd`, and several PCs in `test_condition_world.gd` and `test_spills.gd`. `tools/test_one_system.py` fails if code names a substance, condition or kind of thing, or if a substance or effect goes unused.

Read more only if you need it: [the layers, what's next, how an iceberg sings, and what other games learned](../../../docs/design/systems.md).
