# Dungeon rework: Phase 0 discovery

Read-only survey for `docs/Dungeon_Rework_Plan.md` §2, checked against `docs/Update_Spec.md` §3 "Dungeon gates".
No code was changed. Line numbers are from the tree as of 2026-12-18; another agent was editing scripts at the same
time, so some numbers may drift by a few lines.

**Short version**

- The plan's "pre-placed dungeons" are the **5 kingdom dungeons** (`Realms.REALMS[*].dn`). They are stamped into the open
  world's tile map at startup. They are **not** instanced: they're always present as wall/floor tiles, and they
  "fill" with monsters when you walk inside the footprint.
- The game already has almost everything a gate needs: a seeded-capable room generator (`Dungeon.gen_map`), a
  cave-style instancing path (`Game.enter_cave` / `Structs.enter`), monster kits, bosses, Alphas, chests, materials,
  a Guild rank E–S (plus F), and a "return to the entrance" save rule for caves.
- **Biggest risk:** the kingdom dungeons' footprints are part of the world layout's spacing (`Realms.spots`, the
  `Structs` avoid list). If they are removed from the layout, caves, ruins, homes and Titan arenas move, and the
  saves that store them **by index-based id** (`hm3`, `forest7` …) break. Phase 1 must stop stamping and running the
  dungeons but keep their layout reservations.

---

## 1. Engine, language, structure, how "levels" work

| Item | Value |
|---|---|
| Engine | Godot 4.5.1 (Forward Plus), standard build |
| Language | Typed GDScript, tabs, one file per system (~37k lines) |
| Main scene | `main.tscn`: one `Node3D` running `scripts/game.gd` (`class Game`, 2301 lines) |
| Autoloads | `DB` (`scripts/data.gd`), `Sfx` (`scripts/sfx.gd`). No others are registered (`project.godot:14-17`) |
| Content | `data/*.json` (`mats.json`, `monsters.json`, `journal.json`, `story.json`, `talk.json`, `creatures.json` …) |
| Tests | `tests/<name>test.gd`, run with `godot --headless --path . -- --<name>test` |

There are **no level scenes**. Everything is built in code. `Game._ready` (`game.gd:70-209`) creates every subsystem with
`X.new()`, sets `x.g = self` and `add_child`s it (for example `realm_world = RealmWorld.new()` at `game.gd:95`).

### The one level grid: `g.dun`
- `Dungeon` (`scripts/dungeon.gd`, `class_name Dungeon`, 322 lines) is a tile grid plus its 3D build. It has
  `map` (1 = wall), `rooms`, `stairs`, `seen` (minimap), `doors`, and `is_wall/collide/move/los` (`dungeon.gd:20-90`).
- `g.dun` is whichever grid is "live". Movement, AI, LOS and pets all call `g.dun.*` (`move.gd:286`, `enemy.gd:180,253`,
  `pets.gd:126`).
  - In the Depths, caves and interiors it is `g.depths` (a `Dungeon`).
  - In the open world, `enter_wild` sets `dun = wild` (`game.gd:339`). `Wild` has the same API over streamed chunks.
- Geometry: walls and floors are each **one MultiMesh** (`Dungeon.build`, `dungeon.gd:194-232`). Materials come from
  `Art.surface("dwall"|"dfloor"|"dceil", tint)` (`art.gd:36`).

### Modes and how each is built, entered, left and unloaded

| Mode | Built by | Entered | Left | Unloaded |
|---|---|---|---|---|
| Depths floor | `Game.start_floor()` `game.gd:582-675`: `dun.generate()` → `extras.add_secret()` → `compute_doors()` → `build(B)`, then monsters, guardian, chests, traps | `leave_town(f)` `game.gd:322`, the stairs `game.gd:881-885`, the elevator | Stairs (`floor_n += 1`), elevator to Aldmoor | `_clear()` `game.gd:514-530` frees enemies, shots, pickups, hazards; `build()` frees the old children |
| Colossus / Mob Rush floors | `extras.colo_floor()` / `rush_floor()` via `dun.custom(...)` (`extras.gd:275-365`) | every 10th floor / 1 in 30 | stairs | same |
| Wild cave | `Game.enter_cave(c)` `game.gd:533-570`: same generator, land colours, 12–17 monsters, a dormant elder "guard", 2 chests | walking into a cave mouth, `places.gd:70-75` | standing on `dun.stairs`, `game.gd:877-880` → `leave_cave()` `game.gd:573-579` → `enter_wild(at the mouth)` | `_clear()` + `leave_wild()` |
| Ruins/towers/places interiors | `Structs.enter(id, fl)` `structs.gd:1158-1175` → `_floor()` `structs.gd:1177+`. **Seeded:** `seed(p.seed*31+fl)` → `dun.generate()` → `randomize()` (`structs.gd:1193-1197`). Multi-floor (`g.cave.fl`) | `structs.use`/doors | `Structs.back()` `structs.gd:1292-1315` | same |
| Realm interiors (Hollow Below, Archive …) | `Structs.enter_realm` / `_realm_floor` `structs.gd:1451-1524` (generate up to 7+ rooms) | special doors | `back()` | same |
| Coin Cave | `Myth.enter_cave` `myth.gd:411-482` | Stair-Keep station `stations.gd:654` | `myth.leave_cave` | same |
| **Kingdom dungeon** | **Not a separate level.** Tiles stamped into the wild at layout time, `Realms._dun_plan` `realms.gd:197-269`; roof, label and torches built by `RealmWorld.build` `realm_world.gd:122-136` | walk through its door (you stay `in_wild`) | walk out | monsters/chests removed by `dun_stop` when you're 80+ away; meshes freed by `unbuild` 300+ away |

