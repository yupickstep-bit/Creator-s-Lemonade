# Batch 2: World

## 2a. World surface materials (43 sets)

Every wall, floor, roof, road, metal and ground surface the old game used (its 21 texture slots and 53 material
presets), rebuilt as tileable PBR sets in `assets/textures/world/`. Each set has `high/` (2048 px), `medium/`
(1024 px) and `low/` (256 px, shading painted in) folders; see the main README for the file layout.

| Set | What it is | Old game slot / preset it replaces | One tile covers |
|---|---|---|---|
| `world/black_marble` | Black marble (throne rooms, the Sanctum) | blackMarble | 3.0 m |
| `world/brick` | Plain old brick | brick | 2.0 m |
| `world/bronze` | Hand-hammered bronze (metal) | bronze | 1.2 m |
| `world/castle_floor` | Castle and hall floors | cfloor | 3.0 m |
| `world/castle_stone` | Castle walls: big weathered blocks | castle, castleStone, grimCastle | 3.0 m |
| `world/cave_rock` | Cave walls | caveRock, caveStone | 4.0 m (triplanar) |
| `world/clay_roof` | Clay roof tiles | roof, clayRoof, grimClayRoof | 2.5 m |
| `world/cliff_rock` | Cliffs and boulders (use triplanar) | rock | 6.0 m (triplanar) |
| `world/cobblestone` | Streets | cobblestone, grimCobble | 2.5 m |
| `world/crypt_wall` | Crypt walls | cryptWall | 3.0 m |
| `world/damp_brick` | Wet mossy brick for cellars and sewers | dampBrick | 2.0 m |
| `world/dark_planks` | Dark plank walls and doors | darkPlanks | 2.0 m |
| `world/dirt` | Dirt paths and fields | dirt | 3.0 m |
| `world/dungeon_ceiling` | Forgeborn Depths ceilings | dceil | 3.0 m |
| `world/dungeon_floor` | Forgeborn Depths floors | dfloor | 2.5 m |
| `world/dungeon_wall` | Forgeborn Depths walls | dwall, dungeonWall, grimWall | 3.0 m |
| `world/flagstone` | Large paving slabs | flagstone, grimFlagstone | 3.0 m |
| `world/floorboards` | Interior floors | floorboards | 2.5 m |
| `world/forest_floor` | Leaf litter for woods | overworld | 3.0 m |
| `world/gold` | Hand-hammered gold (metal) | gold | 1.2 m |
| `world/grass_ground` | Base ground under grass | ground, grass, lawn, grimGrass | 3.0 m |
| `world/gravel` | Gravel | paths | 2.0 m |
| `world/ice` | Ice (Frostreach, Ice Cavern) | ice | 3.0 m |
| `world/iron` | Hand-hammered iron (metal) | iron | 1.2 m |
| `world/lava_rock` | Lava rock with glowing cracks (Burning Wastes, Lava Caves) | lavaRock | 4.0 m |
| `world/marble` | White marble (Celestial Heights, statues) | marble | 3.0 m |
| `world/marble_tiles` | Polished stone tiles (chapel, palace) | marbleTiles | 2.0 m |
| `world/mossy_ruins` | Ruins out in the lands | mossyRuins | 3.0 m |
| `world/mud_floor` | Packed earth floors | mudFloor | 3.0 m |
| `world/old_timber` | Old weathered timber, beams | oldTimber, grimLadder | 2.5 m |
| `world/planks` | Plank walls | wood, planks | 2.0 m |
| `world/plaster` | Plaster walls | plaster, grimPlaster | 3.0 m |
| `world/plaza` | Aldmoor's square | plaza | 3.0 m |
| `world/quarry_rock` | Quarries, mines | caveStone | 5.0 m (triplanar) |
| `world/rubble_wall` | Collapsed / rubble walls | rubbleWall | 3.0 m |
| `world/rusted_iron` | Rusted iron (metal) | rustedIron, trim | 1.5 m |
| `world/sand` | Sand | sand | 3.0 m |
| `world/slate_roof` | Slate roofs | slate, slateRoof, grimSlate | 2.5 m |
| `world/snow` | Snow | snow | 3.0 m |
| `world/thatch` | Thatch roofs | thatch (building tier) | 2.5 m |
| `world/timber_plaster` | Timber-framed plaster (Aldmoor houses). One frame per tile: set the uv so a tile covers one wall bay. | timberPlaster, grimTimberPlaster | 3.0 m |
| `world/town_stone` | Town walls: worn ashlar blocks | stone, townStone | 3.0 m |
| `world/violet_slate` | Violet slate (Aldmoor's noble roofs) | violet, violetSlate, grimViolet | 2.5 m |

### How to use them in Godot

1. Copy `assets/textures/world/` and `scripts/quality/texture_set.gd` into the project (Batch 1 must be in place).
2. Godot imports the WebP and PNG files by itself. For every `normal.webp`, Godot switches the import to
   *Normal Map* automatically the first time it is used as one; if it shows flat, open the Import dock, set
   **Compress > Normal Map: Enable** and click *Reimport*.
3. Apply a material in code:
   ```gdscript
   $Wall.material_override = TextureSet.material("res://assets/textures/world/castle_stone")
   ```
   or build a `StandardMaterial3D` by hand in the editor: Albedo = `albedo`, Normal = `normal`, and for
   AO / Roughness / Metallic use the same `orm` texture with channel Red / Green / Blue.
4. Tiling: set **UV1 > Scale** to `1 / uv_metres` with **World Triplanar** on for walls, cliffs and terrain (no UVs
   needed, no stretching). `texture_set.gd` does this when `set.json` says `triplanar: true`; turn it on yourself
   for any wall that should line up across meshes.
5. Lava rock has an `emission` map (glowing cracks); `texture_set.gd` turns emission on when it finds one.
6. Metals (`iron`, `gold`, `bronze`, `rusted_iron`) are real metals: their `orm` blue channel is metallic, so they
   need a reflection source: a WorldEnvironment sky, or a ReflectionProbe in interiors and dungeons.
7. Low quality uses only `low/albedo.png` with *Unshaded* off but roughness fixed; it already contains light and
   shade, so set `metallic = 0` and leave the normal off.

### Weathering (moss, wet, snow, scorch, rust, dirt, cracks)

The old game laid these over walls by code. In Godot use a **decal** (`Decal` node) or a second material pass:
these come in 2b with the land palettes.


## 2b. Lands (34 ground materials, 24 lands, 7 decals)

### New ground materials (`assets/textures/lands/`)

All are triplanar (no UVs needed). Four of them have glowing specks in an `emission` map: ash flats (embers),
celestial grass (light motes), dream moss (spores) and hour sand (golden glints).

| Set | What it is | One tile covers |
|---|---|---|
| `lands/archive_floor` | Worn tiled floor (Infinite Archive) | 3 m |
| `lands/ash_flats` | Grey ash with dying embers (Burning Wastes) | 4 m |
| `lands/battle_mud` | Churned battlefield mud (Eternal Battlefield) | 3 m |
| `lands/black_sand` | Wet black sand (Drowned Kingdom shores) | 3 m |
| `lands/blank_stone` | Colourless, half-written stone (Unwritten Expanse) | 4 m |
| `lands/burned_ground` | Burned earth (Burning Wastes, Ashenfall) | 3 m |
| `lands/celestial_grass` | Silver grass with drifting light motes (Celestial Heights) | 3 m |
| `lands/celestial_stone` | Pale gold-veined stone (Celestial Heights) | 6 m |
| `lands/cracked_earth` | Cracked dry plateau (Shattered Plains) | 3 m |
| `lands/desert_sand` | Dune sand (Sunscorch Desert) | 4 m |
| `lands/dream_moss` | Violet-teal moss with glowing spores (Dreaming Lands) | 3 m |
| `lands/forest_leaves` | Leaf litter (Whispering Forest) | 3 m |
| `lands/forest_moss` | Mossy woodland floor | 3 m |
| `lands/frozen_rock` | Frost-bitten cliffs | 6 m |
| `lands/grass_path` | Worn track through grass | 3 m |
| `lands/hour_sand` | Golden time-sand (Shattered Hour) | 3 m |
| `lands/lichen_rock` | Lichen-covered rock (Hollow Below) | 5 m |
| `lands/marsh_mud` | Swamp mud (Verdant Expanse, Drowned Kingdom) | 3 m |
| `lands/meadow_grass` | Lush meadow (Grassy Plains) | 3 m |
| `lands/packed_snow` | Trodden snow paths | 3 m |
| `lands/pale_rocks` | Hazed pale stony ground (Orrin's Silence) | 4 m |
| `lands/pebbles` | Pebbly riverbanks and shores | 2 m |
| `lands/red_earth` | Red cracked ground (Wyrmreach edge) | 3 m |
| `lands/red_sand` | Red desert sand | 4 m |
| `lands/rock_ground` | General stony ground | 4 m |
| `lands/roots` | Tangled roots (Worldroot Depths) | 3 m |
| `lands/sandstone_cliff` | Sandstone cliffs and mesas | 6 m |
| `lands/snow_ground` | Deep snow (Frostreach) | 4 m |
| `lands/sparse_grass` | Thin grass over earth | 3 m |
| `lands/storm_slate` | Wet blue slate shelves (Thunderreach) | 3 m |
| `lands/volcanic_rock` | Black volcanic cliffs | 6 m |
| `lands/winter_leaves` | Frosted leaves (Frostreach edges) | 3 m |
| `lands/withered_grass` | Dead grass (Shattered Plains, Battlefield) | 3 m |
| `lands/wyrm_scorch` | Dragon-scorched stony ground (Wyrmreach) | 4 m |

### The land table (`data/lands.json`)

Each land names the four materials its ground is made of, its fog, sun and ambient colours, and which trees grow
there. The dungeon themes and cave walls are in the same file.

| Land id (old game id) | Name | Ground | Patches | Paths | Cliffs | Fog / sun |
|---|---|---|---|---|---|---|
| `plains` | Grassy Plains | meadow_grass | sparse_grass | grass_path | cliff_rock | #8a9aa8 / #fff1dc |
| `forest` | Whispering Forest | forest_leaves | forest_moss | dirt | lichen_rock | #4a5a52 / #f0e6cc |
| `frost` | Frostreach | snow_ground | winter_leaves | packed_snow | frozen_rock | #b8c8d8 / #e8f0ff |
| `hell` | The Burning Wastes | ash_flats | burned_ground | lava_rock | volcanic_rock | #4a2018 / #ffb07a |
| `divine` | Celestial Heights | celestial_grass | marble | marble_tiles | celestial_stone | #e8e0d0 / #fff8e0 |
| `desert` | Sunscorch Desert | desert_sand | red_sand | flagstone | sandstone_cliff | #d8b890 / #fff0d0 |
| `shattered` | The Shattered Plains | cracked_earth | withered_grass | rock_ground | quarry_rock | #9a9080 / #ffe8c8 |
| `wyrm` | The Wyrmreach | wyrm_scorch | red_earth | rock_ground | volcanic_rock | #5a3a3a / #ffd0a0 |
| `thunder` | Thunderreach | storm_slate | withered_grass | rock_ground | cliff_rock | #5a6878 / #d8e4ff |
| `hour` | The Shattered Hour | hour_sand | cracked_earth | marble_tiles | celestial_stone | #c8b080 / #fff0c0 |
| `verdant` | The Verdant Expanse | forest_moss | marsh_mud | dirt | lichen_rock | #3a5a40 / #f0f0c8 |
| `ashen` | Ashenfall | ash_flats | burned_ground | gravel | volcanic_rock | #6a6460 / #e0d0c0 |
| `battle` | The Eternal Battlefield | battle_mud | withered_grass | dirt | quarry_rock | #6a6058 / #e8d8c0 |
| `unwritten` | The Unwritten Expanse | blank_stone | pale_rocks | flagstone | pale_rocks | #d8d8d8 / #ffffff |
| `drowned` | The Drowned Kingdom | black_sand | marsh_mud | pebbles | damp_brick | #2a3a40 / #c8d8e0 |
| `hollow` | The Hollow Below | lichen_rock | cave_rock | gravel | cave_rock | #1a2020 / #a0c0b0 |
| `worldroot` | The Worldroot Depths | roots | forest_moss | dirt | lichen_rock | #1a2418 / #c0d0a0 |
| `archive` | The Infinite Archive | archive_floor | floorboards | marble_tiles | castle_stone | #3a3028 / #ffe0b0 |
| `dream` | The Dreaming Lands | dream_moss | celestial_grass | marble_tiles | celestial_stone | #5a4a7a / #e0d0ff |
| `orr_plain` | Orrin's Silence: Footfall Plain | pale_rocks | withered_grass | rock_ground | quarry_rock | #b0aca4 / #f0ece0 |
| `orr_court` | Orrin's Silence: Standing Court | pale_rocks | flagstone | flagstone | castle_stone | #b0aca4 / #f0ece0 |
| `orr_ribs` | Orrin's Silence: Ribfields | pale_rocks | cracked_earth | rock_ground | quarry_rock | #a8a49c / #f0ece0 |
| `orr_sea` | Orrin's Silence: Leaning Sea | black_sand | pebbles | rock_ground | cliff_rock | #90a0a8 / #e8f0f0 |
| `sea` | The open sea | black_sand | pebbles | pebbles | cliff_rock | #5a7080 / #f0f0e8 |

### How to use them in Godot

1. Copy `scripts/world/` and `data/lands.json`. Autoload `scripts/world/lands.gd` as `Lands` (after `Quality`).
2. Terrain: any terrain mesh works (your own heightmap mesh, or a plugin such as Terrain3D / HTerrain; with a plugin,
   load the same textures into its layers instead and skip the shader).
   ```gdscript
   $Terrain.material_override = Lands.terrain_material("forest")
   Lands.apply_atmosphere("forest", $WorldEnvironment.environment, $Sun)
   ```
3. `land_terrain.gdshader` blends four layers on its own: **cliff** on slopes steeper than about 35° (tune
   `cliff_start` / `cliff_end`), **patches** of the second ground from noise (`patch_amount`), and **paths** where
   the mesh's vertex colour red channel is 1. Paint roads into the vertex colours, or generate them from your road
   data when building the terrain mesh.
4. At land borders, either use two terrain chunks with different materials, or put the neighbour land's ground in
   `ground2` and drive the patch mask with vertex colour green across the border for a soft edge.
5. Low quality: `Lands.terrain_material()` automatically loads `low/albedo.png` and sets `low_quality = true`, which
   skips normals and ORM.

### Weathering decals (`assets/textures/decals/`)

`moss`, `wet`, `snow`, `scorch`, `rust`, `dirt`, `cracks`: each is an `albedo.png` with transparency and a
`normal.png`. In Godot add a **Decal** node, set *Textures > Albedo* and *Normal*, size it, and point it at the
surface (snow: from above; moss and dirt: at the foot of walls; scorch: under fire spells and dragon breath;
cracks: on damaged and collapsed buildings). Decals cost little; on Low you can skip the small ones.


## 2c. Trees and nature (45 models, 5 leaf atlases, 5 bark materials)

### Models (`assets/models/nature/*.glb`)

`big_oak_ancient`, `big_oak_mature`, `big_oak_young`, `boulder_a`, `boulder_b`, `bush_broad`, `bush_large`, `bush_small`, `cactus_a`, `cactus_b`, `cactus_small`, `crystal_cluster_a`, `crystal_cluster_b`, `crystal_small`, `dead_tree`, `flax_stage1`, `flax_stage2`, `flax_stage3`, `grass_tall`, `grass_tuft_a`, `grass_tuft_b`, `log_dead`, `log_mossy`, `oak_ancient`, `oak_dead`, `oak_diseased`, `oak_mature`, `oak_sapling`, `oak_young`, `pale_tree`, `pebbles`, `pine_ancient`, `pine_dead`, `pine_mature`, `pine_sapling`, `pine_young`, `reeds_stage1`, `reeds_stage2`, `reeds_stage3`, `rock_a`, `rock_b`, `sapling_stage1`, `sapling_stage2`, `sapling_stage3`, `stump`

- **Growth stages:** oak and pine come as `sapling`, `young`, `mature` and `ancient`; big oak as `young`,
  `mature`, `ancient`. Ancient trees are thicker and more gnarled, with large mossy roots above ground.
- **Conditions:** `oak_diseased` (sparser crown; dress it with the diseased leaves), `oak_dead`, `pine_dead`,
  `dead_tree` (the old game's dead tree), `pale_tree` (pale bark, for the Celestial Heights and Dreaming Lands).
- **Crops:** flax, reeds and the planted sapling in three stages each (`flax_stage1..3` and so on).
- Branches split and taper; leaves are many small clusters of individual drawn leaves on cards, not blocks.
- Sizes: mature oak about 7 m, big oak 9 m, pine 11 m, ancient pine 16 m. Faces: 120 (log) to 4,700 (ancient
  big oak); Godot makes lower-detail versions for distance on import by itself.
- Each tree has a `-colonly` trunk cylinder; Godot turns it into a collision shape on import.

### Seasons and leaves (`assets/textures/nature/leaves_*`)

One atlas per season: `leaves_spring` (fresh green with blossom), `leaves_summer`, `leaves_autumn` (orange, red
and yellow), `leaves_winter` (bare twigs, snowy pine needles, frosted grass) and `leaves_diseased` (yellowed,
spotted). All five share one layout, so the same model changes season just by swapping the texture:
top-left broadleaf cluster, top-right pine spray, bottom-left small-leaf sprig, bottom-right grass.

### Wind and the season in Godot

1. Copy `scripts/nature/` and autoload `nature.gd` as `Nature` (after `Quality`).
2. Project Settings > **Shader Globals**: add `wind_dir` (vec2, e.g. (1, 0.2)) and `wind_strength` (float, 0.35).
3. When you place a tree:
   ```gdscript
   var tree = preload("res://assets/models/nature/oak_mature.glb").instantiate()
   add_child(tree)
   Nature.dress(tree)                       # or Nature.dress(tree, "diseased")
   ```
   `dress()` replaces the placeholder materials (named `bark_oak`, `leaves`, `moss_bark` ...) with the
   `foliage_wind.gdshader` material at the current quality.
4. Season: `Nature.set_season("autumn")` changes every dressed tree at once. Wind: `Nature.set_wind(dir, strength)`
   (0 calm, 1 storm, 2 highstorm).
5. The wind shader reads each model's vertex colours: red = how much it sways (root 0, twig tips 1), green = leaf
   flutter, blue = a random phase, so branches move separately and leaves shimmer.
6. Falling leaves: add a `GPUParticles3D` under the camera and attach `falling_leaves.gd`; it follows the season
   (lots in autumn, none in winter) and the quality setting.
7. Forests: use a `MultiMeshInstance3D` per tree kind for large numbers (one draw call each). Scale the count by
   `Quality.p("foliage_density")`, and give grass a visibility range (40 m on Low, 80 m on Medium, 150 m on High).
8. Crystals glow: give `crystal_*` a `StandardMaterial3D` with emission on (energy 2-3) and an `OmniLight3D` on High.
   Cactus and rocks: use `world/cliff_rock` (triplanar) for rocks; a green StandardMaterial with the
   `lands/sandstone_cliff` normal works for cactus until a dedicated cactus texture arrives.


## 2d. Sky, water and weather

### Files

| File | What it is |
|---|---|
| `assets/textures/sky/stars.png` | 4096 x 2048 star map with the Milky Way (equirectangular) |
| `assets/textures/sky/moon.png` | 1024 px moon with craters and dark seas, transparent outside |
| `assets/textures/sky/clouds.png` | Tileable cloud noise (R big shapes, G detail) |
| `scripts/sky/sky.gdshader` | Day/night gradient, sunrise/sunset glow, sun disc and halo, moon, twinkling stars, two moving cloud layers |
| `scripts/sky/day_night.gd` | Moves the sun and moon over a day (time 0 sunrise, 0.25 noon, 0.5 sunset, 0.75 midnight, like the old game), sets light colours, fog and ambient |
| `assets/textures/water/normal_a.png`, `normal_b.png`, `foam.png` | Tileable wave normals and foam |
| `scripts/water/water.gdshader` | Lakes, rivers and sea: scrolling waves, depth colour, shore foam, refraction, sky reflection |
| `assets/textures/weather/rain, snow, ash, ember, dust .png` | Particle sprites |
| `scripts/weather/weather.gd` | Rain, snow, ash with embers, desert dust and highstorms |

### How to put them in

1. **Sky:** WorldEnvironment > Environment > Background **Sky**, Sky Material **ShaderMaterial** with
   `sky.gdshader`; set `stars_tex`, `moon_tex`, `clouds_tex`. Ambient and reflections can come from the sky
   (Ambient Light Source: Sky).
2. **Day and night:** make a `Node3D` with `day_night.gd` and two `DirectionalLight3D` children called `Sun` and
   `Moon` (Sun first in the tree, so the sky shader reads it as LIGHT0). Set `environment` and `land_id`.
   `day_length_seconds` defaults to 20 minutes.
3. **Water:** a `MeshInstance3D` with a `PlaneMesh` (subdivisions: Low 4, Medium 32, High 128) and a
   `ShaderMaterial` with `water.gdshader`; set the two normal maps and foam. On Low set `refraction = false` and
   `wave_height = 0`. Tint per land: Drowned Kingdom darker (`shallow` 0.06,0.14,0.14), Wyrmreach lava lakes can
   use the same shader with an orange `shallow`/`deep` and emission added.
4. **Weather:** add a `Node3D` with `weather.gd` under the camera; set `environment`. Call
   `$Weather.set_weather("rain", 0.7)`, `"snow"` in Frostreach, `"ash"` in the Burning Wastes and Ashenfall
   (comes with glowing embers), `"dust"` in the desert, `"highstorm"` when the old game's highstorm sweeps through
   (it also drives the tree wind to storm strength). Particle counts follow the quality setting.
5. **Quality:** `day_night.gd` turns the sky's second cloud layer and star twinkle off below High, keeps moon
   shadows off on Low and limits the sun's shadow distance by the setting.
