# Batch 4: Creatures (in progress)

Plan and full catalogue: `docs/Batch4_plan.md`, `data/creatures.json` (199 creatures, each with its own skeleton
template, design brief and animation list). This page covers what is finished and how to put it in the game.

## Shared rules

- Models: `assets/models/creatures/<id>/<id>.glb`, Y up, facing -Z in Godot (+Z in the source), metres, 30 fps clips inside.
- Creatures use the people shader (`scripts/people/character.gdshader`) in mode 2 through
  `scripts/creatures/creature_material.gd`: vertex colour R/G/B mixes three texture sets, vertex alpha 0 marks eyes.
  Detail textures are projected from the rest pose stored in UV/UV2, so no UV unwrap is needed.
- New texture sets for animals in `assets/textures/creatures/`: `coat_short`, `hair_long`, `fur`, `keratin`
  (hoof, horn, claw, beak), `scales`, `hide`. All tintable greys (tint = the colour you get).

## Group 1: wisps (done)

- `assets/models/creatures/wisp/wisp.glb`: one mesh (core, 9 twisting flame tongues, smoke tail) and one rig
  (`root, core, core_pulse, flame_tongue_01..09_1..4, tail_01..05, orbit_spark_01..03`, sockets for light and particles).
- 13 clips: idle_hover, idle_flicker, drift, dash, blink_out, blink_in, spawn_ignite, attack_spark_spiral,
  attack_burst, hit_light, hit_heavy, stagger, death_fade.
- `data/wisp_kinds.json`: all 19 kinds (the 9 old ones plus Blood, Fire, Sun, Nature, Frost, Arcane, Void, Spirit,
  Divine, Corruption): core, flame, edge, light, spark and smoke colours, and a particle style.
- `scripts/creatures/wisp.gd` + `wisp.gdshader`: `Wisp.make("wisp_ember")` builds one with flickering additive
  flame, an OmniLight, sparks and smoke. Low quality: no smoke, 8 sparks, no light shadow; High: 48 sparks, shadows.
- In the game: wherever a wisp was spawned, create `Wisp.make(kind)` and call `play()` with the clip for its AI state
  (`drift` while moving, `blink_out`/`blink_in` for the teleport, `attack_spark_spiral` for the spinning spark attack).

## Group 2 (first part): mount_horse (done; also art handoff items 1 and 2)

- `assets/models/creatures/mount_horse/mount_horse.glb`: a heavy working horse, 9k triangles, rig "MountQuad":
  `root, spine_01..03, neck_01..02, head, jaw, ear.L/R, tail_01..03, leg_{fl,fr,hl,hr}_1..4 + _tip`, sockets
  `socket_saddle`, `socket_rider`, `socket_bridle`.
- 19 clips, in place, 30 fps: idle, idle_breathe, walk (4-beat), trot (diagonal), canter (3-beat), gallop (4-beat),
  turn_l, turn_r, jump_gather, jump_air, jump_land, rear, buck, swim, shake_water, hit, death, mount_on, mount_off.
- Gear, skinned to the same rig: `tack_saddle.glb` (blanket, saddle, girth, stirrups), `tack_bridle.glb`
  (headstall, noseband, bit, reins), `barding_varrowmark.glb` (blackened plate, red caparison, brass trim).
- 4 coats in `data/mounts.json`: bay, black, grey, chestnut.
- Rider poses added to the people bodies: rider_idle, rider_gallop, rider_jump, rider_attack_l, rider_attack_r.
  Attach the rider's root to `socket_rider` with an offset of -0.95 m in Y.
- `scripts/creatures/mount_horse.gd`: `MountHorse.make("grey", true, true)`; set `speed` (m/s) and it picks and
  blends idle/walk/trot/canter/gallop and scales the cycle to the ground speed; `turning` blends the turn clips;
  `play_once("rear")` for one-shots; `set_gear("barding_varrowmark", true)` to arm it.
- The handoff's own mount.gd (procedural gaits, ground fitting, spine bend) can drive these bones on top: the
  leg chains are 4 bones each, ending in `_tip` at the toe, ready for a two-bone IK plus pastern.