`g.cave` is the shared "instance" record. Saving inside any cave stores the **entrance** as the wild position
(`saves.gd:80`: `wx = cave.x + 0.5`, `wz = cave.z + 7.5`), so loading puts you back outside. This is exactly the spec's
"saving inside puts you back at the portal".

---

## 2. The current kingdom-dungeon system (every piece)

### 2.1 Data
| What | Where |
|---|---|
| 5 dungeons: name `dn`, master `boss {name, b (BOSS_DEFS index), c, el}`, offset `dx/dz` | `realms.gd:33-42` (`REALMS`) |
| Thornwood → The Rootdeep Barrows (Grimbark the Rotwood Troll, poison) | `realms.gd:33-34` |
| Frosthelm → The Glacier Crypt (Hrimvald the Frost Lich, frost) | `realms.gd:35-36` |
| Cindergate → The Brimstone Pit (Azrakel, Lord of Cinders, fire) | `realms.gd:37-38` |
| Lumenspire → The Hall of Trials (Seraphiel the Fallen Archon, holy) | `realms.gd:39-40` |
| Sandhaven → The Sunken Pyramid (Ankhotep the Undying Pharaoh, void) | `realms.gd:41-42` |
| Tile ids `T_DWALL := 13`, `T_DFLOOR := 14` | `realms.gd:17-18`, `wild.gd:47-48`; solid via `Wild.SOLID` `wild.gd:57` |
| Respawn `DUNRESP := 30 min` | `realms.gd:29` |
| Art-pack looks for the 5 masters (`realm_grimbark` … `realm_ankhotep`) | `data/creatures.json:3624-3900` (not wired into the game) |

### 2.2 Placement, map stamping, roads (layout, runs once in `Realms.ensure()` → `_layout()`)
- `realms.gd:112`: `k.dun = {n, id, x, z}`, at 330 tiles out from the kingdom plus a 150 sideways offset.
- `realms.gd:132` calls `_dun_plan(k)`. `realms.gd:133` adds **two layout spots**: `[k.x,k.z,40,90]` and `[k.dun.x,k.dun.z,45,90]`.
- `_dun_plan` (`realms.gd:197-269`) builds a 60×60 maze: a 5×5 cell grid, DFS spanning tree plus 5 extra links, the
  boss room farthest by BFS and enlarged, and a door corridor toward the kingdom. It is seeded by `hash(D.id)`, so
  it's deterministic. It writes `D.x0, z0, s, ex, ez, fx, fz, rooms[], boss{}` and stamps `T_DWALL/T_DFLOOR` via `_op`.
- Road: kingdom gate to the dungeon door, `realms.gd:160-161` (`_road([_kgate(k, D.ex, D.ez), Vector2(D.ex, D.ez)])`).
- `Realms.stamp` (`realms.gd:508-518`): roads never overwrite `T_DWALL/T_DFLOOR`.
- `Realms.flat` (`realms.gd:522-531`): terrain flattens around every spot, including the dungeon spot.
- `Structs.place()` keeps 220 tiles away from each dungeon: `structs.gd:165`.
- Rendering of the tiles in the wild chunk mesher: ground colour `wild.gd:637`, 3.4 m dark wall instances
  `wild.gd:688-696` ("dwall"), minimap colours `wild.gd:924-925`.

### 2.3 Buildings and torches (`RealmWorld.build`, `realm_world.gd:56-136`)
- `realm_world.gd:122-136`: a slate roof over the whole 60×60 footprint, the name label over the door, two door
  lights with braziers, and one torch per room plus one in the boss hall.
- Built within 200 tiles, unbuilt past 300: `realm_world.gd:183-185`. `unbuild` (`:138-142`) also calls `dun_stop`.

### 2.4 Entering, running, leaving (`RealmWorld`)
| Function | Lines | Does |
|---|---|---|
| `var dun_on`, `var in_dun` | `realm_world.gd:12-13` | running dungeons / the one you're in |
| `tick(dt)` | `:176-204` | sets `in_dun` when inside the footprint; `dun_start` if not cleared; `dun_stop` past 80 tiles; wakes the master within 11 tiles (`g.guard`, `g.boss_fight`) |
| `cleared(id)` | `:207-209` | `now - prog.realm.dun[id] < DUNRESP` |
| `dun_start(id)` | `:213-238` | level = `Wild.level_at + 14`; land-themed pool from `DB.MONS`; 1–2 monsters per room (meta `dun`, `lv`); 4 chests (`g.add_chest`, pickup `.dun = id`); master = `DB.BOSSES[b]` renamed, HP ×3.6, size 3.6, dmg ×1.25, level +4, meta `dunboss` |
| `dun_stop(id)` | `:241-249` | removes its monsters and chests, ends the boss fight |
| `boss_down(e)` | `:253-275` | writes `prog.realm.dun[id] = now`; 5 × `craft.roll_mat(lv+12, bk)`; 30% a divine tier ≤2 mat; coins ≥200; +1 potion; `Realms.gain(id, 60)`; completes a `"dun"` royal task |
| Called from | `game.gd:1266` | `if e.has_meta("dunboss"): realm_world.boss_down(e)` in `Game.kill` |
| Ticked from | `game.gd:824` | `realm_world.tick(dt)` in the wild |
| Cleared on leaving the wild | `game.gd:424` → `clear()` `realm_world.gd:145-150` | |

