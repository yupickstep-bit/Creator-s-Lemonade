# Creator's Lemonade: update spec (Godot 4)

This is every update requested for Creator's Lemonade, a first-person fantasy RPG, written so another chat can build it from scratch. The game was built in Three.js and is moving to **Godot 4**; the Three.js build is reference only. Every number marked TUNE is a starting value: keep them in data files (JSON), not in code.

## 0. Ground rules (from the owner)

- **Security:** the game must never have unrestricted access to run arbitrary code, edit project files, run commands, or change arbitrary game data. Use a controlled system of approved game actions. AI dialogue must never directly run game actions.
- **No AI:** do not add an AI model or an external AI API. Do not require internet access.
- **Lore:** never silently rewrite established facts.
- **Original art only:** use Dark and Darker as visual inspiration (grim, torchlit, worn), never as something to copy. Every asset, texture, design and effect must be original.
- **Ask first:** when a design decision could significantly affect existing gameplay or save data, explain the issue and ask the owner before making it.
- **Art handoff:** art (models, textures, animations) is done in a separate chat. Code uses placeholders, and every coding reply that needs art ends with an `ART HANDOFF` block listing: kind, name, where in game, code hook, size/format, look, states/variants, quality levels (Potato/Light/Full/High), placeholder now, priority.
- **Saves:** old saves must keep loading. Keep internal ids and save keys when renaming things; only display names change.

---

## 1. Character start and gear

### Start
- Remove the "look" (outfit) option from Lefisha's Lounge. Keep every other Lounge choice.
- Every new life starts in just a loincloth, with no weapons and no starting kit.
- **Bare fists:** with no weapon you punch. A punch is a virtual weapon: dagger-style pattern, 7 damage, 0.38 s cooldown, left and right hands alternating. Show both fists in view, and a HUD box reading "Bare hands · punch · N dmg".
- Remove any "keep at least one weapon" rules and any Iron Sword fallback on load.

### Worn gear slots
The old armor sack is gone. Worn gear has 10 slots:

| Slot | Count |
|---|---|
| Head | 1 |
| Chest | 1 |
| Legs | 1 |
| Feet | 1 |
| Off-hand | 1, either a second weapon or a shield |
| Ring | 2 |
| Trinket | 3 |

- Every armor item carries a `slot` field: greaves go in legs, boots in feet, shields in off-hand.
- Equipping a piece puts it in its slot and swaps the old piece into the Pouch.
- Off-hand: a shield and a second weapon can't both be held. Whichever was equipped more recently wins, and the other goes to the Pouch.
- When loading an old save, keep the rarest piece for each slot and move the extras to the Pouch.
- Each slot gets its own icon: helmet, legs, boot, round shield, chestpiece, and a ring with a stone.
- **New gear:** add lots of unique pieces, coded in the same style as existing items. Done so far: 22 helmets, 19 leg pieces, 6 shields and 13 rings.
- Achievement "Hoarder" becomes "Wear something in every gear slot".
- Remove the merchant's "Bigger Armor Sack" upgrade.

### Pouch
- The pack and the sack are both removed. **Everything goes in one Pouch:** items and materials together.
- The Pouch is bigger than the old pack. Materials stack to 99 per stack.
- Inventory grid order: items, then material stacks, then empty cells.
- The HUD shows "pouch x/y".

---

## 2. The Depths

- The Forgeborn Depths stop at **floor 20** (`MAXF = 20`). The Colossus is the floor-20 boss.
- Beating the Colossus opens the way out, with the message "The way out of the Depths is open."
- Taking the stairs out on floor 20 runs `surface_keep()`: you climb out to the **Stair-Keep** in the wild (5% bank interest, shop restock).
- **Stair-Keep:** a walled keep on the road west of the town's main gate. It has a tower with a beacon light, banners, braziers, a stair hole with a blue glow, and a station that opens the floor picker, capped at floor 20. It shows on the world map as a blue diamond.
- The old stair inside the town is now walled up ("The old way down is walled up…").
- The elevator's top floor is capped at 20. Add a "Ride up to the surface" button.
- Remove the "Endless" (floor 101) achievement.

