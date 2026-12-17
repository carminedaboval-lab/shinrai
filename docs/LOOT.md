# Loot slice (Map 1, first pass, 2026-12-16)

Open **Play Zombie Fight.cmd**. You start at x 100, z 448.5, looking east. Everything below is inside
200 m of that spot. Further out, nothing has changed yet. Nobody has played this yet. Every number
here is a starting value and can be changed in one place.

## One inventory

Map 1 uses the game's own inventory, the one the park raid has: the FIELD KIT cargo screen
(`scripts/extraction_inventory.gd` and its gear overview), the container screen
(`scripts/extraction_loot_panel.gd`), the item catalogue (`extraction_loot_containers.gd` ITEMS),
cargo cells and kilograms, and the item art. The slice's own bag and bag screen were removed
(`loot_screen.gd` is gone). Those screens read everything from the node that runs the park raid,
which Map 1 does not have, so `scripts/loot/items/loot_inventory.gd` stands in for it: it holds the
cargo in the same records and answers the same calls. What Map 1 needed and the inventory lacked
was added to the inventory itself: the household items (`scripts/extraction_household_items.gd`,
never rolled in the park), a crowbar size in the cargo grid, and item buttons a host can add
(Hold, Wear, Dress a wound, Mend the crowbar). The weapons button says Y changes guns here.

The cargo follows the game's rule: pockets of what you wear give cells, 20 kg at most. In Map 1
you wear a work jacket, cargo trousers and a utility pouch: **13 cells**. No backpacks in the slice yet.

## Controls

| Key | What it does |
|---|---|
| **Hold E** on a drawer, fridge, cupboard, wardrobe or shelf | searches it (0.5 to 1.5 s), then the container screen opens |
| Container screen | click a thing to take it, **E** takes the highlighted one, **F** takes everything, **Esc** or **Tab** closes |
| **I** or **Tab** | the inventory. Select a thing to see its buttons: **Hold** the crowbar, **Wear** gloves, **Dress a wound**, **Mend the crowbar** |
| **V** | crowbar in hand, then back to the gun |
| **Left mouse** with the crowbar in hand | swing, 35 damage |
| **Hold E** on a board, with a crowbar | prises that board off (1.6 s). The top board of an overlap comes off first |
| **Hold E** on a locked door, locker or safe, with a crowbar | forces it (door 5 s, staff locker 4 s, gun safe 7 s) |
| **H** | treats bleeding: bandage or plasters for a light bleed, tourniquet for a heavy one |

Without the loot layer (`-- --no-loot`), **C** is the old stand-in crowbar again. With the loot layer on, C is roll.

## The crowbar

All of its wear is set in one place, `scripts/loot/loot_api.gd` (`CROWBAR_KILLS`, `WEAR`).

- It lasts about **50 zombie kills**. A kill takes about 3 head hits or 5-6 body hits (4.5 on
  average), so a hit that lands wears 0.44 %, about 225 hits in all.
- **A board** costs one kill's wear, **2 %**: a crowbar does about 50 boards.
- **Forcing a lock** (a door, a staff locker, the gun safe) costs two kills, **4 %**.
- Leather and tactical gloves make bar jobs 5 % quicker. A bar that breaks leaves your hands and the gun comes back.
- **Crowbar repair kit**: rarer than a crowbar (2 in the slice, in a toolbox or on store-room
  shelves). It gives back **30 % of the wear** the bar has taken, so a 40 % crowbar comes back to
  58 %. A fresh crowbar is always better.
- **No heavy bar** in this slice (owner decision). The tool-tier code is kept for later; nothing
  in the slice needs more than the crowbar.

## What is where

**Homes are the main source.** About 190 buildings have searchable furniture, about 4 to 5 things a home. Each place rolls its contents from its own seed, so a drawer holds the same thing every time it is built.
- **Kitchen:** the fridge has water, tea, canned coffee or sports drinks. The wall cupboard has cup noodles, curry pouches, rice, canned fish or peaches, rice crackers. Under the sink there is sometimes water. The drawers have a can opener, scissors, a knife, a torch, sometimes a bandage.
- **Washroom mirror cabinet** (or the cabinet over the toilet when there is no washroom): bandages, plasters, painkillers, antiseptic.
- **Genkan shoe cupboard or oshiire:** one home in three keeps an emergency box here (hardtack, water, bandage, torch). This is the only place outside a kitchen or shop with food or water.
- **Store-room shelves and the toolbox:** tools, plus work gloves and leather gloves.
- **Wardrobe, tansu, oshiire:** winter gloves.
- **Picked-over homes:** about one home in six (26 of 160) was gone through before you: one thing left at most, and not necessarily anything good.

**Shops were stripped first.** The shelves are nearly empty and one unit has been knocked over. What is left is under the counter, in the stock cartons and the steel rack in the back room, and in the **staff locker**, which needs a crowbar.

**Ammunition: about five finds of rounds for every gun.** 3 guns and 15 finds of rounds in the slice, still rare:
- the hunter's house (rounds in the gun safe, and a separate box elsewhere in the house, as the law makes him keep them apart);
- the police officer's home (rounds with the pistol, a spare box elsewhere);
- the aid post's ammunition case (5.56 mm and a box of 9 mm);
- homes with a hunting licence: the rifle went with its owner, a box or two of 7.62 mm is left in a wardrobe, the oshiire, a tansu or on the shelves (one home in 26);
- a box an evacuation escort dropped, put in the genkan shoe cupboard (one home in 30).