### 2.5 Exclusion from wild spawns
- `RealmWorld.safe(x,z)` `realm_world.gd:154-165`: the dungeon part is `:159-160` (footprint +4).
- Used in `Game.wild_tick` `game.gd:458` (no spawns while you stand there) and `game.gd:465` (no spawn point there).

### 2.6 HUD, map, music, sky and other `in_dun` checks
| Where | Line | What |
|---|---|---|
| HUD place name | `hud.gd:132` | `where = Realms.K[in_dun].dun.n` |
| World map dot and name | `worldmap.gd:249-251` | purple dot `#8a5ad0`, name label |
| Map travel refused inside | `worldmap.gd:143` | "Get back out into the open first." |
| Music | `music.gd:154` | `"dun2"` track set (`music.gd:38`) |
| Dark sky indoors | `game.gd:827` | `sky.indoor = realm_world.in_dun != "" or …` |
| No mounting inside | `mounts.gd:270` | |
| No far view inside | `world2.gd:205` | |
| Transport "out in the open" | `transport.gd:78` | |
| Multiplayer position frame | `net.gd:294` | inside a dungeon you can't be followed (PORT_PLAN.md:262) |

### 2.7 Ruler page and royal tasks (`realm_ui.gd`)
- Ruler-page text: `realm_ui.gd:85` ("Their dungeon, %s, lies beyond the walls.").
- Task line: `realm_ui.gd:105` ("Clear %s and defeat %s").
- Task roll: `realm_ui.gd:187-188`, 40% `{"kind":"dun","need":1}` otherwise `{"kind":"slay","need":25+L*5}`.
- Reward: `realm_ui.gd:194-195` (×2.5 coins and 90 kingdom XP for `dun`).
- Completion: `realm_world.gd:273`. Slay counting: `Realms.on_kill` `realms.gd:583-591`.

### 2.8 Things the spec's scope list doesn't name (also depend on the dungeons)
- **Dungeon portals** (fast travel): `Transport._dports()` `transport.gd:175-183` makes a portal by each dungeon
  (`id "d_<realm>"`, fee 500), built in `_posts_tick` `transport.gd:255-261`. Woken portals are **saved** in
  `prog.trn.port["d_<realm>"] = {id,n,t,d,x,z}` (`transport.gd:681-686`). Travel uses the saved x/z (`:688-689`).
- Docs: `PORT_PLAN.md:137-149` (Part 13), `:300` (map), `:509` (portals).

---

## 3. Everything else that depends on them

| Kind | Finding |
|---|---|
| Royal tasks | §2.7 above. This is the only "quest" tied to the kingdom dungeons |
| Guild quests (`quests.gd`) | **None.** The guild "boss" quest counts only Titans and lair bosses (`quests.gd:178`). Dungeon masters do count toward `life.bosses` (`quests.gd:186`, any `boss` flag) |
| Achievements (`quests.gd:13-23`) | None specific. "Giant Slayer"/"Boss Hunter" count any boss. "Spelunker" counts `life.caves`, which is bumped on any **cave guard** kill (`game.gd:1278`); gates run as caves would count here unless excluded |
| Journal (`data/journal.json`) | `realm_<id>` entries describe the kingdoms only, not their dungeons (`quests.gd:266`) |
| Story (`data/story.json`, `story.gd`) | No objective or text names a kingdom dungeon. Objective kinds: `beasts, big, boss, calm, dist, dragon, floor, godlore, grank, inside, kill, …`. `boss` counts any boss kill (`story.gd:347`); `grank` = guild rank (`story.gd:109`) |
| NPC talk (`talk.gd`, `data/talk.json`) | Generic "dungeon" topic about the Forgeborn Depths only. No kingdom-dungeon lines |
| Lore pages | `pages.gd:9`: King Aldric's "Descend through the **Dungeon Gate**" means the Depths entrance. Watch the name clash with the new "gates" |
| Map markers | `worldmap.gd:249-251` (dots); wild minimap tile colours `wild.gd:924-925` |
| Spawn tables | `realm_world.safe` (§2.5) |
| World layout | `realms.gd:133` spots, `structs.gd:165` avoid list (see the Risks section) |
| Saves | `prog.realm.dun`, `prog.realm.task.kind == "dun"`, `prog.trn.port["d_*"]`, and the run's `wx/wz` if you saved inside a footprint (see §5) |
| Tests | `tests/kingdomtest.gd:20-23` (dungeon in its land), `:43-44` (stamped walls and door), `:105-130` (fill, chests, master, boss_down, task, save of `realm.dun`); `tests/transporttest.gd:78-85` (`TR._dports()[0]` wake and travel). Nothing else touches them; other tests use `g.dun` = the level grid, which is unrelated |
| Art pack | `data/creatures.json` `realm_*` creature briefs; `docs/Batch4_plan.md:278-337` lists them |

Unrelated look-alikes (don't touch): `g.dun` (the live grid, everywhere), `Forge.SITE[*].dun` (Depths-only forges,
`forge.gd:103`, `realms.gd:383`), `roads.gd:163` (`T.has("dun")` on towns), `orrin.gd` `o.dn`, `breed.gd` `dn`.