---

## 3. Dungeon gates (ranked portals, inspired by Solo Leveling)

### Scope
- Replace **only the 5 kingdom dungeons**. Keep the Depths, the caves and the ruins.
- Switch the old dungeons off behind `USE_LEGACY_DUNGEONS = false`. Remove what depended on them:
  - map stamping, roads, buildings and torches;
  - the code that ran them, and their exclusion from wild spawns;
  - map dots, the HUD name and the ruler-page text;
  - royal "clear the dungeon" tasks. An old save holding one gets a slay task instead (25 kills).
- Ignore the saved `prog.realm.dun`.

### Ranks (TUNE)

| Rank | Colour | Monster level | Rooms | Map size | Elites | Life (min) | Base weight | Boss HP × | Loot rarity | Guild pts | Core material | Rare material |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| E | #c9c4d4 grey | 6–15 | 6–7 | 44 | 0–1 | 60 | 40 | 0.55 | 0–1 | 20 | Faint Gatestone | Flickerstone |
| D | #5fd35f green | 15–28 | 7–9 | 48 | 1–2 | 50 | 28 | 0.8 | 1–2 | 40 | Gatestone | Emberseed |
| C | #4aa8ff blue | 28–42 | 9–12 | 56 | 2–3 | 40 | 18 | 1.1 | 1–3 | 80 | Bright Gatestone | Gloamheart |
| B | #c46bff purple | 42–58 | 12–15 | 64 | 3–5 | 30 | 9 | 1.5 | 2–4 | 150 | Gate Crystal | Duskcrown Shard |
| A | #ff9a3c gold | 58–75 | 15–19 | 72 | 5–7 | 25 | 4 | 2.0 | 3–5 | 300 | Radiant Gate Crystal | Sunfall Relic |
| S | #ff2a3a red | 75–95 | 19–24 | 80 | 7–9 | 20 | 1 | 2.8 | 4–6 | 600 | Sovereign Gate Heart | Sovereign Ember |

**Rank spread:** any rank can open anywhere, but the land's own rank (set by the area's level) is the most common there. Weight = base weight × 12 for the land's own rank, × 4 for ranks one step away, and × 0.5^(steps − 1) for ranks further away. On high land, A gates are the most common; on low land, E gates are.

### Spawning (TUNE)
- A new gate every 300 s, up to 8 open at once, and 3 when the world first starts.
- Gates open 60–240 units from the player, at least 120 apart.
- They need open ground (grass, flowers or path). They never open in the sea, in kingdoms, within 90 of the town gate, or within 30 of the Stair-Keep.
- Each gate is saved as: id, rank, shown rank, theme, secret, seed, x, z, opened time, break time, state (open / in / clear / broken / gone), red, double, mismatch, and level.
- **Portal:** a glowing upright ring coloured by rank, with a spinning disc, a light, and a label reading "Rank D Gate / The Rootwarren". The size grows with rank. A mismatch gate flickers. A secret gate is black and violet. The map shows each gate's rank letter, or "?" for a secret gate.
- **Prompt (walk up and press E):** shows rank, theme, monster level, room count, boss name, and your Hunter rank (your Guild rank), with a warning if the gate is above your rank. Red and mismatch gates add a warning. It also shows minutes until the gate breaks. Buttons: "Step through the gate" and "Leave it be".

### Inside
- Inside, a gate runs like a cave, so saving, the HUD, materials and music all work. Saving inside puts you back at the portal.
- **Seeded layout:** the same gate always builds the same dungeon. Map size and room count come from the rank; the generator takes a map size and a room target. Every room must be reachable (a test checks 240 dungeons).
- **Rooms:**
  - start room, with an exit portal beside you (press E to leave);
  - boss room: the biggest room, or the one farthest from the start;
  - 1–3 treasure rooms, each with a chest and either a gem or a glowing pile of the theme's material;
  - elite rooms;
  - fight rooms. Monsters there get 1–3 levels stronger the deeper the room.
