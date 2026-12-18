# Gate dungeon pack

## What is in it

- **Textures**: `assets/textures/gate/<theme>/<surface>/`, one folder per theme, all seamless 1024x1024 PNG:
  - Themes: `drowned_crypt`, `ember_foundry`, `rimefrost_hollow`, `rootwarren`, `bone_ossuary`, `riftbreach`.
  - Surfaces: `wall_1`, `wall_2`, `wall_3`, `floor`, `floor_damaged`, `ceiling`.
  - Files in each surface folder: `albedo.png`, `normal.png` (OpenGL / +Y, as Godot expects), `roughness.png`, `ao.png`, `potato_512.png`, and `emissive.png` where the theme glows. The glowing themes are the foundry's slag cracks and grates, the rootwarren's fungus, and the riftbreach's violet light.
  - Shared detail normal: `_detail/detail_normal.png`, used on High only.
  - All maps are procedural and original (`scripts/gate_tex.py` regenerates them).
- **Materials**: `scripts/gate/gate_tex.gd`, class `GateTex`.
  - Builds a cached `StandardMaterial3D` per theme, surface and quality tier, with world triplanar mapping, so no UVs are needed on generated gate rooms.
  - Quality mapping (the handoff's names on the left):

    | Handoff tier | Texture tier | What it uses |
    | --- | --- | --- |
    | Potato | potato | colour only, 512 |
    | Light | low | colour, 1024 |
    | Full | medium | + normal, roughness, AO |
    | High | high | + detail normal tile |
- **Portal**: `scripts/gate/gate_portal.gdshader` plus `scripts/gate/gate_portal.gd` (class `GatePortal`) and the noise texture `assets/textures/gate/_portal/portal_noise.png`.
  - The shader draws a swirling ring tinted by rank: E grey, D green, C blue, B purple, A gold, S red, plus `"red"` for red gates.
  - It is driven by one `state` value: 0→1 opening, 1 idle, 1→2 breaking (cracks of light, flicker, collapse). Breaking needs no animation frames.
- **Material icons**: `assets/icons/materials/<old_id>.png`, 552 icons at 128x128 with transparency.
  - `index.json` maps each item's `old_id` to its icon path.
  - Each icon is drawn from one of 18 sculpted shapes (gem, mote, rock, nugget, shard, log, coil, shell, horn, blob, feather, bone, ring, flower, pelt, leaf, thorn, ingot), tinted by the material line. Higher tiers get deeper colour, a glow and sparkles.
  - The shapes are also exported as models in `assets/models/items/materials/<shape>.glb`, as `items_catalog.json` expects.

## Hooking it into the game

```gdscript
# Tex.gd (existing hooks)
static func gate_wall(theme: String) -> Material:
	return GateTex.wall(theme, 1 + (randi() % 3))   # or hash the wall cell for a stable choice
static func gate_floor(theme: String) -> Material:
	return GateTex.floor(theme, randf() < 0.15)      # damaged tiles mixed in
static func gate_ceil(theme: String) -> Material:
	return GateTex.ceil(theme)
static func gate_portal(rank: String) -> Material:
	return GatePortal.material(rank)                 # put it on a QuadMesh/disc (or the old torus)
```

- Opening a gate: `GatePortal.open(mat, self)`. Clearing a gate: `GatePortal.shatter(mat, self)`.
- Theme names in your gate data must match the folder names above. Map old names in one dictionary if they differ.
- Icons: in `item_draw.gd`, call `ItemIcons.get_icon(item)` (scripts/items/item_icons.gd). It covers materials (128), armour (128 and 256, `assets/icons/armour/<old_id>.png`) and Anelse blades, and returns null for anything not made yet so your old drawing stays as the fallback.
- Weapon, trinket, ring, gem and gear icons come once their models exist (the weapon part models are Batch 5).
- The 6 bosses are last in this pack, after the creature remodel.

## Gate bosses
One boss per theme, made from scratch with the v2 painted pipeline. Ids are in `data/creatures.json` (group "gate_boss"):

| Theme | Id | Shape |
|---|---|---|
| Drowned Crypt | boss_drowned_abbot | floating, bloated robed abbot, lantern on a chain |
| Ember Foundry | boss_slag_colossus | two-legged slag and iron giant, glowing furnace heart |
| Rimefrost Hollow | boss_rime_wyrm | 12 m ice-spined serpent |
| Rootwarren | boss_rootmother | tree-mother on six root legs |
| Bone Ossuary | boss_ossuary_colossus | skull mound on eight bone legs |
| Riftbreach | boss_breach_herald | floating dark-glass herald with shard wings |

Clips: `idle`, `walk`, three `attack_*` (named per boss), `roar_phase2` (play it when the boss drops to half health), `death`.
Load with `Monster.make("boss_slag_colossus")`; the glow map is in the glb, raise `emission_energy_multiplier` in phase 2 for an enraged look.
