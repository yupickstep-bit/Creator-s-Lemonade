# Creator's Lemonade → Godot 4 port plan

Engine: **Godot 4.5.1, Forward+, GDScript**. Source: the Electron build's `resources/app` (about 15 MB of JS).

## Part 1 (done): playable dungeon slice

| JS original | Godot file | Status |
|---|---|---|
| `genMap`, `buildLevel`, `collide`, `move`, `los` | `scripts/dungeon.gd` | Ported. Walls and floor are one MultiMesh each |
| `WEAPONS` (265), `PATS`, `BODY`, `VARS`, `AI`, `BOSSES`, `DIFF`/`DIFFD`, `BIOMES`, `makeGuardian` | `scripts/data.gd`, `data/weapons.json` | Ported. All 152 monsters are built the same way |
| player movement, jump, dash, `hurtP` | `scripts/player.gd` | Ported (same speeds, gravity, eye height) |
| `spawn`, movement styles, `eFire` shot types | `scripts/enemy.gd` | Ported. Shot types only, not the special KIT attacks |
| `startFloor0`, `fire0` (all 17 patterns), `hit`, elements, coins, chests, guardian and named bosses every 5th floor | `scripts/game.gd` | Ported, simplified |
| HUD, minimap | `scripts/hud.gd` | New, simplified |
| pixel art drawn in code | `scripts/tex.gd` | New, simplified |
| `sfx` synth | `scripts/sfx.gd` | New, simplified |

Check: `godot --headless --path . -- --selftest` plays 12 floors with every weapon pattern.

## Part 2 (done): monster attack kits

All 39 attacks from `KA` are ported, along with `bossSpecial`: acid, screech, spores, bone, laser, spiral, wail, web, fireball, fissure, runes, boulder, slash, dagger, mine, sling, pounce, roll, charge, flame, fireballs, axe, slam, warcry, raise, brood, stomp, quake, web3, meteors and hellfire.

- **Special shots:** lobbed, homing, returning, spiraling, growing, wall-passing, flame and web.
- **Ground hazards:** pools, mines, telegraphed blasts and laser lines. Ground attacks can be jumped.
- **Monster moves:** charge, leap, roll with wall bounce, brute ground slam, burrowing and the dragon's flamethrower.
- **Fights:** you take damage from touching close-range monsters, guardians use their kit order, bosses follow up with shot fans, minions can be summoned and the Cave Troll regenerates.
- **Feel:** the screen shakes on big hits.

The self-test fires every attack.

## Part 3 (done): status effects

- **Named effects:** all 56 effects your build uses (`FXD`, damage-over-time, movement/control and weakening groups) can be put on monsters, with stacking, durations and boss immunity. They change movement, attack speed, damage dealt and taken, crits, healing and elements, and include doom timers, madness breakdowns, exile and knockback/pull.
- **Stacking effects:** all 8 (`PROC`): burn, poison, bleed (double while moving), chill, static (discharges at 5), frost (freezes at 4), expose and sap. Sap cuts the monster's damage to you.
- **Enchantments:** found weapons now carry them. Rare and Epic weapons get 1, Legendary and up get 2. This stands in for the Enchanter until the town is ported.
- **HUD:** badges for the effects on you (burning, poisoned, slowed), plus a target panel showing the name, health and every effect on the monster you aim at.

## Part 4 (done): items

- **Item data:** all 48 armors, 24 trinkets, 7 tribes with 2/4/6-piece set bonuses, 16 abilities, 11 weapon and 6 gear modifiers, 5 weapon traits and 12 gem kinds, exported straight from the JS tables (`data/items.json`).
- **Generation:** `makeItem`, `rollRar` (luck and depth), `gearDrop` (each monster carries its own 3 weapons, armor and trinket with the same seed as the JS game) and gems.
- **Stats:** the full `stats()`: max HP, armor, regen, thorns, speed, crit, cooldown cut, lifesteal, area, luck, damage and coin gain, with modifiers and caps.
- **Weapons:** trinkets boost every weapon and armor (`computeBoosts`), and trinket procs feed the stacking effects. Weapon damage, area, crit and cooldown use all of it.
- **Abilities:** all 16 work: Bulwark, Frost Nova, Retaliate, Swiftness, Ember, Vigor, Greed, Shade, Fury, Giant's Might, Stormcall, Lantern Light, Ward, Bloodthirst, Arcane Bolts and Rebirth.
- **Gems:** twin, leech, might, haste, keen, vast, the 4 elements, fortune, and Ascendant scaling past floor 5.
- **Drops:** from monsters (gear, gems, hearts, elder chests), bosses (rare item, own gear, gems) and chests (luck-rolled).
- **Sockets:** weapons get 1–3 sockets by rarity until crafted wands exist.
- **HUD:** a gear row, plus a character panel on **C** showing stats, gear, abilities, tribe sets, procs, weapons and gems.

## Part 5 (done): inventory, pack and Vault

- **Armor Sack:** a 5×5 grid (expandable to 8×8 once the merchant is ported). Everything in it counts toward your stats, as in the current JS build, where every item is 1×1.
- **Pack:** 54 slots. Walking over loot puts it in your pack, with a warning when the pack is full.
- **Hands:** main and off-hand weapons.
- **The Vault:** 48 slots and kept through death. It sits in the first room of floor 1 until Aldmoor is ported, and is saved to disk in the saves part.
- **Inventory screen (I):** click to pick up and place (swaps when the slot is taken), right-click for quick moves (equip, unequip, store, socket), drop a gem on a weapon to socket it, and press X to drop items on the floor. Item details show stats, modifiers, enchantments, traits, sockets, abilities, procs and tribe. The game pauses while the screen is open.

## Part 6 (done): saves and title screen

- **Save slots:** 5 of them, each with the run (floor, coins, kills, health, hands, Armor Sack with positions, pack) and the slot's progress (Vault, best floor). The creature codex and life stats are shared across slots. Files are JSON in `user://` and are written atomically, so a crash mid-save can't break a slot.
- **Autosave:** on every floor change, every 60 seconds, when you close the inventory, when you pause, and when you close the window. Esc then Q saves and returns to the title.
- **Death:** removes the run but keeps the Vault and best floor, like the JS game.
- **Title screen:** Continue, New game and Delete (asks twice) for each slot, with a dungeon slowly turning behind it.
- **Loading:** every loaded item is checked and repaired (`Saves.fix_item`), so a damaged or old save can't crash the game.
- **Importing old saves:** `tools/export_electron_save.js` reads the Electron build's Chromium LevelDB (from a copy) and writes `import.json`. **Import old saves** on the title screen converts JS items (`pats`, `eq.atk`, `L.w`, `grid`, `bag`, `prog.vault`, `fd-best`, `fd-codex`, `fd-life`) to this game's format.
- **Tested:** a full save/load round trip (29 checks), death, and importing from a fake Chromium LevelDB built in the old game's format.

## Part 7 (done): 3D monster bodies

- **Art:** the game's own pixel art is exported to `data/sprites.json`: 18 body maps (`PXM`, coloured per monster with the JS palette rules), the elder/boss crown, and the 9 hand-placed 32×32 boss pictures (`BIG`).
- **Bodies:** `fdPuffGeo` is ported (`scripts/puff.gd`). Each picture becomes a rounded 3D body via a chamfer distance field, with front, back and side walls and the same shading, emission and alpha cut.
- **Speed:** one shape is shared by all 8 colour variants of a body (44 shapes in total). All shapes are built during the first second on the title screen, so none are built during play. One shader material is shared per monster picture, with tint and hit flash as per-instance parameters, so draw calls stay low.
- **Animation (`en3dTick`):** bodies turn toward you a little slowly, waddle when walking, breathe when standing, rear back before attacking, lean into charges and leaps, and flash on hits. Status tints, a soft shadow blob, burrowing and exile are kept.
- **Not yet:** the rigged characters (`FDRig` in `chars.js`, which the JS game uses for some kinds on High graphics) come with the townsfolk bodies in Part 18.

## Part 8 (done): dungeon extras (`scripts/extras.gd`)

- **Spike traps** (`placeTraps`/`trapTick`): 2–12 per floor on a 2.6 s cycle. They hurt 6×DIFF, and jumping avoids them.
- **Secret rooms** (55% of floors): a 3×3 room behind a cracked wall. Press **E** at the crack to break it; inside are a gold chest and coins.
- **Doors** (`computeDoors`): they slide up into the ceiling as you or monsters come near. Walking into the boss hall wakes its guardian and locks the hall's doors until it falls.
- **Swarm rooms:** 2–3 spawner portals on the walls keep letting fast monsters out (up to 5 each). Two hits shut a portal down, and it drops coins.
- **Elevator** beside you on every floor: ride to any floor you've reached, keeping everything you carry. The ride up to the surface comes with the town.
- **Mob Rush** (1 floor in 30 past floor 10): a sealed 40×40 arena with waves of 30/45/60 monsters (35 alive at most), then a champion boss, 3 gold chests, and the stairs open.
- **The Colossus:** every 10th floor. It has ten stages and wakes further as you fight it: 1 to 5 on floor 10, 6 to 10 on floor 20, fully awake below (until 23 Dec 2026 its stage was floor ÷ 10). The statue is built from blocks, and woken parts are veined flesh while the next part to wake is cracked. It has all 13 powers: quake rings (jump them), falling stone, both fist slams, boulder toss, fissure stomp, leap smash, stonelings, core beam, spike volley, eye-of-ruin orbs and lava, meteors, and wing gust. It walks once its legs are free, enrages at half health, scales its damage to your max health and armor, and breaks apart block by block when it dies.
- **Difference from the JS game:** there, the Depths end at floor 20 (`MAXF`). Here the story ends there too (the ending plays when the Colossus on floor 20 falls), but the dungeon keeps going as Endless mode, and the Colossus returns every 10th floor, stronger each time.

## Part 9 (done): Aldmoor (`scripts/town.gd`, `scripts/stations.gd`)

New Game now starts in Aldmoor, a compact walled town under open sky: timber houses with keepers at their counters, the castle wall, a Site of Grace and a well. The JS game's full 80×80 Aldmoor with castle halls and the Coin Cave arrives with the open world in Part 11.

- **Merchant:** buy from a restocking stock of a potion plus 6–7 items and sometimes a gem (`makeStock`). Sell at 30% (one click sells all junk), reforge for a new modifier, and expand the Armor Sack up to 8×8 (`gupCost`). Prices use `price`/`shopF`, so they rise with depth.
- **Enchanter:** three offers per weapon, an `enchCost` price, 2 slots (3 at Epic+) with the oldest replaced when full, and new offers for 20 coins.
- **Gambler:** double or nothing at 47%, stake an item for a 45% shot at one rarity higher, or upgrade in place (70/55/40/25/12%).
- **Site of Grace:** 9 attributes with `lvCost` prices and half value past 40 points. Levels belong to the save and survive death.
- **Royal Treasury:** deposit and withdraw, safe through death, with 5% interest every time you come back up.
- **Hall of Trophies:** each named boss killed on a 5th floor adds +3% damage (up to 3).
- **The Vault** stands by the castle wall.
- **Stair-Keep:** stairs to floor 1, or the lift to any floor reached. The elevator in the Depths can now **Ride up to Aldmoor**.
- **Potions:** start with 2, **H** heals 40% and puts out fire and poison, and the merchant sells more.
- **Saving:** in town too ("In Aldmoor · Level N…" on the title). Levels, treasury, trophies and stock are all saved, and the Electron importer brings over levels, treasury and trophies.
- **Tested:** `tests/towntest.gd` makes 28 checks covering every station, the round trip, interest, trophies, saving and continuing in town, and potions.