- **Elites:** monsters with modifiers (Armored ×2.2 HP, Swift ×1.5 speed, Regenerating 3%/s, Explosive bursts on death), plus ×1.6 HP and ×1.25 damage. A gate gets 1 modifier per elite (2 from rank B, 3 at rank S). Killing an elite drops the theme's material.
- **Boss:** a gate boss has about 1100 HP × the rank's boss multiplier (secret bosses ×1.4). It waits asleep in its room.
  - Second phase below 50% HP: new attack set, +25% damage, +15% speed, and summoned adds.
  - S rank: a third phase below 20%.
- **New boss moves:**
  - Mirror split: 2 copies of the boss at 8% HP.
  - Burrow / Dive: bursts up next to you with a ring of shots.
  - Bell toll: three shockwave rings.
- **Variants (TUNE):**
  - **Red gate** (6%): the exit stays sealed until the boss dies. Loot ×1.5.
  - **Double dungeon** (2%): a hidden second boss in a side room.
  - **Rank mismatch** (4%): shows one rank lower than it really is. Inside: "This is no Rank D gate. It is Rank C!"
- Leaving an unfinished gate leaves it open. **Not done yet:** kills and opened chests aren't saved, so the gate rebuilds fresh from its seed if you go back in.

### Rewards
- **Boss loot:**
  - the rank's core material, (1 + rank index) × red multiplier;
  - 2–4 of the theme material;
  - a 20% chance of the rank's rare material (always from a hidden boss);
  - a gear piece of the rank's rarity, and coins;
  - a chance of the theme's unique item: 25%, or 40% at rank A and S, +15% for red gates, +50% for a hidden boss.
- **Guild points** = the rank's points. The first clear of each theme + rank pays double. Your Hunter rank is your Guild rank.
- **Breaks (on by default, setting "Gate breaks"):** an open gate left past its time breaks, its portal turns red, and a monster wave pours out (E 4, D 6, C 8, B 10, A 12, S 16). Beat them for a core, coins and half the Guild points. A broken gate disappears after twice its lifetime.
- **Gate Forge** (a new stall in Aldmoor):
  - Make any unique item from 8 of its theme material + 2 gate cores.
  - The best core you hold sets the rarity and level.
  - The Forge also lists the secret skills you've found.

### The 12 themes

| Theme | Home land | Element | Monsters | Boss | Boss attacks (phase 2) | Material | Unique items |
|---|---|---|---|---|---|---|---|
| The Drowned Crypt | plains | frost | skull, ghost, slime, rat | Mother Silt, the Tidewarden | spiral, wail, raise, acid (+meteors) | Silt-pearl | Tide-hook (spear), Drowned Veil (head) |
| The Ember Foundry | hell | fire | imp, golem, kobold, beetle | Kaldrek the Slag-King | slam, fireballs, quake, flame (+meteors) | Cinder-iron | Slagmaul (hammer), Forgeheart Cuirass (chest) |
| Rimefrost Hollow | frost | frost | ghost, wisp, eye, spider | Vessa of the White Hush | laser, wail, spiral, homing (+bell) | Hushglass | Hushglass Bow, Frostbound Greaves (legs) |
| The Rootwarren | forest | poison | shroom, spider, worm, beetle | The Sporemother | spores, brood, acid, spread (+split) | Bloomcap Resin | Thornlash (whip), Moldmantle (trinket) |
| The Bone Ossuary | plains | void | skull, rat, cultist, ghost | Ossric, the Many-Jawed | bone, raise, spiral, ring (+meteors) | Marrowstone | Ossuary Wall (shield), Jawbone Ring |
| The Riftbreach (S rank only) | the Yornlands | void | eye, wisp, imp, cultist | The Unmade Herald | hellfire, meteors, runes, split (+dive) | Riftshard | Herald's Edge (sword), Riftcrown (head) |
| The Gilded Vault | desert | holy | golem, kobold, gnome, goblin | Aurex the Coin-Warden | boulder, slam, stomp, runes (+split) | Tarngold | Miser's Gauntlet (ring), Vaultkeeper (shield) |
| The Mirror Labyrinth | divine | holy | ghost, eye, cultist, wisp | Countess Liraeth, the Twinned | split, laser, homing, dagger (+dive) | Mirrorsilver | Glimmer (dagger), Two-Faced Mask (head) |
| The Clockwork Undercroft | desert | shock | golem, gnome, beetle, kobold | The Grand Escapement | spiral, charge, quake, fireballs (+bell) | Brassheart Cog | Cog-flail (whip), Clockplate (chest) |
| The Ashen Dunes | desert | fire | worm, beetle, kobold, imp | Sarrow the Dune-Wyrm | burrow, boulder, fissure, acid | Glassand | Sunscour Glaive (spear), Dunestrider Boots |
| The Penitent Chapel | divine | holy | cultist, ghost, skull, bat | Abbot Corwen, the Hollow Bell | bell, wail, runes, slam | Vigilwax | Censer (hammer), Penitent's Hood (head) |
| The Stormspire Eyrie | frost | shock | bat, wisp, eye, imp | Skyrend, the Thunder-Roc | dive, fireballs, laser, spread | Galequill | Galecaller (chain), Featherstep Legs |

