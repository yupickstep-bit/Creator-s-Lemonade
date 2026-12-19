# Gate monsters and gate extras (pack 13)

Covers both art handoffs of Dec 19. Unzip over the project (`res://`). Everything was modelled in Blender.
Not tested in Godot itself: the scripts were written against Godot 4 and read through, but never run.

## 1. Gate-theme monsters (6 themes x 4 kinds, each with an elder)

48 models in `assets/models/creatures/<id>/<id>.glb`, each rigged, with the clips `idle`, `walk`, `attack`, `hit`, `die`.
The designs are my own (you chose "design your own"), so the ids are new. Suggested mapping for `themes.json` "enemies"
and `data/enemy_models.json` `by_body`:

| Theme (themes.json) | Biped | Beast | Crawler | Floater |
|---|---|---|---|---|
| drowned_crypt | gm_drowned_thrall (Drowned Thrall) | gm_drowned_hound (Bilge Hound) | gm_drowned_crawler (Crypt Crab) | gm_drowned_floater (Lantern Wisp) |
| ember_foundry | gm_foundry_thrall (Slag Thrall) | gm_foundry_hound (Cinder Hound) | gm_foundry_crawler (Forge Scuttler) | gm_foundry_floater (Ember Skull) |
| rimefrost_hollow | gm_rime_thrall (Rime Ghoul) | gm_rime_hound (Hoarfrost Wolf) | gm_rime_crawler (Ice Weaver) | gm_rime_floater (Frost Wraith) |
| rootwarren | gm_roots_thrall (Root Husk) | gm_roots_hound (Bramble Boar) | gm_roots_crawler (Warren Tick) | gm_roots_floater (Spore Pod) |
| bone_ossuary | gm_ossuary_thrall (Ossuary Ghoul) | gm_ossuary_hound (Bone Hound) | gm_ossuary_crawler (Skull Crawler) | gm_ossuary_floater (Grave Choir) |
| riftbreach | gm_rift_thrall (Shardling) | gm_rift_hound (Rift Stalker) | gm_rift_crawler (Breach Skitter) | gm_rift_floater (Watching Eye) |

- Elder version: add `_elder` to the id (`gm_rime_hound_elder`). It is its own model: 1.3 times the size, a crown of
  spikes, more of the theme's growths and a stronger glow.
- Sizes (normal): bipeds 1.7 to 2.2 m, beasts about 0.9 to 1.0 m at the shoulder, crawlers about 1 m tall and 2 m across,
  floaters 1.2 to 2.0 m hanging about 1.1 m above the floor. Exact heights are in `data/creatures.json` (`height_m`).
- Spawn: `var m := Monster.make("gm_rime_hound"); add_child(m); m.play("attack")`.
  `Monster.make` now loads any id that has `assets/models/creatures/<id>/<id>.glb`, so the six gate bosses load this way
  too. Before this change they did not: the bosses were never added to `data/monsters.json`, so `Monster.make("boss_...")`
  from the Gate pack would have failed. `scripts/creatures/monster.gd` in this zip fixes that.
- Quality:
  | Tier | File | What it is |
  |---|---|---|
  | Potato | `<id>_potato.glb` | about 2,100 triangles (2,700 elder), 256 px colour and glow, no normal map, about 230 KB |
  | Light | `<id>.glb` with Godot's Generate LODs on in the import dock | |
  | Full / High | `<id>.glb` | about 7,000 triangles (9,000 elder), 1024 px colour, normal, roughness and glow maps |
- `data/creatures.json` has all 48 entries under group `gate_monster` (subgroup = theme, `elder` true/false).

## 2. Elite modifier marks

`assets/icons/elite/<name>.png` (64 px) and `<name>_256.png`: `armored`, `swift`, `brutal`, `regenerating`, `explosive`.

In `Gates.make_elite`:

```gdscript
EliteMarks.attach(monster, ["armored", "explosive"])   # icons in a row above the head
EliteMarks.clear(monster)                              # on death
```

On Full/High it also adds a faint rim aura in the first modifier's colour (`scripts/gate/elite_aura.gdshader`).

## 3. Boss phase change

In `Gates._boss_tick`, next to `roar_phase2`:

```gdscript
boss.play("roar_phase2")
BossEnrage.start(boss, rank)      # "A" or "S"; the glow ramps up over 1.6 s and stays
BossEnrage.stop(boss)             # on death
```

It raises the glow already baked into each boss (3 times for A, 4.5 times for S), adds a pulsing rim aura and a light in
the boss's colour. Potato/Light only raise the glow.

