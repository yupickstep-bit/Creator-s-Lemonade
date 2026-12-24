# Creator's Lemonade: feature audit (original Electron build vs the Godot port)

Checked on 2026-12-17, and kept up to date as parts land (last: Part 22). I went through every section header in the original's code (96 in `index.html`'s game script and 364 in
`giants.js`, about 460 in all) and checked each against the Godot project. I also looked at the 9 art files (`nature.js`, `sky.js`,
`fx.js`, `deco.js`, `ui.js`, `hand.js`, `chars.js`, `blender.js`, `icons.js`).

**Status:** **Done**: ported and working. **Partial**: there, but simpler or built to an older design. **Missing**: not in the port.

## Summary

| Area | Done | Partial | Missing |
|---|---|---|---|
| Combat, monsters, the Depths | 25 | 1 | 1 |
| Items, gear, inventory | 30 | 1 | 0 |
| Crafting and the Forge | 19 | 1 | 0 |
| Character, skills, progression | 17 | 0 | 0 |
| The world and its places | 44 | 1 | 0 |
| Towns, people, talking | 28 | 3 | 0 |
| Bosses, giants, dragons, lore | 27 | 0 | 0 |
| Quests, story, journal | 20 | 0 | 0 |
| Movement, mounts, creatures, travel | 26 | 0 | 0 |
| Building and gathering | 13 | 0 | 0 |
| Art, sound, interface | 19 | 6 | 2 |
| Multiplayer, saves, modes | 10 | 3 | 1 |
| **Total (298 features)** | **278 (93%)** | **16 (5%)** | **4 (1%)** |

Not every feature is the same size, so this isn't an exact percentage. A fair reading is that **the port has roughly a quarter to a
third of the original**. That covers the core: the dungeon, combat, monsters, items, the old crafting table, the open world's first 8 lands,
kingdoms, Titans, the Shattered Plains, caves and ruins, guild quests, multiplayer and saves. Most of what came later is still missing.

**Three things matter most:**

1. **The original's latest design changed under the port.** The uploaded build is dated 2026-12-17 and includes that day's changes:
   - **Worn gear** replaces the Armor Sack: a helmet, chestpiece, legs, boots, 2 rings, 3 trinkets, and a shield or second weapon.
   - A **9-slot hotbar** inventory, **E** for inventory and **Esc** for pause.
   - **Gems become wand gemstones** that teach spells, cast with keys 1–5.
   - The **Forgeborn Depths moved out onto the Grassy Plains**, with a floor picker and a cap of floor 20.
   - **The Forge** replaces the crafting table as the main way to make gear.

   The port still uses the earlier versions of these: Armor Sack, socketed gems, crafting table, endless Depths under Aldmoor.
2. **The original's real art was never brought over.** The art files hold about 530 images and models:
   - Blender-baked surfaces with colour, normal and roughness maps for the castle, dungeon walls, floors and ceilings, doors,
     plaster, roofs, slate, wood, ground and lawn.
   - Blender-made figure and hand models.
   - 34 weapon models.
   - 28 cloth, leather, metal, hide and scale materials for people and creatures.
   - 381 item icons.
   - Bark, cloud, moon, flame and smoke textures, and menu art.

   The port draws its own tiny textures in code instead. **This is the main reason the port looks worse than the original.**
3. **Whole late-game systems are missing.** These include skills and EXP, characters and ages, the Forge, talking to people, storylines,
   the Vast, the Wyrmreach's God Dragons, eleven more lands, structures and expeditions, base building and transport.

---

## Combat, monsters and the Depths

