# Batch 1: Quality settings (Low, Medium, High)

## What it does

| | Low | Medium | High |
|---|---|---|---|
| Goal | Frame rate first | Full detail near you, simpler far away | Maximum quality |
| Render scale | 75 % | 100 % | 100 % |
| Anti-aliasing | FXAA | TAA | MSAA 4x |
| SSAO / SSIL | off / off | on / off | on / on |
| SDFGI (global light) | off | off | on |
| Glow, volumetric fog | off | glow | both |
| Shadows | 1024, hard, 40 m | 2048, soft, 80 m | 4096, soft high, 150 m |
| Mesh LOD threshold | 4 (simplifies hard) | 1 (Godot default) | 0.5 (keeps detail longer) |
| View distance | 150 m | 400 m | 1200 m |
| Textures | `low/` 256 px, shading painted in | `medium/` 1024 px + normal + ORM | `high/` 2048 px + normal + ORM |
| Plants, particles | 35 % | 70 % | 100 % |
| Far animation | every 2nd/4th/8th frame past 10/22/40 m | past 18/36/64 m | every frame |

If the game stays under 20 fps for 4 seconds it steps down one setting (High > Medium > Low) and says so, like the
old game did.

## Files

- `scripts/quality/quality.gd`: the settings themselves. **Autoload** it as `Quality`.
- `scripts/quality/quality_menu.gd`: attach to an `OptionButton` in your Settings menu.
- `scripts/quality/distance_anim_lod.gd`: add to every creature, person and animal scene.
- `scripts/quality/texture_set.gd`: `TextureSet.material(path)` builds a material from a texture folder at the
  current quality.

## How to put it in

1. Copy `scripts/quality/` into the project.
2. Project > Project Settings > Globals > Autoload: add `quality.gd`, name it `Quality`.
3. In the main scene, after the camera and WorldEnvironment exist:
   ```gdscript
   func _ready():
       Quality.register_environment($WorldEnvironment.environment)
       Quality.register_camera($Player/Camera3D)
   ```
4. Settings menu: add an `OptionButton`, attach `quality_menu.gd`.
5. For each creature scene (people, monsters, animals): add a `VisibleOnScreenNotifier3D` and a plain `Node` with
   `distance_anim_lod.gd`; set its `mixer` (AnimationPlayer or AnimationTree), `body` (the root) and `on_screen`.
6. Medium's "simpler far away" for models comes from Godot itself: when importing every `.glb`, keep
   **Meshes > Generate LODs** on (the default). For big props add a **visibility range** (GeometryInstance3D >
   Visibility Range End) so they disappear past the view distance; scale those ranges by `Quality.p("view_distance")`.
7. Plants and particles: multiply counts by `Quality.p("foliage_density")` and `Quality.p("particle_amount")` when
   spawning; listen to `Quality.changed` to rebuild.
8. Textures: for any material built from this pack use
   `TextureSet.material("res://assets/textures/world/town_stone")`, and on `Quality.changed` call
   `TextureSet.clear_cache()` and re-assign materials.

## Things the old game did that you may want to keep

- Saved settings from the old game had four levels; there is nothing to migrate in Godot, first run guesses
  Low on small screens and phones, Medium otherwise.
- Monsters are full 3D on every setting (no flat pictures on Low).

The scripts follow the Godot 4.4 API but have not been run inside Godot here (auto mode blocked downloading
Godot to test them); open them in the editor once and fix any warning it reports.