Gates of a theme are more likely (60%) in its home land.

### The 6 secret gates
- **Chance:** 0.4% of spawns. A secret gate shows "??? Gate" with no rank, and its rank is one above the land's own.
- Each secret gate can be cleared only once. Clearing it **teaches a permanent secret skill** (saved) and drops its secret gear at rarity 6.

| Secret gate | Hidden boss | Secret skill | What it does | Secret gear |
|---|---|---|---|---|
| The Hollow Choir | The Last Cantor | Echo Strike | 1 hit in 6 strikes again for 60% | Choirbone Circlet (head) |
| The Sunless Orchard | Mother Grafthollow | Soul Harvest | Each kill heals 4% of your HP and gives +2% damage for 8 s (up to +30%) | Graftbark Mantle (chest) |
| The Weeping Archive | Archivist Nhul | Riftsight | +0.5 luck; every dungeon, cave and gate is fully mapped when you walk in | Inkblind Lens (trinket) |
| The Glass Orrery | Starwright Ophane | Starfall | Every 7 s a star hits the nearest enemy for 2.5× your weapon damage | Orrery Band (ring) |
| The Ninefold Door | The Doorwarden | Last Ember | Once per floor, cave or gate, a killing blow leaves you at 1 HP and burns everything nearby | Doorwarden's Bulwark (shield) |
| The Quiet Hearth | The Cinder Matron | Gatewalker | Inside gates: +20% damage dealt, −15% damage taken | Hearthwalker Treads (feet) |

---

## 4. The Yornlands (formerly the Shattered Plains)

### Renames (display names only; save ids stay)

| Old | New |
|---|---|
| Shattered Plains | The Yornlands |
| Shardblade (Dead / Living) | Fallen / Waking Anelse Blade |
| The 12 top blades | Feather Blades |
| Shardplate | Wardplate |
| Gemheart / Heartgem | Yornheart (Chipped, Clear, Radiant, Flawless Yornheart, Yornheart of the Deep) |
| Highstorm | Riftstorm |
| Stormlight | Riftlight |
| Spren | Motes |
| Chasm Leviathan | kept |
| Stormrock / Shardstone / Heartstone | Riftrock / Anelse Stone / Yornstone |
| Void Ash / Shadow Ember / Void Ichor / Void Shard / Heart of Night | Chasm Ash / Dusk Ember / Rift Ichor / Rift Shard / Heart of the Chasm |
| Prince's Ribbon / Highprince's Seal | Herald's Ribbon / Warlord's Seal |