---

## 4. Reusable systems

| Need | Existing system | Notes |
|---|---|---|
| **Layout generator** | `Dungeon.gen_map()` `dungeon.gd:106-166`: a big hall plus up to 9 rooms, a nearest-room spanning tree, ~70% extra loops, stairs = farthest non-big room. `generate()` `:169-176` retries until ≥6 rooms | **Fixed size** `N = 44` (`generate` forces it), play area 36, ≤9 rooms. Spec wants size 44–80 and 6–24 rooms → add `generate(n, room_target)`. Uses the **global** RNG; `Structs._floor` already makes it deterministic with `seed(...)` → `generate()` → `randomize()` (`structs.gd:1193-1197`). Better: a `RandomNumberGenerator` field |
| Seeded maze (alternative) | `Realms._dun_plan` `realms.gd:197-269`: cell-grid DFS maze with its own RNG and BFS boss room | Good reference for "boss = farthest room" and reachability |
| Doors, secrets, traps, spawners | `extras.gd`: `place_traps` `:41`, `add_secret`/`secret_stuff`/`break_crack` `:85-150`, `doors_tick`/`lock_boss_doors` `:153-179`, `add_spawner` `:188` | `lock_boss_doors` already locks the hall during a boss fight. That fits red gates |
| Cave instancing | `Game.enter_cave` `game.gd:533-570`, `leave_cave` `:573-579`, stairs-exit `:877-880`; `g.cave` dict; `Structs.enter` model `structs.gd:1158-1175` | A gate = `g.cave = {"gate": id, "x": …, "z": …, "bk": …, "lv": …}`. Exit portal = `dun.stairs` (already the "way out") |
| Monster pool and spawning | `Game.spawn(m,x,z)` `game.gd:691-697` scales by `floor_n` (`Enemy.setup` `enemy.gd:96-133`, `DB.diff/diffd` `data.gd:217-223`); land pools filter `DB.MONS` by `B.bodies`/`noel` (`game.gd:470`, `realm_world.gd:217`) | Set `floor_n = lv` around spawns as `dun_start` does (`realm_world.gd:218-234`). Set meta `lv` for EXP (`Skills.mon_level` `skills.gd:116`) |
| Bodies (spec theme monsters) | `DB.BODY` `data.gd:41-54` (slime, bat, shroom, skull, eye, wisp, ghost, spider, imp, worm, cultist, golem, knight) + `DB.WEAK` `:56-62` (goblin, gnome, kobold, rat, beetle), each ×8 variants (`VARS` `:84-86`: elements + Elder) | **All 17 monster kinds named in the spec's 12 themes already exist** |
| AI | `DB.AI` `data.gd:64-72` (hop, swoop, skitter, burrow, brute, blink, phase, kite …), `Enemy.tick/_move` `enemy.gd:226-423` | |
| Attack kits | `DB.KIT` `data.gd:74-83`; `Game.attack` `game.gd:1499-1630`: single, spread, spread5, burst, homing, homing3, ring, acid, screech, spores, bone, laser, spiral, wail, web, fireball, fissure, runes, boulder, slash, dagger, mine, sling, pounce, roll, charge, flame, fireballs, axe, slam, warcry, raise, brood, stomp, quake, web3, meteors, hellfire | Spec boss sets use these, plus **missing:** `bell`, `split` (mirror), `dive`/`burrow` (worm *movement* exists; no burrow attack) |
| Bosses | `DB.BOSS_DEFS` (8 named, `data.gd:88-97`) → `DB.BOSSES` `:185-188`; `DB.make_guardian` `:230-239`; `Game.boss_special` `game.gd:1631-1656`; `Enemy.fire` cycles a kit (`enemy.gd:438-462`, extra fan of shots, more below 40% HP) | **No HP-threshold phase system.** The only "enrage" is the Colossus at 50% (`extras.gd:757`). Phases 2/3 are new code. `Game.summon` `game.gd:1480` exists for adds |
| Elites/modifiers | `Myth.alpha(e)` `myth.gd:53-72` (×1.5 HP/dmg, ×1.22 size, red eyes); Elder variants (×2.6 HP) | No Armored/Swift/Regenerating/Explosive system. Build it the way Alpha works (meta + multipliers) |
| Boss wake | dormant guard pattern: `guard.dormant = true` (`game.gd:651`), `on_boss_wake` `:699` | spec "waits asleep in its room" |
| Loot | `Game.kill` `game.gd:1242-1319` (coins, hearts, boss items, gems, gear drops); chests `add_chest` `:1779`, opened at `:1999-2012` (`DB.make_item(DB.roll_rar(luck, floor_n, min))`, `craft.on_chest`, `myth`/`blades` hooks); `DB.make_item` `data.gd:386`, `gear_drop` `:397`, `make_gem` `:410`, `roll_rar` `:243` | Chest pickups already carry tags (`ruin`, `rst`, `dun`). Use a `gate` tag for per-chest deltas |
| Rarity | `DB.RN` / `DB.RC` `data.gd:6-7`: Common, Uncommon, Rare, Epic, Legendary, Mythic, **Satanic (6)**, Divine … | Spec rank colours E–B **equal** `RC[0..3]`. Spec "loot rarity 0–6" maps straight onto `RN` |
| Materials | `craft.gd`: `MATS/MATI` from `data/mats.json` (260 mats, lands plains…shattered, tiers 0–4, rar 0–7) plus mats added in code (`Lands.add_mats`, `Wyrm.setup`, `Wands.setup_mats`, `craft.gd:62-65`); `roll_mat(lv,bk)` `:136`, `on_kill` `:151`, `on_chest` `:177`, `add_mat` `:122` (Pouch: 24 stacks × 99, `:8-9`) | **Gatestones etc. don't exist.** They must be registered in `MATI` **before a save loads**, because `Saves.apply_run` drops unknown material ids (`saves.gd:192-196`). `craft.on_chest` picks the land from `floor_n` (`depth_land`), even in caves, so gate chests need their own mat roll |
| Inventory | `player.bag/sack/hot`, `inventory.gd`; Vault `g.vault` | |
| Player level/stats | `Skills.sk(g)` (`prog.sk.L`), `xp_need(L) = 50·L^1.55` `skills.gd:48`, cap 1000 (`:137`); `Skills.xp_for` `:123` | |
| Guild rank ("Hunter rank") | `Quests.GR = F,E,D,C,B,A,S`, `GRP = 0,100,300,700,1500,3000,6000` (`quests.gd:7-9`); `prog.guild.pts`; `rank()` `:48-51` | Exists. Spec's per-gate points (20…600) add to `prog.guild.pts` |
| Save/load | `saves.gd`, see §5 | |
| UI prompts | Interact key is **G** (`hud.gd:70-88` "[G] …"; `Game.interact` `game.gd:1899`, `_interact_rest` `:1948-1993` chain of `near_station()`) | Spec says "press E", but E opens the inventory here |
| Prompt pages | `stations.gd` pages (`g.stations.open(...)`), `realm_ui.gd` custom-drawn Control | |
| Music | `music.gd`: `cave` set `:35`, `dun2` `:38`; picker `:150-167` | |
| Settings toggle | `Settings.val(key)` (`settings.gd`) | for "Gate breaks" |
| Map | `worldmap.gd` `_dot/_txt` (`:249-251` pattern) | |

