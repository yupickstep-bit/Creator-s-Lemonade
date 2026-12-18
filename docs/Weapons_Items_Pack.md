# Weapons and items pack (Batch 5 art)

Every model here was built in Blender (scripts in the source `scripts/` folder: `wp_blender.py`, `items_blender.py`,
`anelse_low.py`) and exported by Blender as .glb. Icons were rendered in Blender (`wp_assemble.py`).
Godot 4.x Forward+. No code changes are needed for the weapon parts: `WeaponBuilder` already looks for these files.

## 1. Weapon parts (300 parts = 60 shapes x 5 styles)
`assets/models/weapon_parts/<head|guard|grip|charm>/`
| File | Used for |
|---|---|
| `<shape>.glb` | Iron, Runed and Gilded (shared mesh, different materials) |
| `<shape>_bone.glb` | Bone style: thicker, serrated edges, organic surface (heads and guards) |
| `<shape>_obsidian.glb` | Obsidian style: knapped scalloped edges, faceted (heads and guards) |
| `<shape>_low.glb` | Low quality (head < 300, guard < 150, grip < 120, charm < 80 triangles) |

- Frame: +Y pommel to tip, wide faces on ±Z, edge on +X, origin where the part meets its parent.
- Every socket in `data/weapon_parts.json` is an empty with the same name (socket_tip, socket_guard, socket_charm_1 ...).
- Surfaces are named `primary`, `secondary` and `accent`, and WeaponBuilder fills them from the texture sets.
- Triangles: heads 1,000–2,800, guards 400–1,400, grips 140–1,100, charms 60–560.
- Style variants that share the base mesh (Iron, Runed, Gilded) have no own file: WeaponBuilder falls back from
  `style_model` to `model`, which is how it was designed.

**Rune masks**: `assets/textures/items/rune_masks/<shape>.png` (60). Read on UV2: blades get a column of runes down the
middle, round parts a band around the middle. Only Runed parts glow.

**New texture sets** in `assets/textures/items/`: forged_iron, blackened_steel, runed_steel, rune_emission, obsidian,
ash_wood, sinew, waxed_cord, wire_steel, antler, garnet_glass. `weapon_parts.json` now lists `items/forged_iron` first for
Iron parts (finer hammer marks than `world/iron`, which looked dented on blades).

## 2. Bespoke models (no parts)
| Folder | Models |
|---|---|
| `items/guns/` and `items/held/` | Rune guns: pistol, blaster, rifle, shotgun, cannon (+ `_low`). Barrel along +Y, grip toward −X, rune-ring surfaces named `rune` (the charge band runs breech to muzzle). Sockets: socket_hand, socket_offhand, socket_tip (muzzle), socket_focus. |
| `items/held/` | sickle, flail, trident, crozier, xbow, orb, chakram, whip, nunchaku, claw, prism, boomer, crystal, wand (+ `_low`), and the 26 held kinds that have a part recipe (great, saber, sword ... scythe), assembled from the parts into one model |
| `items/wands/` | willow, yew, ironwood, moonwood, starwood, dreamwood, godwood, worldtree, forged, wand_low. Gem sockets `socket_gem_1..N` spiral down from the tip. |
| `items/gems/` | 12 cuts: brilliant, emerald, cushion, pear, oval, trillion, marquise, rose, cabochon, heart, baguette, hexagonal |
| `items/rings/` | 13 rings (finger along Y, stone toward +Z) |
| `items/trinkets/` | 24 trinkets |
| `items/gear/` | 20 movement gear pieces |
| `items/tools/` | pick, sickle, shovel (the hatchet uses parts) |
| `items/misc/` | coins, potions, keys, books, quest, trophies, lamp_yusoshi |
| `items/mythic/` | 14 mythic items |
| `items/anelse/low/` | profile_00..11 (Low quality Anelse blades). profile_00 and profile_02 stay above 300 triangles because their blades are made of many separate pieces. |

**Materials of bespoke models** come from their material names; `scripts/items/item_materials.gd` (class ItemMaterials) applies them:
`tex__<set>` = a texture set, `gem__RRGGBB` = gem glass, `glow__RRGGBB` = emissive colour, `rune` = rune shader.
`WeaponBuilder.build_item()` now calls `ItemMaterials.apply()` itself. For other uses: `ItemMaterials.apply(node)`.

## 3. Icons (128 px plus `_256`)
`assets/icons/weapons/` (265 loot weapons, held kinds, forge blueprints, tools), `wands/`, `gems/`, `rings/`, `trinkets/`,
`gear/`, `tools/`, `misc/`, `mythic/` (plus the earlier `materials/`, `armour/` and `anelse/`). File name = the item's old id.
`ItemIcons.get_icon(item)` finds all of them. WeaponBuilder can still draw crafted weapons at runtime.

## 4. Known limits
- Long polearms and staffs come out thin at 128 px. That's normal for diagonal icons; use the `_256` version in large panels.
- The bespoke models carry flat material colours as well, so they still read correctly if ItemMaterials isn't applied.
- Godot was not available here. Open the project once and let it import.