Done (23 Dec 2026) but for the Feather Blades, which became the Anelse Blades you find (the twelve named ones keep their names and stories). The two kingdoms are built: `docs/Yornlands_Spec.md` says what was decided where this text left something open. The ten highprinces are the ten old houses that knelt to one crown or the other, and the Voidbringers are the Chasmborn, who stay down in the chasms. Void Shard became the Chasm Shard: the Riftbreach's stone (section 3) is already called Riftshard.

- **Removed:** the 10 highprinces and the Voidbringers. Wild spawns that used to be Voidbringers are now native Yornlands beasts, which belong to nobody.
- **Kept:** the chasms, bridges, ladders down to the chasm floor, the monsters down there, and Chasm Leviathans.
- **Journal entries:**
  - Lands: The Yornlands;
  - the eternal war;
  - Great Beasts;
  - Chasm Leviathans;
  - Cocoons;
  - Riftstorms;
  - Legends: Anelse Blades.

### The two kingdoms

| | Varrowmark | Saelith |
|---|---|---|
| Ruler | Queen Ysenne Varrow, the Iron Widow | High King Edric Lanmere |
| Capital | Varrowhold (the westernmost stronghold) | Lanmere Court (the easternmost stronghold) |
| Colours / banner | #8a1a1a on #1a1a1a, a red anvil on black | #2a5aa8 and #e8e8f0, a blue river-eye on white |
| Faith | the Forge faith of Gorath | the faith of Othryx and Elyndra |
| Land | basalt highlands | riverland riders |
| Wants | the cocoon cores, to forge into blades | the cocoons sealed before what sleeps inside wakes |
| Fighting style | heavy infantry, broad blades: attack 1.0, defence 1.25 | riders, curved blades: attack 1.2, defence 0.9 |
| Nobles | General Hask Oram, Lady Brenna Coal, Marshal Teodric Vane | Captain-Rider Illen Marrow, Lord Cassen Wynd, Seer Amaris Lanmere |

### Strongholds
The 10 old warcamp plateaus, with palisades and bridges, keep their ids and get new names: Greyspan Ford, Cinderwatch, Thornrest, Hollow Bastion, Riftmouth Post, Ashenrise, Kestrel Tower, Sundered Gate, Marrow Hill, The Old Toll.
- The westernmost is Varrowhold and the easternmost is Lanmere Court. **The capitals never fall.**
- At the start, every other stronghold belongs to whichever capital is nearer.
- **A capital, when you're near:**
  - a royal district: keep, palace tower, and side towers in banner colours;
  - a market with stalls, barracks with a training yard, and houses along streets;
  - the ruler and three nobles, and up to 10 soldiers.
  - Note: capitals currently fit on the old camp plateau. Full-size cities would need terrain work. (Built: the ground was widened for walled cities of about 80 m.)
- **An outpost:** tents in the owner's colours, banners and emblems, a commander, up to 6 soldiers, and a label "held by X". An abandoned outpost has burnt-out tents and a cold fire.

