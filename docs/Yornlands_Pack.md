# Yornlands pack: mounts, Great Beasts, cocoons, kingdoms, soldiers, Anelse blades, banners

Everything is made from scratch (no outside models). Godot 4.x Forward+.

## 1. Mounts
Files: `assets/models/creatures/mount_horse` (riding horse), `mount_courser` (white Saelith), `mount_warhorse` (barded Varrowmark), `mount_duskmane` (glowing mane, horns).
- Clips: idle, walk, trot, canter, gallop, rear, paw, plus the old horse set (turns, jumps, hit, death, mount_on/off).
- Rider pivot: every mount has the bones `socket_rider` and `socket_saddle`; attach with BoneAttachment3D. The gait clips move these bones, so the rider follows without hand-tuned offsets.
- `MountHorse.make("bay", true, false, "mount_courser")` loads a Yornlands mount (4th argument: mount_horse, mount_courser, mount_warhorse, mount_duskmane). The painted texture is kept for coat "bay" (the default); any other coat tints it. Tack and barding fit only mount_horse; the warhorse has its barding modelled on.

## 2. Great Beasts (6–10 m)
Ids in `data/creatures.json`: gb_thornmaw, gb_glasswing, gb_hollow_matriarch, gb_riftcaller, gb_ashen_strider, gb_duskmane.
- Clips: idle, walk, attack_1..4, roar, death. gb_duskmane also has `subdued` and `kneel` (for the taming beat).
- Load like any monster: `Monster.make("gb_thornmaw")`. Glasswing, Matriarch, Riftcaller and Strider have an emission map; it is wired in the glb.

## 3. Cocoons
`assets/models/yorn/cocoon_stage1..5.glb` and `yornheart.glb`. Glow strength rises each stage.
The five are one cocoon cracking open: same foot, same plates, same origin. They share their stone textures (`cocoon_shell_*`, `cocoon_core_*`), which the .glb files name instead of carrying them, so keep the pictures beside them; only the light (`cocoon_stage<k>_*_emission`) is each stage's own.
3.3 m high (stage 5, its top gone, 2.1 m), the chest toward -Z. The empty node `core` is the middle of the heart: the place for a light.
Hatch burst: swap stage 5 for a GPUParticles3D burst plus the creature; scale `emission_energy_multiplier` from 2.5 to 8 over 0.6 s first.

## 4. Kingdom kits (capitals and outposts)
Models: `assets/models/yorn/kit/<piece>_<state>.glb`, state = intact / damaged / burned. 2 m grid, every piece under 2k triangles.

| Varrowmark (black basalt, iron, red cloth) | Saelith (pale riverstone, plaster, reed thatch, blue cloth) |
|---|---|
| varrow_wall, varrow_wall_corner, varrow_gate | saelith_palisade, saelith_palisade_corner, saelith_gate |
| varrow_tower, varrow_barracks | saelith_watchtower, saelith_stables |
| varrow_house (stepped stone + timber upper) | saelith_stilt_house, saelith_dome_house |
| varrow_forge_palace | saelith_river_palace |
| varrow_chain_bridge, varrow_farm_plot | saelith_reed_farm |

Textures (shared trim sheets, seamless 1024, plus `_burned` versions): `assets/textures/yorn/kit/<name>/albedo, normal, roughness, ao, potato_512`.
Names: varrow_basalt, varrow_basalt_floor, varrow_iron, varrow_timber, varrow_slate, varrow_cloth, saelith_riverstone, saelith_plaster, saelith_thatch, saelith_timber, saelith_dome, saelith_cloth.
Each mesh surface's material is named after its texture, so the loader finds the texture by name.

Code: `scripts/yorn/yorn_kingdoms.gd` (class YornKingdoms). One MultiMesh per piece and state.
```gdscript
var k := YornKingdoms.new(); add_child(k)
k.build_layout(YornKingdoms.capital_varrowmark(Vector3(0, 0, 0)))
k.build_layout(YornKingdoms.capital_saelith(Vector3(600, 0, 0), 0.2))   # 20% of pieces damaged or burned
for p in [Vector3(300, 0, 200)]: k.build_layout(YornKingdoms.outpost(p, "abandoned"))   # varrow, saelith, abandoned, damaged
```
- Quality: set `YornKingdoms.tier` to "low", "medium" or "high" before building (low = 512 albedo only; high adds AO).
- LOD: leave "Generate LODs" on in the glb import settings (Godot's default). MultiMesh uses the mesh LODs automatically. Visibility range ends at 400 m (220 m on low).
- Height: layouts are flat at y = 0 of the centre. On rough ground, raycast each piece in your own layout pass before `place()`.

## 5. Soldiers
24 looks in `data/looks.json` (kind "soldier", 6 each, men and women): varrow_shieldman_1..6, varrow_hammer_1..6, saelith_lancer_1..6, saelith_bowman_1..6.
Kingdom armour items in `data/armour_items.json`: varrow_plate, varrow_greathelm, varrow_kettle, varrow_tassets, varrow_sabatons, varrow_tower (shield); saelith_scale, saelith_helm, saelith_coif, saelith_chausses, saelith_boots, saelith_leather, saelith_kite (shield).
```gdscript
var s := YornSoldiers.spawn($People, "varrow_hammer")   # armour shows on the body, weapon in hand.R
```
Weapons are built by WeaponBuilder from the look's `weapon` recipe (sword, warhammer, spear, bow). Lancers have `"mounted": true`.

## 6. Anelse blades
82 blades: `assets/models/items/anelse/<id>.glb`, icons `assets/icons/anelse/<id>_256.png` and `<id>.png` (128).
Handoff name → catalogue state: Fallen = dead, Waking = living, Feather Blades = honor, The Last Light = one.
Note: the catalogue has 17 honor (Feather) blades, not 12. All 17 are made; pick 12 if the story needs exactly twelve.

## 7. Banners
`assets/textures/yorn/banners/<kingdom>/<clean|worn>/albedo.png (RGBA cut-out), normal.png, roughness.png`.
Use on a quad with `foliage_wind.gdshader` (scripts/nature) for cloth sway, alpha scissor 0.5.
