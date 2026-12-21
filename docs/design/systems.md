# Living systems: how things affect each other

The fun of this game should come from things meeting that nobody planned: a drunk helmsman, in goo, during a boarding. That only happens if everything speaks the same small language. **Now** is in the game; **next** is a proposal.

## The one way

A thing is a bundle of conditions and stats, and next of substances, described as data, and **one** set of rules works on all of them. Never write:

- **A class for each state:** `BurningCrate`. Ten things in five states would need fifty.
- **Code for each pair:** "if rum meets sea". Fifty things have over a thousand pairs.
- **A second system** for buffs, curses or hunger. They're all conditions.

It's the structure in [architecture.md](architecture.md#one-way-to-build-things), used for behavior.

## The language

| Word | Means | Examples | Where |
|-|-|-|-|
| **Condition** (now) | Something the matter for a while, with levels | Wet, drunk; next: burning, slimed, frozen, poisoned | `conditions.json` |
| **Stat** (now) | A number that conditions change | Walk, jump, stagger; next: swim, health, warmth | `game/things/stats.gd` |
| **Change** (now) | Levels to add or take off | `{"drunk": 1}` | An item's `use`; next: weapon hits, biomes, creatures |
| **Source** (now) | What causes a condition with nobody using anything | Swimming; next: rain, fire close by | `ConditionCatalog.SOURCES` |
| **Look** (now) | The effect that shows a condition to everyone | Drips, bubbles | `effects.json`, see the [VFX bible](vfx-bible.md) |
| **Substance and material** (next) | What is on, in and under it all | Rum, seawater, goo; wood, cloth, flesh | See below |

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

**Don't add new uses of `lowers`:** the next section replaces it.

**Test for every new condition: does it meet at least two others?** If it meets none, it's a number, not a system. Write what happens in the pull request.

## Next: substances, contact and heat

**The bar is Dwarf Fortress.** Nobody there wrote "cats get drunk". Beer is spilled, paws pick it up, cats lick their paws, and alcohol does the rest. What's in the game now can't do that: "wet lowers drunk by one" is still a pair somebody wrote by hand. Conditions are a good way to *show* what's going on, and a poor place to *decide* it.

So go one level deeper, and let conditions follow from it:

| Layer | What it holds | Example |
|-|-|-|
| **Substance** (data) | What it does by nature: burns at, dries, cools, slippery, what it does inside a body | Rum burns at 60 °C, dries fast, makes you drunk |
| **Material** (data) | What a thing is made of: burns at, how much liquid it holds, how fast it warms | Sailcloth holds a lot and burns easily |
| **Matter** (state) | For each thing: liters of each substance **on** it and **in** it, temperature, fuel left | A coat with 0.4 l of rum on it, at 20 °C |
| **Processes** (rules) | A few, which only read properties | See below |
| **Condition** (what players see) | A name, look and stats, from amounts and temperature | Over 0.05 l of drink inside: Drunk |

| Process | Rule |
|-|-|
| Contact | Things that touch share what's on them, and their heat |
| Overflow | More than it can hold runs off, everything in proportion. **That is what washing is** |
| Drying | Leaves over time, faster when hot, and cools as it goes |
| Burning | Hot enough with something that burns: uses it up and makes heat |
| Taking in | Drinking, eating, and animals licking themselves, move it from *on* to *in* |
| The body | Uses up what's inside it, and feels it meanwhile |

**No process ever names a substance.** That's the test for this whole system: adding whale oil is one entry, and it burns, spreads, washes off and makes decks slippery at once.

### What an experiment showed

A throwaway script with these six processes and four substances, on 2026-12-21. Its numbers were guesses, never tuned.

| Question | Result |
|-|-|
| Do chains appear that nobody wrote? | A monkey that walked through spilled rum got drunk from its own feet |
| Does fire care what's there? | Hot iron on a dry deck: nothing. Soaked in rum: spread to 4 things. Rinsed with seawater: 1 |
| And on people? | A torch lit a rum-soaked coat in 1.3 s. It never lit a dry coat, or one that had been for a swim |
| Does it end? | 200 random decks: none still burning after 3 minutes |
| Is anything lost or made from nothing? | Every liter accounted for, to six decimals |
| Cost | 2.8 ms a step for 300 busy things and 3.9 ms with 2,000 there and 326 busy, 4 steps a second, on one fast PC |

What it didn't show: whether it's **fun**, moving ships, several PCs, or what a slower PC makes of it.

### Decided by this

- **Only the host runs it,** 4 times a second, spread over several frames so there's no hitch. Things where nothing is happening sleep and cost almost nothing.
- **Anything can have Matter:** players, dropped items, creatures, deck planks, building pieces. Not terrain or the sea, which are endless sources.
- **Others get the visible part,** rounded, when it changes. Late joiners get all of it.
- **A ship is several things,** such as deck sections, sail and mast, so one end can burn.
- **Saves hold Matter,** with permanent names for substances and materials.
- **Amounts are real,** in liters and degrees, so new content can be guessed from the real world and then exaggerated.

### In this order

Each is playable by itself, behind the feature flag `matter`.

1. **Rum, water and players.** `Matter` replaces how drunk and wet are decided, and `lowers` goes away. It should feel the same as now.
2. **Spills.** Drop or break a bottle and the deck is soaked. Walk through it and leave footprints.
3. **Heat and fire,** with health, a torch and a bucket. Fire arrives together with a way to put it out.
4. **Creatures that groom,** goo from slimes, and gunpowder. By now each should be data alone.

## Keep it under control

- **A chain must end.** Every process uses something up: fuel, liquid or heat. Tests run many random worlds and check that all of them settle.
- **Nothing from nothing.** What's on and in things, plus what dried, burnt or ran off, always adds up to what was put there.
- **Players must see why.** Everything has a look and a name on screen. If a friend can't tell what happened, it's a bug.
- **A friend can always help.** Every bad condition has a cure that someone else can give.
- **Never take control away completely.** Stagger can be fought. Nothing stuns for more than 1 s.
- **Test by throwing everything at it:** many random changes in a random order, on two PCs, must end the same.