### The eternal war (background simulation, saved in `prog.yorn`)
- **Saved state:** start time, last tick, both kingdoms (strength, supply, supply-until, cocoons won), outposts (owner, garrison, capital, damage, abandoned-until), cocoons, the Great Beast, beasts slain, beasts tamed, your standing with each kingdom, who you're sworn to, a news log of the last 30 events, Feather Blades found, and your current task.
- **One war step every 60 s of real time.** The war catches up on time you were away, up to 240 steps. In-game day = sky day length (8 min).
- **Each step:**
  1. Each kingdom regains 2.5 strength × supply (cap 160).
  2. Pick a random stronghold.
     - If it's abandoned and its time is up, a random kingdom moves in.
     - If the Great Beast is within 260: no battle there. The beast damages the garrison (−30). At 0 the outpost is overrun and abandoned for 2 days.
     - Otherwise, a 35% chance of a battle. The attacker is the rival kingdom: its strength × attack × random(0.5–1.5) against (garrison × 0.6 + defender's strength × 0.4) × defence × random(0.5–1.5). Both sides lose strength. If the attacker wins, the outpost changes hands.
  3. Every garrison recovers +2 and repairs a little.
  4. Stalemate guard.
  5. Cocoons.
  6. The Great Beast.
  7. A 12% chance of a world event.
- **Stalemate guard:** if one side holds 6 or more strongholds, or has more than 1.45× the rival's strength, then 35% of the time one of these happens:
  - fresh levies reinforce the weaker side (+45 strength);
  - the stronger side's supply wagons are lost in the chasms (supply 0.4 for 2 days);
  - a riftstorm tears through the stronger side's lines (strength × 0.75);
  - the stronger side's farthest garrison is stretched thin and goes to the rival.
- **Test result:** 500 in-game days of war, 811 changes of hands, nobody held all 10, and both capitals stood throughout.
- **Every change is written as news**, for example "Saelith took Cinderwatch from Varrowmark." Commanders and nobles tell you recent news. Entering the Yornlands shows the latest headline.

### Near the player (made real)
- **Soldiers:** a visible cap of 24 (half on Potato/Light quality). Soldiers far away update every other frame.
  - Soldiers fight native beasts, the Great Beast, enemy soldiers and hostile monsters. Archers fire from 12, melee fights at 1.3.
  - A dead soldier lowers its outpost's garrison by 10.
- **War bands:** every ~45 s, the rival of the nearest outpost you can see (not a capital) sends 4–6 soldiers at it. There are no war bands near a Great Beast.
  - If no defenders are left and the band reaches the centre, the outpost changes hands while you watch, and the news log records it.
- **Native beast raids:** beasts climb out of the chasms and march on a stronghold's gates. Soldiers defend.
- **Reputation:** standing from −100 to 100 with each kingdom.
  - Swearing to a kingdom: +20 with it, −30 with its rival. You can also stay with neither.
  - At −25 or below, that kingdom sends 3 soldiers after you near its land; killing them costs −2 standing. Its ruler won't speak to you.
- **Ruler screen:** the kingdom's description and greeting, the state of the war (strongholds held and strength for each side), your standing, buttons (Swear to X / Stay with neither / Ask for a task), and the last 6 news items.
- **Tasks:**
  - slay 15 native beasts: +15 standing and coins;
  - break a cocoon before it hatches: +25 standing.
- **Travelling merchant** (world event): appears near you for 5 minutes and opens the material trade screen.
- Chasm Leviathans and the chasm floor work as before.

### Cocoons
- **Stages:** Dormant → Awakening → Growing → Critical → Hatching, over about **7 in-game days**. Rare cocoons take ×1.2 as long and great ones ×1.5, each ±15%.
- **Kinds:** common 60%, rare 30%, great 10%. Up to 3 cocoons at once; each war step has an 8% chance of a new one on open plateau ground. The news log announces each new one.
- **Kingdom claims:** both kingdoms build claim each step: 4 × strength/100 × supply / (1 + 0.5 × cocoons won lately) × random. Claims grow at 30% near the Great Beast.
  - The first to reach 100 takes the cocoon: Varrowmark cuts the core out, Saelith seals it. The winner gets +20 strength.
  - Winning cocoons slows a kingdom's next claims, so neither side can keep taking them all.
- **Near you:** the cocoon is a real, still target that grows bigger and glows brighter each stage.
  - Soldiers from each interested kingdom gather around it and fight each other.
  - At Critical, beasts gather too.
- **Breaking it** gives Yornhearts (more for later stages and rarer cocoons), coins, a gear piece, and a 4–16% chance of a Fallen Anelse Blade. Standing: +8 with Saelith, +6 with the kingdom you're sworn to.
- **Hatching:** if no Great Beast is loose, one hatches. If one is already loose, the cocoon cracks and goes dark with nothing inside. **Only 1 Great Beast at a time.**

### Great Beasts

| Beast | Weight | Size | HP | Damage | Element | Attacks | Behaviour | Drops (core, Wardplate piece) |
|---|---|---|---|---|---|---|---|---|
| Thornmaw | 30 | 7.5 | 14000 | 32 | poison | boulder, quake, charge, slam | territorial | Thornmaw Yornheart, Thornhide Wardplate (chest) |
| Glasswing (flies) | 22 | 6.5 | 11000 | 30 | frost | laser, fireballs, spiral, dive | restless, never stays long | Glasswing Yornheart, Glasswing Wardhelm |
| The Hollow Matriarch | 20 | 7.0 | 12500 | 28 | poison | brood, webs, acid, burrow | nester, her brood swarms | Matriarch Yornheart, Broodsilk Wardgreaves |
| The Riftcaller | 14 | 6.5 | 12000 | 34 | void | runes, meteors, raise, split | drawn to awake cocoons | Riftcaller Yornheart, Riftcaller's Mantle |
| The Ashen Strider | 10 | 9.5 | 20000 | 40 | fire | stomp, quake, fissure, flame | so huge it walks through camps (megalophobia) | Strider Yornheart, Ashwalker Wardboots |
| **Duskmane** (tameable) | 4 | 6.0 | 13000 | 30 | void | charge, pounce, roll, wail | rare and proud, runs from crowds | Duskmane Yornheart, Duskmane Wardcloak |

- **Which beast hatches:** chosen by weight, so Duskmane is always the rarest. Rare and great cocoons favour the rarer beasts.
- **In the background:** the beast roams (40 × its speed per step) between plateau spots.
  - After 3 days, each step has a 2% chance that one kingdom's hunters kill it (+15 strength to them).
  - After 21 days it goes back down into the chasms.
- **Near you (within 200):** it becomes a real boss and keeps walking toward its next plateau unless you're within 25.
- **Killing it:**
  - its Yornheart, a gear piece at rarity 5–6, and 6000 coins;
  - a 30% chance of its Wardplate piece;
  - a blade roll: Feather Blade 4%, Waking 12%, Fallen 35%;
  - +10 standing with both kingdoms.
- **Taming Duskmane:** below 12% HP it is subdued: it can't die, it stops fighting, and you get a "tame" prompt. Taming it makes it yours as a mount.

### Anelse Blades (curved "slash" swords)

| Tier | Damage × | Rarity | Where from |
|---|---|---|---|
| Fallen Anelse Blade (void) | 1.35 | 4 | Great Beasts 35%, cocoons, blade caches |
| Waking Anelse Blade (holy) | 1.65 | 5 | Great Beasts 12%, blade caches 15% |
| Feather Blades (12 named) | 1.95 | 6 | Great Beasts 4%; each name drops once until all 12 are found |
| The Last Light (holy + fire) | 2.4 | 7 | Only once every Great Beast has been slain or tamed |

**Feather Blade names** (element): Dawnquill (holy), Mourncrest (void), Ashveil (fire), Thistlecall (poison), Wintersong (frost), Emberwake (fire), Hollowtide (frost), Starling Edge (shock), Greyhallow (void), Sunderplume (shock), Nightwren (void), Gloamfeather (holy).

### World events (12% per war step)
- **Feast:** +8 strength.
- **Shortage** of grain, arrows, horses or iron: supply 0.6 for 1 day.
- **War band sighted:** news only.
- **Travelling merchant**, if you're in the Yornlands.
- **Riftlight disturbance:** news only.
- **Anelse Blade rumour:** if you're there, a chest and a blade appear in the rubble nearby.
- **Abandoned outpost:** a weak outpost (garrison under 70) is left empty for 1 day.
- **Reinforcements:** +20 strength.

### Map
- Strongholds in their owner's colour, with capitals drawn bigger and names shown.
- Cocoons as pink dots. The Great Beast as an orange dot with its name.
- Legend entries: Varrowmark, Saelith, Cocoons, Great Beast, Gates.

---

## 5. Mounts ("with insane animation")

### Getting and using mounts
- **Stable:** a new stall in Aldmoor. Buy mounts there and pick which one comes when you call.
- **Riding:** press **R** in the open wild to call your mount and ride; press R again to get down.
- No riding in towns, gates, caves, the Depths or the chasm floor. Entering any of these puts you on foot.
- You can fight from the saddle. You sit higher (+0.72 × mount size), and jumps are higher.

| Mount | Speed × | Jump × | How to get it | Look |
|---|---|---|---|---|
| Riding Horse | 2.0 | 1.25 | 2,500 coins | bay brown |
| Varrowmark Warhorse | 2.1 | 1.2 | 9,000 coins + Varrowmark standing 30 | black, red barding, size 1.12 |
| Saelith Courser | 2.45 | 1.35 | 9,000 coins + Saelith standing 30 | white, blue barding, size 0.96 |
| Duskmane | 2.8 | 1.6 | tame it in the Yornlands | violet glowing mane, horns, glowing eyes, size 1.25 |

### Procedural animation (no clips)
- **Rig:** pivoting parts, named so a real model can replace them:
  - `root`, `torso` (barrel, chest, hindquarters, saddle);
  - `neck` and `head`, with `ear_l` and `ear_r`;
  - `mane0`–`mane4`, and the tail chain `tail0`–`tail3`;
  - four legs `lf`, `rf`, `lh`, `rh`, each with `_k` (knee or hock) and `_h` (hoof).
- **Gait by speed** (fraction of top speed): idle below 0.15 units/s; walk below 32%; trot below 60%; canter below 85%; gallop above.

| Gait | Leg timing (lf, rf, lh, rh) | Strides per second | Swing | Lift | Body bob | Head nod | Ground time |
|---|---|---|---|---|---|---|---|
| Walk (4-beat) | 0.25, 0.75, 0.0, 0.5 | 0.9 | 0.35 | 0.5 | 0.025 | 0.12 | 0.65 |
| Trot (diagonal pairs) | 0.0, 0.5, 0.5, 0.0 | 1.4 | 0.5 | 0.9 | 0.05 | 0.06 | 0.5 |
| Canter (3-beat) | 0.66, 0.33, 0.33, 0.0 | 1.6 | 0.7 | 1.0 | 0.07 | 0.16 | 0.42 |
| Gallop (4-beat) | 0.55, 0.65, 0.0, 0.1 | 2.1 | 0.95 | 1.2 | 0.09 | 0.2 | 0.35 |

- **Legs:**
  - Planted: the leg sweeps from forward to back under the body.
  - Lifted: it swings forward on an eased curve.
  - Front knees fold the hoof backward; hind hocks bring it forward.
- **Body and head:**
  - The body rises twice per stride for walk and trot, once for canter and gallop, and pitches with the stride.
  - The head nods against the stride, and the neck stretches out at a canter and further at a gallop.
  - The body leans into turns by turn rate × speed.
  - The rider's camera follows the body's rise and fall.
- **Mane and tail:** they trail and flutter faster at higher speed.
- **Extras:**
  - Rearing for 0.9 s when you mount: the front lifts, the front legs tuck, the neck pulls back.
  - Hoof dust at a gallop.
  - Idle: breathing, a weight shift, glances about, ear flicks, a tail swish, and an occasional paw at the ground.
- **Saved:** the mounts you own and which one you call. You always start on foot after loading.

---

## 6. Other requests and notes
- **Lore:** a Word document, a fresh rewrite titled "Creator's Lemonade: The history of Forgeborn", in 8 parts. Points marked † are proposed bridges the owner hasn't approved yet.
- **Still to do:** the audit of features that went missing in the move to Godot:
  - character: the Lounge, skills, stamina and mana, dodge, third-person view;
  - magic and crafting;
  - world content;
  - people and stories;
  - movement, travel and building;
  - local co-op, pets, fusion, the umbrella, mythical items, keys, and the full Aldmoor.
- **Tests that exist for all of this:** gates, mounts, the Yornlands, gear, the Stair-Keep, and the floor-20 run. They check seeded layouts, a long war run, rank spread, red gates, phases, loot, secret skills, breaks, the Forge, taming, blade tiers, gaits, and saving and loading.
