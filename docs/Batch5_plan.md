# Batch 5: items, weapon parts, rune guns, Anelse Blades, effects, animation, interface

This batch moves every item picture in the game from hand-drawn art to 3D. Weapons are put together from parts and
their inventory pictures are drawn automatically from the 3D model. This first delivery is **code and data only**.
No models or textures have been made yet, because the machine was busy building Batch 3 and 4 models. Everything
below runs now with simple stand-in shapes, and the real art drops in later without any code changes.

All scripts are written for Godot 4.4 (Forward+) but have **not been run inside Godot** (Godot is not installed
here). Open the project once and fix anything the editor flags.

---

## 1. What is done

| File | What it is |
|---|---|
| `data/weapon_parts.json` | All **300 weapon parts**: 60 shapes x 5 styles (Iron, Runed, Bone, Obsidian, Gilded). That is 20 heads, 14 guards, 14 grips and 12 charms (pommels, hanging charms and a butt cap), each in 5 styles. Every part has its id, its row on the inventory sheet, kind, shape, style, the weapon families it fits, grip classes, attach socket and offsets in metres, the sockets it provides, material sets per slot (with fallbacks), rune glow on or off, a visual brief and stat hooks that use the old game's keys. |
| `data/items_catalog.json` | **1,199 items** with the old game's ids: 265 loot weapons (44 of them rune-powered guns, each with a redesign brief), 8 wands, 40 held weapon kinds, 34 forge blueprints, 82 Anelse Blades (each with an original design), 123 armour pieces, 13 rings, 24 trinkets, 12 gems, 20 movement gear, 4 tools, 7 other items, 14 mythical/special items, 1 starting look and 552 materials. **231 entries have a part recipe** (179 loot weapons, plus held kinds, forge blueprints and the hatchet) and use 178 different parts. |
| `scripts/items/weapon_builder.gd` | `class_name WeaponBuilder` (static, no autoload needed). It builds a weapon from part ids by attaching each part's .glb to named sockets, then applies the texture sets (or the rune shader). It also builds any catalog item, renders transparent inventory icons in a SubViewport (fixed three-quarter camera, warm key light, cold and ember rim lights), caches them in `user://icons/`, checks recipe compatibility, and runs the rune-gun fire pulse. Missing models are replaced by boxes or cylinders of the right size. |
| `scripts/items/rune_glow.gdshader` | PBR surface plus an emissive rune channel (UV2 mask, vertex red, or the whole surface). It pulses, with its own pattern per element: fire flicker, frost glints, poison bubbles, shock strobes, holy breathing, void swallowing light, and an Anelse glint that travels along the blade. Guns get a charge band that runs from breech to muzzle, plus a flare. A cheap path for Low quality is included. |

### Design decisions taken (full creative freedom, gameplay kept)

- **Weapon frame**: the weapon root is the centre of the main hand. +Y runs from pommel to tip. The wide faces point
  along ±Z. +X is the leading edge, axe bit or hammer face, and the bow string is on -X. Parts chain together like this:
  grip (root) → `socket_guard` → guard → `socket_head` → head. Pommels and butt caps go on `socket_pommel`. Hanging
  charms go on `socket_charm_1/2` (on the guard) and `socket_charm_3` (on a ring pommel). Heads provide `socket_tip`
  (trails and projectile origin), and long grips provide `socket_offhand` (where the second hand goes, for IK).
- **Shape is the player's choice, and the material decides the style.** At the crafting table the player picks one of
  the 60 shapes, filtered by what fits. The material used to forge it picks the style through
  `material_line_to_style` in weapon_parts.json (ore → Iron, crystal/soul/light → Runed, bone/horn/hide → Bone,
  obsidian/lava/ash/ice → Obsidian, holy gold/flowers/feathers → Gilded). Stats still come from the materials exactly
  as in the old `craftEval`. The shape adds the small hooks listed in `stat_hooks`.
- **Guns are rune-powered.** There is no gunpowder and there are no bullets. A rune-cut focus crystal in an open breech
  cage drinks the bearer's mana, and the barrel is a stack of bound rune-rings that light up in sequence when it fires.
  There are 12 silhouettes (pistol, hand blaster, blaster, ray gun with a prong muzzle, rifle, long rifle, musket,
  shotgun, scattergun with a fan muzzle, cannon, launcher, bombard). Each one's look changes with the element and the
  rarity tier. Every gun has its full brief under `gun_redesign`.
