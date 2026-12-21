# Mobs and bosses

Read this before making anything that lives, chases, steals or swallows. Sizes and speeds are in the [design bible](design-bible.md), and what each sea feels like is in [sea-biomes.md](sea-biomes.md).

## What we're building

**Dumb creatures with strong opinions.** You can say what each one does in a sentence, shout it at a friend, and be wrong about it once. They aren't clever and don't need to be. Pac-Man's ghosts all move the same way and only aim at different spots, and people still know their names.

## The recipe

| Every mob has | Such as |
|-|-|
| **One rule** you can say in a sentence | It leaps across your deck and takes someone with it |
| **A life** when nobody's looking | Bobs about, follows the one with the crown, hoards hats |
| **A tell** you can see and hear | Squashes down and gurgles for a second |
| **A twist** nobody expects the first time | It's still wearing the hat it took from you |
| **A home it couldn't leave** | It needs the goo to jump from |
| **A way for a friend to help** | Grab them, distract it, or hit it with a fish |

**Nothing stands still.** When it isn't after you it wanders, grazes, patrols, herds or lurks, and it notices other creatures. If one takes fright, it spreads from neighbor to neighbor.

## How they think

Four steps, the same for all of them: **idle, notice, act, recover**. A mob picks one of each in `creatures.json`:

| Step | Choose from |
|-|-|
| Idle | wander, graze, patrol, herd, lurk |
| Notice | sees you, hears you, is looked at, is touched, a friend is scared, you hold something it wants |
| Act | chase, flee, leap, keep away, steal and run home, grab and carry off, explode |
| Aim at | you, ahead of you, whoever is furthest from the crew, your ship, an item |

New mobs mix these. Write code only for a behavior that isn't here yet, and then every mob can use it.

The host runs them, thinking a few times a second. Far from every crew they sleep. Different ones react a moment apart, because a crowd that moves as one looks like machinery.

## What lives where

Ideas, not decisions. Steal them, change them, beat them.

| Where | Mob | Its rule |
|-|-|-|
| **The Snotwater** | Slime | Leaps across your deck and takes someone with it. Building now |
| | Hat slime | Steals what you're holding and wears it. Chase it down or trade it something better |
| | Mother slime | Hums quietly until you hurt a little one |
| **The Groaning** | Hummer | Hums under the floes and pulls in whoever stands at the edge. The hum is the warning |
| | Ice crew | Frozen at their posts. They move only while nobody is watching them |
| | Snow crab | Looks exactly like a small floe until you stand on it |
| **Where they meet** | Slushling | Frozen in mid-leap. It finishes the leap when you come near |
| **Home Waters** | Bailer | Drowned sailors who climb aboard and bail water *into* your ship |
| | Gulls | Take the food out of your hand, and scatter when somebody shouts |
| **Islands** | Thief monkey | Runs off with your things to a hoard you can find |
| | The island | Dives if you light a fire on it. It was never an island |
| **Jungle Coast** | Hand-tail | Makes the fishing suspiciously good, then grabs the fisher |

The Hummer is the Inuit qalupalik, the Bailer is Japan's funayurei, the island is the aspidochelone, and the Hand-tail is the Aztec ahuizotl. Real sailors were already afraid of all of them.

## Bosses

**A boss is its sea's final exam.** It asks for what that place already taught you, all at once, with everyone needed.

| Sea | Boss | The exam |
|-|-|-|
| **The Snotwater** | **The Crown.** A slime as big as an island, wearing a crown, with a whole galleon inside | Dodge leaps, dive in to cut out what it swallowed, and get out before it closes. Every slime comes when it calls |
| **The Groaning** | **The Old Song.** The biggest iceberg you've ever seen opens an eye | Listen for the groan before each roll, climb it while it turns, and sing back the right tune |

- **Everyone gets a job.** Steering, shooting, bailing, spotting, climbing and saving whoever got grabbed. More players means more problems at once, not a longer health bar.
- **No heroes.** Some moments need two people in two places, so the best player can't do it alone.
- **You hear about it first.** Songs, wreckage and a shape on the horizon come long before the fight.
- **It has a body.** You can see where it's hurt.
- **Losing is quick to shake off.** You're back in it within two minutes.
- **The trophy goes on your ship,** where every other crew can see it, and it opens the next sea.

## Keep it funny

| Do | Never |
|-|-|
| Warn for a second before hitting one person, and two before hitting the ship | Hit from off-screen with no warning |
| Take someone out of play for 20 seconds at most, with something to do meanwhile | Stun them again and again |
| Let friends undo whatever happened | Take away an evening's progress |
| Give the victim the funniest view | Tiny flying things you can't reach |
| Make it their own fault, slightly | Make it tougher by only giving it more health |

Nobody has published a proven number for "too annoying". These come from games that got it right, so change them when somebody stops laughing.
