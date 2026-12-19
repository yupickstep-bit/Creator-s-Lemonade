# Creator's Lemonade: how the art was made (paste this into a new chat)

## The project
- The game is "Creator's Lemonade", a dark-fantasy game being moved to **Godot 4.x Forward+**, with GDScript and .glb models.
- The look is "grim torchlit realism" and "painterly dark fantasy", dark medieval. Dark and Darker is a mood reference only, nothing copied.
- **Every model is our own, built in Blender.** No outside models or creations. The one exception: MakeHuman (CC0) was used for people only.
- Quality tiers are Potato, Light (Low), Full (Medium) and High. Code reads them with `Quality.p("texture_tier")`, which returns `potato`, `low`, `medium` or `high`.
- Each part goes in its own files, with a guide in `docs/` explaining how to hook it up.
- Fixed design choices:
  - Guns are powered by runes.
  - Weapons are built from 300 combinable parts.
  - Shardblades are renamed **Anelse Blades**.
  - NPCs have more than 50 base looks, and armour shows on the body.
  - Gate ranks and colours: E grey `#9a9aa4`, D green `#3fbf5a`, C blue `#3a7bff`, B purple `#a24cff`, A gold `#ffc23a`, S red `#ff3030`, red gate `#c01010`.
- Working style: when the user says "continue", start the next batch as soon as one finishes. Don't stop to ask while the user is away; make the reasonable call and say what was chosen.
- Art requests arrive as "ART HANDOFF" lists. Each item gives kind, name, where it's used, code hook, size and format, look, states, quality and priority. The user's own game files (gates.gd, themes.json, enemy_models.json, item_art.json, hud.gd) are **not** in our copy. So each delivery is the art plus a small helper script plus instructions saying which line to add at their hook.

## Packs delivered (zips; each unzips into the project's `res://`)
| # | Zip | Contents |
|---|---|---|
| 1 | `_1_scripts_docs_models` | quality system, scripts, docs, first models |
| 2 | `_2_textures_world` | world textures |
| 3 | `_3_textures_lands` | land textures |
| 4 | `_4_textures_nature_sky` | nature and sky |
| 5 | `_5_people_v2` | people, v2 |
| 6 | `_6_creatures_part1` | creatures, first set |
| 7 | `_7_creatures_v2_part1-5` | all 94+ creatures remodelled |
| 8 | `_8_gate_pack` | gate textures, portals, 552 material icons, 123 armour icons, 6 gate bosses |
| 9 | `_9_yornlands` | mounts, Great Beasts, cocoons, kingdom kits, soldiers, Anelse blades, banners |
| 10 | `_10_update` | 8 files that changed after their pack went out |
| 11 | `_11_weapons_items` | 60 weapon parts plus variants; about 150 items (guns, wands, gems, rings, trinkets, gear, mythic); icons |
| 12 | `_12_animals_dragons_part1/2` | 17 animals and 26 dragons rebuilt |
| 13 | `_13_gate_monsters` | 48 gate monsters (6 themes × 4 kinds, each with an elder version); elite marks; boss enrage; coiled Rime Wyrm; GATE CLEARED banner; ore seams; 21 gate material icons; gate break tear; clear card and Journal rows; map markers; Echo masters |

The guides for each pack are in `docs/` (for example `Gate_Monsters_Pack.md` and `Weapons_Items_Pack.md`). `README.md` lists the folder layout and conventions.

## Conventions
- Units are metres; a grown person is about 1.75 m. In glTF and Godot, +Y is up and forward is −Z. Blender is Z-up, so a point converts as `bl(P) = (x, -z, y)`.
- Colour maps are sRGB. Normal maps are OpenGL style (green up). `orm` packs AO in R, roughness in G and metallic in B.
- Textures live in `assets/textures/<group>/<set>/{high 2048, medium 1024, low 256}`, plus a `set.json` giving the tiling size in metres.
- Creatures live in `assets/models/creatures/<id>/<id>.glb`. Each has its own skeleton and its clips inside; data is in `data/creatures.json`. Load one with `Monster.make(id)`, which works for any id that has a glb.
- Icons live in `assets/icons/<category>/<id>.png` (and `_256` versions). Look them up with `ItemIcons.get_icon(item)`.
- Delivered file names use only letters, digits, spaces and `. _ -`.