- **Anelse Blades** (formerly Shardblades) use no terms borrowed from published fiction:
  - The four kinds are now *Silent* (old "dead"), *Wakeful* (old "living"), *Anelse Blade* (old "honor") and
    *The Blade Above All*.
  - The ten old groups are now ten original **Choirs**, each with its own visual motif: Kestrel, Gavel, Kiln, Reed,
    Lantern Eye, Veil, Threshold, Wayfarer, Cairn and Knot.
  - The ten powers are now **Graces** with the same effects: Rootbind, Skyward, Cinderbreak, Glidestep, Mending, Glare,
    Stonecall, Wayshift, Ironskin and Thornweave.
  - The old keys are kept in `old_group` and `old_key`, so save games and code still match.
  - Two names that echoed the books are renamed, with the same id and the same stats: d24 is now *Galefall's End* and
    d39 is now *The Last Oathbreaker*.
  - Every blade has an original design: blade profile, length from its reach stat, Choir motif, a feature drawn from its
    name, heart-stone gem and colour, and glow behaviour by kind. The 18 top blades have hand-written designs.
  - The old lore paragraphs should not be shipped. Write new lore from the design fields.
- **Old bugs noticed**: the old name match found "lance" inside "Balanced", so *Balanced Pike* and *Balanced Venom
  Pistol* were held as lances. The catalog uses whole-word matching and records `old_held_kind`.

---

## 2. What remains: models and textures, in this order

The order is chosen so that each step makes the most of the game look right as early as possible. Triangle budgets are
in `weapon_parts.json` → `conventions.triangle_budget`.

1. **New texture sets** (`assets/textures/items/<set>/{high,medium,low}` + `set.json`, same tool as Batch 2a):
   `blackened_steel`, `runed_steel`, `rune_emission`, `obsidian`, `ash_wood`, `sinew`, `antler`, `waxed_cord`,
   `wire_steel`, `garnet_glass`. Until these exist, the builder falls back to existing sets: world/iron, world/gold,
   world/bronze, world/rusted_iron, world/black_marble, people/leather, people/bone, people/scales, people/linen and
   people/chainmail.
2. **The 20 head shapes** (`assets/models/weapon_parts/head/<shape>.glb`). Each needs material slots named `primary`,
   `secondary`, `accent` and `rune`, a `socket_tip` empty, and the origin at the base. These 20 models alone cover
   179 loot weapons.
3. **The 14 grips, 14 guards and 12 charms**, with the sockets named exactly as in the JSON. Hanging charms get one sway
   bone.
4. **60 rune masks** (`assets/textures/items/rune_masks/<shape>.png`, read with UV2), so every Runed part glows.
5. **60 `_low.glb` meshes** for Low quality (under 300 triangles for a head, flat-shaded, albedo only).
6. **Style variants where the outline changes**: `_bone` and `_obsidian` for the 20 heads and 14 guards (68 models).
   Runed, Gilded and Iron share the base mesh.
7. **Rune guns**: 12 silhouettes in `assets/models/items/guns/` (`pistol`, `blaster`, `rifle`, `shotgun` and `cannon`
   plus sub-shapes chosen by name). Each needs a surface whose material is named `rune` (the rune-rings), and the
   sockets `socket_hand`, `socket_offhand`, `socket_tip` (muzzle) and `socket_focus`. Add `_low.glb` versions.
8. **Bespoke held kinds** without parts (`assets/models/items/held/`): claw, sickle, boomer (glaive), trident, crozier,
   orb, crystal, chakram, xbow (crossbow and arbalest), flail, nunchaku, whip and prism. Together these cover 42 loot
   weapons. Wands are separate (see 10).
9. **Anelse Blades**: first the 12 low-detail profile meshes (`anelse/low/profile_00..11.glb`), then the 18 top blades
   (a0, gS, gT, gW, gR, h0-h11, one), then the 24 Wakeful blades, then the 40 Silent blades. The Silent blades can share
   the 12 profiles plus their own details. Each blade has a `rune` surface for its glow and a heart-stone.
10. **Wands and gems**: 8 wand woods with `socket_gem_1..5`, 12 gem cuts and one shared gem shader (refraction plus a
    tint).
11. **Small items**: 13 rings, 24 trinkets (10 are worn), 20 movement gear, pick, sickle and shovel (the hatchet uses
    parts), 7 other items, 14 mythical/special items, and 18 material shapes (log, rock, nugget, blob, pelt, feather,
    leaf, gem, horn, mote, coil, thorn, shard, ingot, bone, shell, flower, ring). The shapes are tinted per material in
    the shader.