A box of 9 mm holds 15 rounds, of 5.56 mm 20, of 7.62 mm 10. Rounds for a gun you carry go straight to its spare rounds; others wait in your cargo until you find the gun.

**Fixed finds** (distances from the spawn):
| What | Where |
|---|---|
| **Crowbar** (worn, 55-95 %) | store-room shelves in houses 1729 (104 m E), 1662 (119 m E), 2073 (150 m NE), 1651 (148 m W) |
| Pistol (AKANE) + 2 boxes (30 rounds) + tactical gloves | police officer's home 4392, 102 m NE, in the locked room; one more box elsewhere in the house |
| Hunting rifle (HAYATE) + 2 boxes (20 rounds) | gun safe (needs the crowbar), hunter's house 1731, 114 m E; 2 more boxes elsewhere in the house |
| Assault rifle (RAIDEN) + 2 boxes of 5.56 mm + a box of 9 mm + tactical gloves | abandoned evacuation aid post, 1734, 125 m NE (its medical case is the best medicine find) |

The launcher already gives you all three guns, so a gun you find is refused as one you already have.

## Loot comes back, but only when nobody is near

A container you have searched or taken from fills again, with a fresh roll from its own seed,
only when **no player has been within 240 m of it for 14 minutes**. Otherwise what you took stays
taken. A lock you forced stays forced. The fixed finds above come back to the same places. The
rule lives in the session store in `loot_api.gd` (`RESPAWN_RADIUS`, `RESPAWN_SECONDS`).

## Getting in

- **Boarded houses:** 781 (52 m E, on your own street), 4374 (60 m N), 1654 (70 m SW), 4389 (87 m N) and 2133 (163 m N). 131 boards cover the ground-floor doors and windows. Each board costs 2 % of the crowbar and is heard 22 m away while you work, 30 m when it comes off. The door or window works again once its last board is off. Every one opens with the ordinary crowbar.
- **Open top-floor windows:** 1720 (40 m SE), 1659 (86 m SE) and 2316 (170 m SW). Get onto the house roof next door, face the open half of the window, hold W and press Space. Inside is a store room or bedroom with a door jammed shut and one container.

## Gloves

There are four kinds: knitted work, leather, tactical, winter. Wear them from the inventory (I). They show on the gun's hands and the bar's hands, and they stay on through gun changes. Worn gloves stay in your cargo, marked worn.

## Hunger (2026-12-16)

Map 1 now runs the park raid's own food reserve (`scripts/extraction_metabolism.gd`: food, water,
energy), held by the inventory node. **HUNGER** on the HUD, right after HP, is its food number,
starting at **100**. Water and energy run at the raid's own rates and show on the inventory screen
(I), as in the raid; nothing new was added for them.

- **Falls over time** (default, `HUNGER_PACE` 3x the raid's food rate in `map1_blockout.gd`):
  100 to 0 in about **90 min walking**, about 2 h 20 standing still, about 50 min sprinting the
  whole time. Not while flying (F3).
- **Eat** from the inventory: select the food, press **EAT** (sealed tins: open first). Each item
  restores its own value: canned mackerel 35, retort curry 30, packed rice 25, emergency biscuits
  20, cup noodles 18, rice crackers 12 (dry things cost a little water). Drinks (water, tea,
  canned coffee, sports drink) restore water, not hunger. The household values are defaults in
  `PROVISIONS`, `extraction_metabolism.gd`.
- **Below 20**: the number turns amber and a short line says to eat. **At 0**: the number turns red
  and health drains 0.25 HP a second (`STARVE_HP_PER_S`), so a full 100 HP lasts about 6 1/2 min;
  no instant death. Standing up again after going down, hunger is at least 30.
- Test: `tests/probe_hunger.gd`.

## Not done yet

- No sounds for any of this (none approved yet).
- Painkillers, antiseptic and splints are carried but cannot be used yet. Water and energy have no effect in Map 1 yet.
- Glove protection is stored but nothing uses it yet. Bleeding shows as text only, with no drips.
- There are no crowbars in road works, car boots or gang boxes yet. All four are inside houses.
- Ramen, curry and sushi shops have little or nothing in them.
- Porch lamps of the boarded houses still light at night, and the window rooms are dark at night.

## Tests

`tests/probe_loot_slice.gd` checks all of the slice together in the real map (headless). It takes the crowbar from its shelf after walking up to it, takes food, water and a bandage, prises a board, hits a zombie, and wears gloves. There is a probe for each part: `probe_loot_furnish.gd` (the counts: 4 crowbars, 2 repair kits, no heavy bar, every lock crowbar-openable, 15 finds of rounds to 3 guns, the picked-over homes), `probe_loot_items.gd` (the inventory, the crowbar's wear, the repair kit, the respawn rule, the swing, gloves, bleeding), `probe_loot_entries.gd` and `probe_loot_entries_climb.gd` (windowed), `probe_hunger.gd` (hunger starts at 100, falls, eating raises it by the item's value, at 0 health drains slowly). `tests/probe_loot_frame_cost.gd` measures the frame cost at the spawn, with and without `--no-loot`.