| Feature | Status | Notes |
|---|---|---|
| 100+ weapons, 17 fire patterns, elements, crits | Done | Part 1 |
| 152 monsters, movement styles, shot types | Done | Part 1 |
| 39 monster attack kits, boss specials, ground hazards | Done | Part 2 |
| 56 named status effects and 8 stacking effects, effect badges | Done | Part 3 |
| Named bosses and guardians every 5th floor | Done | |
| The Colossus every 10th floor (13 powers) | Done | Part 8 |
| Mob Rush arena | Done | Part 8 |
| Spike traps, secret rooms, sliding doors, swarm portals | Done | Part 8 |
| Elevator | Done | |
| Water monsters in lakes and the sea | Done | Part 45: sharks, piranha shoals, storm eels, drift jellies, crabs, sea serpents and the Deep Kraken (a boss at sea that leaves treasure); they never leave the water |
| Alpha monsters (rare, bigger version of every common monster) | Done | Part 45: 1 in 12 commons in the Depths and the wilds; ×1.5 health and damage, bigger, red eyes; twice the EXP and coins, always a material |
| The Sleeper Below (a pit with a face on some floors) | Done | Part 47: about one floor in five from Floor 3. A pit you can't walk into, a stone face that rises and opens its eyes. Lean over it (G): a kind dream heals you and shows you the floor, or it stirs, hurts you and wakes every monster |
| Ancient dwarven forges deep in the Depths | Done | Part 27 |
| Weapon reach arc on the ground | Done | Part 46: a faint arc shows how far your melee weapon reaches |
| Heavy attacks with two-handed weapons | Done | Part 23: right click with a two-handed weapon. Slower and 2.4× the stamina, shakes the ground. The port also makes it hit 1.75× as hard (the original's did the same damage) |
| Dodge roll with invulnerable frames (Shift) | Done | Part 23: tap Shift to roll, hold it to sprint |
| Punching with bare hands (Way of the Empty Hand) | Done | Part 22: punching; Part 48: the Way of the Empty Hand, its combos and its Oath |
| Satan | Done | Part 47: a red door at the Stair-Keep. Three contracts at a time (kill monsters, Titans, bosses, Elder Beasts, climb floors), each harder than the last; fulfil one for a piece of Infernal gear |
| Floor 20 cap and the floor picker at the Stair-Keep on the plains | Done | Part 47: the Stair-Keep's lift picks any floor you have reached. The story ends on floor 20 (since 23 Dec 2026), but the way down is not capped there: the floors below are Endless mode |
| Gates of Aldmoor shut until Floor 10 is cleared | Done | Part 49: the original's newest build keeps the gates open from the start (rOpen returns true) and only has the King cry the news at Floor 10; the port now does the same (Part 47 had shut them) |
| Monster bodies | Partial | Port: puffed pixel bodies. Original also has sculpted, skinned monsters (Full/High) and the "grim look" |
| Sounds per attack and per weapon kind | Done | Part 47: slash, stab, smash, whip and punch for melee; bow, throw, zap, boom and hum for the rest; a deeper ring for a Shardblade |
| Projectile batching | Done | MultiMesh-style batching |
| Coin Cave (3 waves, double coins) | Done | Part 45: from the Stair-Keep every 30 minutes; waves of 16, 22 and 28, two chests, then back up to Aldmoor |
| Graves: your things stay where you fell | Done | Part 23. Dying no longer ends the run: you wake in Aldmoor |
| Dropped things fade after 10 minutes | Done | Part 23 |
| HD sprite pass (4× upscale plus lighting) | Missing | |

## Items, gear and inventory

| Feature | Status | Notes |
|---|---|---|
| 48 armors, 24 trinkets, tribes and set bonuses, 16 abilities, modifiers, traits | Done | Part 4 |
| Gems in sockets | Done | Part 24: as in the original's later versions, gems are wand gemstones and weapons no longer take them |
| Item rarity (8 names) | Done | |
| Pack, Vault, off-hand weapon | Done | Part 5 |
| Armor Sack (5×5 to 8×8) | Done | Part 22: replaced by worn gear, as in the original; old saves convert |
| **Worn gear**: helmet, chestpiece, legs, boots, 2 rings, 3 trinkets, shield | Done | Part 22 |
| 22 helmets, 19 leg armours, 6 shields, 13 rings | Done | Part 22 |
| Your body shows what you wear | Done | Part 22: in the inventory's picture of you |
| Early chests and shops lean toward the armour you're missing | Done | Part 22 |
| Every life starts in a loincloth with bare fists | Done | Part 22 |
| 3×3 "hand" grid around your weapon | Done | Part 48: the original's later build folds the grid into one hand slot whose weapon takes gems in its sockets (mgUI draws one cell, mgAuto is off); the port has that: one weapon per hand, gems in sockets |
| **9-slot hotbar**, mouse wheel to choose | Done | Part 22 |
| Two-handed weapons | Done | Part 22 |
| Hover for 0.5 s to read an item's stats | Done | Part 48 check: the inventory shows the full stats of whatever is under the mouse at once, in its own panel |
| Item icons from the real 3D models (and the 381 drawn icons) | Done | Part 21 |
| **Wand gemstones and spells** (keys 1–5) | Done | Part 24: 12 gemstones × 3 spells, with a spell bar |
| Eight wand woods, 1–5 gem slots, mana | Done | Part 24 |
| Wand-making materials (8 woods, 8 spell cores) | Done | Part 24 |
| Orsolya's Wand Shop and its magic anvil | Done | Part 24 (she doesn't talk yet; talking comes in Parts 32–33) |
| Mythical items (Prismpaw, Zephyr Treads, Riftcaller Wand) | Done | Part 45: Prismpaw's bouncing star-cats, flight in the Treads (8 s, faster as you stay up), the Riftcaller's teleport; very rare drops from bosses and chests |
| Special items (creative menu) | Done | Part 46: Meteor Gauntlet, Stormcaller Staff, Black Hole Orb, Treasure Magnet, Lantern of Truth, Shadow Cloak on the Creative page |
| **Anelse Blades** (once called Shardblades): 40 Fallen, 24 Waking, 12 whole and one above them | Done | Part 47: all 82 (with 5 unique ones), from floor 10 of the Depths on. Fallen blades take eight seconds to summon and bond in five minutes; Waking ones have a mote who talks and remembers, vows, forms and Bladewind; whole ones have two Graces and Riftlight; the Blade Above All has them all. Soulsever, flight, drops by land and boss, and a story page (Right Alt) |
| Motes that remember and swear vows | Done | Part 47: with the Waking Anelse Blades |
| Draw a weapon's look (pixel grid to 3D model) | Partial | Port: drawing at the crafting table only |
| Merchant, Enchanter, Gambler | Done | Part 9 |
| Royal Treasury with interest, Hall of Trophies | Done | Part 9 |
| Potions | Done | |
| Weapon models in your hands | Done | Part 21 |
| Treasury coin piles you can see | Done | Part 48: beside the Treasury's keeper, up to 900 coins in stacks that grow with what you keep in the bank |
| Weapon rack and trophies at your house | Done | Part 48: a trophy for each Titan you have killed, the weapons in your Vault on a rack, your highprince's banner, a garden to harvest every 20 minutes, and a bed that leaves you Well Rested |
| Souls kept forever, and classes | Done | Part 48 check: switched off in the original (soulAdd returns at once and the upgrades reset on load), so the port leaves it out the same way |

## Crafting and the Forge