12. **Armour icons need no new models.** They are rendered from the Batch 3 worn models (`assets/models/armour/`).
    Only *Heart of the Mountain* needs its own textures on the Gothic Plate fit.

### Effects, interface and animation (inventory rows 1968-2150): planned, not yet made

- **Effects**:
  - 12 projectiles and 19 attack-pattern looks become GPUParticles3D scenes plus small mesh trails, using
    `rune_glow.gdshader` (mask source 2) for anything magical.
  - 8 impacts and 12 wand spells reuse the same element colours as the shader.
  - 16 abilities and 12 general particles (flame, smoke x4, embers, sparks, blood, dust, magic glow, reach arc, dodge,
    ground shake, level up, torchlight).
  - Order: impacts, then projectiles, then patterns, then spells, then abilities, then the rest. On Low, use CPU
    particles with fewer than 16 particles and no trails.
- **Interface**:
  - Do these first: icons (done by WeaponBuilder) and the rarity frames (10 rarity colours are in the catalog).
  - Then a dark-fantasy Theme resource: panel, buttons, hotbar, and the health, stamina, mana and EXP bars.
  - Then the 80 status badges. Draw these as one glyph atlas with a dark rim, one tile per FXD id, keeping the old glyph
    families.
  - Then the map and minimap frames, the loading and title screens, and the journal and book pages.
- **Animation sets (11)**:
  1. first-person hands for every weapon kind (uses `held_kind` and `two_handed` from the builder)
  2. people in combat, for each weapon kind
  3. people: walk, run, idle, talk, work, sit, sleep
  4. monster families
  5. bosses
  6. animals
  7. mounts
  8. flyers
  9. secondary motion (the hanging charm sway bone goes here)
  10. faces
  11. environment reactions

---

## 3. Putting it into the Godot game, step by step

1. **Copy the files** into the project: `data/weapon_parts.json`, `data/items_catalog.json` and `scripts/items/`. In
   *Project → Export*, add `*.json` to the non-resource files to export (both the catalog and every `set.json` are read
   at run time).
2. **Batch 1 must be present.** The builder reads `Quality.p("texture_tier")` from the `Quality` autoload and uses
   `TextureSet.material()`. WeaponBuilder itself needs no autoload.
3. **Item data in the port**: keep each item's old id and look it up in the catalog. A loot weapon with old `no` N is
   `"weapon:wN"`, a crafted weapon stores `recipe` (part ids), an armour piece is `"armour:<old base id>"`, a trinket is
   `"trinket:<id>"`, and a material is `"material:<land>.<line>.<tier>"` (the old MATI id). The names, stats,
   rarities and patterns are copied from the old WEAPONS list, so the combat code can read them from the catalog.
4. **Replace the old picture code.** This is where the old game drew pictures, and what to call instead:

   | Old (index.html / giants.js) | What it drew | Godot replacement |
   |---|---|---|
   | `icon(it)` → `WPICS[it.pic]` / `sheetIcon(it)` | the 265 hand-drawn weapon PNGs (later swapped for icons.js renders `FDIC.w`) | `await WeaponBuilder.icon_for_item("weapon:w%d" % no)` |
   | `icon(it)` → `it.art` from `craftArt(compArt(...))`, `PTPL`, `tplFill` | crafted weapons drawn pixel by pixel from 16x16 part templates | `await WeaponBuilder.icon(it.recipe, {"element": it.elems[0], "rarity": it.rar})` |
   | `wIcon(it)` / `ARTU['w:'+pat]` | made-up fallback pictures | `WeaponBuilder.build_item("held:<kind>")` icon |
   | `sbArt(id)` | Shardblade pixel art | `icon_for_item("anelse:<id>")` |
   | `aIcon(it)`, `genArmorIcon`, `breastIcon`, `mapIcon(TMAP...)`, `FDIC.a` | armour, shield, ring and trinket pictures | `icon_for_item("armour:<id>")`, `("ring:<id>")`, `("trinket:<id>")` |
   | `rfgIcon(it)` | forged items rendered in three.js | `icon(it.recipe, {"style": <look style>})`, with the style from `forge_look_to_style` |
   | `matIcon(m)` + `MSH` shapes, `FDIC.m` | material pictures | `icon_for_item("material:<id>")` (tinted shape) |
   | `mythArt(k)` | mythical item pixel art | `icon_for_item("mythic:<k>")` |
   | `fxIcon(k,c)` + `GLYPH` | status badges | the new 80-badge atlas (Interface work) |
   | `fdW3Build` / `fdW3Inst` / hand.js `HWK` meshes, `fdHandsRender` | the weapon in your hands and NPC hands | `WeaponBuilder.build_item(key)` (or `build(recipe)`), parented to the hand |

   Inventory UI pattern: show `WeaponBuilder.cached_icon(key)` straight away. If it returns null, show an empty rarity
   frame and fill it when `await WeaponBuilder.icon_for_item(key)` returns. Icons render one at a time, are saved in
   `user://icons/`, and stay drawn after the first time. Call `WeaponBuilder.prewarm(keys)` on the loading screen for
   the starting inventory and shop stock. Raise `ICON_VERSION` whenever the models change, so old icons get redrawn.
