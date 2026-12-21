class_name Art
extends RefCounted
## The original game's own art, brought over from its art files (blender.js, hand.js, chars.js, icons.js,
## nature.js, sky.js, fx.js, deco.js, ui.js) by tools/extract_art.py into res://art:
##   surfaces/  20 Blender-baked surfaces: colour (baked light folded in), normal and roughness maps
##   weapons/   34 weapon models and their 3×2 material atlas
##   chars/     19 cloth, leather, metal, hide and scale tiles for people (R height, G roughness, B shade)
##   icons/     265 weapon icons, 18 material shapes, 49 gear renders with masks
##   nature/ sky/ fx/ deco/ ui/   bark, cactus, crystal, water, clouds, moon, flames, smoke, banners, menu art
## On Low and Medium quality the surfaces drop their normal and roughness maps, as in the original.

static var _tex := {}
static var _mats := {}
static var _wmesh := {}
static var _icons := {}
static var _wno := {}


static func tex(path: String) -> Texture2D:
	if not _tex.has(path) and path.begins_with("surfaces/d"):   # your own art for the Depths (Part 52)
		var u = YourArt.surface(path)
		if u is Texture2D: _tex[path] = u
		elif u is bool: _tex[path] = null
	if not _tex.has(path):
		var p := "res://art/%s.webp" % path
		_tex[path] = load(p) if ResourceLoader.exists(p) else null
	return _tex[path]


static func hi() -> bool:
	return str(Settings.val("quality")) in ["full", "high"]


## The dark-fantasy texture pack (assets/textures/<group>/<set>/{high,medium,low}, see docs/Batch2_World.md):
## which pack set replaces each of the old Blender surfaces. Surfaces not listed (leaf, window, tuft) have no
## tiling replacement in the pack and keep their old art (the wild's trees and grass use the pack's nature
## models and leaf atlases instead, scripts/world_art.gd; ladders are the pack's old_timber, its grimLadder). Castle walls use town_stone (grey weathered
## blocks): the pack's castle_stone is red brick, unlike its own notes. Houses use timber_plaster (beams painted in,
## like the old plaster art).
const PBR := {"castle": "world/town_stone", "cfloor": "world/castle_floor", "dceil": "world/dungeon_ceiling",
	"dfloor": "world/dungeon_floor", "dwall": "world/dungeon_wall", "plaza": "world/plaza", "wood": "world/planks",
	"door": "world/dark_planks", "plaster": "world/timber_plaster", "roof": "world/clay_roof", "slate": "world/slate_roof",
	"violet": "world/violet_slate", "ground": "world/grass_ground", "lawn": "world/grass_ground",
	"lawnd": "world/grass_ground", "rock": "world/cliff_rock", "trim": "world/rusted_iron", "nature/bark": "nature/bark_oak",
	"ladder": "world/old_timber"}
## Surfaces drawn over each land's vertex colours (surface_vc) expect a near-white texture, so the land's colour
## shows true. The pack's sets are darker and coloured: these multipliers bring each one back to the old
## texture's average brightness, per channel (worked out from the textures' averages).
const VC_BALANCE := {"lawnd": Color(1.83, 1.92, 2.32), "rock": Color(1.87, 2.54, 3.28), "castle": Color(0.64, 0.67, 0.74),
	"nature/bark": Color(1.78, 1.88, 2.14)}
## your own Depths pictures (Part 52) still win over the pack
const YOURS := {"dwall": "tex:wall", "dfloor": "tex:floor", "dceil": "tex:ceil"}

static var _sets := {}


## which of the pack's three texture sizes the quality setting uses: Low → low (256 px, light painted in),
## Medium and High → medium (1024 px), Ultra → high (2048 px)
static func tier() -> String:
	var q := str(Settings.val("quality"))
	return "low" if q == "potato" else ("high" if q == "high" else "medium")