| Feature | Status | Notes |
|---|---|---|
| 260 materials (7 lands), Pouch | Done | Part 10 |
| Crafting table: forge parts, mix, draw, assemble, stat sliders | Done | Part 10 |
| Material Trader, the Guide | Done | |
| Smithing gates | Done | |
| Materials for the 11 newer lands | Done | Part 37: 275 materials for the eleven new lands (lands.gd, RLMAT) |
| **The Forge**: real material properties (hardness, durability, weight, flexibility) | Done | Part 26: 8 properties for all 276 materials, from family, tier and name |
| Blueprints and lost designs | Done | Parts 26–27: 44 blueprints, including the 10 specialists' designs; Part 37: 8 legendary blueprints; Part 38: 8 lost designs found in puzzle compartments and on beaten guardians |
| Smithing specializations (at 10 and 25) | Done | Part 27: Bladesmith, Weaponsmith, Bowyer, Armorer, Runesmith |
| Material synergies, found by forging | Done | Part 27: all 12 |
| Anvil shaping minigame (heat, five strikes) | Done | Part 26 |
| 3D forge preview | Done | Part 53: a turning model of the weapon you are making, in the colours of the materials you chose |
| Forged weapon and armour models | Partial | Part 53: forged weapons are coloured by their blade, grip and core materials, in your hand and in the preview. Forged armour keeps the standard gear pictures |
| Wear, breaking and repair | Done | Part 26 |
| The forging journal | Done | Part 27: designs, synergies (with hints), materials examined, the great forges |
| Weaponsmith and Armorer workshops in Aldmoor | Done | Part 27: forged stock each day, repairs for coins, their forge |
| Master Brandt's apprenticeship | Done | Part 27: nine lessons |
| The great forges of the world | Done | Part 27: six in their lands, and the Ancient Dwarven Forge deep in the Depths |
| Legendary blueprints and materials | Done | Part 37: eight legendary blueprints (Starfall Blade, Gravewarden Cleaver, Crown of the Burned King, Cathedral Aegis, Colossus Maul, Astrolabe Staff, Tidebreaker, Heart of the Mountain), each with a legendary material, at the end of its legendary place |
| Forged armour in the gear system | Done | Part 26 |
| Smithing grows as you forge | Done | Part 26 (and from repairs) |

## Character, skills and progression