---

## 5. Save data

### 5.1 Files (`saves.gd`)
- `user://slot_N[_c].json`: the run (`save_run` `saves.gd:75-96`): floor, coins, hp, items, `town`, `wild`
  (true also in caves), `wx/wz` (in a cave, the entrance), `deep`, `mats`, `parts` …
- `user://prog_N[_c].json`: this character's `g.prog`. `user://world_N.json`: the shared world keys
  `Chars.WORLD_KEYS` (`chars.gd:17`: giants, ruins, dip, brdb, **trn**, vast, …). `realm` is **not** a world key, so it's per character.
- `user://meta.json`: codex, `life` (achievements, maxFloor …).

### 5.2 Kingdom-dungeon state
| Key | Shape | Written | Read |
|---|---|---|---|
| `prog.realm.dun` | `{ "<realm id>": unix time of last clear }` | `boss_down` `realm_world.gd:257` | `cleared()` `realm_world.gd:207-209`; created by `Realms.rd` `realms.gd:539-546` |
| `prog.realm.task` | `{id, kind: "dun"\|"slay", need, have, done?}` | `realm_ui.gd:187`, `realm_world.gd:273`, `realms.gd:583-591` | `realm_ui.gd:103-110,190-195` |
| `prog.trn.port["d_<realm>"]` | `{id, n:"The Rootdeep Barrows", t:"Dungeon portal", d, x, z}` | `transport.gd:684` | Portal Directory, `trnpgo` `:688-689` |
| run `wx/wz` | position | `saves.gd:80` | `continue_game` `game.gd:258-261` |

There are no per-chest, per-kill or per-room flags. A dungeon refills fully after 30 minutes, and a partly done
run is lost when you walk 80 tiles away.

### 5.3 What a migration must handle
1. `prog.realm.dun`: ignore it (spec). Keep the key; `Realms.rd` re-creates it anyway.
2. `prog.realm.task` with `kind == "dun"`: convert it to `{kind:"slay", need:25, have:0}` on load (spec). Otherwise
   `realm_ui.gd:105` calls `k.dun.n`, which only works while `k.dun` still exists, and the task can never be finished.
3. `prog.trn.port["d_*"]`: woken dungeon portals. Keep them as plain fast-travel points (they hold x/z and work
   without `_dports`), or drop or rename them. **Owner decision.** The player paid 500 coins for each.
4. A run saved **inside** a dungeon footprint (`wild: true`, wx/wz in the 60×60 box): once the walls stop being
   stamped this is open ground, so it's safe. If any wall stays, nudge the player to `D.ex, D.ez`.