## Part 10 (done): crafting (`scripts/craft.gd`, `data/mats.json`)
- All 260 materials from the JS game (MLINES → MATS: Grassy Plains, Whispering Forest, Frostreach, The Burning Wastes, Celestial Heights, Sunscorch Desert, The Shattered Plains), rarity 0–7 including Satanic and Divine, roles body/core/infuse, boss trophies, and their 12×12 pixel icons (MSH/MSHAPE).
- The Pouch: 24 slots of 99 (POUCHMAX/PSTACK), shown in the inventory. Saved with the run; the old game's pouch and forged parts import too.
- The Crafting Table in Aldmoor: forge a Head, Guard, Grip and Charms, mixing up to 3 materials per part (mixMat), paint each part's 16×16 drawing (or use its starting shape), then assemble. You pick what it shoots, its movements (homing, bounce, split, pierce, orbit, multishot, giant, swift) and effects, all capped by rarity (CMAX*). Stat points (CPTS) go on six sliders (damage, attack speed, crit chance, crit damage, size, lifesteal). Melee weapons get a swing size (SLASH). The finished weapon keeps its drawing as its icon.
- Smithing gates (SMREQ, smMax) use the Smithing attribute from the Site of Grace.
- The Guide (Guide button at the table): the rules and every material, land by land.
- The Material Trader stall in Aldmoor: buys basic materials, sells anything for a third (matPrice).
- Materials drop in the Depths for now: 5% of kills (15% from elders, plus luck), 2–3 from bosses with a chance of a boss trophy, and more from chests. Floors 1–10 give Grassy Plains materials, 11–20 Whispering Forest and so on (the wild lands come in Part 11).
- Crafted casters (bolt, beam, chain, nova and the like) are wands, which hold more gems (rWandSlots: 1/2/3/4/5 by rarity). Other weapons keep the stand-in socket count until the Wand Shop.
- Homing, bouncing, splitting and orbit blades now work on player shots.
- Test: `-- --crafttest` (34 checks).

## Part 11 (done): the open world (`scripts/wild.gd`)
- Aldmoor's new West Gate leads out into the wild lands. The world uses the JS game's layout: lands of 2100 tiles in a 4×4 grid (landOfBlock with wandering borders), with Aldmoor in the Grassy Plains at the centre. The Whispering Forest lies to the west, Frostreach to the north, the Burning Wastes to the south, then Celestial Heights, Sunscorch Desert, the Shattered Plains and the Wyrmreach, with the sea around the edges.
- Ground tiles come from the same noise as the JS (`wh2`/`vnoise`/`fbm`, 32-bit exact, genRows rules for water/lava, flowers, trees and rocks), so nothing is stored for the whole world. 32×32-tile chunks are built on worker threads around you (about 13 ms each, off the main thread): one ground mesh with flat-shaded vertex colours, an animated water/lava surface, and one MultiMesh per tree kind (oak, big oak, pine, dead, crystal, cactus) and for rocks. Chunks more than 4 away are dropped.
- Hills (hillN) and ridged mountains lift the ground. The game's logic stays on the flat tile grid, and `Wild.gy(x, z)` lifts what you see (you, monsters, shots, pickups, effects). Steep mountain tiles are solid. Hills flatten at shores, along the road and around Aldmoor.
- Water: walk in and you swim, at 55% speed, sunk to your chest, with a blue tint. Lava is solid.
- Aldmoor's walls, towers, banners and gate from outside; a road runs west from the gate. Press E at the gate to go home. You come in at the West Gate.
- Wild monsters (wildTick): up to 16 around you, from the land's own bodies and elements (WBIO bodies/noel), at the land's level (WBASE level plus distance from Aldmoor). They spawn 22–34 tiles away and vanish past 52; none spawn near the gate.
- Materials drop by the land you're in (rollMat at the monster's level). The Depths keep their floor-based lands.
- The HUD shows the land, its level and swimming; the minimap shows the ground around you.
- Saves remember that you're in the wild and where; Continue puts you back there.
- Test: `-- --wildtest` (32 checks).

