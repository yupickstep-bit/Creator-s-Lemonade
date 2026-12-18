# Batch 4: Monsters, bosses, titans, dragons, animals, mounts and wisps

Plan for the Godot 4.4 port of Creator's Lemonade. The data is in `data/creatures.json` (one entry per creature, keyed by the old game's id). This page groups the work by **anatomy family**. Each family has one shared skeleton template, and every creature gets its **own** skeleton built from that template, never the human one.

Owner's choices that apply here: mixed realism (1D), each dragon breed gets its own anatomy and a full animation set (2A), cinematic animation (4C), wisps differ only in looks plus 10 new colours (6), all animal features (7), Low/Medium/High quality (8), bosses get everything (9), full creative freedom within the existing gameplay and lore (11C).

## Counts

**199 creature entries**, with 5088 animation clips listed in total.

| Group | Count |
|---|---|
| boss | 47 |
| monster | 30 |
| wisp | 19 |
| titan | 18 |
| dragon | 18 |
| mount | 15 |
| animal | 15 |
| god | 10 |
| giant | 8 |
| aquatic | 7 |
| bird | 6 |
| hydra | 2 |
| pet | 2 |
| wyvern | 1 |
| drake | 1 |

Dragon-type creatures outside the `dragon`/`wyvern`/`drake`/`hydra` groups: the titan Glacivar (`t_frostdragon`), the bosses Cinderwing and Ignathrax, and the Ember Dragon, Frost Drake and Skyreaver mounts.

| Anatomy family | Count |
|---|---|
| winged_dragon | 22 |
| wisp | 19 |
| humanoid_divine | 18 |
| construct | 9 |
| biped_brute | 9 |
| winged_biped | 8 |
| serpent | 8 |
| quadruped_ungulate | 7 |
| avian | 7 |
| biped_armoured | 6 |
| colossal_static | 6 |
| floating | 5 |
| spirit_humanoid | 5 |
| quadruped_canine | 5 |
| colossal_biped | 5 |
| biped_robed | 4 |
| biped_small | 4 |
| winged_quadruped | 4 |
| amorphous | 3 |
| arachnid | 3 |
| insectoid | 3 |
| plant_giant | 3 |
| biped_skeletal | 3 |
| naga | 3 |
| quadruped_equine | 3 |
| chiropteran | 2 |
| quadruped_rodent | 2 |
| fish | 2 |
| cephalopod | 2 |
| myriapod_giant | 2 |
| cetacean | 2 |
| wyvern | 2 |
| drake | 2 |
| hydra | 2 |
| quadruped_ursine | 2 |
| quadruped_feline | 2 |
| fungal_walker | 1 |
| prop_target | 1 |
| cnidarian | 1 |
| crustacean | 1 |
| reptile_quadruped | 1 |

The old game also had colour and age versions that are **variants, not separate rigs**. Each entry lists them under `variants`:

- 18 common monsters x 8 elemental versions (base, Ember, Rime, Bog, Storm, Umbral, Radiant, Elder). These are material and FX swaps.
- Dragon forms x 5 palettes (obsidian, crimson, forest, frost, gold): 25 old ids `dr_<form>_<palette>`, including `dr_hydra5_*`.
- 12 Wyrmreach breeds x 3 ages (Young, Adult, Elder): 36 spawn types on 12 rigs.
- Animal coats, sexes and breeds (`an_<species>_<option>`), horse coats and builds, and mount coats, genes and mutations.
- The Colossus has 10 stages on one model, and the Wanderers are three individuals on one rig.

## Shared conventions

- **Rig**: Skeleton3D in each .glb. Bone names come from the family template (`spine_01`, `wing_L`...). Families that share a template share an AnimationLibrary, and per-creature libraries are added on top (attacks, specials, boss phases).
- **Quality**: on Low, the template chains only (no jiggle, helper, cloth or feather bones), a simple 3D mesh and clips baked at 15 fps. On Medium, the full rig near the camera and the Low rig beyond the `distance_anim_lod.gd` distance. On High, the full rig with SpringBone/jiggle, simulated cloth chains, fur and feather cards, and per-panel wing membranes.
- **Cinematic animation**: anticipation before every attack, follow-through on tails, ears, wings and cloth, weight shifts in idles, root motion for locomotion, and attack timings matched to the old `KIT` so gameplay does not change.
- **Elements**: elemental versions are material layers (emissive veins, frost, slime, char, void and radiant overlays) plus particle sockets. They need no new mesh.
- **Naming**: `attack_<kit name>`, `phase_transition_N`, `ride_*`, `fly_*`, `swim_*`. The full list is in each entry.

## Families: template, creatures and build order

### 1. Wisps (fast start: one rig, many looks)

**wisp** (19): Living flame: no solid body. A core bone, flame-tongue chains and particle sockets. Colour is the only difference between kinds.

Skeleton template:
- `root(hover)>core>core_pulse (scale bone)`
- `core>flame_tongue_01..06 (4 bones each, wind driven)`
- `core>tail_01..05 (smoke trail)`
- `core>orbit_spark_01..03 (orbit sockets)`
- `sockets: light (OmniLight3D), particles_core, particles_trail`

Creatures: Wisp (`wisp`), Ember Wisp (`wisp_ember`), Rime Wisp (`wisp_rime`), Bog Wisp (`wisp_bog`), Storm Wisp (`wisp_storm`), Umbral Wisp (`wisp_umbral`), Radiant Wisp (`wisp_radiant`), Elder Wisp (`wisp_elder`), Pet Wisp (`pet_wisp`), Blood Wisp (`wisp_blood`), Fire Wisp (`wisp_fire`), Sun Wisp (`wisp_sun`), Nature Wisp (`wisp_nature`), Frost Wisp (`wisp_frost`), Arcane Wisp (`wisp_arcane`), Void Wisp (`wisp_void`), Spirit Wisp (`wisp_spirit`), Divine Wisp (`wisp_divine`), Corruption Wisp (`wisp_corruption`)

### 2. Four-legged animals, mounts and pets

**quadruped_canine** (5): Digitigrade four-legged predator (wolf, fox, dog).