## 4. Rime Wyrm that fits a room

`boss_rime_wyrm_coiled`: the same wyrm in a one-turn floor coil with the head reared, about 5.3 x 4.8 m on the floor and 3.9 m tall, so it fits a
10 x 10 m room at full size. In `enemy_models.json` point the rime master at `boss_rime_wyrm_coiled` and set `"k": 1.0`.
Same bone names and clips as `boss_rime_wyrm`. Its slither clips swing the coil rather than travel in a line.

## 5. "GATE CLEARED" banner

`assets/ui/gate/gate_cleared_<E|D|C|B|A|S>.png`, 900 x 160. In `Gates.show_banner` / `hud.gd`:

```gdscript
GateBanner.show(hud_node, rank)   # drops in, holds 2.2 s, fades, frees itself
```

## 6. Ore seams

`assets/models/gate/ore/<ore>_<state>.glb`. Ores: `iron`, `silver`, `mithril`, `runestone`, `adamant`, `starmetal`.
States: `full`, `half`, `spent`. About 1.1 m wide and 0.9 m tall when full (the spent stump is about 0.45 m), base at y = 0.

```gdscript
var seam := OreSeam.make("mithril"); add_child(seam)          # in Gates._ore_node
OreSeam.set_state(seam, OreSeam.state_for(ore_left, ore_total))
```

Potato/Light load `<ore>_<state>_potato.glb` (one mesh of about 400 triangles, 256 px colour, veins painted in).
Full/High load the 1,400-triangle mesh with normal map and glow map.

## 7. The 21 gate material icons

`assets/icons/materials/gate.<line>.<n>.png`, 128 px, made the same way as the other material icons and added to
`assets/icons/materials/index.json`. `data/item_art_gate.json` holds the 21 `material:<id>` keys to paste into
`data/item_art.json` (that file is not in my copy of the project).

- `gate.gemheart.0-5`: Gatestones as cut stones in rank colour, E grey to S red.
- `gate.soul.0-5`: soul motes in rank colour.
- `gate.ore.0-2`: I drew these as Runestone, Adamant and Starmetal ore. Tell me if they are meant to be other ores.
- `gate.shell.0`, `gate.frostiron.0`, `gate.crystal.0`, `gate.amber.0`, `gate.fbone.0`, `gate.obsidian.0`.

## 8. Gate break tear

```gdscript
var tear := GateTear.make(rank); tear.position = spot; add_child(tear)   # in Gates.break_gate
GateTear.seal(tear)                                                      # when quelled: closes, then frees itself
```

About 2 m wide and 4 m tall. Potato/Light: flat sprite `assets/textures/gate/_tear/tear_<rank>.png` (256 x 512, also
`tear_red.png`). Full/High: `scripts/gate/gate_tear.gdshader` (animated jagged rip, leaking streaks, light stitches while
sealing) plus a light in the rank's colour. The shader reuses the portal noise texture from the Gate pack.

## 9. Clear card, Journal rows, rank pips

- `assets/ui/gate/gate_card_<rank>.png`: 560 x 320 iron plate with a parchment panel and a header strip in the rank colour.
  `GateUI.card_style(rank)` returns it as a nine-patch, so the card can be any height.
- `gate_row.png`, `gate_row_selected.png`: 560 x 56 Journal rows. `GateUI.row_style(selected)`.
- `rank_pip_<E..S|red>.png`: 28 px rank diamonds for the rows. `GateUI.pip(rank)`.

## 10. Gate break map marker

`assets/ui/map/gate_break_16.png` and `gate_break_24.png` (red), plus `gate_break_<rank>_16/24.png` in rank colours.
`GateUI.marker(rank, big)`.

## 11. Hidden master ("The Echo of ...")

```gdscript
var echo := EchoMaster.make("boss_slag_colossus"); add_child(echo)   # in Gates._fill when meta ghid is set
EchoMaster.title("boss_slag_colossus")                               # "The Echo of the Slag Colossus"
```

This is a shader recolour (`scripts/gate/echo_ghost.gdshader`), not six more model files: the master's own model drawn
pale, see-through and rim-lit with drifting mist bands, tinted per theme. Same skeleton and clips.

## Known weak spots

- The monsters are simple shapes: readable and themed, but plainer than the bosses. The bipeds share one body plan, the
  beasts are dog-like (boar for Rootwarren), and the attack clips are generic lunges and swipes.
- The Foundry biped and beast are very dark; their iron plates barely show until the glow is seen up close.
