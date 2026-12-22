# Living systems: how things affect each other

The fun of this game should come from things meeting that nobody planned: a drunk helmsman, covered in goo, in front of an iceberg that sings back. That only happens if everything speaks the same small language. **Now** is in the game; **next** is a plan, tracked in [issue #67](https://github.com/FroncekB/PirateGame/issues/67).

**The bar is Dwarf Fortress.** Nobody there wrote "cats get drunk". Beer is spilled, paws pick it up, cats lick their paws, and alcohol does the rest.

## The one way

Things are described by what's on them, in them and what they're made of, and a few rules work on all of them. Never write:

- **A class for each state:** `BurningCrate`. Ten things in five states would need fifty.
- **Code for each pair:** "if rum meets sea". Fifty things have over a thousand pairs.
- **A second system** for buffs, curses or hunger. They're all conditions.

**No rule ever names a substance, a creature or an item.** Rules read numbers. That's the test for this whole system: whale oil should be one entry, and then it burns, spreads, washes off and makes decks slippery at once.

## The layers

This isn't about liquids. **Anything a thing can be full of is a substance:** rum, goo and sea water, and just as well cheer, fear, bad luck, cold or a song. **Anything can be a thing:** a pirate, a ship, a barrel, a kraken, an iceberg.

| Layer | What it holds | Example | Where |
|-|-|-|-|
| **Thing** (now) | How many liters fit in each of its places: `on`, `inside`, `body` and `heart` | A pirate's stomach holds 1.2 l | `things.json` |
| **Substance** (now) | For each place: how long it lasts, and which conditions it gives | Rum: wet on you, drunk inside you. Cheer: merry in your heart | `substances.json` |
| **Matter** (now) | For one thing: liters of each substance in each place | 0.33 l of rum inside | `game/things/matter.gd` |
| **Condition** (now) | What players see: name, look, levels, stats, and what it gives off | Drunk x2 | `conditions.json` |
| **Stat** (now) | A number that conditions change | Walk, jump, stagger, digest | `game/things/stats.gd` |
| **Material** (next) | How a thing warms and when it burns | Sailcloth burns easily | |

**Substances decide, conditions show.** A condition is never given directly. Something gets on you, in you or into your heart, and the condition follows.

**Fullness counts, not liters.** One bottle makes a pirate tipsy, floors a monkey, and a kraken hardly notices. Fill a ship's hull with rum and the ship is drunk.

## The rules

| Rule | What it does | |
|-|-|-|
| **Overflow** | More than fits runs off, everything in proportion. **That is all washing is** | now |
| **Fading** | Everything dries, digests or calms down over time. Conditions can speed it up, through a stat such as `digest` | now |
| **Giving off** | A condition puts a substance into everything within reach: noise, stench, warmth, fear, a good mood | now |
| **Spilling** | A smashed item's liters land on the deck section, or on whoever stands where it fell | now |
| **Taking in** | Eating and drinking put it inside. Next: animals licking themselves | now |
| **Contact** | Things that touch get equally full of what's on them, a little each step. Nothing is made or lost. That is footprints | now |
| **Burning** | Hot enough with something that burns: uses it up and makes heat | next |

Chains that already work, with no line of code about them:

- A swim makes you wet, wet speeds up digestion, so rum wears off sooner. Lunch does the same, and the two multiply.
- A drunk gives off cheer, so sober friends nearby turn merry and walk faster, until they wander off.

### Getting hurt

There are no hit points. Wounds and bruises are substances in the `body`, and healing is them draining away.

- **Fullness is how hurt.** *Hurt* has a level for each eighth, so everyone sees it, latecomers too.
- **Down** starts at 0.8 full. Its stats say what it stops: `hands`, `jump`, `walk`, and `mend`, which keeps lying there from being a cure.
- **A friend's hand is a substance too.** It goes into the body, so wounds overflow. That's washing again.
- **Nobody comes:** after 30 s, or 4 s alone, you wake at the dock.
- Rum lowers `tender`, so hurts count for less. Lunch and a dip raise `mend`.
- Falls over 4 m pour bruises. The PC that fell says how far, and the host decides what it costs.

### How an iceberg sings

"Icebergs hum shanties back at you" must not be iceberg code, or the hundredth wonder needs code too. It's entries that meet:

- **Song** is a substance that fills hearts. A drunk gives it off, along with cheer.
- **An iceberg is a thing with a heart** (`things.json`), and `prop_things.json` says which sea props are one. They take part while a player is near, and until they're quiet.
- **Song gives the condition *humming*,** whose look has a sound: one low hum, on a note worked out from each thing's id.
- **Humming gives off a little song,** so the next iceberg may join in. An echo is quieter than the singer, so the choir fades out.

Nobody planned that a drunk crew sails past three icebergs and starts a choir. It also takes the edge off the rum. **Next:** a real singer with tunes, and something under the ice that the choir wakes.

## How it runs

- `Things`, `Matter` and `Conditions` are plain. Tests and simulations use them without a scene.
- `ConditionWorld` runs them, 4 times a second. **Only the host knows the liters.** It sends a thing's conditions when a level changes, and all of them to late joiners.
- Every step works from how things were at its start, so the order never matters.
- A prop's id is its `SeaSpot.key()`, so every PC can tell where it is from the conditions alone.
- The host tunes it during play, with the dials that start with `matter.`.

## Next, in this order

**So far players, ships' decks and icebergs take part.** A deck is cut into sections about `matter.deck_section` meters across, by a rule that reads the ship's layout. Anything else joins with `ConditionWorld.add`. Each step is playable by itself.

1. **Players:** rum, water, lunch and good moods. Done.
2. **Ships and spills.** A ship is several things, so one end can burn. Smash a bottle and the deck is soaked. Walk through it and leave footprints. Done.
3. **Creatures and places.** Icebergs sing already. Next: goo from slimes, and animals that lick themselves. By now each should be data alone.
4. **Heat and fire,** with materials, a torch and a bucket. Fire arrives together with a way to put it out.

Dropped items and building pieces can follow. Terrain and the sea are endless sources, not things. Things where nothing is happening should sleep once there are hundreds. Saves hold Matter, by permanent name.

## What other games learned

Read up on 2026-12-21.

| Game | What happened | So we |
|-|-|-|
| **Dwarf Fortress** | Taverns brought spilled drink, and old code for bloody footprints put it on cats. A cat's lick counted as a whole mug, so [cats got sick](https://www.pcgamer.com/how-cats-get-drunk-in-dwarf-fortress-and-why-its-creators-havent-figured-out-time-travel-yet) | Count real liters everywhere. Try every new rule on every substance |
| **Far Cry 2** | One burning barrel set miles alight in two minutes. The fix: each fire gets [a budget for spreading](https://jflevesque.com/2012/12/06/far-cry-how-the-fire-burns-and-spreads/), paid by what lit it | Give fire a budget, and make wet fuel harder to light |
| **Breath of the Wild** | [Elements change materials and each other](https://gamesbeat.com/the-legend-of-zelda-breath-of-the-wild-makes-chemistry-just-as-important-as-physics/). Materials never change each other directly | Same: things only meet through substances |
| **Space Station 14** | Puddles [read thickness and friction](https://github.com/space-wizards/space-station-14/blob/master/Content.Shared/Fluids/SharedPuddleSystem.cs), not names, and only the server makes them. A body digests [only a few things at once](https://docs.spacestation14.com/en/space-station-14/core-tech/chemistry/metabolism.html) | Same for spills: only the host makes them |

## What our experiment showed

A throwaway script with contact, heat and fire, and four substances. Its numbers were guesses.

| Question | Result |
|-|-|
| Do chains appear that nobody wrote? | A monkey that walked through spilled rum got drunk from its own feet |
| Does fire care what's there? | Hot iron on a dry deck: nothing. Soaked in rum: spread to 4 things. Rinsed with seawater: 1 |
| And on people? | A torch lit a rum-soaked coat in 1.3 s. It never lit a dry coat, or one that had been for a swim |
| Does it end? | 200 random decks: none still burning after 3 minutes |
| Cost | 2.8 ms a step for 300 busy things, on one fast PC |

It didn't show whether it's **fun**, or how it does on moving ships, on several PCs or on a slower one.

## Keep it under control

- **A chain must end.** "Give off less than caused it" isn't enough, because a crowd adds up. So an echo can only fill a listener to a share of the singer's fullness, and substances that make each other are refused at launch. A test pours everything on 12 of each kind, close together, and fails if anything is still going after 10 minutes.
- **Players must see why.** Every condition has a look (and maybe a sound), a name and a line on screen. If a friend can't tell what happened, it's a bug.
- **A friend can always help.** Every bad condition has a cure that someone else can give.
- **Never take control away completely.** Stagger can be fought. Nothing stuns for more than 1 s.