Skeleton template:
- `root>pelvis>spine_01>spine_02>spine_03>chest>neck_01>neck_02>neck_03>head>jaw>tongue_01..03`
- `head>ear_L/R (2 each), brow_L/R, lip_L/R, nose`
- `chest>scapula_L/R>humerus>radius>metacarpus>paw>toe_1..4`
- `pelvis>femur_L/R>tibia>metatarsus>paw>toe_1..4`
- `pelvis>tail_01..08`
- `helpers: ruff/mane jiggle, belly jiggle, IK foot targets`

Creatures: Wolf (`wolf`), Fox (`fox`), Dog (`dog`), Frost Wolf (`mount_wolf`), Wolf (pet) (`pet_wolf`)

**quadruped_feline** (2): Digitigrade cat build: flexible spine, retractable claws, long balancing tail.

Skeleton template:
- `root>pelvis>spine_01..04>chest>neck_01>neck_02>head>jaw>tongue_01..02`
- `head>ear_L/R (2), whisker_L/R, brow_L/R`
- `chest>scapula_L/R>humerus>radius>metacarpus>paw>toe_1..5 (claw sub-bone)`
- `pelvis>femur_L/R>tibia>metatarsus>paw>toe_1..4`
- `pelvis>tail_01..10`
- `helpers: shoulder blade slide, belly`

Creatures: Cat (`cat`), Shadow Panther (`mount_panther`)

**quadruped_ungulate** (7): Hoofed cloven-toed grazer (deer, cattle, sheep, goat, pig, boar).

Skeleton template:
- `root>pelvis>spine_01..03>chest>neck_01..04>head>jaw>tongue`
- `head>ear_L/R (2), horn/antler_L/R (rigid), lip_upper, nostril_L/R, eyelid_L/R`
- `chest>scapula_L/R>humerus>radius>cannon>pastern>hoof_inner/outer`
- `pelvis>femur_L/R>tibia>cannon>pastern>hoof_inner/outer`
- `pelvis>tail_01..04 (tuft for cattle)`
- `helpers: dewlap, udder, belly, wool volume`

Creatures: Deer (`deer`), Cow (`cow`), Sheep (`sheep`), Goat (`goat`), Pig (`pig`), Boar (`boar`), Moonhorn Stag (`mount_stag`)

**quadruped_equine** (3): Single-hoofed runner (horse, kelpie, unicorn). Long neck, mane and tail chains, rider socket.

Skeleton template:
- `root>pelvis>spine_01..04>withers>neck_01..05>head>jaw`
- `head>ear_L/R (2), lip_upper/lower, nostril_L/R, eyelid_L/R, forelock_01..03`
- `neck_01..05>mane_01..10 (2 each)`
- `withers>scapula_L/R>humerus>radius>cannon>pastern>hoof`
- `pelvis>femur_L/R>tibia>cannon>pastern>hoof`
- `pelvis>tail_01..08 (+ hair strands 3)`
- `sockets: saddle, rider_seat, reins_L/R, horn (unicorn)`

Creatures: Horse (`horse`), Kelpie (`mount_kelpie`), Unicorn (`mount_unicorn`)

**quadruped_ursine** (2): Plantigrade heavy quadruped that can rear up (bear).

Skeleton template:
- `root>pelvis>spine_01..03>chest>neck_01..02>head>jaw`
- `head>ear_L/R, lip_L/R, nose`
- `chest>scapula_L/R>humerus>radius>wrist>paw>claw_1..5`
- `pelvis>femur_L/R>tibia>ankle>paw>claw_1..5`
- `pelvis>tail_stub`
- `helpers: fat/fur jiggle back and belly, rear-up IK`

Creatures: Bear (`bear`), Stoneback (`orq_back`)

**quadruped_rodent** (2): Small crouched quadruped (rat, rabbit): long hind feet, big ears or long tail.

Skeleton template:
- `root>pelvis>spine_01..03>chest>neck>head>jaw`
- `head>ear_L/R (3 bones for rabbit), whisker_L/R, nose`
- `chest>scapula_L/R>humerus>radius>paw`
- `pelvis>femur_L/R>tibia>metatarsus(long)>paw`
- `pelvis>tail_01..10 (rat) / tail_stub (rabbit)`

Creatures: Giant Rat (`rat`), Rabbit (`rabbit`)

**reptile_quadruped** (1): Sprawling lizard gait, side-to-side spine wave (dune strider).

Skeleton template:
- `root>pelvis>spine_01..05>chest>neck_01..03>head>jaw>tongue_01..03`
- `head>frill/crest helpers, eyelid_L/R`
- `chest>shoulder_L/R>humerus>radius>hand>toe_1..5`
- `pelvis>femur_L/R>tibia>foot>toe_1..5`
- `pelvis>tail_01..12`
- `sockets: saddle, rider_seat`

Creatures: Dune Strider (`mount_strider`)

### 3. Birds, winged mounts and bats

**avian** (7): Bird: keeled chest, long neck, feathered wings with grouped feather bones, scaly legs and toes.

Skeleton template:
- `root>pelvis>spine_01>spine_02>chest(keel)>neck_01..05>head>beak_upper, beak_lower`
- `head>crest/comb/wattle helpers, eyelid_L/R`
- `chest>wing_L/R: humerus>ulna>hand>primary_group_1..3, secondary_group_1..2, alula`
- `pelvis>femur_L/R>tibiotarsus>tarsometatarsus>toe_1..4 (2-3 bones each)`
- `pelvis>tail_fan_01..05`
- `owl: neck rotation range 270 deg`

Creatures: Hen (`hen`), Rooster (`rooster`), Raven (`raven`), Owl (`owl`), Eagle (`eagle`), Duck (`duck`), Roc (`mount_roc`)

**winged_quadruped** (4): Four legs plus a separate pair of feathered wings (pegasus, griffin, moonwing, aetherwing). Six-limbed: own skeleton, never a horse with wings glued on.

Skeleton template:
- `quadruped core (equine/feline/avian-head variant)`
- `withers>wing_root_L/R>humerus>ulna>carpometacarpus>primary_group_1..3, secondary_group_1..2, alula`
- `sockets: saddle, rider_seat (behind wing roots)`
- `griffin: head = avian head (beak upper/lower, crest); front legs = eagle talons`

Creatures: Pegasus (`mount_pegasus`), Griffin (`mount_griffin`), Moonwing (`mount_moonwing`), Aetherwing (`mount_aetherwing`)

**chiropteran** (2): Bat: membrane wing built on the hand, reversed short legs, big ears.

