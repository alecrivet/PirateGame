# Inventory and items: Design

Status: proposed, for issue #32. Alec asked for it to be planned and built.
Date: 2026-12-21

Items marked **(call)** are Claude's decisions. Change any of them.

## Intent

Give players things to pick up, carry, store and share, on a base that gathering, crafting, loot, trade and saving can all use without changing it later.

## Done when

1. A player picks up something from the ground, a moving deck or the sea, and it shows in their backpack.
2. Friends share cargo through the ship's hold and by dropping things for each other.
3. However people grab, move and split at the same time, nothing is ever copied or lost.
4. Adding a new item takes one entry in a data file and one model, with no code.

## In this step

- Item kinds in `game/data/items.json`, checked when the game loads.
- A backpack with a hotbar, and one hold per ship, opened at the hatch.
- Dropping, picking up, moving, splitting, merging, swapping and sorting.
- Screens for all of that, with icons drawn from the items' own models.
- Seven starter items, handed out until gathering exists.

## Not in this step

| What | Waits for |
|-|-|
| Gathering, crafting, chests at a base, saving | #15 |
| Using items, worn gear, the marker where you died | #16 |
| Heavy cargo carried in your arms | #17 |

## How it works

**Kinds and stacks.** A kind is described once and has a permanent ID. A stack is an ID, a count and optional extras such as gear level or age. Stacks merge only if the kind and extras match.

**Storage.** The backpack and the hold are the same class, `Storage`: a row of slots with rules for moving stacks. It needs no scene or network, so tests and simulations use it directly. Chests and bodies can use it later.

**The host decides.** A player's PC only asks. The host checks the request, applies it, then sends the new contents to whoever can see them: a backpack to its owner, a hold and dropped items to everyone. Each request names the item it expects to find, so one that arrives late, after things have moved, does nothing.

**Dropped items** rest on the ground or deck below, and float if there is only water. On a ship they are stored relative to it, so they stay put while it sails.

**Leaving.** The host keeps a leaver's backpack and returns it when someone with that name rejoins. It lasts until the host closes the game, because there are no saves yet **(call)**.

## Choices waiting for an answer in #32

| Question | Built as | To change it |
|-|-|-|
| Slots, weight or both? | Both. Too much weight slows you down **(call)** | Raise `comfortable_weight` |
| Does gear wear out? | No **(call)** | Add wear to a stack's extras |
| Does food spoil? | No **(call)** | Same |
| Is gold an item? | Not decided, so there is no gold | Add it as a kind |

## Controls

| Key | Does |
|-|-|
| E | Pick up, or open the hold |
| Tab or I | Open and close the backpack |
| 1 to 8 | Choose a hotbar slot |
| G, Shift+G | Drop one, or the whole stack |
| Drag | Move a stack. Drag it off the panel to drop it |
| Shift+click | Send a stack across, between backpack and hold |
| Right-click | Split a stack in half |
| R | Sort |

## Risks

| Risk | Answer |
|-|-|
| Items copied by lag or lost messages | Reliable messages, one decider, and a test of many random moves from several players |
| Someone's items vanish when they lose connection | The host keeps them for the name |
| Each new item needs an icon | Icons are drawn from the model while the game runs |