| Feature | Status | Notes |
|---|---|---|
| Site of Grace levels (9 attributes) | Done | Part 23: folded into the skills, as the original did |
| Achievements | Done | Part 17 (22 achievements; the original has more, with 5 per storyline) |
| **Twelve skills** (to 150), EXP from kills, skill points | Done | Part 23 (plus Smithing) |
| Stamina bar (sprint, attacks, rolls) and mana bar | Done | Part 23 |
| Charisma prices, Dexterity potions, Taming | Done | Part 23: Charisma and Dexterity; Part 29: Taming with mounts; Part 48: the Beast Whisperer adds to it |
| Level Up page, floating +EXP | Done | Part 23 |
| Magic that grows with use, and a magic bar | Done | Part 23 (#67's version: it grows at any age) |
| **Five characters per world** with their own saves | Done | Part 25. The world (Titans, ruins, kingdoms' relations) is shared |
| Ages and growing up, childhood chores, the magic window | Done | Part 25: ages 16–100, a year every 2 hours of play, elders slower. The original later removed childhood, chores and the magic window (Part A, #67), so they aren't ported |
| The Tears of Immortality | Done | Part 25 (on the Level Up page) |
| Hardcore characters | Done | Part 25 |
| "Who are you playing as?" on the title screen | Done | Part 25 |
| Your body's look (made in Lefisha's Lounge) | Done | Part 25: build, skin, hair, beard; shown on the inventory figure and in third person (Part 29) |
| Lefisha's Lounge (character creation) | Done | Part 25 |
| **13 specialization traditions** (9 secret, 4 open), mastery, active skills, skill bar | Done | Part 48: all 134 skills. Each tradition has a mastery level to 40; passives always work; four active skills on F5–F8; the Skills page on F9. Secret traditions are found by how you play |
| People of the traditions, and their quests | Done | Part 48: 14 people, 9 questlines with duels, choices and the Empty Hand Oath; milestones for the 4 open traditions |
| Prince reputation tiers (Stranger to Sworn Shield) | Replaced | By your standing with two crowns, -100 to 100 (owner, 23 Dec 2026: "Build the kingdoms"; an older save's standing carries over). Was, Part 43: five tiers per prince from Voidbringer kills and cocoons near his camp and his errands; 500 coins at Friend, two of his soldiers ride with you on the Plains at Ally, his Wardplate at Sworn Shield |

## The world and its places

| Feature | Status | Notes |
|---|---|---|
| The world grid, lands, wandering borders | Done | Part 11 |
| Hills and mountains | Done | |
| Swimming | Done | |
| Grassy Plains, Whispering Forest, Frostreach, Burning Wastes, Celestial Heights, Sunscorch Desert | Done | |
| The Shattered Plains (now the Yornlands): chasms, bridges, the deep layer, warcamps | Done | Part 15; the ten warcamps are ten strongholds of two kingdoms at war since 23 Dec 2026 (`docs/Yornlands_Spec.md`) |
| The Wyrmreach as a land | Done | Part 40: its twelve kinds of dragon, its 25 materials, Anelse's and the God Dragons' nests |
| Sky, day and night, clouds, stars | Done | Part 12 (the original also has the Milky Way) |
| Weather by land | Done | |
| Grass, bushes, pebbles, logs, wildlife | Done | |
| Five kingdoms, roads, kingdom dungeons | Done | Part 13 |
| Kingdoms growing and diplomacy | Done | |
| Caves, ruins, claimable houses | Done | Part 16 |
| World map with house teleport | Done | Part 49: the map stays dark until you have walked there (kept in the original's format), up to 8 waypoints with right-click and beams of light over them in the world, every land's name and danger, and the roads out of Aldmoor |
| Far view: the whole world drawn cheaply in the distance | Done | Part 49: the whole world beyond the detailed ground, with tree clumps around you and castles and towns as blocks; the haze is pushed out to about 2,200 tiles (less in bad weather). A setting turns it off |
| **Eleven new lands**: Thunderreach, the Shattered Hour, the Verdant Expanse, Ashenfall, the Eternal Battlefield and others | Done | Part 37: seven on the uncharted sea (with the Unwritten Expanse and the Drowned Kingdom) with their own ground, trees, weather, monsters, levels, music, 25 materials each and 29 kinds of place; four realms below or beyond (the Hollow Below, the Worldroot Depths, the Infinite Archive, the Dreaming Lands) with endless floors |
| **Orrin's Silence** (a region with Striders, Skywhales, Stonebacks, 3 dungeons and a storyline) | Done | Part 43: four grounds east of the Wyrmreach and the Shattered Plains (levels 60–104), eight wonders drawn from far off (the Standing Court, the Hollow Stair, the Ribfields and the skull, the Unfinished Wall, the Leaning Sea, the Helm, the Lowered Hand) and solid up close, footprint lakes, Striders, Skywhales, climbable Stonebacks, Burrowers, the Measurers' camp, three dungeons |
| The realms below and beyond (deeper and deeper floors) | Done | Parts 37–38 (counted here at last): the Hollow Below, the Worldroot Depths, the Infinite Archive and the Dreaming Lands go deeper floor by floor |
| Legendary places (one of each) | Done | Part 37: the Fallen Star, the Giant's Grave, the Forgotten Throne, the Crystal Cathedral, the Broken Colossus, the Lost Observatory, the Sea Fortress and the Hollow Mountain, with their legends, guardians and floors |
| **Structure framework**: ruins, towers, underground ways, natural wonders, military posts | Done | Part 36: 36 kinds in seven categories (with settlements and special discoveries), 126 places, each built from a kit in its land's stone, timber and roofing, worn by its condition (weathered, burned, overgrown, collapsed, flooded, buried...) |
| Structure interiors, puzzles, lore of each place | Done | Part 36: floors, guardians, chests, writings, puzzles, the Sealed Door; Part 51: the secret rooms behind cracked walls, remembered once found |
| Discovery: unknown landmarks become named once explored | Done | Part 36: seen within 90 paces, named within 22, both shown on the map |
| Discovery Journal | Done | Part 36: K. Filter by kind; where each place is, its condition, its history if you read it, floors explored, puzzle and guardian |
| Restoration of places | Done | Part 38: watchtowers and posts (map the land around), observatories (map a whole land), bridges, machines (something rare every day), cold forges (a forge of your own, one in every land) and fallen settlements (trading posts), with the land's materials, coins and a day or two |
| Riftstorms: a wall of storm sweeps the lands, find shelter | Done | Part 35: a 35-second warning as the wall comes in from the east, then 70 seconds of storm that pushes you west and hurts you outside shelter (towns, kingdoms, warcamps, houses, caves). The original's Stormlight refill waits for the Shardblades (Part 45) |
| Seeded rain that people react to | Done | Part 49: rain on about one day in four, at the same hours for everyone; Aldmoor's people go under a roof, talk about it and run home from monsters. (The port's day counter was fixed on the way: it had been mixed up with daylight) |
| Wind | Done | Part 30: wind, thermals, storms; Part 51: the sky ring courses (six rings on a winged mount, 900 coins the first time, Skybound) |
| Trade wagons on the roads | Done | Part 35: wagons between kingdoms that aren't at war, with two guards; save one for coins and the kingdom's thanks, lose it and the two kingdoms blame each other |
| Bandits on the roads | Done | Part 35: ambushes on the wagons (a chief, cutthroats, hexers and brutes, or monsters), as well as the bandit camps of guild quests |
| War fronts where armies meet | Done | Part 35: halfway between two kingdoms at war, seven soldiers a side; you fight for your pledged kingdom (or Aldmoor's friend), and every foe you fell counts in the war |
| Camps that can fall | Done | Part 49: raids you aren't there to stop wear a camp down; a fallen camp is ash held by Voidbringers and a Voidbringer Lord until you win it back (+40 with its prince), or its soldiers retake it after 25 minutes |
| Towns around the kingdoms (Millbrook, Ashford and others) with market rows | Done | Part 35: 13 towns with an inn, three shops, a well and lamps, on their own road to the kingdom; a market row of four stalls outside every kingdom's south gate. Trinketsmith, Alchemist (potions and ten elixirs), Gem Cutter, Armorer |
| Houses of other kingdoms you can enter | Done | Part 51: every house in the five kingdoms opens (an inn, a weaver, a hunter, a healer, a miller, an elder), each with someone at home to talk to, and the keep's great hall |
| Aldmoor's Outer Ward | Done | Part 34: no monsters close to the walls; the HUD says Aldmoor · Outer Ward |
| Lower Aldmoor, the town outside the west gate | Done | Part 34: ten solid houses along the west road, Old Maren, Corwen the carter and Sister Pell |
| Aldmoor by district | Done | Part 34: Market Row, the Gate Ward, the Plaza, Castle Square and the South Ward, with market stalls, lamp posts and training dummies (the graveyard was taken out, owner 21 Dec 2026) (Aldmoor stays the port's compact 34 × 34) |
| Inside Castle Aldmoor | Done | Part 34: the Great Hall, the throne and the court to talk to |
| Inside every building | Partial | Part 34: Aldmoor's castle, Adventurers' Hall and your house; Part 51: the kingdoms' houses and keeps. Aldmoor's shops keep their keepers at the door, as the port's town is laid out |
| Gates and doors that swing open | Done | Part 49: Aldmoor's west gate swings open as you walk up and closes behind you. Dungeon doors still slide |
| Signposts and land-danger warnings | Done | Part 49: a signpost outside the west gate names the four nearest lands and their danger; crossing into a land far above your level warns you once |
| The Adventurers' Hall | Done | Part 34: six adventurers trading tips, and the guild board |
| The Old Kings' Hall | Done | Part 39: ten rooms with statues veiled until you find each giant, lecterns with their books, the Old Kings' chests, the treasury of seven crowns and Orrin's Unworn Crown, the Map of the Vast and Archivist Velmora |
| Houses that show your story (decorations) | Done | Part 48: Titan trophies, the weapon rack, your highprince's banner, the garden |
| Animals: livestock and pets in towns | Done | Part 49: hens, a rooster, cats, dogs, goats, pigs, sheep, a cow and a horse in Aldmoor, wandering and grazing near home; cats keep away from you and dogs come to say hello |
| Sites: one jittered spot per sector | Done | Part 36: 340-pace sectors with a 70-pace dead zone, no two neighbours alike |
| A world remembered between visits (ruins, bosses, dungeons) | Done | |

## Towns, people and talking

| Feature | Status | Notes |
|---|---|---|
| Aldmoor stations and keepers | Done | Part 9 |
| King Aldric, rulers, guards | Done | |
| People with jointed bodies, walking, waving | Done | Part 18 |
| Realistic townsfolk (sculpted, skinned bodies) | Partial | Port: simple block bodies |
| A guild master in every kingdom | Done | |
| Princes and their soldiers | Done | |
| **Talk to anyone**: you type and they answer, with a built-in reply system and no AI | Done | Part 32: T near anyone; the original's patterns and phrase banks, ten speaking styles |
| Personalities, memory of you, gifts | Done | Part 32: friendship and romance, what you told them, favours, gifts that match what they love |
| Romance and weddings | Done | Part 33: courting, rings and Rings of Starlight, proposals, the wedding at the shrine, married life, divorce |
| Knowledge base: people know true things about the world | Partial | Part 32: the topic facts (44 topics); the later understanding engine (stage C) isn't ported |
| World news and rumours | Partial | Part 32: rumours about each other, about you, Titans and pledges |
| **Townsfolk who live their days** (home, work, lunch, evenings out) | Done | Part 33: fourteen of them, walking real paths through Aldmoor |
| Goals that last for days | Done | Part 33 |
| Townsfolk talking to each other | Done | Part 33: overheard when you're close |
| The People page | Done | Part 33: P, or People in the inventory |
| Following someone you're looking for | Done | Part 33: Track puts a marker over them |
| First-time introductions ("what they do") | Done | Part 32 |
| Lefisha's shrine and the Church of Lefisha (Faith) | Done | Part 33: the vow, six ranks, twelve prayers by Faith |
| Lefisha's lounge for her spouse | Done | Part 33 (and for the Voice of Lefisha) |
| The Housing Office: buy or build a house in Aldmoor (Cottage to Great Keep) | Done | Part 34: four styles, Cottage to Great Keep, restyling, ten furnishings |
| Your house as spawn point, storage, forge and stables | Done | Part 34: you wake there after a fall; chests open your Vault, your own forge, a garden. Stables stay with the Stablemaster |
| Well Rested | Done | Part 34: sleep in your bed (+8% damage, +2 regen for 20 minutes), and the fireplace (+2 regen) |
| The cartographer of Aldmoor | Done | Part 38: Ilsabet Marrow in Market Row, with expeditions and her story, The Unmapped Lands |
| Crowds with daily routines in the kingdom towns | Done | Part 35: out to the square by day, gathering in the evening, home at night |
| Hireable guild members as companions | Done | Part 49: thirty guild members of eight classes and seven ranks; one walks with you out in the world (a Cleric heals you), and comes back two minutes after being knocked out |
| Voice lines and captions | Done | The original ships no voice files (its voice folder is empty), so its talk is captions only, as the port's is |
| The knight's story | Done | Part 43: the opening and ending pages (StoryPages) |
| The Kingdom page (ruling as a ruler) | Done | Part 42: the Granary Ward (then the kingdom), seven measures, taxes, orders, advisers, matters to decide, a daily share |
| Duels | Done | Part 42: storyline duels; Part 48: the traditions' duels |
| Coachmasters, ferrymen | Done | Part 31 (coaches and ferries), Part 32 (you can talk to coachmasters) |
| Tips the first time you use a station | Done | Part 32: the introductions |

## Bosses, giants, dragons and lore

| Feature | Status | Notes |
|---|---|---|
| 18 Titans in arenas | Done | Part 14 |
| The four great lairs: goblin, orc, dragon, devil | Done | Part 14 |
| Voidbringers (now the Chasmborn, only down in the chasms), cocoons (now also what six Great Beasts hatch from), Chasm Leviathans | Done | Part 15; 23 Dec 2026 |
| Each Titan's music | Done | Part 20 |
| The world remembers slain bosses | Done | |
| **The Vast**: giants of the first age | Done | Part 39: eight of them, drawn from Godot meshes (no rigged models), far-visible |
| The Wanderer (a walking mountain) | Done | Part 39: Orm, Hesk and Vael on their circles in real time, footfalls and feet you can't pass through |
| Lumeth, the Night-Swimmer (a sky whale) | Done | Part 39 |
| Thalassor, the Undertow | Done | Part 39: its shadow under the open sea while you swim |
| The Bones of Kaul-Vorath and their risen bones | Done | Part 39 |
| Oathcleaver, the sword in the hill | Done | Part 39 |
| Ommorak, the Watcher in the Hill | Done | Part 39: its eyes open when you stand before it |
| The Rift-Eye under the Shattered Plains | Done | Part 39 (and the Sleeper's pit on dungeon floors) |
| Close encounters with giants (good or bad) | Done | Part 39: the original's thirteen timed effects, badges and vignette |
| People who remember the Vast, and the books | Done | Part 39: six people, the books' pages open as you find and meet them, the Journal of the Vast |
| **The Wyrmreach**: twelve kinds of dragon (young, adult, elder) | Done | Part 40: more and older the further north |
| Anelse, the stone angel, and the Last Light | Done | Part 40: pull it, beat her in ten minutes or it goes back. The Last Light is a Mythic weapon until Shardblades come (Part 45) |
| **The four God Dragons**: they talk, the ten tasks, their gifts | Done | Part 40: the accord (30 divine materials), the forty tasks, the fight and the fang. "Alpha" tasks count elder monsters until alphas come (Part 45); the Chained King's place is marked for Part 41 |
| Slow time (X) and step through space (Z) | Done | Part 40 (X still slides without Chronavar's gift) |
| Taming dragons | Done | Part 40: with Regnathar's Crown-right, a dragon below a third of its health |
| **Vaseshamel, the Chained King**, and the gold mirage | Done | Part 41: the stone king, his chains and shouts, the Crown Range and the hollow mountain |
| **Yusoshi the genie**: three wishes, typed in your own words | Done | Part 41: the original's interpreter (refusals, sizes, costs and tasks, secret wishes), three wishes and one back every three days |
| The Eleventh Divinity: eleven marks, the Sanctum, Harishmal | Done | Part 41: ten domains (wards, guardians, prisons), the other divine realms and their great foes, Harishmal's five modes, the Haven, mantles, the Council, his and Lefisha's story, the Final Covenant. Not ported: the Vaelthor storms and the news lines |
| The Divine Covenant | Done | Part 41 |
| Dream and Hunger effects | Done | Part 39: the Sleeper's Dream and the Rift-Eye's Hunger |
| The Chronicle of Forgeborn (L) | Done | Part 39: eighteen chapters, eight to be earned in later parts |
| The Chronicle of the Old Kings | Done | Part 39 |

## Quests, story and journal

| Feature | Status | Notes |
|---|---|---|
| Adventurers' Guild: ranks F–S, quest board, slayer and bounty contracts | Done | Part 17 |
| Royal tasks from rulers | Done | Part 13 |
| Journal of things seen | Done | Part 17 |
| Bestiary | Done | |
| Achievements | Done | |
| Writings: everything you read is kept | Done | Part 38: inscriptions, realm writings and journals, in the Discovery Journal's Writings tab |
| **The opening cutscene**: a narrated flight over the world | Removed | Part 42 built it; the owner took it out on 20 Dec 2026 (`scripts/cine.gd` deleted) |
| The tutorial in Aldmoor | Done | Not ported on purpose: the original removed it (#67) |
| A new game that starts inside | Done | Part 43: a new world opens in the great hall of Castle Aldmoor (`Game.first_steps`) |
| Story pages with art, and Endless mode | Done | Part 43: the original's pixel pictures (the fall, the feast, the Depths; the four intro pages were taken out on 20 Dec 2026) and text, page by page; the ending when the Forgeborn falls on floor 20 (floor 100 until 23 Dec 2026), which opens Endless mode |
| **Ten storylines** that begin on their own, with decisions and endings | Done | Part 42: 134 steps, rumours, story people in town and out in the lands, decisions, duels, endings with boons and titles; eight crossovers and What the Stones Remember |
| The Storylines page | Done | Part 42 (O) |
| The Ninth Name (Orrin's Silence storyline) | Done | Part 43: eight steps with Halewyn and Ysolde, the Hollow Heart, the Burrower Queen, the Warden of the Wall, the Ninth Plinth, three endings (keep the silence, say it, write it down) with titles, rewards and the Ninth of the Vast; Orrel's errands; on the quest tracker |
| The Unmapped Lands story chain | Done | Part 38 (counted here at last): Ilsabet's eight steps through the new lands, ending with you named a Pathfinder |
| Expeditions (quests made from real places) | Done | Part 38: find, explore, read, solve, defeat the guardian, the lost expedition, restore; up to four at once, from Ilsabet or settlers; the nearest show at the right of the screen |
| Quest tracker (U) | Done | Part 42: the Divinity, Anelse, the Depths, God Dragon tasks, expeditions and storylines |
| Escort quests | Done | Part 43: "Save N trade wagons from an ambush" on the guild board; a wagon you save on the roads counts |
| The journal's tabs: places, expeditions, writings, realms, legends | Done | Part 38 |
| Prince reputation quests | Done | Part 43: each prince asks you to bring down Voidbringers near his camp, pays, and remembers |
| Story achievements (5 per storyline) | Done | Parts 42–43: fifty on the achievements page (a beginning, chapters 3 and 5, an ending, a rarer ending), Three Lives and Seven Lives, and five for Orrin's Silence |

## Movement, mounts, creatures and travel

| Feature | Status | Notes |
|---|---|---|
| Walk, jump, dash | Done | |
| Swimming | Done | Part 28: diving, breath, drowning, currents and sunken caches |
| Wildlife | Done | |
| Climbing down chasm ladders | Done | Ladders on the chasm walls take you down into the Shattered Plains' chasms and back up (G) |
| **Movement update**: acceleration, terrain feel, variable jump, slide | Done | Part 28: terrain types, ice and mud, jump cut, slide and slide jump, dash jump |
| Climbing walls | Done | Part 28: walls, cliffs, trees and spires; climbing leap and vault over the top |
| Wall running | Done | Part 28: wall kick and wall to wall |
| Gliding | Done | Part 28: glider gear, dive and flare |
| Grappling hook | Done | Part 28: F to fire, anchors on spires, rope, swing release |
| The Movement page | Done | Part 28: 7 masteries, traversal gear and the Outfitter, profiles, secrets, spires |
| Flying with a fuel bar | Done | Part 29: flying mounts climb on wing endurance that grows with Flying; the sky gift (Part 45) and Shardblades (Part 47) fly too |
| **Mounts**: horses and rare creatures, taming by riding | Done | Part 29: 11 kinds with their gifts (moonlit, sand, water, shadow, healing, pack hunting, flight, frost and fire breath) |
| Stables and your creatures | Done | Part 29: the Stablemaster in Aldmoor builds them (the original puts them behind your house, which comes in Part 44); bond, V to call |
| Four new flying families | Done | Part 30: Roc, Skyreaver, Moonwing (by night) and Aetherwing, with flight speed, endurance, turning and wind resistance |
| Breeding with inherited looks, stats and temperament | Done | Part 30: genes, eleven stats, eight temperaments, patterns, mutations, rare crosses, lineage and new breeds |
| Growing up | Done | Part 30: young ones grow over two days (or 40 minutes of play) |
| **Pets** (Wisp, Wolf, Bat) | Done | Part 29: adopted from the Stablemaster |
| Trophy statues | Done | Part 44: the trophy stand at your base; Part 48: a trophy for each Titan in your house |
| Third person (F3) | Done | Part 29: your own body, sitting in the saddle when you ride |
| **Portals** with a directory | Done | Part 31: settlement, dungeon, ancient and hidden one-way portals, the Portal Directory, your own portal stone |
| Coaches, your own wagon, cargo runs | Done | Part 31 |
| Caravans you can ride | Done | Part 31: as in the original's newest build (stage G), you trade with the caravans rather than ride them |
| Boats (rowboat, sailing boat, cog) and ferries | Done | Part 31: landings, rowing and steering, mooring, ferries |
| Cable lifts (gondolas) | Done | Part 31 |
| The Old Line minecarts | Done | Part 31: halts linked to their neighbours, the greased axle-box |
| Posts outside every realm | Done | Part 31 |

## Building and gathering

| Feature | Status | Notes |
|---|---|---|
| Building materials and the Build Stash | Done | Part 44: 27 kinds (raw, each land's own, refined) in a stash with no slot limit, shown on the Build page |
| Tools (pick, axe and others) and a tool belt | Done | Part 44: Hatchet, Pickaxe, Sickle and Shovel in six tiers that wear and break; the belt beside the hotbar shows tier and wear |
| Resource nodes to gather | Done | Part 44: trees, rocks and ore veins (with coloured flecks), bushes, pebbles, logs, tall grass and earth; hold attack; they grow back on the base clock |
| Stonecall and Woodsplitter | Done | Part 44: gatherer gems for wands (sold at the Wand Shop); Earthshaper clears 3 by 3 and comes only as loot from bosses in the wilds |
| ARK-style base building | Done | Part 44: pieces on the tile grid in six tiers (Thatch, Wood, Stone, Metal, Land, Arcane) with the original's placing rules, costs and Building levels; walls and closed doors are solid; take pieces down for half back |
| The Build menu | Done | Part 44: B opens the Build page (stash and tools, refining and repairs, tiers and pieces, travel to your bed); build mode with a ghost, R, [ ], T, G and hold right click |
| Storage chest (27 slots) | Done | Part 44 |
| Base anvil | Done | Part 44: repairs tools; weapons and armour go to the forge |
| Garden plot | Done | Part 44: Flax, Reeds and Saplings grow while you play |
| Trophy stand | Done | Part 44: your weapon on display, turning slowly |
| Bed in your base | Done | Part 44: Well Rested, travel back to it, and you wake there if you die in the wilds |
| Pickups that fly to you | Done | Part 44: what you gather falls to the ground and flies to you when you come close |
| Gathering and Building on the Level Up page | Done | Part 44 |

## Art, sound and interface

| Feature | Status | Notes |
|---|---|---|
| Pixel-art monsters inflated to 3D | Done | Part 7 |
| HUD, minimap, effect badges, target panel | Done | |
| Pause menu and settings | Done | Part 20 |
| Graphics quality levels | Done | |
| Soundtrack of 133 tracks by mood | Done | Part 20 |
| Sky shader | Done | |
| Loading screen | Done | Part 46: when you continue a game, until the land around you is built; a tip, a bar, any key skips |
| **Blender-baked surfaces** (colour, normal, roughness) | Done | Part 21 |
| **Depth-lit materials** for walls, floors, roofs and the square | Done | Part 21 |
| Blender models for figures and hands | Missing | |
| 34 weapon models | Done | Part 21 |
| 28 cloth, leather, metal and scale materials | Partial | Part 21: on people. Monsters keep their puffed look |
| 381 item icons | Done | Part 21 |
| Bark, cloud, moon, flame and smoke textures | Partial | Part 21: bark, moon and flames. Clouds stay procedural |
| The grim look for everything alive | Missing | |
| The deep-blue interface theme | Done | Part 52: on by default as in the original, with a setting for the classic colours; meaningful colours and every picture stay as they are |
| Menu art (panel and button images) | Partial | Part 21: the panel backing |
| Synth sound effects | Done | Part 47: 22 sounds here and more for the Vast, made in code like the original's |
| Synth music: four kingdom songs and the dungeon rock | Partial | Replaced by the 133-track soundtrack |
| Sounds of the Vast | Done | Part 39: rumble, drone, grind and whispers |
| Key rebinding | Done | Part 46: the Controls page (pause menu): 25 actions, any key; the key you choose is passed on as the one it replaces |
| Tooltips on everything | Partial | |
| Menus that never leave a blank screen | Done | |
| Uploading your own art | Done | Part 52: Options → Your art: your own pictures for the Depths' walls, floor and ceiling, any kind of creature, and each weapon kind's pack picture |
| The creative menu, with pictures from the 3D models | Done | Part 50: every monster button shows its picture |
| First-person hands | Partial | Port: block hands. Original: Blender hand models |
| Colossus with painted 256-pixel surfaces | Done | Part 21 |

## Multiplayer, saves and modes

| Feature | Status | Notes |
|---|---|---|
| Online multiplayer: host and join, see each other, chat | Done | Part 19 (ENet instead of the ws relay) |
| Controllers | Done | |
| 5 save slots, autosave, import from Electron | Done | Part 6 |
| Settings | Done | |
| Keep inventory | Done | |
| World map | Done | |
| Downloading and loading save backups | Done | Part 46: back up a world to a file, restore one, open the backups folder |
| Two players on one screen (split screen) | Partial | Part 50: Start on a second controller splits the screen side by side; Player 2 walks, looks, jumps, swings a sword, drinks potions, goes down and gets back up, and is brought along between places. The original swaps whole player states, so its Player 2 also has an inventory, magic and skills; the port's doesn't |
| Creative mode | Done | Part 45: F10; can't be hurt, coins, potions, any item of any rarity, the Mythical items, any monster, floors |
| Hardcore mode | Done | Part 25 |
| Touch controls | Missing | Left out on purpose for Windows |
| Old-save conversion for the newer systems (gems to gemstones and others) | Partial | Part 24: gems come out of weapons into the pack and are renamed |
| Save-slot import of newer data (skills, characters, forge) | Done | Part 50: the forge (journal, lessons, synergies, specialization, sites, XP), the traditions and the map you uncovered come over too |
| Multiplayer bodies | Partial | Port: soldier bodies. Original: knights with your look |

---

## Suggested order for the missing parts

Each line is one part, about the size of the earlier ones. Earlier parts unblock later ones.

21. ✅ **Bring over the original's real art** (done). Extract the ~530 images and models from the art files: Blender surfaces with normal and
    roughness maps, 34 weapon models, 381 icons, character materials, bark, clouds, flames. Use them in the Depths, Aldmoor, the wild,
    hands and menus. **This is the biggest visual fix and it uses art that already exists.**
22. ✅ **Worn gear, the hotbar, two-handed weapons, bare fists, and E/G keys** (done).
23. ✅ **Skills and EXP, stamina and mana, the Level Up page, the dodge roll and graves** (done).
24. ✅ **Wand gemstones and spells, wand woods, Orsolya's Wand Shop** (done).
25. ✅ **Characters, ages, Hardcore, Lefisha's Lounge, the title screen's "who are you"** (done; the tutorial was removed in the original).
26. ✅ **The Forge, part 1: material properties, blueprints, anvil shaping, wear and repair** (done).
27. ✅ **The Forge, part 2: specializations, synergies, smiths, apprenticeship, great forges** (done; legendary blueprints come with the unmapped lands).
28. ✅ Movement: slide, climb, wall run, glide, grappling hook, diving, and the Movement page.
29. ✅ Mounts, stables, taming, third person (F3), and pets.
30. ✅ Flying families, breeding, wind.
31. ✅ Transport: portals, coaches and wagons, boats and ferries, gondolas, minecarts.
32. ✅ Talking to people, part 1: the conversation system, personalities, memory, gifts.
33. ✅ Talking to people, part 2: daily routines, goals, the People page, weddings, Lefisha's shrine and church.
34. ✅ Aldmoor in full: districts, the Outer Ward, Lower Aldmoor, the castle and building interiors, and the Housing Office.
35. ✅ Towns around the kingdoms, crowds, trade wagons, bandits on the roads, war fronts, highstorms.
36. ✅ The structure framework: towers, underground ways, wonders, posts, interiors, puzzles, discovery, the Discovery Journal.
37. ✅ Eleven new lands and their materials, and the legendary places.
38. ✅ Expeditions, the cartographer, restoration, lost designs, writings, and the realms below.
39. ✅ The Vast: the six giants, encounters, the books, the Old Kings' Hall, the Chronicles.
40. ✅ The Wyrmreach: dragons, Anelse, the God Dragons with their tasks and gifts, and taming dragons.
41. ✅ The Chained King, Yusoshi's wishes, and the Eleventh Divinity.
42. ✅ Storylines (10 campaigns), the Kingdom page, the quest tracker, and the opening cutscene.
43. ✅ Orrin's Silence and The Ninth Name (done; with escort quests, prince reputation, story pages and Endless mode, and the storylines' achievements).
44. ✅ Base building and gathering (done).
45. ✅ Mythical items, alpha monsters, water monsters, the Coin Cave and Creative mode (done; Shardblades came in Part 47, the Special items in Part 46).
46. ✅ Final pass (done): the loading screen, key rebinding, save backups, the reach arc and the Special items. The far view and a full side-by-side playthrough with the original are left, with the rows still marked Missing or Partial.
47. ✅ The Depths and Anelse Blades (done): Satan's contracts, the Sleeper Below, the gates of Aldmoor, the floor picker, a sound for each attack, and all 82 Anelse Blades with their motes.
48. ✅ Items and character (done): the 3×3 weapon grid, materials for 11 lands, the weapon rack, coin piles in the treasury, souls and classes, the 13 specialization traditions (the Empty Hand with them).
49. ✅ The world and towns (done): the map you uncover and waypoints, the far view, seeded rain, warcamps that fall, signposts and danger warnings, the swinging gate, animals in Aldmoor, hired companions, and the gates open from the start as in the original.
50. ✅ Look, interface and modes (done): split screen, the creative menu's pictures, the import of the original's forge, traditions and map, and the rows found already done. What is left, and why, is listed below.

That's about **26 more parts**, more than the 20 already done. That's consistent with the port being roughly a quarter to a third of the
original. A full feature-by-feature playtest of the original next to the port would still turn up small differences. This audit lists
every system, but it doesn't check every number inside each one.

51. ✅ Places (done): secret rooms in the world's places, the sky ring courses, the houses of the other kingdoms.
52. ✅ Interface (done): the deep-blue theme and your own art.
53. ✅ The forge (done): the 3D preview and forged weapons coloured by their materials.

## What is left, and why (after Part 53)

All 53 parts are done. What is not fully ported, and the reason:

**The original's sculpted look** (its skinned 3D bodies come from art data baked into the Electron build: `blender.js`, the creature and cloth sheets). Porting these means rebuilding those models and rigs for Godot, which is an art job more than a code job:
- Monster bodies (Partial): the port's puffed pixel bodies stay.
- Realistic townsfolk (Partial), Multiplayer bodies (Partial), First-person hands (Partial): block bodies and hands.
- Blender models for figures and hands (Missing).
- The grim look for everything alive (Missing): a shading style for those sculpted bodies.
- 28 cloth, leather, metal and scale materials (Partial): on people only, since monsters don't have the sculpted bodies to wear them.
- HD sprite pass (Missing): a 4× upscale and relight of the original's flat sprites; the port draws its own textured 3D bodies instead.

**Smaller gaps**:
- Forged armour models (Partial): forged weapons show their materials; forged armour uses the standard gear pictures.
- Draw a weapon's look (Partial): drawing works at the crafting table, not at the other benches.
- Inside every building (Partial): Aldmoor's shops keep their keepers at the door.
- Knowledge base (Partial), World news and rumours (Partial): the original's later "understanding engine" (stage C) is a large text system on its own.
- Menu art (Partial), Tooltips on everything (Partial): the panel backing and item details on hover are there; not every button has a picture or a tooltip.
- Bark, cloud, moon, flame and smoke textures (Partial): clouds stay procedural.
- Synth music (Partial): replaced by the 133-track soundtrack.
- Two players on one screen (Partial): Player 2 has a sword, potions and their own health, not a whole inventory, magic and skills.
- Touch controls (Missing): left out on purpose for Windows.
- Old-save conversion (Partial): gems come out of weapons and are renamed; the original's other one-off conversions of very old saves aren't all repeated.
