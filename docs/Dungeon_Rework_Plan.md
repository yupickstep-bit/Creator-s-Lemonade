# Dungeon Rework: Generative Ranked Gates

> **For Claude:** This is the plan for replacing the game's current dungeon system. Read the whole note first. Then do **Phase 0** before you write any code, and check in with the developer after Phase 0 and after every later phase. The note doesn't name an engine or language on purpose. Use whatever the project already uses, and follow its existing patterns.

> **Note (added when saved to the repo):** `docs/Update_Spec.md` §3 "Dungeon gates" covers the same feature in more
> detail and gives game-specific values (12 themes, 6 secret gates, rank table with monster levels 6–95, Gate
> Forge, Guild points as Hunter rank). Where the two differ, ask the owner which wins before building.

---

## 1. Goal

Right now the dungeons are **pre-placed and already loaded in the world**. That system goes away. In its place comes a **generative gate system** inspired by Solo Leveling:

- **Portals (gates)** appear in the overworld over time. They are not placed by hand.
- Every gate has a **rank** (E, D, C, B, A, S). The rank sets its difficulty, size, enemies, boss and rewards.
- Walking into a gate loads a **procedurally generated dungeon instance** that is built from a seed.
- Clearing the dungeon (killing the boss) closes the gate and pays out **rank-scaled rewards and materials**.
- A gate that is left alone too long can **"break"**, and its monsters spill into the overworld. This is optional (Phase 6).

Design pillars:
1. **Data-driven.** Ranks, themes, enemies, loot and materials all live in config/data files, not hardcoded.
2. **Deterministic.** The same gate seed always produces the same dungeon layout and contents.
3. **Instanced.** Dungeons don't sit in the world. They load when entered and unload when left.

---

## 2. Phase 0: Discovery (do this first, no code changes)

Find out how the game works today and write the findings to `docs/dungeon-discovery.md`:

- [ ] Engine, language, project structure, scene/level system.
- [ ] Every file, scene, prefab, script and data asset that belongs to the **current dungeon system**. Note how dungeons get placed, loaded, entered and exited.
- [ ] Anything else that depends on the current dungeons: quests, map markers, save data, achievements, spawn tables, NPC dialogue, tutorials.
- [ ] Existing systems you can reuse: enemy spawning, AI, loot/drop tables, inventory, items, player level/stats, save/load, scene loading, UI.
- [ ] How save data stores dungeon state (cleared flags, chest flags and so on). This matters for migration.
- [ ] Any tile/room assets that could be reused for generated rooms.

**Stop and show the developer the discovery file before going further.** Ask about anything unclear (for example, whether a dungeon is tied to the story and has to stay).

---

## 3. Phase 1: Remove the old dungeon system safely

- [ ] Put the old system behind a feature flag first (`USE_LEGACY_DUNGEONS = false`) rather than deleting it outright. Delete it in a later commit once the new system works.
- [ ] Take the pre-placed dungeon entrances and contents out of the world scenes/maps.
- [ ] Fix or stub every dependency found in Phase 0 (quests pointing at old dungeons, map markers and so on). List each one in the commit message.
- [ ] **Save migration:** old saves must still load. Old dungeon fields get ignored or converted (for example, an "old dungeon cleared" flag becomes a one-time material payout). Never crash on unknown or missing fields.
- [ ] Check: the game boots, the world loads, old saves load, and no errors or missing references show up.

---

## 4. Core concepts and data model

### 4.1 Gate ranks (config: `data/gates/ranks.json` or engine equivalent)

| Rank | Color | Recommended player level | Rooms | Enemy level | Elites | Boss | Lifetime before break | Spawn weight |
|---|---|---|---|---|---|---|---|---|
| E | White/grey | 1–10 | 5–7 | 1–10 | 0–1 | Weak boss | 60 min | 40 |
| D | Green | 10–20 | 7–10 | 10–20 | 1–2 | Boss | 50 min | 28 |
| C | Blue | 20–35 | 10–14 | 20–35 | 2–3 | Boss | 40 min | 18 |
| B | Purple | 35–50 | 13–18 | 35–50 | 3–5 | Boss + minions | 30 min | 9 |
| A | Orange | 50–70 | 16–22 | 50–70 | 5–7 | Two-phase boss | 25 min | 4 |
| S | Red/black | 70+ | 20–28 | 70+ | 7+ | Raid-style boss | 20 min | 1 |

Every number here is a **starting value for tuning**. Keep them all in data and none in code. Match the level ranges to the game's real level curve, which Phase 0 will turn up.

Optional special variants. Each is a flag on a gate, rolled rarely:
- **Red gate:** the exit locks until the boss dies. Harder, better loot.
- **Double dungeon:** a hidden second boss room behind a secret. Very rare.
- **Rank mismatch:** the gate *looks* one rank lower than it really is (for example, a "D" that is really a "B"). Rare. Shown as a flickering portal.

### 4.2 Gate data (runtime object, saved)