## Part 12 (done): sky, day and night, weather, nature and wildlife (`scripts/sky.gd`, `scripts/fauna.gd`)
- A sky shader over Aldmoor and the wild lands: a gradient from horizon to zenith, a sun disc with glow, the moon, twinkling stars that turn slowly at night, and drifting fbm clouds.
- The day-night clock (DAYLEN 480 s, port of dayTick): the sun and a pale moon light move across the sky, and fog, ambient light and sky are tinted from night blue through orange dawn and dusk to clear day. The wild's land fog colour is mixed in. The time of day is saved, and the HUD shows the clock.
- Weather by land: rain (with lightning when it's heavy) on the plains and in the forest, snow in Frostreach, ash in the Burning Wastes, dust in the desert. It eases in and out, darkens the sky and light, and pulls the fog in. The particles follow you (CPUParticles3D, so the Compatibility renderer works too).
- Nature in every chunk (port of the JS tuft/bush/peb/log): grass tufts in the plains and forest, bushes, pebbles and fallen logs as coloured MultiMeshes. Tufts and pebbles cast no shadows and fade out past 60 m.
- Harmless wildlife, up to 8 around you, chosen by land: rabbits and hares that hop and bolt, deer that graze and run, birds, doves and vultures that circle and scatter, fish that leap in lakes, and lizards in the desert.
- The Depths have no sky, weather or wildlife.
- `-- --wildtest` now has 40 checks.

## Part 13 (done): the kingdoms (`scripts/realms.gd`, `scripts/realm_world.gd`, `scripts/realm_ui.gd`)
- The five kingdoms of the JS REALMS sit where they did in the original, one in the heart of each land: Thornwood (forest), Frosthelm (frost), Cindergate (Burning Wastes), Lumenspire (Celestial Heights) and Sandhaven (desert), with Aldmoor at home.
- Each kingdom is a 44×44 walled town with a gate in every side, a keep with towers, six houses, guards at the gates, lamps, a crafting table, a material trader and its ruler on a dais (realmBuild). It's built when you come within 200 tiles and put away when you leave. No wild monsters spawn inside the walls.
- The layout is worked out once at start (about 0.2 s) as tile stamps per chunk, so the threaded chunk builder only stamps them in. That covers the walls, plazas and houses, each kingdom's dungeon (a dunPlan port, seeded per kingdom), and the roads: the wandering 3-wide roads out of Aldmoor's gate to every kingdom along the JS waypoints, and from each kingdom to its dungeon, with bridges over water. The hills flatten along the roads and around kingdoms and dungeons.
- Dungeons: a roofed maze of rooms lit by torches. Walking in fills its rooms with the land's monsters at the land's level +14, puts chests in four rooms and wakes its master in the deepest hall when you come within 11 tiles (Grimbark, Hrimvald, Azrakel, Seraphiel, Ankhotep). Beating the master gives materials (sometimes a Divine one), coins and a potion, grows the kingdom, and keeps the dungeon clear for 30 minutes. It's dark inside.
- Rulers (and King Aldric, now on a dais in Aldmoor's plaza) hold court:
  - Pledge your sword: each level of your kingdom after the first gives +1% damage and +3 max health.
  - Donate coins and take royal tasks: slay N monsters in the land, or clear its dungeon. Claim the reward when it's done.
  - See all six kingdoms' levels, people and soldiers. Kingdoms grow on their own, even while you're away (realmTick, capped at two days).
- Diplomacy (dip*): relations between every pair start from the JS DIPBASE. Every 45 s events happen (caravans, gifts, joint fights, border clashes, insults and outrages), and relations drift back toward the base. War breaks out only after dreadful relations and piled-up grievances; battles are fought until a tribute peace. The court shows the relation table, wars and news.
- Saved in the slot's progress: pledge, kingdom levels, task, cleared dungeons and diplomacy.
- Fix: leaving the wild no longer waits on chunk builds still running (that could deadlock with the renderer); their results are thrown away when they land.
- Test: `-- --kingdomtest` (41 checks).

## Part 14 (done): the Titans and the great bosses of the plains (`scripts/realms.gd`, `scripts/realm_world.gd`, `data/titans.json`)
- All 18 TITANS from the JS (Elderbark, Vespera, Medusa, Rhinoclaw, Glacivar, the Kraken, Count Vorlath, Ignaroth, Magmaw, Grimwing, the Drowned God, Zahir, the Chronomancer, Nyx, the mech, Kagemaru, the skeleton army and the bronze colossus).
  - Each has an arena deep in its own land, at least 170 tiles from every other place and 420 from Aldmoor, placed by a seeded search.
  - Each arena is a clearing with a stone floor, a ring of twelve standing stones, braziers and its name in the sky. The land flattens around it.
- Waking a Titan (titanStart/titanTick): come within 22 tiles. It fights with its own kit (Enemy now takes a monster's `kit` over its body's) and has 7000 base health scaled to the land's level +16.
  - 8 of its horde rise around it, more come every 1.5 s (up to 16), and the HUD counts them.
  - Every 12 s it roars, calling them in and healing them 30% (8 s once it's below 40%).
  - It slowly heals. Run more than 75 tiles away and the fight resets.
- A fallen Titan gives 5 materials of its land, a big pile of coins, two rare items and two potions. Its horde crumbles, and it rises again in 1 hour (remembered in the save).
- The four lairs of the plains (lairStart/lairTick), on roads from Aldmoor:
  - The Goblin Warcamp: 100 goblins, then Grubnak the Goblin King.
  - Uzgar's Stockade: a palisade, with 6 elder goblins.
  - The Dragon's Crags: a ring of crags open to the south, with Ignathrax the Elder Dragon.
  - The Devil's Pit: lava pools and black pillars, with Malphas the Devil.
  - Each gives its LAIRLOOT trophies, materials, coins and a potion, grows Aldmoor, and returns after 40 minutes.
- Standing stones, crags and pillars are a new solid tile drawn as stone columns in the chunk MultiMesh. No wild monsters spawn in arenas or lairs.
- Test: `-- --titantest` (24 checks).

## Part 15 (done): the Shattered Plains (`scripts/shattered.gd`, `scripts/wild.gd`, `scripts/realms.gd`)
- Chasms (spCell/spF): the Shattered Plains super-land (four lands, south-east) is broken into plateaus by 6-deep chasms along the borders of a jittered grid, with bridges across the middle of most borders. Hills are off there.
  - Chasms are drawn with dark floors and sheer walls (both faces); bridge decks have their underside showing.
  - Ladders (ladderAt) sit at chasm edges as a MultiMesh.
- Two levels: press E at a ladder to climb down into the chasms or back up. Down there only the chasm floor and the space under bridges are open, and the plateaus are walls. Its own creatures live there (30% Voidbringers), and sometimes a Chasm Leviathan. It's dark, and the HUD says "The Chasms". The save remembers which level you're on.
- The ten warcamps of the highprinces (spPlan): a 25-radius plateau with a palisade and four gates, and bridges out to the next plateau in each direction. When you come near, each is built with tents and a great tent in the prince's colours, banners, a fire, the prince to speak with, and up to 10 soldiers from its garrison (saved; 240 to start, regrows to 300).
- Soldiers (a light allyTick): swordsmen and archers go after Voidbringers within 30 tiles of their post, and Voidbringers wound them back.
- Voidbringers (voidM/vbSpawn): soldier, caller, wraith, brute, crawler and skull, recoloured to the void, plus the Voidbringer Lord.
  - Raids (raidTick, every 55–100 s on the plains) march on the nearest camp through its gate, or on you. 30% of wild spawns there are Voidbringers, and they sometimes drop void ash.
- Heartgem cocoons (cocoonSpawn/cocoonTick, every 2–3.5 min, up to 3) rise on a plateau 40–85 tiles away, with a raid racing for them. Crack one for 2–3 heartgems, coins and an item. Left alone for 4 minutes with no soldiers near, it hatches a Voidbringer Lord, or a Chasm Leviathan 15% of the time.
- Chasm Leviathan (LEVIM): 8000 base health with its own kit. It rarely hauls itself onto the plateaus, and hunts in the chasms. It drops a heartgem, carapace, 3000 coins, a top weapon and a potion.
- Fixes:
  - Chunk building on worker threads now only makes arrays (normals and MultiMesh buffers included). Meshes are made on the main thread, which removes a renderer deadlock and an exit crash.
  - The game waits for builds still running when it closes.
- Test: `-- --shatteredtest` (29 checks).

## Part 16 (done): caves, ruins and houses (`scripts/places.gd`, `scripts/realms.gd`, `Game.enter_cave`)
- Laid out once with the rest of the world (about 0.3 s in all), each place far from every other, as in the JS plan:
  - 20 caves and 12 ruins in each of the seven lands.
  - 3 houses in each of the six home lands, named as in the JS (Meadowbrook Cottage, Fernhollow Lodge, Snowpine Cabin, Emberhold, Sunspire Retreat, Oasis House).
- Caves (caveOps/caveWalk): a rocky mound of stone columns, tallest in the middle, with a tunnel in its south face, a rock lintel, torches and darkness inside.
  - Walking to the end of the tunnel takes you inside: rock halls in the land's cave colours (CAVEBIO), full of the land's monsters at its level, with an elder guardian in the deepest hall and two chests. Materials drop 1.8× as often in caves.
  - The stairs lead back out to the cave mouth. A save made in a cave continues at its mouth.
- Ruins: a broken ring of standing stones with four pillars round a stone floor.
  - Come within 45 tiles and a gold chest appears, watched by 2–3 elder guardians of the land at its level +4.
  - An opened ruin stays empty for 30 minutes (remembered in the save).
- Houses (homeOps/homeMesh/homeClaim): a 10×10 house with a door and a path, a roof in its land's colour, a bed, a chest, a table and a lamp. Its sign says whether it's free to claim or yours.
  - Claim it at the door. Its chest opens your Vault, and its bed lets you sleep till dawn, fully healed.
  - Teleporting home from the world map waits for the map (Part 20).
- Test: `-- --cavetest` (21 checks).

## Part 17 (done): the guild, quests, journal, achievements and bestiary (`scripts/quests.gd`, `scripts/book_ui.gd`, `data/journal.json`)
- The Adventurers' Guild (guildD/gRank/gQuest/gBoard/guildClick): a Guild Master on a stall in Aldmoor's plaza and in every kingdom, with a notice board.
  - The board offers six quests around your rank, fresh every 15 minutes, or sooner for 200 × (rank + 1) coins. You can carry three.
  - Quest kinds:
    - Slayer: N of a body, anywhere.
    - Hunt: N monsters in a land.
    - Gather: N of a material, from your Pouch.
    - Bounty: a named elite with 4× health appears when you come near its mark.
    - Bandit camp: five bandits; clear them all.
    - Boss: a Titan or a lair boss.
    - Deep hunt: a Chasm Leviathan.
  - Rewards are coins, guild points and sometimes an item.
  - Ranks run F to S (GRP thresholds). Each rank gives +3% damage and +5% coin gain.
  - Escort quests and hireable companions are left for later: they need the wagons and companion AI.
- The Journal (jrAdd/jrTick/jrPage): all 36 JS entries.
  - Lands and kingdoms are written as you reach them.
  - The Shattered Plains entries come as you meet the Voidbringers, the chasms, a Leviathan and the cocoons. Highstorms come with heavy rain.
  - The guild entry comes when you take your first quest, and the Shardblades legend after a Titan falls.
  - The 16 torn pages come from ruin chests.
- Achievements (ACH/achTick): 22, life-wide in the meta save.
  - Kills, floors, bosses, Titans, surviving a Mob Rush, dashes, secret rooms, an 8×8 Armor Sack, 10,000 coins, S-rank, 10 cleared caves, claiming a house and crafting a weapon.
  - JS ones about pets, fusion and the umbrella wait for those systems.
- The Bestiary (beastsUI): every monster's picture (dark until you've met it, from the codex the game keeps). Pick one for its number, where it appears, how it moves, base health, element, elder note and kit.
- The book opens with J (Journal, Achievements, Bestiary, and your guild card). At a Guild Master it opens on the board.
- Test: `-- --questtest` (20 checks). The town now has 12 stations.

## Part 18 (done): people with bodies and first-person hands (`scripts/folk.gd`, `Game._make_view_model`)
- People (in the spirit of the JS FDBody/FDRig skinned townsfolk): a low-poly jointed body on a node rig (hips, spine, neck, head, shoulders, elbows, hips and knees), built from shared box meshes and materials, so a crowd only costs draw calls.
  - Outfits: villager, merchant (apron), robe (hooded), guard (helm and spear), knight (helm and sword), noble (crown and cape), soldier and archer (bow). Skin and hair colours vary, and a prince's or station's colours recolour the outfit.
- Animation is procedural:
  - Breathing and a looking-around idle.
  - Walking: legs and arms swing and the body bobs, worked out from how fast the body moves, so anything that moves a person animates it.
  - A wave when you come within 2.6 tiles (every 8 s at most, like the JS 'wave' clip).
  - An attack swing.
- Who has bodies now:
  - Aldmoor's keepers, including the Guild Master, and King Aldric on his dais.
  - Every kingdom's ruler, guards, trader and Guild Master.
  - The highprinces and their soldiers. Soldiers swing when they strike a Voidbringer.
- First-person hands (in the spirit of hand.js): a sleeved right hand holds the weapon by its pattern (sword, dagger, axe, hammer, spear, staff with a glowing orb that lights the scene), and a left hand holds the bow and comes up to cast.
  - Each family has its own animation: a sweeping cut, an overhead slam, a thrust, a draw and loose, and a push with the orb flaring.
  - The weapon takes its rarity and element colour.
- Monsters keep their puffed bodies and the waddle, breathe and lean they already had.
- Test: `-- --bodytest` (13 checks).

## Part 19 (done): multiplayer (`scripts/net.gd`, `scripts/net_ui.gd`)
- This is a port of giants.js `MP`/`mpConnect`/`mpMsg`/`mpTick`/`mpUI`/`mpChat` and the relay in main.js.
  - The Node `ws` relay is replaced by Godot's ENet (`ENetMultiplayerPeer`, UDP port 47800, up to 8 players).
  - The host's game is also the relay: whatever one player sends reaches all the others, with `from` added, and `to` sends to one player only.
  - Messages are small dictionaries packed with `var_to_bytes`; objects are never decoded. Position updates are unreliable but ordered; everything else is reliable.
- **N** opens the menu:
  - Your name, which is kept with the save slot.
  - Host a game, which lists the LAN addresses friends can use.
  - Join an address (`ip` or `ip:port`).
  - The player list, "Go to" for each player, and Leave.
- **Y** opens chat. The last 7 lines show in the corner.
- **Sharing, as in the original:**
  - Each player fights their own monsters.
  - Everyone sees each other in Aldmoor and the wild lands as soldier bodies (Folk), each with their own colour and a name and health tag.
  - Other players walk, face the way they look, jump, and swing when they attack.
  - Players are interpolated from 10 updates a second. Anyone silent for 15 s is dropped.
- **Joining and travel:**
  - When you join, the host tells you where they are and you go to them: out of the gate into the wild lands, or back into Aldmoor. You arrive on a free tile beside them.
  - Someone in the Depths, a cave, a kingdom dungeon or under the plains can't be followed.
  - The host's time of day is sent on join and every 10 s.
- **People coming and going:**
  - Newcomers are told who is already there.
  - When a player leaves or loses connection, everyone is told and their body is removed.
  - When the host leaves, every client is disconnected cleanly. Before this was fixed, freeing the ENet peer inside its own poll crashed the game.
- Without hosting or joining nothing is networked, so single player is unchanged.
- Test: `-- --nettest` (33 checks). The game hosts and bare Net peers in the same process play the friends. It covers connecting, hello, where/world, bodies, tags, walking, swings, visibility across lands, the relay between friends, chat, private messages, time of day, travelling to the host in the wild lands, in town and in the Depths, leaving, the host closing, and hosting again.

## Part 20 (done): settings, pause menu, controllers, the soundtrack, the world map and polish
- **Settings** (`scripts/settings.gd`, `scripts/settings_ui.gd`). This ports `SET`, `SROWS`, `SCHK` and `settingsUI`. Settings are kept in `user://settings.json` and take effect at once.
  - Graphics quality has four levels:
    - Low: 60% render scale, no MSAA, no glow, no sun shadows.
    - Medium: 80% render scale.
    - High: 2× MSAA.
    - Ultra: 4× MSAA and SSAO.
  - Sliders: field of view, mouse and stick sensitivity, view distance (stretches each place's fog and the camera's reach), brightness, weapon size on screen, music volume and sound effects volume. Music and sound effects each have their own audio bus.
  - Switches: invert look, head bob, screen shake, damage numbers, minimap, crosshair, FPS counter, soundtrack, keep inventory, fullscreen (also F11) and V-Sync.
  - Keep inventory: dying sends you back to Aldmoor with everything you carried.
  - Reset asks twice. The page lists every key and controller button.
- **Pause menu** (Esc): Resume, Settings, Map, Multiplayer, Journal, and Save & quit to title. The title screen has a Settings button too.
- **Controllers** (`scripts/pad.gd`, port of `padTick`/`padPlay`):
  - The left stick moves, the right stick looks (with the sensitivity and invert settings), RT attacks with your main hand and LT with the other.
  - The buttons press the keys the game already answers: A jump, B dash or back, X potion, Y take or talk, LB swap hands, RB map, Back inventory, Start pause. So every screen works with a controller.
  - The title screen's buttons move with the D-pad or stick, and A presses. Menus made of Godot controls move and press on their own.
  - Touch controls were left out: the Windows build is for keyboard, mouse and controllers.
- **Soundtrack** (`scripts/music.gd`). This ports `TRK`, `TRKT`, `TRKNOW`, `trkMood`, `trkNat`, `trkPick` and `trkTick`. All 133 tracks are in `res://music`.
  - 34 moods are picked from where you are and what's happening:
    - The title screen.
    - Aldmoor by day and by night, the castle and shops, and a claimed house.
    - Each land, night in the open lands, the sea, storms, caves, the chasms and kingdom dungeons.
    - Depths floors 1–15, 16–40 and 41+.
    - Fights (lingering 6 s), dragons, the warcamps' war, a boss, the final boss (floor 20), the Colossus, a Leviathan and the great lairs.
    - Each Titan's own theme, the quiet before a boss, a victory theme when a Titan falls, and a death sting followed by something sad.
  - A mood never repeats its last song. Songs cross-fade. Fights and bosses cut in at once, and calmer moods wait 2.2 s.
  - A song you leave resumes where it was if you come back within 2 minutes. A missing file is skipped.
- **World map** (M, `scripts/worldmap.gd`):
  - The whole 8,400-tile world at one pixel per 32 tiles. It is drawn once on a worker thread at start and cached in `user://worldmap_v1.png`. Water and lava come from the same rule as the terrain.
  - It marks the kingdoms and their dungeons, Aldmoor, the 18 Titans (greyed once slain), the 4 great lairs, the warcamps, caves, ruins, houses (yours in gold), friends in multiplayer, and you as an arrow.
  - Drag to pan and scroll to zoom.
  - Click a house you own to go home. This is refused for a house that isn't yours, in a boss, Titan or lair fight, with monsters on you, and down in the Depths, a cave, a dungeon or a chasm. This finishes the house teleport left over from Part 16.
- **Polish:**
  - The first-person hands sit lower and further away and scale around their grip with the weapon size setting.
  - The staff's orb is smaller and its light and glow are about half as strong.
  - An `export_presets.cfg` for Windows Desktop is included.
- Test: `-- --settingstest` (48 checks).

## Part 21 (done): the original's real art (`scripts/art.gd`, `scripts/surf.gdshader`, `scripts/weapon.gdshader`, `tools/extract_art.py`)
- `tools/extract_art.py` pulls the original's art out of its 9 art files into `res://art/`. That's 551 files (12 MB of WebP), each with import settings: mipmaps, VRAM compression, and normal maps flagged as normal maps.
  - **20 Blender-baked surfaces** (blender.js): castle, dungeon wall, floor and ceiling, castle floor, plaza cobbles, wood, door, plaster, roof, slate, violet slate, ground, rock, trim, leaf, lawn, window (with glow), ladder and tuft. Each has colour (with the baked light folded in, as `grmBuild` does), a normal map and roughness from the shine map. There's also a grey grass detail made from the lawn.
  - **34 weapon models and their material atlas** (hand.js), decoded as in `hwDecode`.
  - **19 cloth, leather and metal tiles plus 3 beast hides** (chars.js). Each tile packs height, roughness and shade.
  - **Icons** (icons.js): 265 weapon icons, 18 material shapes, and 49 gear renders with their colour masks.
  - **Nature, sky, fx, deco and menu art**: bark, cactus, crystal, water, 6 clouds, the moon, the 16-frame flame, smoke, Aldmoor's and the Depths' banners, the sign board, and the menu panel and button.
  - The Blender statues and the giant hand for Orrin's Silence (later parts).
- **Where the art goes:**
  - **The Depths:** stone walls, floors and ceilings tinted by each biome, real doors and stair steps, and torches with the animated flame.
  - **Aldmoor:** plaza cobbles, castle stone walls, plaster houses with timber frames, tiled roofs, plank doors and wooden stalls, and the tower banners on the castle wall.
  - **The wild:** grass detail over each land's colours (flower tiles are now a hint of colour in the grass), bark trunks and leafy crowns, cactus and crystal skins, Blender rock on rocks and pebbles, bark on fallen logs, and castle stone on Aldmoor's outer walls, house walls and the kingdoms (plaster, timber, roofs, slate, doors).
  - **The Colossus:** Blender rock instead of 16-pixel stone. Its cracked parts glow through the rock.
  - **People:** skin, hair, linen, wool, twill, leather, dark leather, mail, plate and gilded plate. These are laid on with a triplanar shader (the JS `fdTri`/`fdPerturb`) whose height bends the normal.
  - **Your hands:** the real weapon model for each weapon (`fdW3Kind`/`HWK` choose it), coloured like `hwBuild`:
    - Steel brightens with rarity, rare weapons get gold trim, and the element tints the blade.
    - Wood and leather vary by name, and gems and runes glow on rare and elemental weapons.
    - It's sized and held like the block weapon it replaces. Crafted weapons keep the shape you drew.
  - **Menus:** every weapon shows its own picture, and armour, trinkets and shards show the Blender render coloured through its mask (`icnGear`). Materials show their drawn shape in their colour, and the settings, pause and multiplayer panels sit on the original's stone backing.
  - **The night sky** shows the original's painted moon.
- On Low and Medium quality the surfaces drop their normal and roughness maps, and people wear plain colours, as in the original.
- Test: `-- --arttest` (28 checks).

## Part 22 (done): worn gear, the hotbar, two-handed weapons and bare fists (`Player` hands and gear, `scripts/inventory.gd`, `scripts/figure.gd`, `Folk.make_dressed`)
- **Worn gear** (giants.js WORN GEAR, 2026-12-17) replaces the Armor Sack:
  - You wear one helmet, chestpiece, leg armour and pair of boots, two rings, three trinkets, and a shield in the left hand (`WRCAP`, `wrSlot`).
  - The original's 22 helmets, 18 new leg armours (19 with greaves), 6 shields and 13 rings are in `data/items.json`, each with how it looks on you and its icon.
  - Wearing something puts it in its slot and sends what was there to the pack (`autoPlace`).
  - A shield and a left-hand weapon never both, and a two-handed weapon leaves no hand for a shield (`wrFix`).
  - Shields and the Mirror Charm can turn an enemy shot back at its shooter (`defl`/`dfb`, stronger with rarity).
  - Early on (floors 1–3, or fewer than 2 pieces worn), chests, shops and monsters lean toward the armour pieces you're missing.
  - "Fully Dressed" replaces the old 8×8-sack achievement, and the merchant's Bigger Armor Sack is gone, as in the original.
- **Your body shows what you wear:** `Folk.make_dressed` builds you from your gear (`wrLookOf`/`wrDress`), with your skin, hair and loincloth underneath.
  - It shows hoods, caps, kettle hats, nasal helms, coifs, great helms and crowns.
  - It shows robes, mail, leather jerkins, gambesons and cuirasses with pauldrons; cloth, leather, mail or plate legs; leather, plate or sandal feet; shields; cloaks; gloves; and belts.
  - The inventory shows the figure turning in a little picture (`wrFigure`), rendered by a SubViewport only while the inventory is open.
- **The hotbar** (BATCH 1: `rHotFix`, `rHotSelect`, `rHudTick`): 9 slots on screen, with your left hand beside them.
  - The mouse wheel or 1–9 picks a slot, and a weapon in the chosen slot is in your right hand. The name shows for a moment.
  - A weapon you pick up goes into the first empty hotbar slot. The controller's LB swaps hands.
- **Two-handed weapons:** the original's 11 (Greatsword, Warmaul, Greataxe, Halberd, Zweihander, Great Scythe, Titan Maul, Dragon Cleaver, Executioner Greataxe, Worldbreaker Maul, Moonreaver Scythe) hit 1.3–1.7× harder.
  - The left hand rests while you hold one, and comes back when you pick a one-handed weapon.
- **Bare hands** (`rspFistOn`/`rspFistTick`): with nothing in your hands you punch: a quick blow in front of you that grows stronger as you go deeper.
  - Your hands show in first person, and every life starts this way.
- **The original's keys:** E opens the inventory, G takes, opens and talks, and I still opens the inventory. The prompts read "[G] ...". The controller's Y presses G and Back presses E.
- **The inventory screen:**
  - Hands (right and left, or the shield), the hotbar, and worn gear round the picture of you. The pack, pouch and Vault are as before.
  - Drag onto any slot. Right-click wears armour and rings, puts a weapon in the hotbar, or puts things away.
- **Old saves:**
  - Two hands become hotbar slot 1 and the left hand.
  - An Armor Sack keeps its best piece per slot, and the rest goes to the pack, with a message.
  - Electron imports read the newer builds' `hot`/`hsel` and the left hand.
- Test: `-- --geartest` (41 checks). The other tests now give the player a sword where they need one.

## Part 23 (done): skills and EXP, stamina and mana, the Level Up page, the dodge roll, graves
Ported from BATCH 1 and 2 (v121) and #67.
- **scripts/skills.gd (Skills):**
  - The 12 skills plus Smithing (RSK, max 150) and EXP. The level curve is rXpNeed = 50·L^1.55, with 2 points per level.
  - Kill EXP follows rXpKill: 6·(1+level)^1.25, ×10 for bosses, ×3 for elders.
  - The stats come from lvStats, and damage multipliers from rSkMul.
  - Also here: mana and stamina costs, Charisma prices, and respec at round(200·L^1.4) coins.
  - Magic power follows #67: 1 + 0.15·√mp, growing with every spell.
  - Migration (rSk): the old coin-bought Site of Grace attributes become skills, and unknown ones are refunded as points. Smithing stays in prog.lv.
- **player.gd:**
  - Stamina and mana: 32/s regeneration, slower for 0.55 s after use; you're exhausted until a quarter is back.
  - Shift: a tap under 0.26 s rolls, and holding it sprints (×1.55, 16 stamina/s, wider view).
  - The dodge roll lasts 0.34 s with 0.42 s of invulnerability and a camera tumble, costs 18 stamina, and both scale with Agility.
  - Heavy attack: right click with a two-handed weapon. It has ×1.75 cooldown and ×2.4 stamina, shakes the ground, and (port choice) hits 1.75× as hard.
  - Dexterity potions.
- **graves.gd (Graves):**
  - When you die, your pack, hotbar, left hand, pouch and coins stay in a sack under a beam for 10 minutes (at most 5 sacks).
  - On a floor of the Depths the sack waits by where you come in; a sack from a cave waits at the cave mouth.
  - Walk up to it to take everything back.
  - The HUD shows a countdown line with a distance and an arrow.
  - Dropped coins and loot fade after 10 minutes and blink for the last 30 s.
- **Dying:** the run is no longer over. You wake in Aldmoor with the "You died ..." card, and worn gear, skills, the Vault and the Treasury stay.
- **The Level Up page** replaces the Site of Grace's coin levels. It has +1/+5/+10 per skill and an "Unlearn all" button that you click twice. It opens from the inventory's button and from the Site of Grace.
- **The HUD:** stamina and mana bars over the hotbar, an EXP bar, the level, points and magic power, and floating +EXP.
- **Saves:** prog.sk, prog.mp and prog.graves are saved, and the Electron importer reads sk.
- **tests/skilltest.gd:** 50 checks. The savetest and towntest were updated for the new death and levels.

## Part 24 (done): wand gemstones and spells, wand woods, Orsolya's Wand Shop
Ported from BATCH 4 (v123).
- **scripts/wands.gd (Wands):**
  - RGEM: 12 gemstones (the old gem kinds renamed and recoloured). RSPL: three spells each, by rarity tier.
  - RWANDS: 8 woods, added to the weapon list with wand=true. Slots run 1/2/3/4/5/5/5/5.
  - Wand-making materials: 8 woods and 8 spell cores, the "arcana" line. They drop from 5% of kills, with the tier set by monster level / 16.
  - Gem icons: a cut stone drawn in its colour, with sparkles by rarity.
  - Casting (rCast): hold a wand, keys 1–5. Mana costs base × (1+0.15·rarity) × Arcane. Cooldowns are cut by Arcane and Dexterity, and casting grows your magic.
  - Damage is the wand's × the spell's × (1+0.25·rarity). Heal restores 18% (+3% a rarity) × Faith. Rarity 5+ makes the spell big, and "*" picks a random element.
  - The shop stock is four wands (Common to Epic) with gems already set, changing every hour. Prices use the original's tables × (1+0.02·cleared) × Charisma.
  - migrate(): gems come out of non-wand weapons into the pack on load and are renamed.
- **Gems no longer power weapons:** sock_fx returns nothing, as in the original. The inventory points you to the anvil.
- **Town:** Orsolya's Wand Shop stall and a glowing magic anvil in the plaza (13.5–15.9, 24.6).
- **Stations "wands":** tabs for Buy a wand, Buy gems, Magic anvil (choose a wand, take gems out or set them in) and Craft a wand.
- **HUD:** the spell bar over the hotbar while you hold a wand, with cooldown numbers and a tint when you're short of mana.
- **tests/wandtest.gd:** 31 checks. The towntest, crafttest and savetest were updated (14 stations, 276 materials, gems out of weapons).

## Part 25 (done): characters, ages, Hardcore, Lefisha's Lounge, "who are you playing as"
Ported from BATCH 3 (v122), with the original's later Part A and #67 changes. Those removed childhood, chores, the magic window and the tutorial, so they aren't ported.
- **scripts/chars.gd (Chars):**
  - Stores up to 5 characters in user://chars.json. Character 1 is Sir Knight, who keeps the old save names, so old saves are his.
  - Each character has slot_N_cK.json and prog_N_cK.json. The world keys (giants, ruins, dip) live in world_N.json, shared by everyone in the slot (Saves.load_prog/save_prog fold them in and out).
  - Ages run 16–100 at a year every 2 hours, with birthday messages. Elders get rAgeF (up to −21% health and −35% speed at 95); Chars.stats is applied in recompute.
  - Starting points come from rAgePts. Tears of Immortality, Hardcore deaths, create/remove, and the body look (elders go grey, teens have no beard).
- **Magic power is the character's (c.mp)**, as in the original. Older saves' prog.mp moves onto the character.
- **scripts/lounge.gd:**
  - A 3D hall: marble floor, 12 golden columns, clouds and falling petals, with Lefisha in white on light behind you and your new self turning in front.
  - The panel sets name, age (±1/±10 and a bar), build, skin and hair swatches, hair and beard, starting skills (age points), and Hardcore. Lefisha's five lines play as captions.
- **Title:** "Playing as …" with a Characters (n/5) list (Play, Delete asked twice, make a new one). A brand-new player's New game opens the Lounge first.
- **Level Up page:** a character card (stage, age in years and months, immortal, Hardcore, magic power) and the Tears (asked twice).
- **Hardcore death:** the character is marked dead, their saves are deleted (the world stays), and a "… has fallen" screen shows.
- **Folk:** build scaling, beard, and the hair on/off switch for the inventory figure.
- **Import:** the old build's fd-chars come over, and old slots go to character 1.
- **tests/chartest.gd:** 34 checks.

## Part 26 (done): the Forge, part 1
Ported from v126 stage 3 and stage 4's wear.
- **scripts/forge.gd (Forge):**
  - prop(): 8 properties for every material from its family (LN), tier and name. Dragon, titan and ancient parts get bonuses. A name-seeded jitter makes them the same every time.
  - BP: 34 blueprints. slots(): the parts each blueprint has, what each may be made of, how many, and the least it needs.
  - PREP: preparation options.
  - eval(): rfgEval and rfgEvalArm, giving hardness, weight, flexibility, conductivity, purity, durability, stability, quality, grade, rarity, damage, speed, crit, and armour stats. It also checks element clashes, Smithing gates, the Intelligence or Smithing needed for enchanting, and the cost.
  - make(): rfgForge and rfgMakeItem. The item is built before anything is used up, and the design goes into the journal (prog.forgeJ).
  - xp() (rfgXP): Smithing levels from forging and repairing.
  - Forged armour bases f{helm,chest,legs,boots}_{L,M,H} and fshield_{S,M,T} (special, so never looted).
  - Wear: weapons lose 0.25 a strike (broken weapons hit for half). Armour loses 6% of the damage taken (broken armour gives half its stats).
  - repair_cost/repair: the item's own kind of material, at least as rare, plus coins.
- **scripts/forge_ui.gd:**
  - The ten-step window with Master Brandt's tips and a live summary (grade, rarity, numbers, property bars, and the last material looked at).
  - Material chips with icons, preparation choices, the anvil minigame (bellows heat for 3 s, then five strikes, using Space or a click), reinforcement, enchanting with a gemstone or elemental material, finish (polish, decoration, wrap, name), inspect and forge.
  - A Repair page, and an "Old Crafting Table" button.
- **Wiring:**
  - The town's Crafting Table opens the Forge.
  - Durability shows in the inventory.
- **Also fixed:** the Colossus could crash on death if its body was already gone.
- **tests/forgetest.gd:** 41 checks.

## Part 27 (done): the Forge, part 2
Ported from v126 stage 3 (specializations, synergies, journal) and stage 5 (forge sites, Brandt's apprenticeship, the Weaponsmith and the Armorer).
- **forge.gd:**
  - SPEC: 5 crafts. The first opens at Smithing 10 and the second at 25 (prog.forgeSpec), with a respec for 500 coins. There are 10 specialist blueprints.
  - _post() (rfgPost) applies the specialization bonuses, the Runesmith's enchant +5% and halved clash penalty, and site bonuses: quality, element, the land's material +10%, durability, and working one or two rarities above your skill.
  - The 12 SYN synergies are tested and applied. New ones are discoveries (prog.forgeSyn).
  - SITE: 7 great forges. LESSONS: Brandt's 9 lessons (prog.forgeL), tracked through forgeStats (open, mini, rep, made) and forgeSeen.
  - SHOP: shop_stock() forges each shop's daily stock in a simulated mode (no owning, no skill gates); shop_repair_cost().
- **forge_ui.gd:**
  - Pages: Forge, Repair, Journal (designs, synergies with hints, materials examined by kind, great forges), Crafts and Brandt.
  - Forging at a site shows its name and colour.
  - The summary lists synergies and your craft.
- **Realms._places:** one great forge in each of its six lands, shown as a stone hearth under an arch with a crystal glowing in the land's colour (Places._build_forge). Walking within 45 tiles finds it, and G forges there.
- **The Depths:** past floor 8 (not boss floors), there is an 18% chance of an Ancient Dwarven Forge in a room.
- **Aldmoor:** the Weaponsmith (Hagen Ironhand) and Armorer (Osric Mailwright) stalls (Buy, Repair, Use the forge), and Master Brandt beside the forge.
- **Not yet:** legendary blueprints and materials, and lost designs. They're found in the unmapped lands' places (Part 37).
- **tests/forge2test.gd:** 43 checks. The towntest now counts 17 stations. The settingstest music check keeps floor 1's monsters asleep, which removes a flaky failure.

## Part 28 (done): movement
Ported from the original's MV system (mvL/mvXP levels, MVP numbers, terrain, traversal gear, profiles and secrets).
- **move.gd (Move):** made with the player. It saves in prog.mv (masteries, gear owned and worn, profiles, secrets, caches, spires), so old saves load with nothing learned.
  - 7 masteries with EXP from new places (novelty cells), and level perks through f(key) and has().
  - Terrain (grass, road, sand, snow, mud, ice, stone, water) changes speed and grip.
  - Slide, slide jump, jump cut, dash jump, climbing (with a leap and a vault over the top), wall running (wall kick, wall to wall), gliding (dive and flare), swimming (diving, breath, drowning, currents) and the grappling hook (anchors, rope, swing release).
  - 18 pieces of traversal gear in 6 slots, bought in Aldmoor, and 5 profiles.
  - Secrets: stone spires in the wild (a ledge to rest on, a prize on top) and sunken caches.
- **player.gd:** Move takes over movement while climbing, wall running, gliding, sliding or on the hook. The camera tilts and dips for them.
- **game.gd:** X slides and F fires the hook. **hud.gd:** a movement line and an underwater tint.
- **stations.gd:** the Movement page, opened from the inventory.
- **tests/movetest.gd:** about 35 checks.

## Part 29 (done): mounts, stables, pets and third person
Ported from the original's R0 / RSP / RSH / rhc riding system, PETS / petTick / petXP, and RTP third person.
- **mounts.gd (Mounts):**
  - 11 species (RSP) with lands, rarity, speed, jump, taming difficulty and a gift (RAB), and a procedural body for each (port of rModel): body, neck and head, legs with knees, mane, tails, horns, antlers, beaks and wings. anim() ports rAnim: walk, gallop, graze, buck and fly.
  - Up to 4 wild creatures (and horse herds) around you in the open world. They wander and graze, and flee from riders, rolls and swings.
  - Taming (G): the bucking balance needle (A and D), trust that grows faster while you're steady, a throw that hurts, and the Taming skill making it easier. A tamed creature goes to a stable with room and becomes your mount, with some EXP.
  - Riding: speed (spd × bond × Taming × land gifts), gravity (1 / jmp), a higher camera that bucks while taming, hoof dust. Night, sand, water, shadow (foes lose you), healing, fang (+15% damage, in Game.hit) and breath (a cone of fire or frost on each swing).
  - Flight for the Pegasus, Griffin and Ember Dragon: hold Space to climb on wing endurance (20 s + 2 per Flying level), let go to glide. Flying grows the Flying mastery.
  - Stables in prog.rhc ({horse, beast, act, stab}). Old saves load with none. V calls your active mount (rCall) and gets you down.
- **pets.gd (Pets):** a Wisp, Wolf or Bat (prog.pet) that follows at your shoulder, attacks foes in range with line of sight, and levels on kills (every lvl × 8 kills, up to 20).
- **thirdp.gd (ThirdP):** F3 (Settings "tp"). Your dressed body (Folk.make_dressed with your look), scaled to your size, walking, swinging and sitting in the saddle (a new Folk.sit pose). The camera sits behind you and stops short of walls.
- **Aldmoor:** the Stablemaster (Wenna) by the West Gate. Her page (stations "stable") has Horse Stable, Beast Stable and Pets tabs: build, Ride, move between stables, Release (asks twice), adopt a pet. The original builds stables behind your house, which comes with base building (Part 44).
- **The HUD:** a "[G] leap on" prompt, the taming bars, a riding line, and wing endurance.
- **tests/mounttest.gd:** 44 checks. towntest now expects 18 stations. forgetest's broken-weapon check no longer trips on a random crit.

## Part 30 (done): flying families, breeding and wind
Ported from the original's v127 "stage G" (BRDF, brdGenes, brdDress, brdMake, brdNewBreed, the breeding pen and lineage, brdFlyTick, WNDV, the thermal site).
- **mounts.gd:** four new species and shapes: Roc (bird: two legs; climbs to 70 m), Skyreaver, Moonwing (spawns only at night, 15% faster then) and Aetherwing (hover: short legs, a spinning halo, sinks slowly). The Raven griffin coat.
  - Temperament in riding: playful, nervous, aggressive (foes near) speed; protective −8% damage (Player.hurt_by); loyal, curious and independent bond rates.
  - Flight: speed from flight speed and a head or tail wind, ground speed from acceleration; endurance from the genes, the Flying mastery, gear and temperament; spent wings can only glide; a turning rate from the Turning stat; wind push scaled by wind resistance (calm, the Flying mastery, Obsidian dragons); updrafts refill endurance at Flying 6.
  - Wind: one vector for the sky, retargeted every 30–55 s, stronger up high and in storms; wind_at() adds thermal lift and the storm's downdraft over water; wind_name() for the HUD.
  - Young ones can't be ridden; V calls a grown one instead. Growth ticks every 20 s.
- **breed.gd (Breed):** genes (deterministic from the id for old creatures), marks, dress() (patterns, eyes, wing scale and shape, horn, tail, crest, spikes, glow, body width, smaller while growing), compat (same kind, same family, 4 crosses), check, cost, make (seeded by the parents and a saved counter, so a reload can't reroll), mutations (inherited and 6% new), new_breed and breed_make (named automatically), pedigree (prog.brd) and the breed record (prog.brdb, a shared world key).
- **move.gd:** thermal sites (sector 150) with a faint shimmering column; the glider drifts with the wind and rides thermals up.
- **stations.gd:** the Breeding pen tab (pick First and Second, the preview with stat ranges, pair, the newborn's card) and the Lineage view (card, parents, grandparents, young, marks, breeds on record). Stable rows show generation, temperament, growth and a Lineage button.
- **tests/breedtest.gd:** 33 checks. mounttest updated for 15 kinds and the new endurance.

## Part 31 (done): transport
Ported from the original's v127 stage G transport (TRN, trnRide, trnPosts, trnPortUI, the boats, MVSITE.lift, MVSITE.rail, trnCaravanTick). The routes, portals, wagon, boat and cargo live in prog.trn, a shared world key.
- **transport.gd (Transport):**
  - Rides along a route (start_ride, _ride_tick, ride_end): you're carried along the points, high up on a lift, and G gets you down where there's ground. Coach, wagon, caravan, cart, gondola and boat meshes (vmesh).
  - Coach posts outside every realm (Aldmoor's by the gate): found when you walk up; coach fares by distance; your own wagon (2500) with axles and bed (800 × level); cargo runs.
  - Portals: a settlement portal at every post (300), dungeon portals (500, level 5), ancient arches (sector 520, 600, level 8), hidden one-way arches (sector 900, to the far side of the world), your own portal stone (1500, set from the Movement page); the Portal Directory.
  - Boats: landings (sector 200) with a jetty; a rowboat, sailing boat or cog (trade-ins at half); rowing and steering on the water only, running aground steps you ashore; the boat moors where you leave it; ferries between landings you know across one body of water (free with a cog).
  - Cable lifts (sector 380, in the frost, shattered, wyrm, hell and desert lands): three stations on one cable.
  - The Old Line (sector 300): halts linked to their four neighbours, rails toward each, carts at 18 (24 with the greased axle-box).
  - Trading caravans that wander the roads and open the Outfitter anywhere (Move.caravan_shop).
- **move.gd:** the transport site kinds join SITE_K. **player.gd:** carried while riding (no walking, falling, jumping or rolling), rowing in a boat, a higher eye. **game.gd:** G uses the nearest stop or gets you down; X, F and V wait while you're carried. **stations.gd:** the transport pages (Transport.draw) and a routes summary and portal-stone button on the Movement page.
- **tests/transporttest.gd:** 40 checks.

## Part 32 (done): talking to people, part 1
Ported from the original's v124 conversation engine (t5persona, t5parse, t5reply, t5give, t5gossip, t5tip, t5voice, t5tidy, t5open and its chips and gift list) and RINTRO.
- **data/talk.json:** the original's topics and facts, personas (T5WHO), speaking styles, food, hobbies, fears, dreams, secrets, the 48 intent patterns, contractions, the typo vocabulary and all 220 phrase banks, extracted with node from the original source.
- **talk.gd (Talk):** the #symbol#, {a|b} and $value expander and the tidier; personas (fixed ones from T5WHO plus Aldmoor's smiths, Stablemaster, Keeper of Trophies and warden; everyone else worked out from their key); reading what you type (intents, questions, topics, names mentioned, your name, likes, hates, role, feelings, deeds, age, typo fixes); reply() with answers to its own questions, rudeness and apologies, greetings, romance up to engagement (rings come in Part 33), questions about them, opinions of others, topics with true facts, rumours, favours, advice, compliments, jokes, hugs, feelings, an opener by mood, a question back, the style voice, no repeated lines, and the daily limit on what talking alone can win; gifts with values by what they love (coins, potions, materials, items) and favour rewards. Memory lives in prog.rel (per character).
- **talk_ui.gd (TalkUI):** the chat window (header with standing and hearts, the log, five suggestions, Give, Say, Leave) and the first-time introduction pages for 16 stations.
- **game.gd:** T talks to the nearest person (talk_target: town keepers, realm rulers, guild masters and traders, princes, coachmasters); town stations show their introduction the first time. **hud.gd:** a "[T] talk to" prompt.
- **tests/talktest.gd:** 32 checks. Older tests skip the introductions.

## Part 33 (done): talking to people, part 2
Ported from the original's v124 batch 5 and v127 stage C/D (RFOLKD, rFolkPlan, rFolkPath, rFolkTick, rFolkWhere, rFolkSched, RGOALT, rgoalFor, rFolkChat, rShrineTick, the Church of Lefisha's STYCR and STYPR, rLefVisit, rCeremony, t5wedding, t5spouseGift, the People page and rTrackTick).
- **people.gd (People):**
  - Fourteen townsfolk with homes, work spots and evening haunts mapped onto the port's Aldmoor. Their plan for each hour is seeded (home, morning, work, lunch, errands, evenings, visiting friends). They walk breadth-first paths smoothed into straight legs, wander a little when they arrive, vanish indoors at home, and wait if you're in their way.
  - Goals that last for days (prog.rgoal): away from town, or working at a spot, with what they say about it.
  - Overheard talk between two of them near you. Where someone is, and their schedule in words, for the conversation engine.
  - The Shrine of Lefisha (a new Aldmoor station, with an introduction): the vow, ranks by Faith, twelve prayers once a day each (healing, bread, Light of Lefisha, Guidance, Mercy, the Road, Soul's Rest, Sanctuary, Favour, Miracle, Remembrance with the Missing Pages, the Open Door). Buffs feed Game.hit, the player's speed and Skills.give_xp; Mercy catches a killing blow.
  - Rings and Rings of Starlight, weddings with their vows, +5% health married (+10% to Lefisha), a spouse's daily gift, break-ups and divorce.
  - Tracking: a marker over the person you're looking for.
- **lef_lounge.gd (LefLounge):** her Lounge in its own little world (white floor, columns, clouds, falling petals, a daybed of light): talk with her, rest once a day (full health, +2 potions), return.
- **talk.gd / talk_ui.gd:** townsfolk in the people anyone can mention; their schedule when asked; "let us have the wedding"; engagement and wedding from the chat; the spouse's gift when you meet; TalkUI.pages for the vows and the Missing Pages.
- **stations.gd:** the People page and the Church page. **inventory.gd:** a People button. **game.gd:** P opens People; T talks to townsfolk (they stop) and to Lefisha at her shrine.
- **tests/peopletest.gd:** 35 checks. towntest now expects 19 stations.

## Part 34 (done): Aldmoor in full
Ported from the original's v127 stage H (twnDress), the Royal Housing Office (RH, RPRICE, RFURN, rOffice, rAct, rRoom), the Adventurers' Hall (RADV, RADVF), homeBed, Lower Aldmoor (ORQLOW, orqLowCollide) and the Outer Ward (inWard).
- **aldmoor.gd (Aldmoor):**
  - Districts by position (Market Row, the Gate Ward, the Plaza, Castle Square, the South Ward), shown on the HUD. Dressing: three market stalls, ten lamp posts, a small graveyard by the shrine, training dummies by the Hall.
  - Doors in the walls (castle, Hall, your house) with names. Interiors rebuild the shared grid with `dun.custom`: the castle's Great Hall (carpet, pillars, throne, banners, Captain Veyra, Lady Seraphine and the Royal Steward), the Adventurers' Hall (six adventurers at their tables with the original's tips, and the guild board), and your house sized by tier and coloured by style.
  - The Royal Housing Office (prog.rh: tier, style, furnishings, garden time): build, buy, grow, restyle, ten furnishings. Chest count is limited by tier.
  - Your house: the bed (Well Rested, sleeping to morning at night), chests (your Vault), your forge, a garden (materials every 20 minutes), a fireplace (+2 regen). You wake there after a fall (`enter_town(..., wake)`).
  - Lower Aldmoor: ten houses with push-out collision and three people to talk to, built when you come within 110 of it and freed when you leave. The Outer Ward stops wild spawns near the walls.
- **town.gd:** `inside`, `go_inside`, `go_out`; build_town calls Aldmoor.dress, adds the doors and the Housing Office desk. **stations.gd:** the "housing" page. **game.gd:** door, exit, person and house stations; talk targets for the court, the Hall and Lower Aldmoor. **people.gd:** rest and warm buffs (dmg_mul, regen_add). **player.gd:** regen bonus. **hud.gd:** district and interior names, Lower Aldmoor and the Outer Ward, a line of active blessings.
- **tests/aldmoortest.gd:** 32 checks. towntest now expects 22 stations.

## Part 35 (done): towns, roads, wagons, war fronts, highstorms
Ported from the original's townPlan, townBuild, houseTrim, stallMesh, TTHEME/ctrinket, ELIX, SHOPK, tshopStock/tshopUI/tshopClick, the inns, realmMarket, CROWD/crowdFor/crowdTick, wagonMesh/wagonSpawn/wagonStep/wagonLost/wagonTick, warFront/warTick/warKill and the highstorms (stormStart, stormEnd, stormTick, stormShelter, stormHud).
- **realms.gd:** `towns` (3 near Aldmoor, 2 per kingdom, in its own land, 70+ from everything) laid out with the world: a cleared ring, a plaza, solid houses, stalls and well, flattened ground and a road to the nearest gate. Every kingdom's four market stalls are solid. TOWNN, TOWNH, TOWNSHOPS, MARKET.
- **roads.gd (Roads):**
  - Towns built within 220 (freed past 300): seven timber-framed houses with footings, shutters, flower boxes, lanterns and chimneys, the inn, three stalls with keepers, a well, lamps, the name. Market rows by each kingdom's south gate.
  - Shops: stock seeded per shop and half hour (prog.tbuy remembers what's sold), themed trinkets, gems, arms, potions and elixirs (prog.elix, read by `Roads.stats` in Player.recompute). Inns: rest, a round and gossip, the diplomacy news.
  - Crowds: 12 per town and 18 per kingdom, wandering by day, gathering in the evening, home (or hidden) at night.
  - Allies (wagon guards and your side at a war front) that fight their foes and take hits.
  - Trade wagons: on the roads 30–48 from you, steering along road tiles toward their destination kingdom; ambushes of bandits (chief, cutthroats, hexers, brutes) or monsters that go for the wagon; saved and lost outcomes feed the kingdoms and diplomacy.
  - War fronts every 3 seconds for wars within 110; `war_kill` from Game.kill adds to the war score.
  - Highstorms: a timer that runs in the wilds, the storm wall, then rain, dark fog and lightning via `SkyDay.storm_k`, the push and the damage outside shelter.
- **stations.gd:** the town shop and inn pages. **game.gd:** roads created, ticked and cleared; G at shops and inns; talk to shopkeepers; war kills. **hud.gd:** town names, the highstorm warning, shop prompts. **worldmap.gd:** towns. **sky.gd:** storm_k.
- **tests/roadstest.gd:** 33 checks.

## Part 36 (done): the structure framework
Ported from the original's v126 stage 6: RSXC, RSXCOND, RSXPAL, RSXTHEME, RSXT, RSXSYL, rstPois, rstKit and RSXKIT, rstBuild, rstStreamTick, rstSee/rstMark, rstLore/rstRead, rstEnter/rstFloor/rstGo/rstUnseal, rstPuzzle/rstPuzUse/rstPuzDone, the guardians and the Discovery Journal (rsjOpen).
- **structs.gd (Structs):**
  - `place()` runs with the world plan (from Realms._layout, after the towns): per land, 340-pace sectors with a 70-pace dead zone, 62% filled, weighted by kind with no two neighbours alike, kept off kingdoms, dungeons, lairs, Titans, towns, camps, forges, caves, ruins and homes. Each place clears and flattens its ground; a dry run of its kit stamps its walls as solid tiles (leaving its doorway open).
  - `Kit`: the original's 21 kits (temple, hall, fort, village, market, tower, entrance, tree, crystals, arch, fossil, float, camp, post, train, colossus, grave, star, throne, machine, door) built from boxes, cylinders, cones, spheres, octahedra and tori into one vertex-coloured mesh per place; walls cut into blocks that the condition knocks down, vines, rubble, char, sinking, water, lights.
  - Streaming within 300 (one build per 0.4 s), freed past 380; a way in with its name, a plaque, a chest (once), residents or soldiers who wander and talk, guardians that rise when you come close.
  - Discovery in prog.rstD: seen, explored, lore read, floors reached, puzzle solved, guardian beaten, unsealed. Opened chests in prog.rsto.
  - Interiors use the cave mechanism (`g.in_cave`, `g.cave.st`): seeded floors in the place's theme, stairs onward, the floor's own stairs back (outside from the first), guards, chests, writings, the guardian and the puzzle on the last floor.
- **game.gd:** created, ticked and cleared; G at stations inside and out; stairs back; chest and guardian hooks; K. **stations.gd:** the writings page and the Discovery Journal. **hud.gd:** the place and floor inside; prompts. **worldmap.gd:** places you've found.
- **tests/structstest.gd:** 31 checks. wildtest waits a little longer for wildlife.

## Part 37 (done): eleven new lands and the legendary places
Ported from the original's v126 stage 7: RLAND, RLMAT, RLSPLIT, rLandLv, the new RSXT kinds and RSXKIT pieces, RLEG and rlegPois with the legendary kits, RLR, rlEnter/rlFloor/rlProps, RLLORE, rlDreamAsk and the legendary blueprints (RFGBP, rlegHas).
- **data/lands.json:** the original's tables, extracted with node: the lands (biomes, levels, music, journal text), their materials, the legendary places (with their lore, bosses, blueprints and materials) and the realms' writings.
- **wild.gd:** eleven more LANDK entries (after the old ones, so old indices hold), WBIO/WLV/WNAME, SPLIT (each uncharted sea block shared by two lands, half and half with a wandering border; the Drowned Kingdom's ragged coast) and NEWC (each land's heart: level rises up to 14 away from it).
- **lands.gd (Lands):** the materials join the crafting tables the way the original registers them (25 per land, trophies with their single pattern); music and journal pages; the legendary blueprints join Forge.BP (now a static var) and are locked until found; the realms' looks.
- **structs.gd:** 29 new kinds of place for the new lands with ten new kits (circle, bridge, treehouses, rods, tilted, hourglass, siege, memorial, monolith, unfinished), weighted double in their own lands; the eight legendary places placed first near set points with their own kits, drawn from 900 away; one gate into each realm always placed near the heart of its land. Legendary interiors: the boss renamed, the blueprint (only once the guardian falls), and the Hollow Mountain's way down. Realms: `enter_realm`, endless floors with props, writings and a way further in; the dream wakes you at home.
- **Others:** realms.gd (LANDPOS for the new lands), craft.gd (the materials), forge.gd/forge_ui.gd (legendary gating), sky.gd (weather by land), hud.gd (realm and depth), game.gd/stations.gd (the dream from your bed), worldmap.gd (the new lands' names; map cache v2).
- The new kinds are kept to the new lands, so places in the old lands stay exactly where they were.
- **tests/landstest.gd:** 33 checks. crafttest expects 551 materials.

## Part 38 (done): expeditions, the cartographer, restoration, lost designs, writings
Ported from the original's v126 stage 8: RXK, rxMake/rxOffer/rxAccept/rxTick/rxClaim/rxAbandon, the quest tracker lines, RXCART (Ilsabet Marrow) and rxCartUI, rxAskUI, the lost expedition's camp, RXSTORY/RXSTREW, restoration (rxRestoreDef, RXSVC, rxRestoreUI, rxRestoreTick, rxReveal, rxForgeSite, rxTradeUI, the machine), f_forge and its kit, the lost designs, rxWrite, the new achievements and the journal's tabs.
- **expeditions.gd (Expeditions):** expeditions in prog.rexpQ (seven kinds, judged against the Discovery Journal's records), Ilsabet's offers (nearest fitting place for your level, never a legendary one), settlers' requests (40% when you talk to someone at a settlement), claims (coins, two of the land's materials, XP), the HUD tracker; The Unmapped Lands in prog.rexpS (rxLand records each new land you set foot in; step 3 marks every legendary place); restoration in prog.rstR by day (watch: reveal within 900; stars: the whole land; forge: a Forge.SITE of your own, re-registered on load; machine: once a day; trade: four of the land's materials a day); the lost expedition's camp and journal; lost designs into prog.rflegBP; writings in prog.rxWrit; ten new achievements.
- **structs.gd:** f_forge and the forgeruin kit, one cold forge per land placed after the grid (so the old lands' places don't move); restored places build as "restored" (or "kept"); restoration posts, scaffolding, trading posts, the machine and your forge as stations; the camp on a lost expedition's deepest floor; puzzles also give a gem and sometimes a lost design, guardians sometimes a lost design; reading keeps the writing.
- **Others:** town.gd (Ilsabet and her map table in Market Row), game.gd (created and ticked; her station; talk to her), stations.gd (her page, a settler's request, restoration, trading post, the journal's tabs: places, expeditions, writings, realms and legends), hud.gd (the tracker), forge.gd (SITE is a static var; restored forges aren't counted among the great forges), quests.gd (ACH is extendable).
- **tests/expedtest.gd:** 30 checks. towntest expects 23 stations.

## Part 39 (done): the Vast, the Old Kings' Hall and the Chronicles
Ported from the original's GIANTS, GCHRON, GNPCS, GOUT/GFXD, GVX (the Wanderers, the still giants, Lumeth, Thalassor, the Rift-Eye, the Sleeper), the books (gPagesOpen), GHALL (the Old Kings' Hall), the sounds of the Vast (gRumble, gDrone, gGrind, gWhisper) and RLORE/RLOCK (the Chronicle of Forgeborn).
- **data/vast.json:** GIANTS, GNPCS, GCHRON, RLORE and GTIPS, extracted from the original with node.
- **vast.gd (Vast):** the giants are drawn from Godot meshes (the port has no rigged creature models): Orm, Hesk and Vael walk their circles in real time, with footfalls you hear and feel and feet you can't walk through; the Bones of Kaul-Vorath (walk inside the ribs; they whisper), Oathcleaver (its mound pushes you back), Ommorak (its eyes open when you stand before it); Lumeth crosses the night sky; Thalassor's shadow passes under the open sea while you swim; the Rift-Eye waits in the Shattered Plains' chasms; the Sleeper's pit opens on 22% of floors from 3 down. Past 1,800 tiles a giant is drawn nearer and smaller so it looks the same, and the camera sees 2,600 tiles while one is up. Encounters with hysteresis and a 150 s cooldown, good or bad, with the original's effects (low gravity, knocked flat, Echo of the Oath, Watcher's Sight, Blinded, Starlit, Whalesong, Abyssal Blessing, Pulled Down, Rift-Gaze, the Eye Hungers, Whispered Ward, Sleeper's Dream) as badges under your health and a vignette; the risen bones and the void-things. Hask, Edda and Tomm at the sites; the books (1 page, +1 found, +1 met, +1 met three times); the Journal of the Vast (a tab in the Discovery Journal); world map marks; the Chronicle of Forgeborn (L) with its eight locked chapters (lore_open for later parts). State in prog.vast, shared by a world's characters (Chars.WORLD_KEYS).
- **The Old Kings' Hall:** a door in Aldmoor's north wall by Market Row; inside, ten rooms (eight giants, two waiting), statues veiled until found, a lectern and an Old King's chest in each (1,500 + 750 × i coins and a relic), the treasury with seven crowns, the Chronicle of the Old Kings, the sealed treasury (10,000 coins and Orrin's Unworn Crown once all eight are found), the Map of the Vast and Archivist Velmora. Old Brannoch and Pilgrim Ysolde are in the streets.
- **Others:** game.gd (created and ticked, damage, fog and far plane, the Sleeper on new floors, G and L), player.gd (speed and gravity), hud.gd (prompts, badges, the Hall's name; the minimap ignores monsters off the grid), stations.gd (the book page and the journal tab), aldmoor.gd and town.gd (the door, the interior, the way out), worldmap.gd (marks), chars.gd ("vast" is a world key).
- **tests/vasttest.gd:** 57 checks. towntest expects 26 stations.

## Part 40 (done): the Wyrmreach, Anelse and the God Dragons
Ported from the original's RWY/RAGE/rWyDef/rWyrmMon, rWyrmPois and rPoiOps (the nests), RAN (Anelse and the Last Light), RGOD/RGQ/RGLINE/RGGIFT (the God Dragons, their talk, the accord, the ten tasks, the fight, the fang), RTS/rSlowTime/rSpaceStep (the gifts), rTameDragonTick and the Wyrmreach's own materials (put back from the original's music table, as its v-fix does).
- **data/wyrm.json:** the Wyrmreach's five material lines (25 materials), extracted with node.
- **wyrm.gd (Wyrm):** twelve kinds of dragon in three ages, 62% of what spawns in the Wyrmreach, older further north; Anelse's Nest and the four God Dragons' nests (bone spikes, and the hoard, the rings, the floating stones and the crowned pillars), flattened and cleared while the world is laid out (after the places, so nothing else moves). The port's Wyrmreach is the north-east land alone, so the nests' targets move into it; the Chained King's spot (desert) is chosen for Part 41. Anelse: pull the Last Light (bound until you win), ten minutes, lose by running past 110 tiles or falling and it is taken back from wherever you put it. The God Dragons sleep in their nests, roar, speak when you come within 80 tiles (and open their Chronicle chapters), and their page offers the story, the accord (30 divine materials) or the fight (twice, to be sure); each fight has its own trick (folding the distance, slowing you, the gold-storm, calling dragons); a fallen God Dragon drops its fang and never rises. The forty tasks (kills by kind, age, night and land, walking, flying, keeping watch, places, Titans, floors, giants, the lamp, Anelse, the nests, materials and coins); the gifts: Astraveth's Folded Star and Z, Chronavar's Patience and X, Aurumvex's 15% rebate, Regnathar's Crown-right (G beside a weakened dragon tames it). State in prog.rgod, prog.rgnest and prog.ran, shared by a world's characters.
- **Others:** game.gd (created and ticked, Wyrmreach spawns, kills, G for Anelse and taming, X and Z), realms.gd (Wyrm.layout after the places), craft.gd (the materials), hud.gd (prompts), stations.gd (the God Dragon's page), worldmap.gd (the nests; the map cache is v3), chars.gd (world keys).
- **tests/wyrmtest.gd:** 50 checks. crafttest expects 576 materials.

## Part 41 (done): the Chained King, Yusoshi's wishes and the Eleventh Divinity
Ported from the original's RK/VASE/rKingPois/rPoiOps/rKingTick/rMirage/rLamp, v127 stage F (Yusoshi listens: GWACT, GWNO, GWPOW, gwParse, gwPropose, gwConfirm, gwTaskClaim, the lamp's window) and v127 stage E (the Eleventh Divinity: DVG, DVRM, DVHAV, DVMANT, DVREL, DVCN, dvFloor, the Sanctum, dvPanel, the ritual, dvRise, Harishmal's company, the Final Covenant and three chapters).
- **data/divinity.json:** the ten Gods and their domains, the other divine realms, relics, tiers, the Haven, modes, mantles, the story, the Council, Harishmal's lines, the frozen memories, the king's ten lines and the three new chapters, extracted with node.
- **king.gd (King):** Vaseshamel at the spot Part 40 chose in the desert (Wyrm.poi), laid out with the world after the nests: his rock, six pillar sites, the Crown Range (seven mountains, one hollow, with a tunnel and a boulder gap). Drawn from Godot meshes like the Vast (far off, nearer and smaller); the chains are one MultiMesh of links. He shouts (and his head follows you), opens king2 and king4, and near him a gold mirage appears and turns to sand. Inside the hollow mountain it is dark; the lamp: Yusoshi comes out and you type in a box under his window. The interpreter is the original's (refusals, power words, numbers, thirty-odd kinds of wish, secret wishes) proposing only approved actions that clamp their numbers; big wishes cost coins or a task; three wishes, one back every three days (two once he is free); prog.rwish is the world's.
- **divinity.gd (Divinity):** the eleven marks by Lefisha's shrine (ready at level 20, a legendary place, or eight places explored); the divine realms run on the realm floors of Part 37 (structs.gd asks Divinity for their look, foes and lore), and every floor goes through on_floor: the Sanctum's statues and altar, wards and guardians and prisons in the ten domains, named and ranked foes, the Last Horizon's memories and Guardian, the great foes and secret foes, the Origin Heart in the Worldroot Depths; the altar's page (the Eleven, the Covenant, the Haven, Harishmal, the Council); the ritual's three waves and the return; Harishmal walks with you (guardian, aggressive, support, exploration, divine) and talks about the lands; the Haven's ten levels (coins and divine shards), mantles and relics as stats; the story of Harishmal and Lefisha; the Final Covenant and the title "The Twelfth". Stairs back up lead to the chapel yard.
- **Others:** game.gd, realms.gd (King.layout), structs.gd (divine realms, the way back, wards on the stairs), lands.gd (divine lore), player.gd (boons, damage reduction and dodge), hud.gd, stations.gd, town.gd, worldmap.gd, vast.gd (the far plane covers the king), chars.gd ("rwish" is a world key).
- **tests/kingtest.gd:** 80 checks.

## Part 42 (done): storylines, the Kingdom page, the quest tracker and the opening cutscene
Ported from the original's v127 stage D (STYN, STYH, STYP, STYD with STYADD folded in, STYX, STY13, styTick, styTalk, styStart, styChoose, styStepDone, styFinish, styDuel, styTown, the Kingdom page STYKS/STYKA/STYKADV/STYKEV/styKdTick, the Storylines page), rQTLines/rQTTick (the quest tracker) and rCine (the opening cutscene).
- **data/story.json:** the eleven story people, the houses and princes, the ten campaigns (134 steps), the eight crossovers and What the Stones Remember, extracted with node; each campaign's start condition is written out in Story.SIG.
- **story.gd (Story):** the facts and counts stories use (kills by land, bosses, great foes, dragons, tames, paces walked and ridden, time in the Wyrmreach, lands visited, places, writings, legendary places, God Dragons met, level, guild, floors, marriage, houses...); a rumour every 20 s when the way you play points at a story (150 s after one starts); the people (King Aldric, the Royal Steward, the Guild Master, Lefisha, Archivist Velmora and eleven story people, who stand in town or meet you in their land): a station with a story waiting talks about it first, with "Other business"; decisions remembered for good (endings, houses, princes, flags, the Kingdom's measures); objectives counted from where you took them on; duels that find you in a land; rewards; endings chosen by what you decided, each a title and a lasting boon in your stats. The Kingdom page (from the Ruler's story): seven measures, taxes, orders, three advisers, a matter to decide every other day, and a daily share. The quest tracker (U) replaces the expedition list at the right. The Storylines page (O).
- **cine.gd (Cine):** on a new world, the original's eleven shots over a 1/20 model of the world (land colours and heights from Wild.land_at, Aldmoor, the Forge far below with its embers, a Wanderer, Oathcleaver, the Bones, the Chained King, four dragons over the Wyrmreach, a knight at the gate) with captions; Esc, Enter or Skip ends it; the game waits while it plays.
- **Others:** game.gd (created and ticked, kills, the station interception, U and O, the cutscene's pause), hud.gd (the tracker, prompts), stations.gd (the pages), player.gd (ending boons), title.gd (a new world plays the cutscene).
- **tests/storytest.gd:** 46 checks.

## Part 43 (done): Orrin's Silence and The Ninth Name, and the rest of the quest rows
Ported from the original's v127 stage I and I part 2 (ORR, orrMarks, orrPrints, orrPois, orrBuild, orrTick, orrCollide, ORRSAY, ORQD, orqFloor, orqBoss, ORQP, ORQST, ORQTALK, orqHalewyn, orqYsolde, orqChoose, orqEnd, orqKill, ORQJOB, orqStrider, orqWhale, Stonebacks, orqBurrow, orqSites; ORQLOW was already in Part 34), gQuest's escorts, PRT/prAdd/squadTick, the storylines' ACH, and STORY/storyArt/showStory.
- **wild.gd:** four new lands (orr_plain, orr_court, orr_ribs, orr_sea) two land-squares east of the Wyrmreach and the Shattered Plains, with their ground, monsters, names, and levels from 60 to 104 going east. The world map now reaches them (its cache is v4).
- **orrin.gd (Orrin):** 65 wonders laid out once. Each is merged into one mesh from boxes, cylinders and spheres. Past 1800 tiles it is drawn nearer and smaller, and it fades to the fog's colour, so it shows from 2600 tiles off. The footprint lakes and clear, flat ground under each wonder. Collision for the statues' legs, the Wall (its gates open), the towers, the Helm, the skull and every step of the Stair. Finding the eight wonders adds journal pages. Striders, Skywhales, Stonebacks (they join the movement's spires, so you climb them like one), and Burrowers. The Measurers' camp, Halewyn, Orrel, Bede and Ysolde talk on the story page. Three dungeons with their own foes come in through Structs' realm floors; the third floor of each is the bottom. There you find the Hollow Heart, the Ninth Plinth and the Warden of the Wall. The Burrower Queen comes from her nest. The Ninth Name has eight steps and three endings, and each ending gives a title, coins, XP and an item. Orrel's three errands. Five achievements. State is in prog.orr, kept with the world.
- **Others:** quests.gd (escort quests, event()), roads.gd (a saved wagon counts), shattered.gd (prince reputation: tiers, gifts, errands, the squad), story.gd (fifty storyline achievements, the Ninth Name on the tracker), pages.gd (StoryPages: the original's six pictures painted from blocks, the intro and ending pages), cine.gd (the intro pages after the flight), game.gd (Orrin, the pages, Endless mode), title.gd (a new game starts inside the castle), structs.gd and hud.gd (Orrin's dungeons), chars.gd (orr, prep and prtask belong to the world).
- **tests/orrintest.gd:** 75 checks.

## Part 44 (done): gathering and base building
Ported from the original's PART B (BMAT, BSIG, BTOOL, BUILD_RECIPES, BPIECE, bS, bOre, bProp, BNODE, bAim, bYield, bHarvest, bGatherTick, bRegrowTick, bGeo, bCheck, bCost, bPlace, bDemolish, bToggleDoor, bGhostTick, the Build tab, the gatherer gems and the Level Up lines) and r_base2.js (the stations, b2Drop pickups, the tool belt, the bed and waking there).
- **base.gd (Base):** prog.base (the world's) with safe defaults and the free Flint tools. Gathering reads the land's own tiles and the props it draws. Felled trees, broken rocks and gathered props are kept in two shared maps (Base.harv, Base.noprop) that the land applies when it makes a chunk, and the chunk is rebuilt in place. Regrowth runs on a base clock. Pickups bob on the ground and fly to you. Pieces are drawn as one MultiMesh per shape and tier near you, and their blocking tiles go into Base.solid, which the land's is_wall reads. Build mode with a ghost (green or red) and the reason it can't go there. The Build page, the chest, anvil and garden pages, the trophy stand and the bed are on stations.gd's "base" mode. The HUD shows the gathering ring, the ghost's label and the tool belt.
- **Others:** wild.gd (harvested tiles, gathered props, ore flecks, base walls, rebuild()), wands.gd (the three gatherer gems and their spells; not in wands for sale), stations.gd (the Build page, the Level Up lines, no Earthheart in the shop), game.gd (created and ticked, G on a station, waking in your bed), hud.gd, player.gd (no attacks while building), worldmap.gd ("Your base"), chars.gd (base belongs to the world).
- **tests/basetest.gd:** 65 checks.

## Part 45 (done): alpha and water monsters, Mythical items, the Coin Cave and Creative mode
Ported from RALPHA/rAlpha/rAlphaOK, AQK/aquaM/aquaSpawn/aquaSpot/aquaTick, MYTH.prism/sky/rift with blinkTo and the drops, townStop0's Coin Cave and caveTick, and creativeUI.
- **myth.gd (Myth):** Alphas (×1.5 health and damage, ×1.22 size, red eyes, double EXP and coins, a material or two) for commons spawned in the Depths and the wilds. Seven water monsters made from the base monsters, kept in the water by Dungeon.move, spawned near and in water (more when you swim, more at sea); the Deep Kraken is a boss. Prismpaw (three bouncing, piercing star-cats with each swing), the Zephyr Treads (flight fuel, speed in the air), the Riftcaller Wand (teleport), with their drops. The Coin Cave: a dungeon floor of its own, three waves in its biggest room, double coins, two chests, the way back up. Creative mode on its own page (F10).
- **Others:** game.gd (Alphas at spawn, the Coin Cave's coins, chests, the way back), dungeon.gd (water monsters stay in water), player.gd (the Riftcaller's click, flight speed, Creative can't be hurt), inventory.gd (Mythical items' text), stations.gd (the Coin Cave on the Stair-Keep page, the Creative page), hud.gd.
- **tests/mythtest.gd:** 33 checks.
- Still to come: Shardblades and spren, the Special items and split screen.

## Part 46 (done): the final pass
Ported GLD/gLoadShow/gLoadTick (the loading screen), MYTH.meteor/storm/hole/magnet/lantern/cloak with SPIT, spD, aimPoint, holeTick and specTick (the Special items), and added what the original had in other forms: key rebinding, save backups and the reach arc.
- **final.gd (Final):** the loading screen (CanvasLayer 70) while the land around you is built after Continue; key rebinding kept in user://keys.json, where the key you choose is passed on to the game as the one it replaces (Input.parse_input_event, with the passed-on keys counted so they go through); save backups (every file of a world in one JSON file in user://backups, restore into a slot, open the folder); the reach arc for melee weapons.
- **myth.gd:** the six Special items: meteors that fall and burn, lightning that leaps between 8 foes, a black hole that drags foes in and collapses, and three trinkets (a magnet for pickups, the whole floor on your map, a cloak when you stand still). On the Creative page.
- **Others:** game.gd, settings_ui.gd (Controls & save backups on the pause menu), stations.gd (the Options page).
- **tests/finaltest.gd:** 22 checks.

## Part 47 (done): the Depths and Shardblades
Ported SBD_LIST (82 blades) with the summon, bond, spren talk, memory, Ideals, living forms, Bladewind, Surges and Stormlight, Soulsever and the drop rules; the Sleeper Below (slPit, slLean); Satan's contracts; the gates of Aldmoor; and a sound for each attack kind.
- **blades.gd (Blades) and data/blades.json:** the blades, made from a slash weapon scaled by kind and level; summoning blocks attacks; the bond, the spren's lines and memory, Ideals 2–5; Bladewind and living forms on each swing; Surges in recompute and on hit; flight time for myth.fly_max; drops on kills and chests; the story page (stations mode "blade", Right Alt).
- **deep.gd (Deep):** the Sleeper's pit (map cells of 2, which dungeon.gd treats as wall but doesn't floor), its face, and leaning over it; Satan's contracts (prog.satan, offer, take, count, collect, Infernal gear); the gates (prog.gates, opened by Floor 10, old saves or other progress).
- **Others:** game.gd, player.gd, myth.gd, dungeon.gd, stations.gd (the red door, the Satan page), worldmap.gd (shut gates), inventory.gd, sfx.gd (12 new sounds).
- **tests/deeptest.gd:** 35 checks.

## Part 48 (done): items and character
Ported the v127 stage B specializations (RSPEC, RSPN, RSPDISC, RSPQ, RSPMIL, rspXP, rspPas, the stats/hit/hurtP/drinkPotion/rTameDone/rfgXP hooks, rspFistTick, rspKill, rspCast and rspDo, rspTick, rspCheck, the people and their talk, duels, the Oath, the quest tracker lines, the skill bar and the Skills tab), refreshPile (the Treasury's coin piles) and homeDecor/homeGarden/homeBed.
- **spec.gd (Spec) and data/spec.json:** 13 traditions and 134 skills, mastery to level 40, passives in your stats, 21 kinds of active effect, four slots on F5–F8, the Skills page on F9 (stations mode "skills"). The nine secret traditions are found by how you play; then their people come to find you (or wait near a place in their land) with questlines, duels, choices and the Empty Hand Oath. The four open ones have milestones.
- **places.gd:** a house you own shows a trophy for each Titan you've killed, the weapons in your Vault on a rack, your highprince's banner, and a garden; its bed leaves you Well Rested. **town.gd:** the Treasury's coin piles.
- **Checked and closed without code:** the 3×3 hand grid (the original folds it into one slot with sockets), hover stats (the port shows them at once), souls and classes (switched off in the original), the eleven lands' materials (Part 37).
- **Others:** game.gd (hit, kill, the keys, talking), player.gd (stats, max health, the Oath, hits taken, potions), skills.gd (XP, Taming), mounts.gd, forge.gd, story.gd (tracker lines), hud.gd, myth.gd (skill bar), stations.gd, final.gd (5 rebindable keys).
- **tests/spectest.gd:** 29 checks.

## Part 49 (done): the world and towns
Ported rme* (the map you uncover, waypoints, their beams), gFar* (the far view), rwx* (seeded rain) with the rain parts of rFolkPlan, rFolkSched and rFolkChat, rFolkDanger, r_world.js (wwTick's danger warnings, wwSign, the big map's land danger and roads), SWING/addGate for Aldmoor's west gate, fdFauna for the town, campFallTick/campOccupy/campRetakeCheck/campRuin, and GMEM/compD/compTick with the guild's hire list. Also rOpen: the original's newest build keeps Aldmoor's gates open from the start, so the port does too (Part 47 had shut them).
- **world2.gd (World2):** all of the above. The far view is one textured plane from the world map with a hole where the detailed ground is (a small shader), 7,000 tree clumps around you and castles/towns as blocks; game._view_fog pushes the haze out while it shows (Settings: "Far view").
- **A fix on the way:** sky.day was used both for how light it is and as the day counter, so the counter was always 0 or 1. sky.dayn is now the calendar (saved with the time of day), and people's goals, expeditions, rent, breeding, the King's wishes and the talk use it.
- **Others:** worldmap.gd (fog, land danger, roads, waypoints with right-click), sky.gd (the rain plan), people.gd (shelter, rain talk), shattered.gd (fallen camps, spots inside a camp), roads.gd (an ally's damage), wild.gd (the gate's two leaves), town.gd (animals), book_ui.gd and stations.gd (the hire page), deep.gd (gates, the King's word at Floor 10), settings.gd, game.gd, saves.gd.
- **tests/world2test.gd:** 28 checks.

## Part 50 (done): look, interface and modes
Ported p2Join/p2Leave/bringTo/tether/render2/p2Hud and the controller rules (split screen), the creative menu's pictures, and more of the Electron save import.
- **split.gd (Split):** Start on a second controller splits the screen: two SubViewports share the world, the left one following Player 1's camera and the right one Player 2's; the main view stops drawing 3D while split. Player 2 walks, looks, jumps, swings a sword, drinks potions, takes hits from monsters close by, goes down and gets back up, and is brought along between places. Player 1's hands are hidden from Player 2's camera, and Player 2's own body from theirs.
- **myth.gd:** monster pictures on the creative menu. **saves.gd:** the import also brings the forge (journal, lessons, synergies, specialization, sites, XP), the traditions and the map you uncovered.
- **Checked and closed:** chasm ladders down, trophy statues, riding caravans (traded with, as in the original).
- **FEATURE_AUDIT.md** ends with what is left and why.
- **tests/lasttest.gd:** 16 checks.

## Parts 51–53 (done): places, interface, the forge
Ported addSecret for the places of the world, MVSITE.rings/wndRingTick, roomStamp/roomBuild (the kingdoms' houses), RTHM/rthRGB (the deep-blue theme), artUI/ARTSLOTS/loadArt (your own art), and the forge's part colours and 3D preview.
- **structs.gd, extras.gd:** places with a secret chance get a secret room behind a cracked wall (seeded per floor), remembered once you break in.
- **move.gd, mounts.gd:** sky ring courses: six golden rings, 90 seconds on a winged mount, coins and the Skybound technique (+15% flight endurance).
- **world2.gd:** every kingdom house and keep opens into a furnished room with someone at home; the HUD names the house.
- **ui_theme.gd (UiTheme):** a canvas shader on every menu and the HUD that turns soot-brown, charcoal, ember and gold to blues by the original's rule, keeping meaningful colours and every picture (anything drawn from a coloured texture). Settings: "Deep-blue theme".
- **your_art.gd (YourArt):** the Your art page on the Options page; images copied into user://art and used by Art.tex, Art.weapon_icon and Tex.monster_image.
- **forge.gd, art.gd, forge_ui.gd:** forged weapons remember their materials' colours; the weapon model uses them; the Forge shows a turning preview.
- **Tests:** placestest (13), uitest (11), forgemodeltest (5).

## All parts done
Parts 1–20 ported the core game; Parts 21–50 worked through `FEATURE_AUDIT.md`. All 53 parts are done (278 of 298 features fully, 16 in a simpler form; the rest, and why, are at the end of `FEATURE_AUDIT.md`), and a full test run passes (45 suites):
- Test suites: selftest (to floor 100), towntest, crafttest, wildtest, kingdomtest, titantest, shatteredtest, cavetest, questtest, bodytest, nettest, savetest and settingstest.

## Speed rules (why this will run smoother than Electron)

- Repeated geometry uses MultiMesh (one draw call each). Never one node per wall or tree.
- Tile-grid collision as in the original, with no physics bodies for walls or monsters.
- One renderer and one loop (the Electron build had 7 WebGL renderers in `giants.js`).
- Torches use `omni_range` 6 with no shadows. The open world will use visibility ranges and LOD.
- The Godot project renders with the dedicated GPU by default. There is no low-power switch as in the JS build.