Skeleton template:
- `root>body>neck>head>jaw`
- `head>ear_L/R (3), nose_leaf`
- `body>wing_L/R: humerus>forearm>digit_2..5 (3 each) + thumb_claw; membrane helpers`
- `body>leg_L/R: femur>tibia>foot>toe_1..5 (hanging grip)`
- `body>tail_membrane_01..03`

Creatures: Bat (`bat`), Bat (pet) (`pet_bat`)

### 4. Bipedal monsters

**biped_small** (4): Small hunched biped (goblin scale). Own skeleton, not the human one: shorter femur, long forearms, big head, optional tail.

Skeleton template:
- `root>hips>spine_01>spine_02>chest>neck>head>jaw`
- `head>ear_L/R (2 each)`
- `head>brow_L/R, lip_upper, lip_lower, eyelid_L/R`
- `chest>clavicle_L/R>upperarm>forearm>hand>finger_1..3 (3 each)+thumb (2)`
- `hips>thigh_L/R>shin>foot>toe`
- `hips>tail_01..05 (optional)`
- `sockets: weapon_R, offhand_L, back_pack`

Creatures: Goblin (`goblin`), Gnome (`gnome`), Kobold (`kobold`), Goblin Warcamp King (`lair_goblin_king`)

**biped_brute** (9): Heavy biped (2-4 m). Hunched mass, thick neck, long arms for knuckle-walking, belly and jowl jiggle bones.

Skeleton template:
- `root>hips>spine_01>spine_02>spine_03>chest>neck_01>neck_02>head>jaw`
- `head>brow_L/R, cheek_L/R, lip_upper/lower, eyelid_L/R, ear_L/R`
- `chest>clavicle_L/R>upperarm>forearm>hand>finger_1..4 (3 each)+thumb (3)`
- `hips>thigh_L/R>shin>foot>toe_1..3`
- `spine_02>belly_jiggle; chest>pec_jiggle_L/R`
- `hips>tail_01..06 (optional)`
- `IK: hand_L/R ground targets for knuckle-walk; foot_L/R`
- `sockets: weapon_R, weapon_L, head_top, back`

Creatures: Orc (`orc`), Troll (`troll`), Ogre (`ogre`), Minotaur (`minotaur`), Gorrak the Orc Warlord (`boss_gorrak`), Bloodhorn the Minotaur (`boss_bloodhorn`), Mossjaw the Cave Troll (`boss_mossjaw`), Uzgar the Orc Warlord (`lair_uzgar`), Ignaroth the Living Flame (`t_fireel`)

**biped_armoured** (6): Armoured biped warrior. Own skeleton with armour sub-bones so plates do not clip.

Skeleton template:
- `root>hips>spine_01>spine_02>chest>neck>head>jaw (jaw hidden by helm)`
- `chest>clavicle_L/R>pauldron_L/R; clavicle>upperarm>elbow_cop>forearm>hand>finger_1..4 (3)+thumb`
- `hips>tasset_front/back/L/R; hips>thigh_L/R>knee_cop>shin>foot>toe`
- `chest>cape_01..06 (x3 strips)`
- `head>plume_01..04 / crest`
- `sockets: weapon_R, shield_L, scabbard_hip_L, visor_glow`

Creatures: Knight (`knight`), Death Knight (`dknight`), The Tyrant (`tyrant`), Sir Malgrave the Death Knight (`boss_malgrave`), The Champion Who Never Lost (`dvg_guard_dravok`), Kagemaru the Ronin (`t_samurai`)

**biped_robed** (4): Caster in heavy robes. Legs optional (can hover); robe hem and sleeves are chains for cloth sim on High.

Skeleton template:
- `root>hips>spine_01>spine_02>chest>neck>head>jaw`
- `chest>clavicle_L/R>upperarm>forearm>hand>finger_1..4 (3)+thumb; forearm>sleeve_01..03`
- `hips>thigh_L/R>shin>foot (hidden under robe)`
- `hips>robe_front_01..05, robe_back_01..05, robe_L_01..04, robe_R_01..04`
- `head>hood_01..03`
- `sockets: staff_R, focus_L (orb/tome), crown, orbit_ring (circling skulls/runes)`

Creatures: Cultist (`cultist`), Lich (`lich`), Morvane the Lich King (`boss_morvane`), Hrimvald the Frost Lich (`realm_hrimvald`)

**biped_skeletal** (3): Undead skeleton. Every bone is its own rigid mesh so it can fall apart and reassemble.

Skeleton template:
- `root>pelvis>lumbar_01..05>ribcage>cervical_01..03>skull>mandible`
- `ribcage>scapula_L/R>humerus>radius>hand>finger_1..4 (3)+thumb`
- `pelvis>femur_L/R>tibia>foot>toe`
- `ribcage>rib_flare_L/R (breathing rattle)`
- `skull>eye_ember_L/R (light sockets)`
- `helper: detach_* per bone for collapse/reassemble`
- `sockets: weapon_R, shield_L, crown`

Creatures: Ankhotep the Undying Pharaoh (`realm_ankhotep`), The Bone King (`t_skelarmy`), Risen Bone (`g_skel`)

**winged_biped** (8): Biped (brute or slim) with a pair of membrane wings and usually a tail (demons, gargoyles, imps).

Skeleton template:
- `biped_brute or biped_small core chain`
- `chest>wing_root_L/R>wing_humerus>wing_forearm>wing_metacarpal>wing_finger_1..3 (3 each) + thumb_claw; membrane helpers between fingers`
- `hips>tail_01..08>tail_tip`
- `head>horn_L/R (rigid sockets)`
- `sockets: weapon_R, aura_core`

Creatures: Imp (`imp`), Demon (`demon`), Azgoroth the Demon Lord (`boss_azgoroth`), Malphas the Devil (`lair_malphas`), Azrakel, Lord of Cinders (`realm_azrakel`), Count Vorlath (`t_vampire`), Grimwing the Gargoyle (`t_gargoyle`), The Drowned God (`t_cthulhu`)

**spirit_humanoid** (5): Floating spectral torso whose lower body dissolves into trailing tatters.

Skeleton template:
- `root(hover)>pelvis>spine_01>spine_02>chest>neck>head>jaw`
- `chest>clavicle_L/R>upperarm>forearm>hand>finger_1..4 (3)`
- `pelvis>tatter_center_01..06, tatter_L_01..05, tatter_R_01..05`
- `head>hair_01..05 (x4 strands)`
- `sockets: core_light, wail_fx`