```
Gate {
  id: unique id
  rank: E|D|C|B|A|S
  seed: int                 // drives all generation
  theme_id: string          // e.g. "crypt", "ice_cave", "insect_hive"
  variant_flags: [red_gate, double_dungeon, rank_mismatch]
  world_position
  spawn_time, expire_time   // world/game time
  state: OPEN | IN_PROGRESS | CLEARED | BROKEN
  first_clear_by: player id or null
}
```

### 4.3 Themes (`data/gates/themes/*.json`)

A theme holds: the tileset/room kit, the enemy pool for each rank, the boss pool for each rank, the ambient look (lighting, fog, music), and the theme's own material drops. Start with **2 themes** and add more later.

```
Theme {
  id, display_name
  allowed_ranks: [E, D, C, ...]
  room_kit: reference to room prefabs/tiles
  enemy_pool: { rank: [ {enemy_id, weight} ] }
  boss_pool:  { rank: [ boss_id ] }
  theme_materials: [ {material_id, weight} ]
}
```

---

## 5. Phase 2: Gate spawning in the overworld

- [ ] **GateManager**: one global system that owns every active gate.
- [ ] Spawn loop: every `spawn_interval` (data-driven, for example every 5–10 minutes of game time), try to spawn a gate if `active_gates < max_active_gates`.
- [ ] Choose the rank by **weighted random** from `ranks.json`. Optionally shift the weights toward the player's level so a level 5 player mostly sees E and D.
- [ ] Choose a position with valid rules: on walkable ground, not inside buildings or water, at least `min_distance` from other gates and from towns or safe zones, and inside loaded or valid terrain.
- [ ] Choose a theme that allows that rank, using biome if the world has biomes (for example, ice_cave only in snow).
- [ ] `seed = hash(world_seed, gate_id)` so every gate can be rebuilt exactly.
- [ ] Portal visual: color by rank, size grows with rank, plus a particle effect. The rank-mismatch variant shows the fake color.
- [ ] Map/minimap markers with the rank letter.
- [ ] Interaction: walk up and a prompt shows **rank, theme name, recommended level, and a warning if the player is underleveled**. Confirm to enter.
- [ ] Gates expire. When `expire_time` passes, a gate becomes BROKEN (Phase 6) or simply closes if breaks are off.
- [ ] Save and load every active gate.

---

## 6. Phase 3: Procedural dungeon generation

Generation runs **only from the gate's seed** through a seeded RNG. Never use the global random source.

### 6.1 Layout algorithm (pick whichever suits the game's view and engine)

**Recommended default: room graph + prefab rooms** (the Binding of Isaac / Enter the Gungeon style):
1. Roll the room count from the rank range.
2. Build a graph: start room → main path to the boss room (about 60% of the rooms) → side branches for treasure, elite and secret rooms.
3. Add 1–2 loops on B rank and above so the layout isn't a straight line.
4. Put a handmade **room prefab** from the theme's room kit at each node, matched by door connections (N/S/E/W).
5. Join rooms with corridors or straight door-to-door links.
6. Check the result: the boss room can be reached, there is no overlap, and the start is far from the boss. If a check fails, reseed with `seed + attempt` and retry, up to N times.

Alternatives, if they fit the game better:
- **BSP rooms and corridors** for a classic grid dungeon look.
- **Cellular automata** for natural caves, best for cave themes.
- **Wave Function Collapse** for tile-based 2D games that already have a tileset with socket rules.

### 6.2 Room types

| Type | Contents | Frequency |
|---|---|---|
| Start | Entrance/exit portal, safe | 1 |
| Combat | Enemy pack from the theme pool | Most rooms |
| Elite | One strong enemy with modifiers | Count from rank table |
| Treasure | Chest, no enemies or a light guard | 1–3 |
| Mining/Resource | Material nodes to harvest | 0–2 (more at higher ranks) |
| Secret | Hidden entrance, bonus loot | 0–1, 15% chance |
| Pre-boss | Rest spot / checkpoint | 1 (B+ only) |
| Boss | Boss arena, exit portal appears on clear | 1 |

### 6.3 Instancing
- [ ] The dungeon loads as its **own scene/instance** that isn't part of the world. Save the player's overworld position on entry and send them back there on exit.
- [ ] Unload the dungeon when the player leaves it.
- [ ] If the player leaves mid-run: in normal gates the gate stays IN_PROGRESS and the layout regenerates from the seed, while killed enemies and opened chests stay saved as deltas. In red gates they can't leave until the boss is dead.

---

## 7. Phase 4: Enemies and bosses

- [ ] Enemy level = a roll inside the rank's enemy level range, rising slightly the deeper the room sits.
- [ ] Pack size and composition come from the theme's enemy pool for that rank.
- [ ] **Elites:** a normal enemy with 1–3 random modifiers (for example, Armored, Swift, Regenerating, Explosive on death). Modifiers are defined in data.
- [ ] **Boss:** taken from the theme's boss pool for that rank. A-rank bosses get a second phase. S-rank bosses get several phases and adds.
- [ ] Reuse existing enemy and AI systems wherever you can. Only build new enemies if Phase 0 shows there aren't enough.
- [ ] Killing the boss → gate state becomes CLEARED, the exit portal and the reward chest appear, and "Gate Cleared" UI shows.

