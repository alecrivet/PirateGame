# Living systems: how things affect each other

The fun of this game should come from things meeting that nobody planned: a drunk helmsman, in goo, during a boarding. That only happens if everything speaks the same small language. **Now** is in the game; **next** is a proposal.

## The choice: shared parts described as data, not ECS

| Option | Verdict |
|-|-|
| **Parts described as data, on ordinary Godot nodes** | Yes. A thing is a bundle of conditions, stats and tags, and one set of rules works on all of them |
| Full ECS | No. It gives speed with tens of thousands of things, and costs us Godot's physics and scenes. What makes behavior emerge is shared *rules*, not how memory is laid out |
| Classes that inherit: `BurningCrate` | Never. Ten things in five states would need fifty classes |
| Code for each pair: "if rum meets sea" | Never. Fifty things have over a thousand pairs |

We keep the useful half of ECS: **state is plain data, rules are separate, and anything can have any part.**

## The language

| Word | Means | Examples | Where |
|-|-|-|-|
| **Condition** (now) | Something the matter for a while, with levels | Wet, drunk; next: burning, slimed, frozen, poisoned | `conditions.json` |
| **Stat** (now) | A number that conditions change | Walk, jump, stagger; next: swim, health, warmth | `game/things/stats.gd` |
| **Change** (now) | Levels to add or take off | `{"drunk": 1}` | An item's `use`; next: weapon hits, biomes, creatures |
| **Source** (now) | What causes a condition with nobody using anything | Swimming; next: rain, fire close by | `ConditionCatalog.SOURCES` |
| **Look** (now) | The effect that shows a condition to everyone | Drips, bubbles | `effects.json`, see the [VFX bible](vfx-bible.md) |
| **Tag** (next) | What something is made of | Wood, cloth, metal, flesh, explosive | On items, pieces and creatures |

**Anything that affects something does it by giving a condition.** A slime, a cannonball, a stew and a curse all use the same door. Then everything that already works on that condition works on them too.

## How it works now

- `Conditions` is the plain state and rules for one thing. It needs no scene, so tests and simulations use it.
- `ConditionWorld` holds one for each player. The host decides and sends it reliably when it changes, and all of it to whoever joins late.
- Levels wear off one at a time. That needs only the shared clock, so nothing is sent for it.
- Shares multiply and amounts add up, so the order in which things happened never matters.
- Starting a condition can lower others: getting wet takes one level off drunk.

## Adding to it

| You want | You do |
|-|-|
| A new condition | An entry in `conditions.json`, and a look in `effects.json` |
| Food or drink that does something | `"use": {"drunk": 1}` on the item |
| A stat nobody has yet | One line in `Stats`, **plus the code that reads it**, in the same pull request |
| A new source | One line in `SOURCES` and one in `ConditionWorld._causes` |

**Test for every new condition: does it meet at least two others?** If it meets none, it's a number, not a system. Write what happens in the pull request.

## Next, in this order

Build each when its first real content needs it, not before.

1. **Conditions from the world.** Sea biomes and slimes give conditions, such as slimed: slow, slippery, and washed off by clean water. `swim` becomes a stat, multiplied with the water's own pace.
2. **Health,** as one number the host decides. Conditions such as burning take from it.
3. **Things other than players.** Dropped items, creatures and ships each get a `Conditions` of their own. This is the big step: it's what lets a crate burn and a ship be slimed.
4. **Tags and spreading.** Burning spreads to what's tagged wood or cloth within 2 m, never to what's wet. Fire then works on crates, sails, huts and enemies with no code for any of them.
5. **Gear and food** change stats through the same `Stats`.

## Keep it under control

- **A chain must end.** Conditions only take levels off each other, so they can't go round in circles. Spreading things need fuel that runs out.
- **Players must see why.** Everything has a look and a name on screen. If a friend can't tell what happened, it's a bug.
- **A friend can always help.** Every bad condition has a cure that someone else can give.
- **Never take control away completely.** Stagger can be fought. Nothing stuns for more than 1 s.
- **Test by throwing everything at it:** many random changes in a random order, on two PCs, must end the same.
