# Batch 3: People, clothes, hair and armour you can see when it is worn

Everything for the game's people: a man's and a woman's body with their own skeleton and 18 animations, 67
clothing, hair and beard pieces that fit those bodies, 123 armour items (185 meshes) that show on the body as
soon as they are equipped, 10 people textures, a character shader, an assembler script, and 220 ready-made looks.

## What is in this batch

| Folder / file | What it is |
|---|---|
| `assets/models/people/body_male.glb`, `body_female.glb` | Bodies. Own skeleton, shape keys, 18 animations, eyes |
| `assets/models/people/parts/<piece>_<male/female>.glb` | Clothes, hair and beards, skinned to the same skeleton |
| `assets/models/armour/<item>_<male/female>.glb` | Chest and leg armour (one per body) |
| `assets/models/armour/<item>.glb` | Helmets and boots (fit both bodies) and shields (held, not worn) |
| `assets/textures/people/` | skin, linen, wool, burlap, leather, fur, bone, chainmail, scales, hair |
| `scripts/people/character.gdshader` | Skin, cloth and three-material armour in one shader |
| `scripts/people/eye.gdshader` | Eyes (iris colour, optional glowing eyes) |
| `scripts/people/people.gd` | Autoload `People`: builds a person from a look, equips armour, faces |
| `data/looks.json` | 220 looks: 120 townsfolk, 78 people you can talk to, 22 adventurers |
| `data/armour_items.json` | Every armour item: name, slot, style, its three materials and details |
| `data/part_cover.json` | Which body zones each piece covers (stops skin poking through) |
| `data/old_outfit_to_look.json` | The old game's outfit ids mapped to the new looks |

## Setting it up

1. Copy the folders into the project (same paths under `res://`).
2. Add the autoload **after** `Quality`: Project → Project Settings → Globals → Autoload → `People` =
   `res://scripts/people/people.gd`.
3. On import, leave every `.glb` at its defaults. In the import dock for the two bodies, under *Animation*,
   set the clips `idle`, `walk`, `run`, `sneak` to *Loop Mode: Linear*.
4. Make a person:

```gdscript
var npc := People.build("master_brandt")          # a look from data/looks.json
add_child(npc)
var anim: AnimationPlayer = npc.find_child("AnimationPlayer", true, false)
anim.play("idle")
```

## The bodies