Creatures: Shade (`ghost`), The Forsaken Echo (`dv_forsaken_echo`), The Last Ferryman (`dvg_guard_othryx`), The Nightmare She Kept For Company (`dvg_guard_elyndra`), Nyx the Starless (`t_wraith`)

**fungal_walker** (1): Walking mushroom: a stalk body, a cap rim ring that flexes, root-legs and two stubby arms.

Skeleton template:
- `root>stalk_01>stalk_02>stalk_03>cap_center`
- `cap_center>cap_rim_01..08 (radial)`
- `cap_center>gill_puff (spore FX socket)`
- `stalk_01>rootleg_01..04 (3 bones each)`
- `stalk_02>arm_L/R (3 bones)`
- `stalk_03>face_mouth, eyelid_L/R`

Creatures: Sporecap (`shroom`)

**plant_giant** (3): Tree-bodied biped: brute core plus branch and root chains, bark plates and moss.

Skeleton template:
- `biped_brute core chain`
- `chest/back>branch_01..06 (4 bones each, with leaf-cluster sockets)`
- `foot_L/R>root_toe_01..04 (3 bones)`
- `hand_L/R>twig_finger_1..4 (4 bones)`
- `head>beard_moss_01..04`
- `sockets: hive/spore/glow`

Creatures: Grimbark the Rotwood Troll (`realm_grimbark`), The Gardener Who Stayed (`dvg_guard_lefisha`), Elderbark the Ancient (`t_treant`)

**naga** (3): Humanoid torso on a long serpent tail (Medusa, Zahir). Coil-based locomotion.

Skeleton template:
- `root>tail_base>tail_01..14>tail_tip (lower body)`
- `tail_base>spine_01>spine_02>chest>neck>head>jaw`
- `chest>clavicle_L/R>upperarm>forearm>hand>finger_1..4 (3)+thumb`
- `head>hair_snake_01..08 (4 bones each, each with own jaw) or hair chains`
- `tail_01..14>belly_scale helper (ground contact)`
- `sockets: weapon_R, focus_L, crown`

Creatures: Yusoshi the Genie (`g_genie`), Medusa the Stone Gaze (`t_medusa`), Zahir of the Lamp (`t_genie`)

**construct** (9): Rigid construct (golem, clockwork, bronze, foundry machine). Segmented plates, no skin weights except seals; joints are visible pivots.

Skeleton template:
- `root>core>spine_plate_01..03>chest_core>neck_pivot>head`
- `chest_core>shoulder_L/R>upperarm>elbow>forearm>fist (fingers 2-4 rigid)`
- `core>hip_L/R>thigh>knee>shin>foot`
- `plate_* free bones for crack/shed FX`
- `gear_01..08 spin bones (clockwork)`
- `sockets: core_glow, vent_L/R, weapon`

Creatures: Golem (`golem`), The Warden of the Wall (`orq_warden`), The Fallen Sentinel (`dv_fallen_sentinel`), The Moment That Would Not Pass (`dvg_guard_aurelith`), The First Thing Ever Forged (`dvg_guard_gorath`), Magmaw the Molten (`t_lavagolem`), The Chronomancer (`t_clock`), Overseer Mk-IX (`t_mech`), Talos the Bronze Sentinel (`t_bronze`)

### 5. Bugs and many-legged beasts

**insectoid** (3): Six-legged insect: head, thorax, segmented abdomen, elytra and flight wings.

Skeleton template:
- `root>thorax>head>mandible_L/R; head>antenna_L/R (3); head>horn (rhinoceros beetles)`
- `thorax>abdomen_01..04>stinger_01..03 (hornets)`
- `thorax>leg_1..3_L/R: coxa>femur>tibia>tarsus_01..02`
- `thorax>elytra_L/R (hinged) >wing_L/R (2 bones each, high-rate flutter)`

Creatures: Cave Beetle (`beetle`), Vespera the Hive Queen (`t_hornet`), Rhinoclaw the Ironshell (`t_beetle`)

**arachnid** (3): Eight-legged spider: cephalothorax, abdomen with spinneret, fangs and pedipalps.

Skeleton template:
- `root>cephalothorax>abdomen>spinneret`
- `cephalothorax>chelicera_L/R>fang`
- `cephalothorax>pedipalp_L/R (3)`
- `cephalothorax>leg_1..4_L/R: coxa>femur>patella>tibia>metatarsus>tarsus`
- `cephalothorax>eye_cluster (8 eyelid helpers)`
- `queen: abdomen>egg_sac_01..03, crown spikes`

Creatures: Crawler (`spider`), Brood Queen (`spiderq`), Queen Vexthra (`boss_vexthra`)

**crustacean** (1): Armoured crab: carapace, eye stalks, two great claws, six walking legs.

Skeleton template:
- `root>carapace>abdomen_flap`
- `carapace>eyestalk_L/R (2)`
- `carapace>antenna_L/R (3)`
- `carapace>cheliped_L/R: merus>carpus>propodus>dactyl`
- `carapace>leg_1..3_L/R: coxa>merus>carpus>dactyl`
- `carapace>mouthparts (2)`

Creatures: Ironclaw Crab (`crab`)

**myriapod_giant** (2): Huge armoured many-legged beast: repeated body segments each carrying a leg pair.

Skeleton template:
- `root>head>mandible_L/R, antenna_L/R (4)`
- `head>segment_01..N (N=7 leviathan)`
- `segment_k>leg_k_L/R: coxa>femur>tibia>tarsus`
- `segment_k>plate_k (shed/crack FX)`
- `segment_N>tail_spike`

Creatures: Chasm Leviathan (`leviathan`), The First Devourer (`dv_first_devourer`)

### 6. Water, soft and floating creatures

**serpent** (8): Legless body: long spine chain, hinged jaw, optional fins/frills/horns.

Skeleton template:
- `root>head>jaw_lower>tongue_01..02`
- `head>horn_L/R, frill_01..06, whisker_L/R (optional)`
- `head>spine_01..N (N=16-32) >tail_tip`
- `spine_k>fin_k / spine_k>ring_plate_k (optional)`
- `IK: spline IK along path for slither/swim`