## a pack set's set.json (uv_metres, triplanar, alpha_scissor, low_roughness), or {} if the set isn't there
static func set_info(set_path: String) -> Dictionary:
	if not _sets.has(set_path):
		var f := FileAccess.open("res://assets/textures/%s/set.json" % set_path, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_sets[set_path] = d if d is Dictionary else {}
	return _sets[set_path]


static func _pack_tex(set_path: String, t: String, name: String) -> Texture2D:
	var p := "res://assets/textures/%s/%s/%s.%s" % [set_path, t, name, "png" if t == "low" else "webp"]
	return load(p) if ResourceLoader.exists(p) else null


## a material from one of the pack's sets at the current quality: albedo, and above Low a normal map and the
## ORM map (R ambient occlusion, G roughness, B metallic). One copy of the texture covers uv_metres metres.
## Returns null when the set is missing, so the caller can fall back to the old art.
static func pack_material(set_path: String, tint := Color.WHITE, triplanar := true, world := true) -> StandardMaterial3D:
	var I := set_info(set_path)
	var t := tier()
	var alb := _pack_tex(set_path, t, "albedo")
	if I.is_empty() or alb == null: return null
	var m := StandardMaterial3D.new()
	m.albedo_texture = alb; m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var orm := _pack_tex(set_path, t, "orm") if t != "low" else null
	var nrm := _pack_tex(set_path, t, "normal") if t != "low" else null
	if nrm != null:
		m.normal_enabled = true; m.normal_texture = nrm; m.normal_scale = 1.0
	if orm != null:
		m.ao_enabled = true; m.ao_texture = orm; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = 1.0; m.roughness_texture = orm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0; m.metallic_texture = orm; m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	else:
		m.roughness = float(I.get("low_roughness", 0.9)); m.metallic = 0.0   # Low: shading is painted into the albedo
	var em := _pack_tex(set_path, t, "emission")
	if em != null:
		m.emission_enabled = true; m.emission_texture = em; m.emission = Color.WHITE; m.emission_energy_multiplier = 1.2
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # add (the default) would light the whole surface white
	if bool(I.get("alpha_scissor", false)):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var s: float = 1.0 / maxf(0.1, float(I.get("uv_metres", 2.0)))
	if triplanar:
		m.uv1_triplanar = true; m.uv1_world_triplanar = world; m.uv1_scale = Vector3(s, s, s)
		m.uv1_triplanar_sharpness = 4.0
	else:
		m.uv1_scale = Vector3(s, s, 1.0)
	return m


## a repeating surface: key is one of the 20 (castle, dwall, dfloor, dceil, cfloor, plaza, wood, door,
## plaster, roof, slate, violet, ground, rock, trim, leaf, lawn, window, ladder, tuft). scale = repeats per metre.
## Keys in PBR use the texture pack (at its own real-world tile size, so scale is not used); the rest use the
## original Blender-baked art.
static func surface(key: String, tint := Color.WHITE, scale := 0.5, triplanar := true) -> StandardMaterial3D:
	var k := "%s|%s|%.3f|%s|%s|%s" % [key, tint.to_html(), scale, triplanar, hi(), tier()]
	if _mats.has(k): return _mats[k]
	if PBR.has(key) and not (YOURS.has(key) and YourArt.has(YOURS[key])):
		var pm := pack_material(PBR[key], tint, triplanar)
		if pm != null:
			if key == "nature/bark": pm.albedo_color = tint * VC_BALANCE[key]   # trunks are tinted brown over grey bark
			_mats[k] = pm; return pm
	var m := StandardMaterial3D.new()
	var base := key if "/" in key else "surfaces/" + key     # "nature/bark" and the like work too
	var c := tex("%s_c" % base)
	if c == null:
		m.albedo_color = tint; _mats[k] = m; return m
	m.albedo_texture = c; m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if hi():
		m.normal_enabled = true; m.normal_texture = tex("%s_n" % base); m.normal_scale = 1.0
		var rt := tex("%s_r" % base)
		if rt != null:
			m.roughness_texture = rt; m.roughness = 1.0; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		else: m.roughness = 0.85
	else:
		m.roughness = 0.9
	if key in ["ladder", "tuft"]:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gl := tex("%s_g" % base)
	if gl != null:
		m.emission_enabled = true; m.emission_texture = gl; m.emission = Color("#ffc070"); m.emission_energy_multiplier = 1.2
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	if triplanar:
		m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3(scale, scale, scale)
		m.uv1_triplanar_sharpness = 4.0
	else:
		m.uv1_scale = Vector3(scale, scale, 1.0)
	_mats[k] = m
	return m


## a surface multiplied over vertex colours (the wild's ground, rocks and trees keep their land's colours)
static func surface_vc(key: String, scale := 0.25, strength := 1.0) -> StandardMaterial3D:
	var k := "vc|%s|%.3f|%.2f|%s|%s" % [key, scale, strength, hi(), tier()]
	if _mats.has(k): return _mats[k]
	var m: StandardMaterial3D = surface(key, Color.WHITE, scale).duplicate()
	m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = false   # the wild's colours are already linear
	m.albedo_color = Color(strength, strength, strength)
	if PBR.has(key) and VC_BALANCE.has(key) and m.albedo_texture != null and m.albedo_texture.resource_path.begins_with("res://assets/"):
		m.albedo_color = VC_BALANCE[key] * strength   # the land's colour comes from the vertices: keep the pack texture neutral
	_mats[k] = m
	return m


# ---------------------------------------------------------------- people's cloth, leather and metal

## per surface: tile size, bump, how much the tile sets roughness and shade, metal (the JS SURF table)
const SURF := {"skin": [0.035, 0.5, 0.6, 0.85, 0.0], "hair": [0.1, 1.6, 0.7, 0.85, 0.0], "linen": [0.05, 1.1, 0.75, 0.85, 0.0],
	"wool": [0.08, 1.4, 0.75, 0.85, 0.0], "twill": [0.05, 1.0, 0.75, 0.85, 0.0], "burlap": [0.09, 1.6, 0.75, 0.85, 0.0],
	"gamb": [0.24, 2.4, 0.75, 0.85, 0.0], "leather": [0.12, 1.2, 0.8, 0.85, 0.0], "dleather": [0.12, 1.3, 0.8, 0.85, 0.0],
	"mail": [0.07, 1.6, 0.6, 0.7, 0.6], "rmail": [0.07, 1.6, 0.9, 0.55, 0.55], "plate": [0.3, 0.7, 0.9, 0.85, 0.9],
	"rplate": [0.3, 0.9, 0.9, 0.85, 0.6], "gplate": [0.3, 0.7, 0.9, 0.85, 0.95], "fur": [0.14, 2.2, 0.75, 0.85, 0.0],
	"bone": [0.1, 0.9, 0.75, 0.85, 0.0], "hide": [0.22, 1.6, 0.7, 0.85, 0.0], "scales": [0.16, 1.8, 0.8, 0.85, 0.0],
	"chitin": [0.25, 0.8, 0.9, 0.85, 0.0], "wart": [0.12, 1.6, 0.7, 0.85, 0.0], "slime": [0.15, 1.0, 0.5, 0.6, 0.0],
	"stone": [0.25, 1.2, 0.8, 0.85, 0.0], "feather": [0.1, 1.2, 0.75, 0.85, 0.0], "bark": [0.2, 1.8, 0.8, 0.85, 0.0],
	"sinew": [0.12, 1.6, 0.7, 0.85, 0.0]}

static var _surf_shader: Shader

## which texture-pack set replaces each cloth, leather and metal tile (grey sets, tinted by the outfit's colour).
## Wool and gambeson use the plain linen weave for now: the pack's wool is a black-and-white houndstooth check.
## Armour plate uses the pack's hammered iron.
const CLOTH_PBR := {"skin": "people/skin", "hair": "people/hair", "linen": "people/linen", "twill": "people/linen",
	"wool": "people/linen", "gamb": "people/linen", "plate": "world/iron", "gplate": "world/gold", "rplate": "world/rusted_iron",
	"burlap": "people/burlap", "leather": "people/leather",
	"dleather": "people/leather", "mail": "people/chainmail", "rmail": "people/chainmail", "fur": "people/fur",
	"bone": "people/bone", "scales": "people/scales", "hide": "creatures/hide", "bark": "nature/bark_oak"}

static func cloth(surf: String, c: Color) -> Material:
	var k := "cloth|%s|%s|%s|%s" % [surf, c.to_html(), hi(), tier()]
	if _mats.has(k): return _mats[k]
	if CLOTH_PBR.has(surf):
		# mapped in the body's own space, so the cloth moves with the person
		var pm := pack_material(CLOTH_PBR[surf], c, true, false)
		if pm != null:
			_mats[k] = pm; return pm
	var t := tex("chars/" + surf)
	if not hi() or t == null or not SURF.has(surf):
		var sm := StandardMaterial3D.new(); sm.albedo_color = c; sm.roughness = 0.85
		if SURF.has(surf) and SURF[surf][4] > 0.0: sm.metallic = SURF[surf][4] * 0.7; sm.roughness = 0.45
		_mats[k] = sm; return sm
	if _surf_shader == null: _surf_shader = load("res://scripts/surf.gdshader")
	var S: Array = SURF[surf]
	var m := ShaderMaterial.new(); m.shader = _surf_shader
	m.set_shader_parameter("tile", t); m.set_shader_parameter("base", c)
	m.set_shader_parameter("tile_size", S[0]); m.set_shader_parameter("bump", S[1] * 0.001)
	m.set_shader_parameter("rk", S[2]); m.set_shader_parameter("ak", S[3]); m.set_shader_parameter("metal", S[4])
	_mats[k] = m
	return m


# ---------------------------------------------------------------- weapons in your hands

## which of the 34 models a weapon uses: by its name first, then by how it fires (the JS fdW3Kind and HWK)
const W3K := [["shardblade|honorblade|anelse|fang|blade above|last light", "great"], ["scythe|reaper", "scythe"], ["zweihander|greatsword|claymore", "great"],
	["saber|scimitar", "saber"], ["longsword|broadsword|warblade|sword|blade|cleaver", "sword"], ["dagger|dirk|knife", "dagger"], ["claw", "claw"],
	["greataxe|battleaxe|waraxe", "daxe"], ["hatchet|tomahawk|axe", "axe"], ["sickle|hook|crescent", "sickle"], ["boomerang|glaive", "boomerang"],
	["morningstar", "mace"], ["warhammer|maul", "hammer"], ["club", "club"], ["mace", "mace"], ["trident", "trident"], ["halberd|partisan", "halberd"],
	["lance", "lance"], ["pike|spear|javelin", "spear"], ["crozier", "crozier"], ["scepter", "scepter"], ["wand", "wand"], ["rod", "staff"],
	["staff|stormcaller", "staff"], ["black hole|orb", "orb"], ["crystal|prism", "crystal"], ["disk|wheel|halo|chakram|throwing star|shuriken", "chakram"],
	["crossbow|arbalest", "crossbow"], ["longbow|bow", "bow"], ["musket|rifle", "rifle"], ["scattergun|shotgun", "shotgun"], ["blaster|pistol|gun", "pistol"],
	["cannon|launcher|bombard", "cannon"], ["flail", "flail"], ["nunchaku", "nunchaku"], ["whip|lash", "whip"]]
const W3P := {"slash": "sword", "orbit": "chakram", "spear": "spear", "scatter": "shotgun", "bolt": "staff", "chain": "staff", "meteor": "cannon",
	"whip": "whip", "dagger": "dagger", "hammer": "mace", "bow": "bow", "boomerang": "axe", "shuriken": "chakram", "beam": "orb", "nova": "orb",
	"aura": "scepter", "siphon": "scepter", "flask": "orb", "prism": "crystal", "riftw": "wand", "stormw": "staff", "holew": "orb", "meteorg": "cannon"}

static var _w3re: Array = []

static func weapon_kind(it: Dictionary) -> String:
	if _w3re.is_empty():
		for r in W3K:
			var re := RegEx.new(); re.compile(r[0]); _w3re.append([re, r[1]])
	var n := str(it.get("name", "")).to_lower()
	for r in _w3re:
		if r[0].search(n) != null: return r[1]
	return W3P.get(str(it.get("pat", "slash")), "sword")


## the decoded model: positions, normals, material role per vertex, triangle indices
static func weapon_data(kind: String) -> Dictionary:
	if _wmesh.has(kind): return _wmesh[kind]
	var f := FileAccess.open("res://art/weapons/%s.bin" % kind, FileAccess.READ)
	if f == null: _wmesh[kind] = {}; return {}
	var nv := f.get_32(); var ni := f.get_32()
	var P := f.get_buffer(nv * 12).to_float32_array()
	var N := f.get_buffer(nv * 12).to_float32_array()
	var R := f.get_buffer(nv)
	var I := f.get_buffer(ni * 4).to_int32_array()
	var lo := Vector3(INF, INF, INF); var hi_ := -lo
	for i in nv:
		var v := Vector3(P[i * 3], P[i * 3 + 1], P[i * 3 + 2]); lo = lo.min(v); hi_ = hi_.max(v)
	_wmesh[kind] = {"P": P, "N": N, "R": R, "I": I, "lo": lo, "hi": hi_}
	return _wmesh[kind]


static var _wshader: Shader

## a weapon model coloured for this item (steel by rarity, gold trim on the rare ones, its element in the gems), as
## hwBuild does: one surface with the atlas, one glowing surface for gems and runes
static func weapon_mesh(it: Dictionary, kind: String) -> ArrayMesh:
	var D := weapon_data(kind)
	if D.is_empty(): return null
	var rar := clampi(int(it.get("rar", 0)), 0, 9)
	var seed := hash(str(it.get("name", "x")))
	var EC := Color("#d8dce4")
	if not it.get("elems", []).is_empty() and DB.EL.has(it.elems[0]): EC = Color(DB.EL[it.elems[0]].c)
	var AC := Color(DB.RC[mini(rar, DB.RC.size() - 1)])
	var steel := Color("#8d949b") if rar < 1 else (Color("#b9c2cb") if rar < 3 else (Color("#d2dae2") if rar < 5 else Color("#e6ecf2")))
	var wood: Color = [Color("#6a4428"), Color("#5a3a22"), Color("#7a5232"), Color("#4a3020")][absi(seed) % 4]
	var leather: Color = [Color("#3a2418"), Color("#2a2a30"), Color("#4a1e1a"), Color("#1e2a3a")][absi(seed >> 3) % 4]
	var trim: Color = Color("#d8a440") if rar >= 4 else (AC.lerp(steel, 0.35) if rar >= 2 else Color("#6f6a62"))
	var has_el: bool = not it.get("elems", []).is_empty()
	var blade := steel.lerp(EC, 0.14 if has_el else 0.0)
	var FC: Dictionary = it.get("forged", {}).get("col", {}) if it.get("forged") is Dictionary else {}
	if FC.has("blade"): blade = Color(FC.blade).lerp(steel, 0.25)   # a forged weapon shows what it's made of (Part 53)
	if FC.has("grip"): wood = Color(FC.grip); leather = Color(FC.grip).darkened(0.35)
	if FC.has("trim"): trim = Color(FC.trim)
	var dark := (steel * 0.55).lerp(Color("#3a3a42"), 0.3); dark.a = 1.0
	var gem: Color = EC.lerp(Color.WHITE, 0.2) if (rar >= 2 or has_el) else trim
	var RC := [blade, dark, trim, wood, leather, gem, Color("#d8cfb8"), EC.lerp(Color.WHITE, 0.35), EC.lerp(Color.WHITE, 0.3)]
	var keep_glow := rar >= 4 or has_el
	var P: PackedFloat32Array = D.P; var N: PackedFloat32Array = D.N; var R: PackedByteArray = D.R; var I: PackedInt32Array = D.I
	var mesh := ArrayMesh.new()
	for pass_glow in [false, true]:
		var pos := PackedVector3Array(); var nor := PackedVector3Array(); var col := PackedColorArray(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array()
		for t in I.size() / 3:
			var r: int = R[I[t * 3]]
			if (r == 8) != pass_glow: continue
			if r == 8 and not keep_glow: continue
			var v: Array = []
			for q in 3:
				var k: int = I[t * 3 + q]; v.append(Vector3(P[k * 3], P[k * 3 + 1], P[k * 3 + 2]))
			var fn: Vector3 = (v[1] - v[0]).cross(v[2] - v[0]).abs()
			var ax := 2 if (fn.z >= fn.x and fn.z >= fn.y) else (0 if fn.x >= fn.y else 1)
			for q in [0, 2, 1]:    # Godot winds the other way round
				var k: int = I[t * 3 + q]; var p: Vector3 = v[q]
				pos.append(p); nor.append(Vector3(N[k * 3], N[k * 3 + 1], N[k * 3 + 2]))
				col.append(RC[mini(r, 8)])
				uv.append(Vector2((p.z if ax == 0 else p.x) * 1.4, (p.z if ax == 1 else p.y) * 1.4)); uv2.append(Vector2(r, 0))
		if pos.is_empty(): continue
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_NORMAL] = nor; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if pass_glow:
			var gm := StandardMaterial3D.new(); gm.vertex_color_use_as_albedo = true; gm.vertex_color_is_srgb = true
			gm.emission_enabled = true; gm.emission = EC; gm.emission_energy_multiplier = 1.5
			mesh.surface_set_material(mesh.get_surface_count() - 1, gm)
		else:
			if _wshader == null: _wshader = load("res://scripts/weapon.gdshader")
			var sm := ShaderMaterial.new(); sm.shader = _wshader
			sm.set_shader_parameter("atlas", tex("weapons/atlas_c")); sm.set_shader_parameter("natlas", tex("weapons/atlas_n"))
			sm.set_shader_parameter("use_normal", hi())
			mesh.surface_set_material(mesh.get_surface_count() - 1, sm)
	return mesh


# ---------------------------------------------------------------- icons

## the picture of a weapon: your own art for its kind, else the art pack's icon, else the original's (icons.js WPICS)
static func weapon_icon(it: Dictionary) -> Texture2D:
	var yk := "yart:w:" + str(it.get("pat", ""))   # your own art for this kind of weapon (Part 52)
	if not _tex.has(yk):
		var yi = YourArt.image("w:" + str(it.get("pat", "")))
		_tex[yk] = ImageTexture.create_from_image(yi) if yi != null else null
	if _tex[yk] != null: return _tex[yk]
	var pk := ItemArt.icon(it)   # the art pack's icon (Batch 5), when it has one
	if pk != null: return pk
	if _wno.is_empty():
		for w in DB.WEAPONS: _wno[str(w.name)] = int(w.get("pic", -1))   # icons.js replaces WPICS[pic], so pictures go by pic
	var pic := int(_wno.get(str(it.get("name", "")), -1))
	return tex("icons/w%d" % (pic + 1)) if pic >= 0 else null


## which gear render an armor piece or trinket uses (ICNSHAPE)
const GSHAPE := {"plate": "cuirass0", "spiked": "spiked", "robe": "robe", "ironboots": "greaves", "windboots": "boots", "boots": "boots", "chain": "scale",
	"leather": "vest", "scale": "scale", "bone": "spiked", "arcrobe": "robe", "cinder": "robe", "holy": "robe", "dragon": "spiked", "shadow": "vest",
	"golden": "cuirass3", "aegis": "cuirass2", "kshield": "shield", "bloodboots": "boots", "emberboots": "boots", "frostboots": "boots", "shadeboots": "boots",
	"stormboots": "boots", "spurred": "spurred", "gildboots": "greaves", "greaves": "greaves", "pilgrim": "sandal", "sandals": "sandal", "sigil": "sigil",
	"rime": "rime", "vial": "vial", "coil": "coil", "clover": "clover", "mirror": "mirror", "doll": "doll", "cloak": "cloak", "gloves": "gloves",
	"belt": "belt", "circlet": "circlet", "lantern": "lantern", "totem": "totem", "fang": "fang", "orb": "orb", "feather": "feather",
	"hourglass": "hourglass", "coin": "coin", "lens": "lens", "whet": "whet", "shard": "shardgem", "ring": "ring", "amulet": "amulet", "charm": "charm"}
const BASEC := {"plate": "#9aa2ac", "robe": "#6a4a9a", "leather": "#8a5a32", "vest": "#8a5a32", "boots": "#6a4a2e", "chain": "#8a929c", "scale": "#6a8a7a",
	"bone": "#d8ceb4", "dragon": "#9a3a2a", "golden": "#d8a840", "holy": "#e8e0c0", "cinder": "#9a4a2a", "shadow": "#4a4a6a", "arcrobe": "#4a5ab0"}

## the art pack's icon of an armour piece, shield, ring or trinket; else the original's gear render coloured for
## this item: its mask's red part takes the main colour, green the trim, blue the gem
static func gear_icon(it: Dictionary) -> Texture2D:
	var pk := ItemArt.icon(it)   # the art pack's icon (Batch 5), when it has one
	if pk != null: return pk
	var b := str(it.get("bases", [""])[0]) if not it.get("bases", []).is_empty() else ""
	var shape: String = "shardgem" if it.get("cat", "") == "shd" else GSHAPE.get(b, "")
	var BD: Dictionary = DB.IT.ARMS.get(b, {}) if it.get("cat", "") == "arm" else DB.IT.TRKS.get(b, {})
	if BD.has("ic"): shape = BD.ic                          # the new helmets, legs, shields and rings name their picture
	if b == "greaves": shape = "legs"
	if shape == "" and it.get("cat", "") == "arm" and DB.IT.ARMS.has(b):   # the named plates (BPLATE) wear one of four cuirasses
		shape = "cuirass%d" % (DB.IT.ARMS.keys().find(b) % 4)
	if shape == "" or tex("icons/a_%s_s" % shape) == null: return null
	var rar := clampi(int(it.get("rar", 0)), 0, 9)
	var key := "%s|%s|%d" % [shape, b, rar]
	if _icons.has(key): return _icons[key]
	var main := Color(BD.get("lc", BASEC.get(b, BASEC.get(shape, "#8a8a92")))).lerp(Color(DB.RC[mini(rar, DB.RC.size() - 1)]), 0.35)
	var trim := Color("#d8a440") if rar >= 4 else Color("#a8aeb6")
	var gem := Color(DB.RC[mini(rar, DB.RC.size() - 1)]).lightened(0.2)
	if it.get("cat", "") == "shd" and DB.IT.SHK.has(it.get("sk", "")): gem = Color(DB.IT.SHK[it.sk].c); main = gem.darkened(0.2)
	var S: Image = (tex("icons/a_%s_s" % shape) as Texture2D).get_image(); var M: Image = (tex("icons/a_%s_m" % shape) as Texture2D).get_image()
	S.decompress(); M.decompress(); S.convert(Image.FORMAT_RGBA8); M.convert(Image.FORMAT_RGBA8)
	var out := Image.create(S.get_width(), S.get_height(), false, Image.FORMAT_RGBA8)
	var neutral := Color(128.0 / 255.0, 97.0 / 255.0, 71.0 / 255.0)
	for y in S.get_height():
		for x in S.get_width():
			var s := S.get_pixel(x, y); var m := M.get_pixel(x, y)
			var L := s.r * 0.3 + s.g * 0.59 + s.b * 0.11
			var w: float = min(1.0, m.r + m.g + m.b)
			var Lg := (L * (1.0 + 0.3 * m.b) + 0.05 * m.b) * 1.15
			var h: float = clamp((L - 0.82) * 3.0, 0.0, 1.0)
			var c := (main * m.r + trim * m.g + gem * m.b + neutral * (1.0 - w)) * Lg
			c = c.lerp(Color.WHITE, h); c.a = s.a
			out.set_pixel(x, y, c)
	_icons[key] = ImageTexture.create_from_image(out)
	return _icons[key]


## a material's shape, tinted with its colour
static func mat_icon(shape: String, c: Color) -> Texture2D:
	var key := "m|%s|%s" % [shape, c.to_html()]
	if _icons.has(key): return _icons[key]
	var t := tex("icons/m_" + shape)
	if t == null: return null
	var S: Image = t.get_image(); S.decompress(); S.convert(Image.FORMAT_RGBA8)
	for y in S.get_height():
		for x in S.get_width():
			var p := S.get_pixel(x, y); var L := (p.r + p.g + p.b) / 3.0
			var q := (c * (L * 1.6)); q.a = p.a; S.set_pixel(x, y, q)
	_icons[key] = ImageTexture.create_from_image(S)
	return _icons[key]


# ---------------------------------------------------------------- menus

static var _panel_sb: StyleBoxTexture

## the menus' backing: the painted dark oak and iron frame every drawn menu wears (task #30, UIKit "wood");
## the original's carved stone tile only if that art is missing
static func panel_box() -> StyleBox:
	var wood := UIKit.style("wood")
	if wood != null: return wood
	if _panel_sb == null:
		var t := tex("ui/panel")
		if t == null: return null
		_panel_sb = StyleBoxTexture.new(); _panel_sb.texture = t
		_panel_sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_panel_sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_panel_sb.modulate_color = Color(0.3, 0.25, 0.22)
		_panel_sb.set_content_margin_all(18)
	return _panel_sb