5. **In the hands**: on the character, add a `BoneAttachment3D` on the right-hand bone with a child `Marker3D` named
   `grip` (rotate it so that +Y runs along the closed fist, with the thumb on +Y). Add the node returned by
   `build_item()` as a child of `grip`. If `weapon.get_meta("two_handed")` is true, point the left-hand IK target at
   `WeaponBuilder.socket_transform(weapon, "socket_offhand")`. Swing trails and projectiles start at `socket_tip`.
6. **Crafting table**: keep the old steps (head → guard → grip → charm → build) and the old `craftEval` maths.
   Replace pixel drawing with a shape list:
   - Filter the shapes with `grip_classes` and `families`, or call `WeaponBuilder.check(recipe)` and show its messages.
   - The style is `material_line_to_style[material.line]`.
   - Show a live 3D preview in a SubViewportContainer with `WeaponBuilder.build(recipe)`.
   - The number of charm slots stays `CMAXINF[rarity]`.
   - Save the item with `it.recipe` (part ids) instead of `it.art`.
7. **Old saves**: items that have `it.art` and `S.parts[*].px` need a recipe made for them:
   - The head comes from `PATFAM[pat]`: blade → `arming_blade`, axe → `hand_axe_head`, spear → `spear_tip`,
     orb → `staff_crown`, bow → `bow_limbs`.
   - The guard is the first guard whose `families` include the head family.
   - The grip is the first grip whose class fits the head.
   - Every charm becomes a `tassel`.
   - The style comes from each part's material line.
   - Then drop `px`.
8. **Rune guns**: build them with `build_item("weapon:wN")`, which makes the rune materials unique per gun. Call
   `WeaponBuilder.fire_pulse(gun)` on every shot and spawn the projectile at `socket_tip`. Shot looks: bolt = spinning
   glyph, bow = lance of light, scatter = five shards, meteor = lobbed rune-orb (see `gun_redesign.shot`).
9. **Anelse Blades**: replace every visible "Shardblade" string with the kind names in `anelse_kinds`. Replace the Choir
   and Grace names using `anelse_choirs` and `anelse_graces`, and the card labels as described in
   `anelse_text_rules`. For the summon effect, fade the rune glow up from 0 over the summon time.
10. **Quality**: on Low the builder loads `_low.glb` when it exists and the low texture tier, and the rune shader runs
    its cheap path. Icons are always rendered at High and cached, so Low pays nothing for them.
11. **Test**:
    - Build `weapon:w3` (Iron Sword) and check the parts sit flush at their sockets.
    - Check that `icon_for_item` writes a PNG with a transparent background.
    - Build one gun and call `fire_pulse`.
    - Run `WeaponBuilder.check()` on every catalog recipe in a tool script: all 231 should pass. They were checked in
      Python when the data was made.

---

## 4. Counts

- Weapon parts: 300 (head 100, guard 70, grip 70, charm 60). Inventory rows 2161-2460.
- Catalog: weapon 265 (gun 44), wand 8, held_kind 40, forge_blueprint 34, anelse_blade 82, armour 123, ring 13,
  trinket 24, gem 12, movement_gear 20, tool 4, other 7, mythic 14, starting_look 1, material 552.
  Total: 1,199.
- Styles of the loot weapons: Iron 94, Gilded 67, Runed 61, Obsidian 24, Bone 19.
- Models still to make (minimum): 60 part shapes, 60 low part meshes, 68 style variants, 12 gun silhouettes,
  13 bespoke held kinds, 82 + 12 Anelse meshes, 8 wands, 12 gem cuts, about 100 small items, 18 material shapes.
- Texture sets still to make: 10, plus 60 rune masks.