## How things were built (workspace method)
- **Tools.** Blender ran headless as a Python module: `python3 -m venv bl && bl/bin/pip install bpy`, then scripts run as `bl/bin/python script.py -- args`. The venv also needs scipy, opencv-python-headless and scikit-image. 2D art was drawn with cairo (`pip install cairocffi`) and OpenCV.
- **Machine limits.** The workspace had 2 CPUs and 8 GB RAM. Never run two heavy Blender bakes at once, or memory runs out. Long batches run under `nohup` in resumable shell scripts that write a done-marker file per item. Background jobs die a few minutes after a turn ends, so stay in the turn with ~9-minute sleep loops.
- **Creatures** (metaball anatomy pipeline):
  1. Sculpt from metaball primitives (`bl_meta.MetaSculpt`, which uses the same API as the older `Sculpt`: `ell`, `cap`, `box`, `cut`, plus tags). Tags mark glow/soft parts (G), hard parts (B) and eyes.
     - Calibration: STIFF=3 and THRESH=0.6, so a ball's surface sits at 0.644 × radius. Tapered limbs are chains of short capsules.
  2. Voxel remesh and smooth, then save `b4v2/<id>_hi.npz` (and `b4/<id>_raw.npz` and `<id>_joints.json` for the generic rig).
  3. Bake the painterly surface with `v2_build_sdf.py -- <id> <tris> <tex>`. It reads its recipe (colours, `detail` type of fur, hide, bone, chitin or scales, `glow`) from `scripts/v2_recipes.json`.
  4. Rig with one of three scripts. All export clips with NLA tracks.
     - `b4_quad_rig` for four-legged animals.
     - `b4_bird_rig` for birds.
     - `b4_gen_rig` for everything else, by template: floating, arachnid, insectoid (biped with claws), serpent, fungal_walker, amorphous, dragon.
  5. Potato version: `gm_potato.py` cuts triangles to 30%, drops the normal map and uses 256 px JPEGs.
  6. Previews: `v2_show.py` renders in Cycles (torch key light, cool rim light, stone floor). `hi_tiles.py` makes quick workbench tiles.
- **Anatomy modules.**
  - `anatomy.py` holds the carnivore, ungulate, bird and dragon builders.
  - `gate_monsters.py` builds thrall, hound, crawler and floater for 6 themes, plus elder versions, with themed dressing: barnacles and kelp, slag plates, ice spikes, thorns and fungus, bones, rift shards.
  - `b4_misc_mesh.py` holds the bosses and the coiled wyrm.
- **Weapons and items** were built in Blender (`wp_blender.py`, `items_blender.py`).
  - Parts are lofted blades, lathes and tubes, with sockets.
  - Each part has variants: base, `_bone`, `_obsidian` and `_low`. Rune masks go on a second UV set.
  - Recipes are assembled by `wp_assemble.py`, which also renders the icons.
  - Materials are named `tex__<set>`, `gem__RRGGBB`, `glow__RRGGBB` and `rune`, and Godot applies them with `ItemMaterials.apply`.
- **Material icons**: a grey 3D shape render, tinted by material line and tier, with a halo, sparkles and a dark outline, at 128 px (`icon_paint.py`, `gate_mat_icons.py`).
- **2D UI art** (cairo, then grain and glow in OpenCV): `gate_ui_art.py` (elite marks, banners) and `gate_ui_art2.py` (tear sprites, card, rows, pips, map markers).
- **Ore seams**: `ore_seams.py` sculpts a noise rock in Blender, cuts pick bites out with booleans, sets nuggets in the face and scatters rubble. It bakes the rock colour, a vein mask and a normal map, then exports each ore and state with a glow map and as a potato version.
- **Checking**: render a contact sheet of every batch and look at it before shipping. Report weak spots honestly.

## Known weak spots (from earlier reports)
- **Animals and dragons:** dog head, cat face, eagle (looks like a pigeon), fox markings and rabbit ears are weak. All dragons share one body plan.
- **Kits and icons:** kit buildings are boxy, and long polearm icons are thin.
- **Gate monsters:** they are simple. The bipeds share one body, the beasts are mostly dog-shaped, attack clips are generic, and the Foundry ones are very dark.
- **Godot testing:** nothing has been run inside Godot itself.

## Open items
- **`gate.ore.0-2` names.** I drew them as Runestone, Adamant and Starmetal ore; still waiting on the user to confirm.
- **One complete file.** The user asked for everything in one file. The whole project is about 2.1 GB, and the upload limit is 500 MB, so it has to be split into about 5 standalone zips of ~440 MB each. That split was stopped partway at the user's request, and no part was delivered.
- **Build scripts in a new chat.** A new chat won't have this workspace. To continue the same pipeline there, upload `Creators_Lemonade_build_scripts.zip` (all the Blender and Python scripts above, plus the handoff texts) along with whichever pack zips the work touches.
