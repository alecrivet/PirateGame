---
name: game-systems
description: How things affect each other - conditions such as wet, drunk, burning or slimed, stats, buffs, debuffs, food and drink effects, damage over time, status effects and emergent behavior. Use when an item, creature, weapon, place or weather should DO something to someone. This is the only system for it, so never build a second.
---

# Things that affect each other

**Anything that affects something gives it a condition.** Never write "if rum meets sea": both speak the language of conditions, and the meeting happens by itself.

| You want | You do |
|-|-|
| A new condition | An entry in `game/data/conditions.json`: levels, seconds, stats and a `look`. Don't use `lowers`: it's being replaced |
| Food or drink that does something | `"use": {"drunk": 1}` on its entry in `items.json`. F uses what's in hand |
| Code that gives one | On the host only: `game.conditions.change(player_id, {&"drunk": 1})` |
| To read a stat | `game.conditions.stat(&"walk")` for this PC's player |
| A new stat | One line in `game/things/stats.gd` **and the code that reads it**, together |

## Rules

1. The host decides. `ConditionWorld` already sends it, late joiners included, so don't write your own message.
2. Shares multiply (1 is normal) and amounts add up (0 is normal).
3. Every condition has a look everyone can see. See the `vfx` skill.
4. It meets at least two other things. Say which in the pull request.
5. A friend can cure it, and it never takes away control completely.
6. Multiply with what's there. Never overwrite `motor.pace`.

Only players have conditions so far. Test the rules in `test_conditions.gd`, and two games together in `test_condition_world.gd`.

Read more only if you need it: [substances, contact, heat and fire: where this is going](../../../docs/design/systems.md).