---

## 8. Phase 5: Rewards and materials

### 8.1 Material tiers (`data/gates/materials.json`)

Every rank has its own materials, used for crafting and upgrades. Names are placeholders, so rename them to fit the game's world.

| Rank | Core drop (every clear) | Ore / resource nodes | Rare drop |
|---|---|---|---|
| E | Dim Mana Shard | Iron Ore | Cracked Core |
| D | Mana Shard | Iron, Silver Ore | Faint Core |
| C | Mana Crystal | Silver, Mithril Ore | Beast Core |
| B | Bright Mana Crystal | Mithril, Runestone | Elite Core |
| A | Radiant Mana Crystal | Runestone, Adamant Ore | Monarch Fragment |
| S | Pure Mana Crystal | Adamant, Starmetal | Monarch Core |

Each theme also adds its own drops (for example, an ice cave drops Frost Fang and Frozen Heart).

### 8.2 Where rewards come from
- **Normal enemies:** small chance of materials and gold.
- **Elites:** guaranteed material, plus a chance at gear.
- **Mining nodes:** harvestable ore for the gate's rank (needs a pickaxe/tool if the game has gathering).
- **Treasure chests:** gear plus materials.
- **Boss:** the guaranteed core drop for the rank, a gear roll, and a chance at the rare drop.
- **Clear reward chest:** gold, XP and a rank-scaled bundle of materials.
- **First clear bonus:** extra reward the first time a player clears a given rank or theme.

### 8.3 Loot rules
- [ ] Every drop table lives in data, with weights and min/max quantities.
- [ ] Gear level and rarity scale with rank. For example, E only drops Common/Uncommon, while S can drop Legendary.
- [ ] Variant bonuses: red gate ×1.5 loot, double dungeon hidden boss gets its own table, rank mismatch pays out at the *real* rank.
- [ ] Loot rolls use a seeded RNG derived from `gate.seed` plus the source id, so results can be reproduced in tests.
- [ ] Hook these into the game's existing inventory/item system. If materials don't exist as items yet, add them.
- [ ] Optional: a crafting/upgrade recipe that uses the materials, so they have a purpose. Ask the developer before building this.

---

## 9. Phase 6 (optional): Gate breaks

- [ ] When a gate expires without being cleared, it becomes BROKEN.
- [ ] Monsters from the gate's pool spawn around its world position in waves (the count scales with rank).
- [ ] A world event shows up: a warning message plus a map marker.
- [ ] Killing every break monster gives a reward. Leaving them alone means they roam and might attack nearby towns, if the game has town or NPC systems.
- [ ] A setting can turn breaks off.

---

## 10. Phase 7: UI and player progression

- [ ] Gate prompt UI (rank, theme, recommended level, warnings).
- [ ] In-dungeon HUD: room counter or minimap of explored rooms, boss indicator.
- [ ] Clear screen: time, kills, loot summary.
- [ ] Optional: a **Hunter Rank** for the player (E→S) that goes up as they clear higher gates and can be used to unlock harder gates. Ask the developer first.
- [ ] Optional: a gate list or journal of active gates and their ranks.

---

## 11. Testing and validation

- [ ] **Determinism test:** generate the same seed 100 times and check the layout is identical every time.
- [ ] **Bulk seed test:** generate 500 dungeons per rank. Check every one has a reachable boss, no overlaps and no softlocks. Log failures along with their seeds.
- [ ] **Distribution test:** spawn 10,000 gates in simulation and check the rank frequencies match the weights.
- [ ] **Loot test:** simulate 1,000 clears per rank and print average materials and gear rarity, so the developer can tune.
- [ ] **Save test:** save with gates open, mid-dungeon and after a clear, then reload each case.
- [ ] **Old save test:** a save from before the rework loads without errors.
- [ ] A debug command/menu to spawn a gate of any rank/theme/variant at the player's position and to teleport to the boss room.

---

## 12. Build order (milestones)

1. **Phase 0:** discovery doc → check in.
2. **Phase 1:** old dungeons disabled, game stable, old saves load → check in.
3. **MVP:** one theme, E rank only. A gate spawns, you enter it, a simple generated layout loads, enemies and a boss appear, killing the boss gives a reward, you exit → check in and playtest.
4. Every rank from E to S, with rank scaling for rooms, enemies and loot.
5. Material tiers and full reward tables.
6. Second theme, elites, room types (treasure, mining, secret).
7. Variants (red gate, double dungeon, rank mismatch).
8. Gate breaks (optional).
9. UI polish, Hunter Rank (optional), balancing pass using the test scripts.

---

## 13. Rules for Claude while working on this

- Don't delete legacy dungeon code until the new system is working and the developer agrees.
- Keep every tunable number in data files. If a value is a guess, add a `// TUNE:` comment and list it for the developer.
- Reuse the existing systems for enemies, loot, inventory, saves and UI. Don't build parallel ones.
- Commit in small steps, one checklist item or a few at a time, with clear messages.
- When something in this plan doesn't fit how the game actually works, say so and suggest a change rather than forcing it.
- If anything about the game's story or lore depends on the old dungeons, ask before removing it.