- Low quality: in the import dock turn on Generate LODs (a ~3k-tri level matches the handoff's Low target).

## Group 2 (second part): four-legged animals (done, first pass)

- 17 models in `assets/models/creatures/<id>/`: wolf, pet_wolf, mount_wolf, fox, dog, cat, mount_panther, deer,
  mount_stag, cow, sheep, goat, pig, boar, bear, rat, rabbit. Each has its own proportions and the same MountQuad
  bone names as the horse (so mount scripts and IK work on the wolf, panther and stag mounts too).
- Clips: exactly the list in `data/creatures.json` for that creature (idle, walk, run, attack_bite, attack_pounce,
  howl, eat, sleep, lie_down, hit, death, ... and mount clips for the mounts).
- `data/animals.json`: model, three texture sets (R coat / G mane, tail or long hair / B hoof, horn, claw), named
  coats (tints) and eye colour. Also lists the horse, kelpie and unicorn (unicorn uses the horse plus `unicorn_horn`).
- `scripts/creatures/animal.gd`: `var a := Animal.make("wolf", "frost"); add_child(a); a.play("run")`.
  Babies: scale the adult 0.45 to 0.6.

## Group 3: birds (done, first pass)

- hen, rooster, raven, owl, eagle, duck. Rig "Bird": `root, body, neck_01..02, head, beak_lo, wing_{L,R}_1..3,
  tail, leg_{L,R}_1..3`. Wings are modelled spread and folded by the clips, so flight poses don't stretch.
- Clips from `data/creatures.json` (idle, peck, walk, hop, take_off, fly, glide, land, flap_alarm, attack_dive,
  hit, death, ...). The same `Animal.make("raven")` works for birds; they're listed in `data/animals.json`.

## Group 4: humanoid monsters (done, first pass)

- goblin, gnome, kobold, imp, orc, troll, ogre, minotaur, demon, golem, skeleton, lich in
  `assets/models/creatures/<id>/`. Built on the MakeHuman body, authored at human scale and then scaled as a whole
  (goblin 0.62, gnome 0.48, imp 0.55, orc 1.19, ogre 1.64, troll 1.7, minotaur 1.58, demon 1.55, golem 1.47), with
  their own heads, horns, tusks, ears, tails, wings, bellies, hides and gear sculpted in.
- They use the **people skeleton and all 23 people clips**, so people animation and AI code works on them unchanged.
  `data/monsters.json` has a `clip_alias` table per monster that maps the catalogue's clip names
  (attack_club_swing, attack_fireball_throw, taunt, ...) to the nearest people clip.
- Knights, dark knights, cultists and ghosts are people: a people look with Batch 3 armour (ghost: character shader
  `aura` and alpha 0.45). g_skel uses the skeleton model at scale 1.1.
- Known limits: imp and demon wings are sculpted folded and have no wing bones yet, so their fly clips map to idle.

## Group 5: small monsters with their own anatomy (done, first pass)

- slime (amorphous), skull, eye, gazer (floating), shroom (fungal walker), spider, spiderq (arachnid), beetle
  (insectoid), worm (serpent), bat, pet_bat (chiropteran), dummy (training target).
- Each has its own skeleton (`root` + template bones: `core`, `blob_*`, `pseudopod_*`, `stalk_*`, `lid_up`, `iris`,
  `jaw`, `leg_L1_1..`, `fang.L/R`, `abdomen`, `seg_01..10`, `petal_*`, `wing_L_1..3`, `post`, `arm.L/R`) and
  **every clip listed for it in `data/creatures.json`**, generated from shared motions per anatomy (move, strike,
  hit, death, emerge, taunt, flight, burrow, climb, pet behaviours).

## Group 6: aquatic (done, first pass)

- shark, piranha (fish: `spine_01..06`, `jaw`, `fin.L/R`), eel and serpent (serpent chain with jaw), jelly
  (bell + 8 trailing threads), crab (shell, claws `claw_L_1..2`, 8 legs), kraken (mantle, beak, 8 arms of 4 bones).
- Swim clips: swim_idle, swim, swim_fast, breach, school_swirl (piranha), dive_under, surface, plus the attacks.
- Piranha schools: spawn 6-12 with a random clip start offset (`anim.seek(randf() * length)`).

## Using monsters in Godot

```gdscript
var m := Monster.make("orc", "grey")   # coat ids are in data/monsters.json
add_child(m)
m.play("attack_club_swing")           # catalogue name; mapped through clip_alias where needed
```

- `scripts/creatures/monster.gd` builds the material from `data/monsters.json` (three texture sets, coat tints, eye
  colour, glowing eyes for undead, demons, golems and magic creatures).
- The character shader has two new uniforms for creatures: `eye_colour` and `eye_emission`.
- Translucent creatures (slime, jelly, ghost): set the material's `transparency` in a duplicate and lower alpha in
  the shader, or use the Low quality path (opaque) for performance.


## Creatures v2: the remodel (replaces the first-pass look)

Every creature was rebuilt to a higher standard. The aim was painterly dark fantasy with real anatomy, sculpted surface detail and painted textures.

- **Humanoid monsters** (goblin, orc, troll, gnome, ogre, imp) start from the MakeHuman base mesh (CC0).
  - Real anatomy, pushed past human limits with MakeHuman's own targets: ears, noses, jaws, bellies, hunches and hands.
  - The surface is sculpted at about 850k vertices, with wrinkles, pores, warts, veins and scars. That sculpt is baked onto the game mesh (13k quads) as albedo, normal and ORM maps at 2048.
  - Each has real eyes with painted irises, teeth, tusks and horns, and a burlap loincloth.
  - They use the people skeleton and MakeHuman's own skin weights, so all people clips work.
- **Other creatures** (animals, birds, dragons, small monsters, sea creatures, Great Beasts) are anatomical sculpts with detail added at sculpt level:
  - fur strands and clumps that follow the body;
  - feathers, chitin, hide or bone;
  - scales and plates baked in at full resolution through the normal map.
- **Painting**: countershading, a darker back saddle, markings, socks, light fur tips, and dark cavities.
- **The game mesh**: decimated, UV-unwrapped and baked (albedo, normal, ORM, plus an emission map where something glows). It keeps its creature's skeleton and full clip list.
- **Materials are now inside each .glb** as standard PBR materials.
  - `animal.gd` and `monster.gd` keep them.
  - A non-default coat tints the baked albedo instead of swapping texture sets.
  - Low quality: in the import dock, turn on Generate LODs and use Godot's texture size limits.
- Scripts: `scripts/v2_mhmon.py`, `v2_build_mh.py` (humanoids); `v2_quad.py`, `v2_build_sdf.py` (sculpt, detail and bake); `v2_detail.py` (detail and paint recipes); `v2_auto_recipes.py`.
- Showcase renders: `out/v2_*.jpg`. All creatures: `out/Creatures_v2_sheet_*.jpg`.

### Yornlands mounts and Great Beasts (from the Yornlands handoff)

- **Mounts** on the MountQuad rig:
  - `mount_horse` (riding horse), `mount_courser` (white Saelith courser), `mount_warhorse` (Varrowmark warhorse; wear `barding_varrowmark`), `mount_duskmane` (black, violet glowing mane and eyes, horns).
  - Clips include idle, walk, trot, canter, gallop, rear, paw, and kneel/subdued for Duskmane.
  - They use clips rather than mounts.gd's code-built pivots. Replace `_build()` with `MountHorse.make()`-style loading and play the clips.
- **Great Beasts**, each with its own silhouette:
  - `gb_thornmaw`: thorn-backed hulk, 7 m.
  - `gb_glasswing`: crystal-winged flyer with glowing glass wings, 6 m.
  - `gb_hollow_matriarch`: spider queen whose hollow rib-cage abdomen holds a glowing brood heart.
  - `gb_riftcaller`: floating hooded void with clawed arms and orbiting rift shards.
  - `gb_ashen_strider`: a 10 m walker on two stilt legs, with ember cracks and a drooping neck.
  - `gb_duskmane`: a giant 6 m Duskmane.
  - Clips: idle, walk, 4 attacks, roar or taunt, hit and death; see `data/creatures.json`.

Still to come in this batch: the strider and other mounts, dragons, bosses, giants, titans and gods, in the order
of `docs/Batch4_plan.md`.

## v3 remodel: animals and dragons rebuilt in Blender (Dec 18)
17 animals (dog, fox, cat, bear, rabbit, rat, cow, goat, sheep, pig, boar, duck, hen, rooster, owl, raven, eagle) and all
26 dragons (dr_great, dragon, dr_wyvern, dr_drake, dr_hydra, dr_hydra5, the 12 w_* dragons, the 4 w_god_* dragons,
mount_dragon, mount_drake, gb_thornmaw, gb_glasswing) were remodelled from scratch.
- Sculpted as Blender metaballs from muscle-level anatomy (rib cage, shoulder blades, haunches, skulls with brow,
  cheekbones, muzzle and jaw), then voxel-remeshed and smoothed in Blender. Source scripts: anatomy.py, bl_meta.py, bl_species.py.
- Dragons now have real wing membranes (arm and finger bones with scalloped skin between them), toothed jaws, brow ridges,
  horns, neck and tail spikes and clawed feet. Hydras have slimmer necks and bigger heads.
- Same file names and the same animation clips. Dragon bones are unchanged; animal joints were rebuilt with the new
  proportions and the rigs follow them, so nothing in the game code changes.

## In the game (animals, pets, mounts)
`scripts/creatures/pack_beast.gd` (`PackBeast.make("mount:horse", coat)`) draws the game's animals with these models;
`data/animal_looks.json` says which model, size, coat tint and gait speeds each game kind uses (wildlife `fauna:*`,
Aldmoor's farm animals `town:*`, coach horses and wagon oxen `draft:*`, pets `pet:*`, mounts `mount:*`). Clips are
picked from the ground speed and state (eat, sleep, fly, buck, attack); kinds without a model keep the code-built look.
Screenshots: `tests/animalshots.gd`.

## In the game: monsters, bosses, dragons and wisps (wired in)
Every hostile creature the game spawns through `Game.spawn` now wears its pack model instead of the old puffed
pixel sprite. `scripts/creatures/enemy_look.gd` (`EnemyLook`) builds it inside `Enemy.setup`; the table of which
model each monster gets is `data/enemy_models.json` (by exact name for bosses and titans, by `aq` / `wyrm` field for
water monsters and Wyrmreach dragons, then by body). Knights, death knights, cultists, ghosts and Kagemaru are
PeopleKit looks (plate, robes, a see-through ghost with an aura); wisps are `Wisp.make` with the element's colour.
- Visual only: hitbox (`cr`), `s`, speed, damage, ids and saves are unchanged. The model is scaled so its
  max(height, width) matches the old sprite size `s` (per-model `k`, `fit: len` for long low bodies).
- Clips follow the AI: idle, walk/run (charges, rolls and leaps run), wind-up, an attack clip per kit move
  (`kit_slot`: breath, cast, heavy, roar...), a flinch on hits, sleep while a boss is dormant, fly clips while
  flying (their root lift is taken off, the Enemy keeps its own flying height), and a death clip: the body stays
  where it fell for a few seconds (`max_corpses` per quality) and goes at once if you leave the floor.
- Hit flash and status tints (frozen, slowed...) are an overlay shader (`enemy_flash.gdshader`) set only while they
  show. Elemental versions, elders and bosses tint the painted albedo with their colour (`tint` strengths).
- Performance: one PackedScene per model (cached), tinted materials shared per colour, far models animate every
  2nd/4th/8th frame (`distance_anim_lod.gd`) and off-screen ones not at all; on Low, small monsters cast no shadow.
- Fallback: no model listed (`old`), the player's own body picture (YourArt), or a load failure keeps the old body.
- Not replaced yet (no pack model): the spawner portal, the Heartgem Cocoon, the Colossus (extras.gd), the Vast's
  giants, the Chained King, the Sleeper Below, the Eleven Gods' statues. Several titans borrow the nearest pack
  model until they get their own (see the table in `data/enemy_models.json` `by_name`).
- Screenshots: `tests/monstershots.gd`; test: `tests/monstertest.gd` (`-- --monstertest`).