5. New gate state must not use `prog.gates` / `prog.gatesV`, because those keys are taken (Aldmoor's gates, `deep.gd:206-213`).
6. New gate materials must be in `craft.MATI` before `apply_run`, or they're deleted from pouches.

### 5.4 Tolerance for unknown or missing keys
- `_read` returns the default on a missing or unparsable file (`saves.gd:12-17`). Writes go through a temp file (`:20-28`).
- `g.prog` is a free-form Dictionary and is written back whole (`prog.duplicate()`, `saves.gd:82`), so **unknown keys
  survive** a save round-trip.
- Readers use `.get(k, default)` and normalisers (`Realms.rd`, `Quests.gd()` `quests.gd:41-46`, `Transport.S()`
  `transport.gd:41-48`). The pattern for the new system: a `gd(g)`-style accessor that creates or repairs `prog.<key>`.
- Items go through `fix_item/fix_list` (`saves.gd:118-163`). Materials and parts are filtered by known ids (`:192-205`).

---

## 6. Reusable room and tile assets

### 6.1 In use today (`art/surfaces`, via `Art.surface`)
- `dwall_*`, `dfloor_*`, `dceil_*` (colour/normal/rough, Depths, caves and interiors), `castle`, `cfloor`, `rock`,
  `door`, `slate`, `violet` …. Players can replace Depths walls/floor/ceiling with their own pictures (`YourArt`,
  `art.gd:19-23`). Note: the user asked a parallel agent to swap the game's textures for the new packs, so
  `Art.surface` may change while Phase 1 runs.
- `art/deco/dungeon.webp` (title/deco art).

### 6.2 New world texture sets (`assets/textures/world/<set>/{high,medium,low}/albedo|normal|orm.webp`, `set.json`)
| Set | `set.json` says | Gate use |
|---|---|---|
| `dungeon_wall` | Depths walls; slot `dwall` | generic gate walls |
| `dungeon_floor` | Depths floors; `dfloor` | generic gate floors |
| `dungeon_ceiling` | Depths ceilings; `dceil` | ceilings |
| `crypt_wall` | crypt walls; `cryptWall` | Drowned Crypt, Bone Ossuary, Penitent Chapel |
| `cave_rock` | cave walls; `caveRock` | Rootwarren, Ashen Dunes, cave-like themes |
| also `damp_brick`, `mossy_ruins`, `rubble_wall`, `castle_floor`, `black_marble`, `marble_tiles`, `bronze`, `gold`, `ice`, `lava_rock`, `sand` | | Gilded Vault (gold, marble), Clockwork (bronze, iron), Ember Foundry (lava_rock), Rimefrost (ice) … |
Loader: `TextureSet.material(path)` (`scripts/quality/texture_set.gd`, not wired yet).

### 6.3 Gate pack (`docs/Gate_Dungeon_Pack.md`)
- Textures: `assets/textures/gate/<theme>/{wall_1,wall_2,wall_3,floor,floor_damaged,ceiling}/` (albedo, normal,
  roughness, ao, potato_512, emissive where it glows), for **6 themes**: `drowned_crypt`, `ember_foundry`,
  `rimefrost_hollow`, `rootwarren`, `bone_ossuary`, `riftbreach`. Plus `_detail/detail_normal.png` and `_portal/portal_noise.png`.
- `scripts/gate/gate_tex.gd` (`GateTex.wall/floor/ceil(theme)`, cached, world-triplanar). This fits `Dungeon.build`'s
  MultiMesh walls (one material per MultiMesh, so wall variants 1–3 would need 3 MultiMeshes or one fixed choice).
- `scripts/gate/gate_portal.gd` + `.gdshader` (`GatePortal.material(rank)`, `open()`, `shatter()`; state 0→1→2).
- 6 gate boss models `assets/models/creatures/boss_*` (`.glb` with clips idle/walk/attack_*/roar_phase2/death),
  ids in `data/creatures.json` group `gate_boss`; loader `Monster.make` (`scripts/creatures/monster.gd`, not wired;
  the game's monsters are puffed billboards from `Tex.monster`, `enemy.gd:115-121`).
- Material icons `assets/icons/materials/*.png` (old ids only. There are no Gatestone icons yet).
- **Blockers:** `GateTex` and `GatePortal` call `Quality.p(...)`, but `Quality` (`scripts/quality/quality.gd`) is not a
  registered autoload, so both scripts won't compile until it is. The `Tex.gate_*` hooks in the doc don't exist in
  `tex.gd` yet.

---

## 7. Already present vs. spec §3

| Spec item | In the game today? |
|---|---|
| `USE_LEGACY_DUNGEONS` | **No.** Not anywhere |
| Gate / portal entities, `GateManager` | **No.** Only portal *meshes* for travel (`Transport.portal_mesh` `transport.gd:140`) and the unwired pack `GatePortal` |
| "Gatestone" materials, cores | **No** (not in `mats.json` or code) |
| Hunter rank | **Yes, as the Guild rank** F–S (`quests.gd:7-9`). Spec: "Your Hunter rank is your Guild rank", which matches. The extra **F** rank sits below E |
| Guild points | Yes, `prog.guild.pts`. Gate points would add here |
| Ranked rarity colours | Yes, `DB.RC` matches the spec's E–B colours exactly. Pack `GatePortal.RANKS` uses **different** hex values (E `#9a9aa4`, D `#3fbf5a`, …) |
| Seeded generator with size and room target | Partly: `gen_map` (fixed 44, ≤9 rooms); seeded use exists in `Structs._floor` |
| "Inside runs like a cave", save at the portal | **Yes**, the cave path (§1) |
| Exit portal beside you | Partly: exits are `dun.stairs`, which is the room the generator puts farthest away, not beside the start |
| Treasure rooms, chests, gem | Chests yes; gems via `DB.make_gem` |
| Elites with modifiers | No (Alphas and Elders only) |
| Boss phases at 50% / 20% | No (only the Colossus enrage) |
| Boss moves bell / split / dive / burrow | No |
| Red gate exit sealed | Mechanism exists: `stairs_sealed` (`game.gd:25,881-883`) + `lock_boss_doors` |
| Gate Forge stall in Aldmoor | No (Forge exists: `forge.gd`, `forge_ui.gd`, town stations in `town.gd:16+`) |
| Secret skills (Echo Strike …) | No |
| "Gate breaks" setting | No |
| `MAXF = 20`, wild Stair-Keep, `surface_keep()` (spec §2, needed for "30 from the Stair-Keep") | **No.** The Depths go to floor 100 then Endless (`PORT_PLAN.md:86`, `game.gd:1312-1315`). The Stair-Keep is a building **inside Aldmoor** (`town.gd:16`); "Endless" is still an achievement (`quests.gd:18`) |
| Never in kingdoms / near the town gate | Helpers exist: `RealmWorld.safe`, `wild.gate`, `Wild.in_water`, tile types `T_GRASS/T_FLOWER/T_PATH` |
| 12 themes' monsters | All bodies exist (§4) |
| 12 themes' textures and bosses | 6 of 12 (§6.3) |

---

## 8. Open questions for the owner

1. **Lore:** no story step, journal entry or NPC line depends on the 5 kingdom dungeons. Their names and masters
   (Grimbark, Hrimvald, Azrakel, Seraphiel, Ankhotep) appear only in `realms.gd`, the ruler page and the art-pack briefs.
   OK to retire them, or should some come back as themed gates or secret bosses?
2. **Which numbers win?** The plan and spec differ:
   - Rooms: plan E 5–7 … S 20–28; spec E 6–7 … S 19–24 (plus map sizes 44–80).
   - Levels: plan "player level" E 1–10 … S 70+; spec monster level E 6–15 … S 75–95.
   - Lifetimes and weights are the same (60/50/40/30/25/20 min; 40/28/18/9/4/1).
   - Materials: plan "Dim Mana Shard / Iron Ore / Cracked Core"; spec "Faint Gatestone / Flickerstone …". The spec's
     fit the world's names better.
   - Themes: plan starts with 2; spec lists 12 (+6 secret). The art pack covers 6.
   - Plan wants mining/resource rooms and pre-boss rest rooms; the spec has neither.
   - The spec explicitly skips saving kills and chests ("Not done yet"); the plan wants deltas saved.
3. **Level curve fit:** land levels run **6 to ~125** (`Wild.WLV` `wild.gd:94-95`, `level_at` adds up to +15, and the Orrin
   lands 60–104). The old kingdom dungeons ran at about **51 / 67 / 87 / 107 / 81** (land level +14; master +4). The
   Depths go to floor 100+. Player level is uncapped up to 1000 (`skills.gd:137`). The spec's S rank tops out at 95, so
   what rank are lands above 95 (Unwritten 110, Dream 105, Archive 100, Hour 96)? Is it S with a level clamp?
4. **Hunter rank F:** the Guild starts at rank F (0–99 pts). Does an F-rank player get the "above your rank" warning on E gates?
5. **Interact key:** the spec says "press E"; the game's interact key is **G**. Keep G?
6. **Dungeon portals:** keep the woken `d_*` portals as plain waypoints, refund 500 coins, or remove them?
7. **The empty sites:** the 5 dungeon clearings stay flat and reserved (see Risks). Leave them empty, or put something there (a ruin, a gate that always reopens)?
8. **Royal tasks:** the spec converts old `dun` tasks to 25 kills. Should new rulers offer "close a gate in our land" instead of "clear our dungeon"?
9. **Spec §2 first?** "30 from the Stair-Keep" needs the wild Stair-Keep from §2, which isn't built. Also, story step
   "Go down to floor twenty-five" (`data/story.json`) conflicts with the §2 cap at floor 20.
10. **Pack vs. spec boss identities:** pack bosses (Drowned Abbot, Slag Colossus, Rime Wyrm, Rootmother, Ossuary
    Colossus, Breach Herald) vs. spec bosses (Mother Silt, Kaldrek, Vessa, the Sporemother, Ossric, the Unmade Herald).
    The Rime Wyrm and Abbot shapes don't match the spec's Vessa and Mother Silt. Should the models be renamed, or the spec?
11. **Rank colours:** the spec's (= `DB.RC`) or the pack shader's `GatePortal.RANKS`?
12. **Spelunker achievement:** should gate clears count as "caves"?

---

## 9. Risks and suggested Phase 1 checklist

### Risks
- **World layout shift (high).** `Realms._layout` places Titans, caves, ruins, homes, forges and towns with
  `far()` checks against `spots` (`realms.gd:297-300, 353-356`). The dungeon spots are added at `realms.gd:133`, and
  `Structs.place()` avoids `k.dun` (`structs.gd:165`). Saves reference these by **index-based** ids: caves `"<land><n>"`,
  ruins `"<land>r<n>"` (`realms.gd:368-370`), homes `"hm<n>"` (`:377`), Structs ids. Owned houses, opened ruins and
  Titan kills would point at different places. → **Keep `k.dun` (x, z, n, x0/z0/s) and both spot entries; only skip the tile stamps.**
  Terrain flattening also uses spots (`Realms.flat`), so keeping them also keeps the ground heights the same.
- **`k.dun` is read in 9+ places** (§2). Removing the dict crashes those lines. Gate each read with the flag instead.
- **Threading:** `Realms.stamp` runs on chunk worker threads, so the flag must be a `const`, not a setting.
- **Global RNG:** `gen_map` and spawning use `randf()`. Seed with an RNG object or reseed/`randomize()` around
  generation (as `Structs` does), or gate layouts won't be deterministic and other systems' randomness will be skewed.
- **`craft.on_chest` and `on_kill` in caves** use the Depths/cave land. Gate drops need explicit handling.
- **The parallel texture swap** may change `Art.surface` and `Dungeon.build` while Phase 1 runs. Coordinate.
- **`GateTex`/`GatePortal` won't compile** until `Quality` is an autoload. The `Lands` autoload name clashes with `class_name Lands`.
- **Tests:** `kingdomtest` (15 checks on dungeons) and `transporttest` (dungeon portal) will fail by design. Update them in the same commit.

### Phase 1 checklist (proposed)
1. **Flag:** `const USE_LEGACY_DUNGEONS := false` in `realms.gd` (class `Realms`, top constants). Read it as `Realms.USE_LEGACY_DUNGEONS`.
2. **Layout:** in `_layout` keep `k.dun = {…}` and `spots.append` (`:112, :133`). Wrap `_dun_plan(k)`'s `_op` stamping
   (`:265-266`) so it still computes `x0/z0/s/ex/ez/rooms/boss` but doesn't stamp; skip the dungeon road (`:160-161`).
   Keep `structs.gd:165`.
3. **Buildings:** `realm_world.gd:122-136` (roof, label, torches). Wrap in the flag.
4. **Runtime:** `realm_world.gd:186-201` (in_dun, dun_start/stop, master wake): wrap in the flag, so `in_dun` stays `""`.
   `game.gd:1266` (`boss_down`) is then never hit; leave it.
5. **Spawn exclusion:** `realm_world.gd:159-160`: wrap in the flag.
6. **HUD, map, ruler text:** `hud.gd:132`, `worldmap.gd:249-251`, `realm_ui.gd:85`: wrap in the flag. `in_dun`
   checks in `music.gd:154`, `game.gd:827`, `mounts.gd:270`, `world2.gd:205`, `transport.gd:78`, `worldmap.gd:143`,
   `net.gd:294` become no-ops on their own (no change needed).
7. **Royal tasks:** `realm_ui.gd:187` always rolls `slay` when the flag is off. `realm_ui.gd:105` must not show `dun` lines.
   Add a load-time migration (in `Realms.rd` or `RealmUI.open`): `task.kind == "dun"` → `{kind:"slay", need:25, have:0, id}`.
8. **Dungeon portals:** `transport.gd:175-183, 255-261`: skip `_dports` when the flag is off. Decide what happens to saved `prog.trn.port["d_*"]` (Q6).
9. **Wild tiles:** `wild.gd:637,688-696,924-925` and `realms.gd:516` can stay (no tiles of that type will exist).
10. **Save migration:** leave `prog.realm.dun` alone. If a run's `wx/wz` falls inside a dungeon box, it's open ground now (OK).
11. **Tests:** update `tests/kingdomtest.gd:20-23,43-44,105-130` to check the dungeon is **gone** (no `T_DWALL` at `D.x0,z0`,
    no `dun_on`, a `dun` task migrates to slay 25), and `tests/transporttest.gd:78-85` (use a settlement portal instead).
    Add an **old-save test**: write a prog with `realm.dun`, `realm.task.kind == "dun"` and `trn.port.d_thornwood`, then load it.
12. **Verify:** `--kingdomtest`, `--transporttest`, `--wildtest`, `--placestest`, `--structstest`, `--titantest`,
    `--selftest` (layout unchanged: assert cave/ruin/home/Titan positions equal the legacy ones, e.g. by hashing `Realms.caves+ruins+homes+TITANS`).
13. **Commit message** lists each stubbed dependency above.

### Later phases: where to hook in (for planning)
- New `scripts/gates.gd` (`class_name Gates`, a Node like `RealmWorld`): spawn loop in the wild tick (`game.gd:824`),
  portals built near the player, prompt via the `_interact_rest` chain plus the HUD `[G]` line, and state in a new key
  (e.g. `prog.gate`, **not** `prog.gates`). Should it be shared like `trn` (`Chars.WORLD_KEYS`) or per character? (owner)
- Entering = a `Game.enter_cave`-style path with `g.cave.gate = id`; HUD branch next to `hud.gd:122-128`; music `"cave"` or a new set.
- Data: `data/gates/ranks.json`, `themes.json` (TUNE values), materials registered into `craft.MATI` at `craft._ready`.

## Owner decisions (answered 2026-12-18)

1. **Old kingdom dungeons:** retire the 5 kingdom dungeons and their masters. Keep their layout spots
   (realms.gd) in place so the index-based saved ids of caves, ruins and Titans don't shift.
2. **Numbers:** the Dungeon Rework Plan's numbers win over Update_Spec §3 (all kept in data JSON).
3. **Lands above level 95:** S rank (no rank above S).
4. **"Above your rank" warning:** only when the gate is 2 or more ranks above the player.
5. **Interact key:** stays G.
6. **Paid portals to old dungeons (`prog.trn.port["d_<realm>"]`):** on load, remove them and refund the coins paid.
7. **Spelunker achievement:** gate clears count toward it.
8. **Bosses and colours:** the art pack wins over the spec.