Creatures: Burrower (`worm`), Storm Eel (`eel`), Sea Serpent (`serpent`), The Burrower Queen (`orq_queen`), The Star Eater (`dv_star_eater`), The Leviathan of the First Tide (`dvg_guard_nymara`), Thalassor, the Undertow (`g_deep`), Burrower (Orrin's Silence) (`orq_burrower`)

**fish** (2): Fish body: flex spine to tail fin, jaw, fins.

Skeleton template:
- `root>head>jaw; head>gill_L/R`
- `head>body_01..04>tail_base>tail_fin_upper/lower`
- `body_01>pectoral_L/R (2); body_02>dorsal (2), pelvic_L/R; body_03>anal_fin`

Creatures: Reef Shark (`shark`), Razor Piranha (`piranha`)

**cephalopod** (2): Octopus/squid: mantle, beak, eight arms and two long tentacles, each a long chain.

Skeleton template:
- `root>mantle_01..03; root>head>beak_upper/lower, eye_L/R lids, siphon`
- `head>arm_1..8 (12 bones each, spline IK)`
- `head>tentacle_L/R (18 bones, club at tip)`
- `mantle>fin_L/R (squid variant)`

Creatures: The Deep Kraken (`kraken`), The Kraken (`t_kraken`)

**cnidarian** (1): Jellyfish: pulsing bell ring and trailing tentacles.

Skeleton template:
- `root>bell_center>bell_rim_01..08 (2 each)`
- `bell_center>oral_arm_01..04 (6 bones)`
- `bell_rim_k>tentacle_k (10 bones)`

Creatures: Drift Jelly (`jelly`)

**cetacean** (2): Whale body: long flexible back, flukes, flippers, wide jaw.

Skeleton template:
- `root>head>jaw; head>eye_L/R lids`
- `head>body_01..06>peduncle_01..02>fluke_L/R (2)`
- `body_01>flipper_L/R (3)`
- `body_03>dorsal_ridge`
- `sockets: star_pattern_glow / back_ruins`

Creatures: Lumeth, the Night-Swimmer (`g_whale`), Skywhale (`orq_whale`)

**amorphous** (3): Slime/ooze/cocoon: soft-body lattice bones drive shape keys and spring jiggle.

Skeleton template:
- `root>core`
- `core>blob_top, blob_bottom, blob_side_01..06 (spring bones)`
- `core>mouth_upper/lower, eye_L/R (floating in jelly)`
- `core>pseudopod_01..04 (3 bones, for attacks)`
- `core>inner_item socket (swallowed loot visible on High)`

Creatures: Slime (`slime`), Chasm Cocoon (`cocoon`), The Thing It Decided To Be Today (`dvg_guard_xaltherion`)

**floating** (5): Hovering body with no legs (skull, gazer, wisp-like orbs). Hover root plus trailing chains.

Skeleton template:
- `root(hover offset)>core>head_or_eye`
- `core>jaw (skull) / eyelid_upper, eyelid_lower, iris, pupil (eye)`
- `core>trail_01..06 (4 bones each: tendrils, ember tails or stalks)`
- `sockets: core_light, beam_origin`

Creatures: Skull (`skull`), Gazer (`eye`), Elder Gazer (`gazer`), The Hollow Watcher (`dv_hollow_watcher`), The Book That Reads Back (`dvg_guard_sylvaris`)

### 7. Dragons

**winged_dragon** (22): Great dragon: four legs and two separate wings (six limbs). Breeds change skull, horns, wings, tail and proportions on this template.

Skeleton template:
- `root>pelvis>spine_01..05>chest>neck_01..08>head>jaw>tongue_01..03`
- `head>brow_L/R, eyelid_L/R, nostril_L/R, lip_L/R; horn/crest sockets (breed specific)`
- `chest>scapula_L/R>humerus>forearm>wrist>claw_1..4 (3 each)`
- `pelvis>femur_L/R>shin>metatarsal>toe_1..4 (3 each)+dewclaw`
- `chest>wing_L/R: wing_humerus>wing_forearm>wing_metacarpal>wing_finger_1..4 (3 each)+thumb_claw; membrane helpers per panel`
- `pelvis>tail_01..14>tail_tip (club/blade/spike/fin socket)`
- `spine_k>crest_k (dorsal spikes/plates/crystals)`
- `IK: four feet, wing-tip ground contacts for quadrupedal walking; neck look-at chain`
- `sockets: breath_origin (mouth), rider_seat (mount), heart_glow`

Creatures: Cinderwing the Dragon (`boss_cinderwing`), Ignathrax the Elder Dragon (`lair_ignathrax`), Glacivar the Frost Wyrm (`t_frostdragon`), Dragon (generic monster body) (`dragon`), Great Dragon (`dr_great`), Ember Dragon (`w_fire`), Rime Dragon (`w_ice`), Storm Dragon (`w_storm`), Earth Dragon (`w_earth`), Venom Dragon (`w_venom`), Shadow Dragon (`w_shadow`), Tide Dragon (`w_tide`), Wind Dragon (`w_wind`), Crystal Dragon (`w_crystal`), Magma Dragon (`w_magma`), Bone Dragon (`w_bone`), Sun Dragon (`w_sun`), Astraveth, the Space Dragon (`w_god_space`), Chronavar, the Time Dragon (`w_god_time`), Aurumvex, the Wealth Dragon (`w_god_wealth`), Regnathar, the Ruler Dragon (`w_god_ruler`), Ember Dragon (mount) (`mount_dragon`)

**wyvern** (2): Two legs, wings are the arms (walks on wing-wrists like a bat). Stands tall on hind legs.

Skeleton template:
- `root>pelvis>spine_01..04>chest>neck_01..07>head>jaw>tongue`
- `chest>wing_L/R: humerus>forearm>wrist(walking knuckle)>wing_finger_1..3 (3 each)+thumb_claw`
- `pelvis>femur_L/R>shin>metatarsal>toe_1..3+hallux`
- `pelvis>tail_01..12>tail_stinger/barb`
- `head>horn sockets`

Creatures: Wyvern (`dr_wyvern`), Skyreaver (`mount_skyreaver`)

**drake** (2): Wingless low heavy dragon: sprawling crawler, frilled neck.

Skeleton template:
- `root>pelvis>spine_01..06>chest>neck_01..05>head>jaw>tongue`
- `neck_01>frill_01..08 (fan spines with membrane)`
- `chest>scapula_L/R>humerus>forearm>wrist>claw_1..4`
- `pelvis>femur_L/R>shin>foot>toe_1..4`
- `pelvis>tail_01..10`
- `sockets: breath_origin, rider_seat`

Creatures: Drake (`dr_drake`), Frost Drake (mount) (`mount_drake`)

**hydra** (2): Wingless body with three (or five) independent necks and heads.

Skeleton template:
- `root>pelvis>spine_01..04>chest`
- `chest>neck_A..C (or A..E)_01..07>head_X>jaw_X>tongue_X (each head fully independent)`
- `chest>scapula_L/R>humerus>forearm>wrist>claw_1..4`
- `pelvis>femur_L/R>shin>foot>toe_1..4`
- `pelvis>tail_01..10`
- `helper: stump_X sockets for severed-head/regrow FX`

Creatures: Hydra (3 heads) (`dr_hydra`), Hydra (5 heads) (`dr_hydra5`)

### 8. Divine figures, colossi and giants

**humanoid_divine** (18): Tall divine or angelic figure with its OWN skeleton (longer limbs, extra wing/halo/robe chains); not the player humanoid.

Skeleton template:
- `root>hips>spine_01..03>chest>neck_01..02>head>jaw, eyelid_L/R, brow_L/R, lip helpers`
- `chest>clavicle_L/R>upperarm>forearm>hand>finger_1..4 (3)+thumb (3)`
- `hips>thigh_L/R>shin>foot>toe`
- `chest>wing_L/R (feathered: humerus>ulna>hand>primary_group_1..3, secondary_1..2) optional`
- `hips>robe/hem chains (4 x 5); head>hair_01..08 (4)`
- `sockets: halo, weapon_R, aura`

Creatures: Seraphiel the Fallen Archon (`realm_seraphiel`), The Guardian of the Last Horizon (`dv_horizon_guardian`), The Crownless King (`dv_crownless_king`), The Null King (`dv_null_king`), The Thunder That Answers (`dvg_guard_vaelthor`), Anelse (stone angel) (`g_anelse`), Anelse, Angel of the Last Light (`g_anelse2`), Harishmal (`harishmal`), Lefisha, The First Light (`dvg_lefisha`), Vaelthor, The Storm Sovereign (`dvg_vaelthor`), Nymara, The Eternal Tide (`dvg_nymara`), Othryx, The Keeper of Souls (`dvg_othryx`), Aurelith, The Weaver of Time (`dvg_aurelith`), Dravok, The God of War (`dvg_dravok`), Sylvaris, The Infinite Scholar (`dvg_sylvaris`), Gorath, The World Foundation (`dvg_gorath`), Elyndra, The Dreaming Goddess (`dvg_elyndra`), Xaltherion, The Chaos Sovereign (`dvg_xaltherion`)

**colossal_biped** (5): World-scale walking giant or boss statue. Few big bones, slow inertia, rubble and ruin sockets on the body.

Skeleton template:
- `root>hips>spine_01..03>chest>neck>head>jaw`
- `chest>shoulder_L/R>upperarm>forearm>hand>finger_1..4 (2 each)`
- `hips>thigh_L/R>shin>foot`
- `body>ruin/moss/rubble sockets (shed FX)`
- `head>eye_glow sockets`

Creatures: The Ninth of the Vast (`orq_ninth`), The First Guardian (`dv_first_guardian`), The Colossus (10 stages) (`colossus`), The Wanderers (Orm, Hesk, Vael) (`g_walker`), Strider (`orq_strider`)

**colossal_static** (6): Giant that does not walk (half-buried king, giant face, sword, ribcage). Only local bones for eyes, lids, jaw, chains and FX.

Skeleton template:
- `root`
- `root>local bones as needed: eyelid_L/R, brow, jaw, chain_01..06 (8 bones each), crack/glow sockets`

Creatures: Vaseshamel, the Chained King (`g_king`), The Bones of Kaul-Vorath (`g_ribs`), Oathcleaver (`g_sword`), Ommorak, the Watcher in the Hill (`g_face`), The Rift-Eye (`g_rifteye`), The Sleeper Below (`g_sleeper`)

**prop_target** (1): Non-living target (training dummy). One root, a wobble spring and a hit-flex spine.

Skeleton template:
- `root>post>body_01>body_02>head`
- `body_01>arm_L/R (1 bone, rigid)`
- `spring: post wobble`

Creatures: Training Dummy (`dummy`)

### Why this order

The owner's batch order is monsters, then bosses, then dragons, then animals. Inside Batch 4 the work is ordered by **rig reuse**: each step builds and tests a template that later steps use again.
1. Wisps prove the pipeline (rig, shader and LOD in Godot) at almost no modelling cost and deliver 19 entries, including the 10 new colours.
2. The quadruped templates are needed by animals, mounts, pets, the wolf monster, the bear-based Stoneback and the hoof logic of the minotaur.
3. The avian wing (feather groups) is reused by the pegasus, griffin, moonwing, aetherwing, roc, seraph and angel wings.
4. The biped templates cover most common monsters, all dungeon bosses and most titans. Each boss gets a unique mesh and its own extra bones and clips on top of its template.
5 and 6. Bugs, serpents, fish, octopus and slimes complete the monster list.
7. Dragons come after the wing, quadruped and serpent pieces are proven. Build the `winged_dragon` template first, then the 12 Wyrmreach breeds as separate proportion and skull/horn/wing/tail sets on that template (each breed has its own rest pose and walk cycle), then the 4 god dragons, then the wyvern, drake and hydra templates and the mount versions.
8. Gods, colossi and giants are mostly unique set pieces with few bones. Build them last, with the cinematics.

Send pictures to the owner after each numbered step.

## Dragon breeds at a glance

| id | Name | Skull | Horns | Wings | Tail | Proportions | Gait |
|---|---|---|---|---|---|---|---|
| `boss_cinderwing` | Cinderwing the Dragon | Long crocodilian skull, heavy cheek plates, burn-scarred snout | Two black back-swept horns, a row of short brow spikes | Huge bat-type wings, left wing ragged with healed tears | Long, ends in a spiked mace | Classic great dragon, deep chest, medium neck | Heavy four-legged prowl, wings folded as forelegs' shields |
| `lair_ignathrax` | Ignathrax the Elder Dragon | Massive, blunt, armoured with layered plates; jaw beard of long spines | Crown of 6 horns grown together | Very broad, holed and frayed membranes | Thick, ends in a flat blade | Heavier and longer than Cinderwing, low-slung belly | Slow, deliberate; drags the tail; ground shakes per step |
| `t_frostdragon` | Glacivar the Frost Wyrm | Long wedge skull, icicle teeth, frozen beard | Crown of ice-crystal horns | Wide, membranes like cracked ice sheets | Long, ends in an ice blade | Long neck and tail, lean body | Gliding stalk; claws leave frost |
| `dragon` | Dragon (generic monster body) | see resolved form | see resolved form | see resolved form | see resolved form | see resolved form | flyer: circles you in the air |
| `dr_great` | Great Dragon | Long wedge skull, heavy jaw muscles, nostril ridges, rows of cheek scutes | Two long swept-back horns + short brow horns | Broad bat-type wings, 4 fingers, wingspan about 2.5x body length | Long, tapering, tail_01..14 with spike socket | Deep chest, strong shoulders, medium neck (8 bones), body length ~3x height | Quadruped prowl: diagonal pairs like a big cat but heavier; wings folded, wrist claws off the ground |
| `dr_wyvern` | Wyvern | Narrow, beaked-looking snout, light skull, crest at back of head | Two short curved horns pointing backward, small cheek spikes | Very large, the main limbs; walks on folded wing-wrists | Long whip with a barbed stinger | Slim body, long hind legs, short torso, long neck (7) | Stalks upright on hind legs, wrist-knuckles touch down when moving fast (bat-like) |
| `dr_drake` | Drake | Broad flat skull, crocodile jaw, small eyes under heavy brow | Short thick horns plus a fan frill of 8 spines with membrane | None | Thick, muscular, 10 bones, club-like end | Long low body, short sprawling legs, short neck (5) | Sprawling lizard walk with a side-to-side spine wave, belly drags on slopes |
| `dr_hydra` | Hydra (3 heads) | Three serpentine skulls, each slightly different (one scarred, one younger) | Small back horns per head, frills behind jaws | None | Thick, 10 bones | Barrel body, four sturdy legs, three long necks (7 each) | Heavy quadruped plod; heads sway out of sync |
| `dr_hydra5` | Hydra (5 heads) | Five serpentine skulls, big centre head | Centre head has a crown of horns | None | Thick, 10 bones | Larger barrel body, five necks | Slower plod, necks counterbalance |
| `w_fire` | Ember Dragon | Aggressive wedge skull, deep jaw, ember glow between teeth | Back-swept horns (hs: back) plus a spike crest down the neck | Standard bat wings, orange-lit membranes with soot edges | Spiked tail tip (3 spikes) | Classic great dragon, lean and athletic | Quick predatory prowl, head low, smoke from nostrils every few steps |
| `w_ice` | Rime Dragon | Narrow elegant skull, icicle fangs, frost beard | Crown of ice horns (hs: crown) and crystal crest | Translucent pale membranes with frost veins | Tail ends in an ice blade | Slender, long-limbed | Careful high-stepping walk, leaves frost footprints |
| `w_storm` | Storm Dragon | Sharp angular skull, crackling jaw | Spear-like straight horns (hs: spear) | Oversized wings (ws 1.25) with ragged finned trailing edge | Finned tail | Light body, big wings | Restless twitchy walk, wings half-open, sparks on footfalls |
| `w_earth` | Earth Dragon | Blunt heavy skull (blunt 1.1), beak-like armoured snout | Ram horns curling (hs: ram, x1.3) | Small wings (ws 0.55): flies poorly, short hops and glides | Club tail | Bulky (bk 1.25), thick tall back plates (crestH 1.8) | Lumbering, plants every foot; ground cracks; nearly flightless |
| `w_venom` | Venom Dragon | Snake-like skull, hinged fangs dripping acid | Back horns plus neck frill | Standard wings with purple membranes | Spiked tail | Sinuous, medium build | Low slinking crawl, head weaving like a cobra |
| `w_shadow` | Shadow Dragon | Long narrow snout (sn 1.15), hollow cheeks | Back horns, fin crest | Ragged, holed wings | Blade tail | Long thin neck (nk 1.3, neckR 0.85), gaunt | Silent glide-walk, low to the ground, fades into shadow |
| `w_tide` | Tide Dragon | Eel-like skull, long whiskers, gill slits | Branching antler horns (hs: antler) | Fin-like wings, can swim with them | Fin tail like a fish | Long neck (nk 1.25), sinuous | Undulating water-serpent walk; swims as well as flies |
| `w_wind` | Wind Dragon | Small light skull, long whiskers | Crown horns, slim | Huge wings (ws 1.45), long fingers | Fin tail | Very light body (bk 0.8), long neck (nk 1.15) | Barely touches the ground; hops into flight; wings always moving |
| `w_crystal` | Crystal Dragon | Faceted geometric skull | Crown of crystal horns | Membranes like stained glass | Crystal blade tail | Standard build, crystals on back | Graceful, measured walk; crystals chime |
| `w_magma` | Magma Dragon | Massive blunt skull (blunt 1.25), magma drool | Ram horns of obsidian | Short heavy wings (ws 0.8) | Club tail with molten core | Bulky (bk 1.25), heavy plates | Slow heavy crawl, leaves burning footprints |
| `w_bone` | Bone Dragon | Bare skull with dried skin strips, teal eye fire | Ram horns, cracked | Ragged wings, bone fingers with torn skin | Spike tail of vertebrae | Gaunt, thin neck (neckR 0.8), ribs visible | Jerky undead crawl, bones clack; part-detach on hit |
| `w_sun` | Sun Dragon | Noble, straight-profile skull | Radiant crown of horns | Large (ws 1.15), gold-lit membranes | Blade tail | Regal, upright neck | Proud upright walk, head high, glow pulses with breath |
| `w_god_space` | Astraveth, the Space Dragon | Long serene skull, star-lit eyes | Antler horns of starlight (hs: antler) | Immense wings (ws 1.6) showing a starfield | Fin tail trailing stardust | Long neck (nk 1.35), elegant | Slow drifting walk, hovers slightly |
| `w_god_time` | Chronavar, the Time Dragon | Wise long skull, whiskers | Ram horns with clock-ring grooves | Large wings (ws 1.3) | Blade tail | Long neck (nk 1.2), plated back | Measured, ticking stride; afterimages |
| `w_god_wealth` | Aurumvex, the Wealth Dragon | Heavy broad skull, gem teeth | Crown horns, gold | Wings ws 1.2 | Club tail studded with gems | Bulky (bk 1.35), greedy belly | Waddling heavy walk, coins fall off |
| `w_god_ruler` | Regnathar, the Ruler Dragon | Commanding skull, tall brow | Huge crown of horns (hornR 1.6) | Wings ws 1.35 | Spike tail | Tall crest (crestH 1.4), frill | Upright regal stride |
| `mount_dragon` | Ember Dragon (mount) | Like the Ember Dragon but shorter snout | Back horns, saddle-friendly spikes removed on the back | Bat wings | Spike tail | Compact, strong back for a rider | Rideable prowl and gallop, takeoff from a run |
| `mount_drake` | Frost Drake (mount) | Flat frosted skull | Short horns + ice frill | None | Thick tail | Low long body | Fast sprawling run, slides on ice |

Every dragon gets the full set: breathing, blinking, roaring, sleeping and waking, takeoff and landing, flapping and gliding flight, hover, dive, breath on the ground and in the air, bite, claw, tail and wing attacks, injury limp, and death on the ground and in the air. This is the inventory's 'Animations' row for all dragons.

## Ambiguities and decisions in the old data

1. **Bosses have no body ids in the old game.** `BOSSES`, lair bosses, realm bosses, Orrin's Silence bosses and divine-realm bosses exist only as a name plus a borrowed body (for example Gorrak = `orc`). They were given new ids (`boss_*`, `lair_*`, `realm_*`, `orq_*`, `dv_*`, `dvg_guard_*`, `harishmal`, `colossus`) with `new_id: true`, and `old_refs` points to where each came from.
2. **Id collisions.** The mounts `wolf`, `dragon` and `drake` collide with monster ids, so they are `mount_wolf`, `mount_dragon` and `mount_drake` (`old_id` keeps the original). The animal `horse` (MKIND) and the mount `horse` are the same creature, so they are merged into one entry. Pets became `pet_wolf`, `pet_bat` and `pet_wisp`. The giant ids `eye` and `sleeper` (GIANTS) have no body and collide with the monster `eye`, so they are `g_rifteye` and `g_sleeper`. The Eleven gods are `dvg_<id>`.
3. **AQK and MKIND share ids** (`shark`, `piranha`, `eel`, `jelly`, `crab`, `serpent`, `kraken`), so they are merged. The AQK `base` field (spider, imp, wisp...) only picked the old 2D sprite and was ignored.
4. **`eye` and `gazer`**: BODY's `eye` is named "Gazer", and MKIND also has a separate `gazer` key. `gazer` is treated as a larger Elder Gazer. Please confirm.
5. **`ogre`** is in MKIND (wart family) but has no BODY, KIT or AI entry, so its behaviour (brute) is a guess.
6. **`t_fireel` (Ignaroth the Living Flame)**: the id reads "fire eel", but the old body is a horned flame giant (demon). It was designed as a flame giant. A fire serpent is the other option.
7. **Titan bodies were borrowed sculpts** (Vespera used the dragon body, Rhinoclaw the minotaur, Medusa the lich, the Overseer the eye). Each now has its true anatomy (hornet, rhinoceros beetle, naga, hover construct), because every creature gets its own skeleton.
8. **The Ember Dragon mount** has bat wings but `ab:'fire'`, not `'fly'`, in RSP. As data it is a non-flying mount, so no flight clips are listed. The owner should decide whether it flies.
9. **The `dragon` MKIND key is an alias.** At spawn the game picks a form and palette by element (`FDDRK`: none→wyvern_crimson, fire→great_crimson, frost→great_frost, poison→wyvern_forest, shock→wyvern_gold, void→great_obsidian, holy→great_gold). `t_frostdragon` uses `dr_great_frost`, and Cinderwing uses `dr_great_crimson`. Glacivar, Cinderwing and Ignathrax still get their own unique models.
10. **Chasm Leviathan**: the inventory lists it as a water monster, but the code places it in the chasms of the Shattered Plains with a boss flag (hp 8000). It is kept as a world boss with a many-legged anatomy.
11. **Wisp colours overlap.** The old elemental wisps (Ember, Rime, Bog, Storm, Umbral, Radiant, Elder) plus the pet wisp are close to several of the 10 new colours (Fire/Ember, Frost/Rime, Void/Umbral, Divine and Sun/Radiant, Nature and Corruption/Bog). All 19 are kept as separate looks. The owner may want to merge some.
12. **Common monsters have 8 elemental versions** (and the inventory mentions an "alpha"). These are treated as material and FX variants on one rig, not separate models.
13. **Domain foes** (30 names such as Bloom Warden, Petal Wisp, Slag Giant, Voidcrawler) reuse common bodies in the old code and have no entries of their own. They could become named variants later. **Voidbringers** (Shattered Plains) have no body; they are probably people for Batch 3.
14. **Orrin's Silence creatures** (Striders, Skywhales, Stonebacks, Burrowers) were built from primitives with no ids, so they are `orq_*`. The Stoneback uses the ursine template with pillar legs; a separate tortoise-like template would be cleaner.
15. **Not really creatures** but kept because they are MKIND or giant ids: `dummy` (training target), `g_sword` (Oathcleaver), `g_ribs`, `cocoon`. They are static or near-static, with FX sockets only.
16. **The Eleven gods** are filed under Bosses and titans in the inventory but are statues or NPC forms. They are included as group `god` (statue + divine form).
17. **Lair "Goblin Warcamp king"** and **Harishmal** have no body ids. Their designs are new.
18. **Heights are estimates.** The old sizes are sprite scale factors (`s`), not metres. Titans are about 3.4-6.8x, Wyrmreach ages 1.6/2.5/3.6x, and giants are given approximate world scale.
19. **"The Tyrant"** is a BIG body (`tyrant`) and is listed as a dungeon/lair boss in the inventory, so it is grouped as a boss.

## Files

- `data/creatures.json`: `meta` (style, rules, counts), `families` (templates with the ids that use them) and `creatures` (per id: name, group, anatomy_family, height_m, element, design_brief, dragon_design for dragons, skeleton, animations, behaviour_tags, variants, old_refs, notes).
- This plan: `docs/Batch4_plan.md`.