Version 2 (after the owner's review: "way too thick, don't match the textures"): the bodies are now made from the
**MakeHuman** base body (CC0, free for any use), shaped with MakeHuman's own targets to a lean, realistic build,
posed into the game's A-pose and rigged with MakeHuman's skin weights merged onto the game's bones. Clothes, hair
and beards were rebuilt to sit close to these bodies (a shirt is about 3.5 mm thick), with creases, rolled and
stitched hems, quilting, leather grain and hair strands; armour was refitted. Dyes in `data/looks.json` are dark and
muddy. Women's looks use `height` about 0.94.

- Bones: `root, hips, spine, chest, neck, head`, and `.L`/`.R` for `clavicle, upper_arm, forearm, hand,
  fingers, thumb, thigh, shin, foot, toe`. People have their own skeleton; creatures in Batch 4 get theirs.
- Animations (30 fps): `idle, walk, run, sneak, talk, work_hammer, wave, attack_slash, attack_heavy,
  attack_stab, shoot_bow, cast, block, hit, death, jump, sit, crouch`.
- Shape keys (Godot calls them blend shapes), all 0 to 1:
  - build: `build_thin`, `build_heavy`, `build_muscular`
  - age: `age_elder`, `age_teen`
  - face: `face_broad`, `face_narrow`, `face_soft`, `nose_big`, `lips_full`
  - expressions: `blink_L`, `blink_R`, `mouth_open`, `smile`, `frown`, `brows_up`, `brows_angry`
- Every clothing and armour piece has the same build and age keys, and pieces worn on the head also have the
  expressions, so `People.set_key(person, "build_heavy", 0.7)` moves the body and everything worn together.
- The meshes need no UV unwrap. Each vertex stores its rest-pose position in UV and UV2, and the shader
  projects the textures from that, so cloth and skin detail stays put while the body moves.
- The body's UV2.y also holds its zone (head, torso, upper arms, forearms, hands, hips, thighs, shins, feet).
  The assembler reads `data/part_cover.json` and tells the skin shader to pull covered zones in by 8 mm, or not
  draw them at all under long robes and dresses. That is what stops skin poking through clothes and armour.

## Making people

```gdscript
# any look by id
var guard := People.build("gate_guard")

# a look made in code
var p := People.build_look({
    "sex": "f", "skin": "#8a5a3a", "hair_colour": "#1a120c", "eye_colour": "#2a4a6a",
    "keys": {"build_muscular": 0.6, "face_narrow": 0.4},
    "parts": [{"part": "shirt", "tint": "#4a4438"}, {"part": "pants", "tint": "#3e3a34"},
              {"part": "boots", "tint": "#3a2418"}, {"part": "hair_braid", "tint": "#1a120c"}],
    "armour": {"chest": "chain", "head": "nasalhelm"}
})

# faces
People.expression(p, "smile", 0.8)
People.blink(p)                       # call every 3 to 6 seconds at random
People.set_key(p, "mouth_open", 0.5)  # drive from the voice level while someone talks
```

Clothing pieces: `shirt, shirt_short, tunic, tunic_sleeveless, jerkin, gambeson, robe, dress, skirt, pants,
breeches, loincloth, boots, shoes, gloves, bracers, belt, apron, hood, cap, cloak, scarf, sash`.
Hair: `hair_short, hair_cropped, hair_long, hair_ponytail, hair_bun, hair_braid, hair_wild, hair_mohawk`.
Beards (men): `beard_short, beard_full, beard_goatee, moustache, beard_braided`.

## Armour you can see on the body

Every armour item the player can equip now has a worn model (owner's request: "I want armor for each of
those"), and adventurers wear the same armour.

```gdscript
People.equip(player_model, "chest", "plate")      # slots: head, chest, legs, feet, shield
People.equip(player_model, "head", "")            # take it off
```

- 40 chest, 28 head, 22 legs, 16 feet and 17 shields, including the 26 forged blueprints in their own looks.
- Each item has up to three materials (main, secondary, trim). The mesh's vertex colour says which is which
  (red main, green secondary, blue trim). The texture sets and tints are in `data/armour_items.json`; metal
  sets come from Batch 2 (`world/iron`, `world/gold`, `world/bronze`, `world/rusted_iron`).
- Shields are held, not worn: `equip` puts them on a `BoneAttachment3D` on `forearm.L`. Adjust the offset in
  `equip()` once you see it with the game's block animation.

### Changes in the game

1. Where the old game swapped a flat armour picture or colour on the player when equipping, call
   `People.equip(player_model, slot, item_id)`. Item ids are the keys in `data/armour_items.json`: the old
   game's own armour ids (`plate`, `aegis`, `greathelm`...), and `f_` plus the blueprint name for forged armour.
2. Do the same for adventurers in the Adventurers' Hall and in dungeons: give each one a look from the
   `adv_*` entries, or build one from the armour they carry.
3. Show the worn model in the inventory and character screen: put a `SubViewport` with the player's model in
   the equipment panel, and update it with the same `equip` call.

## Townsfolk and the people you can talk to

- 60 jobs, each with a man and a woman (120 looks): fishmonger, butcher, miner, hunter, herbalist, priest,
  nun, scribe, beggar, minstrel, tanner, cooper, mason, carpenter, weaver, potter, glassblower, innkeeper,
  stablehand, shepherd, beekeeper, gravedigger, lamplighter, town crier, tax collector, courier, ferryman,
  sailor, fisher, apothecary, physician, midwife, pilgrim, wandering knight, retired soldier, guard captain,
  night watchman, and more. Each gets a random face, build, skin, hair and dye from its job's colours.
- Every person you can talk to has a look of their own (78), for example `king_aldmoor`, `banker`,
  `gate_guard`, `altar_keeper`, `enchanter`, `guild_master`, `master_brandt`, `lefisha`, `velmora`,
  `edda_kray`, `garran`, `pale_broker`.
- Owner's request: everyone you can interact with has their own look, and townsfolk still have their own
  outfits. In the game:
  1. Give each interactable NPC its look id (add a `look` field where the NPC is defined).
  2. For crowds, pick a random townsfolk look for the area's jobs and vary it at spawn: change `skin`,
     `hair_colour`, `keys` and part `tint`s a little, so no two passers-by match.
  3. Old outfit ids still work: `data/old_outfit_to_look.json` maps them (for example `smith` →
     `craft_master`, `guard` → `gate_guard`).

## Quality settings

| | Low | Medium | High |
|---|---|---|---|
| Textures | 256 px, no normal maps | 1024 px | 2048 px |
| Animation | thinned with distance (Batch 1 `distance_anim_lod.gd`) | thinned far away | every frame |
| Suggested | 15 people on screen; replace far crowds with impostor cards | 40 | 80 |

Optional: in the import dock, turn on *Generate LODs* for the bodies and clothes; Godot then lowers detail far
away on its own.

## What to check in Godot

- The scripts have not been run inside Godot here. Open the project once and fix any warnings the editor shows.
- `_attach()` binds each piece to the body's skeleton by bone name; all pieces were exported with the body's
  skeleton, so the bone order matches.
- Helmets and boots were fitted to the man's body and are re-bound to the woman's by bone. If one sits off,
  move it in `equip()` or ask for a woman's version.
## Texture colour rule

Every grey people set (skin, linen, wool, burlap, leather, fur, hair, chainmail, scales) averages 50% grey, so the
shader multiplies it by 2 and by the tint: the tint you pick is the colour you get. Sets with their own colour
(the `world/` metals and `people/bone`) use a gain of 1 and a light tint. `people.gd` sets the `gain_a/b/c`
uniforms for you.

Sources: MakeHuman base mesh, targets and weights (CC0, makehumancommunity/makehuman). Skin, chainmail, scales and hair textures were generated by code; linen, wool, burlap, leather, fur and
bone are graded Poly Haven scans (CC0).
