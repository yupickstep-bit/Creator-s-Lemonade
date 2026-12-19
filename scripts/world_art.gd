class_name WorldArt
extends RefCounted
## The art pack's open-world look, ready for the game's builders (wild.gd chunks, sky.gd, town wells, places):
## the nature models (assets/models/nature) as MultiMesh-ready meshes dressed with the wind shader
## (scripts/nature/foliage_wind.gdshader) and each land's leaf atlas, each land's ground material
## (data/land_looks.json via the LandLooks autoload's shader), water, sky and weather textures.
## Visual only: nothing here decides where things are. data/land_art.json maps the game's lands, tree kinds and
## props to pack assets. Everything returns null when a file is missing, so callers keep the old art.
## The pack's textures were imported without mipmaps; tex() adds them once at load (far ground and leaves
## otherwise shimmer and read slowly).

const TABLE := "res://data/land_art.json"
const MODELS := "res://assets/models/nature/"
const NTEX := "res://assets/textures/nature/"
const FOLIAGE := preload("res://scripts/nature/foliage_wind.gdshader")
const TERRAIN := preload("res://scripts/world/land_terrain.gdshader")
const WATER := preload("res://scripts/water/water.gdshader")
const BARK := ["bark_oak", "bark_pine", "bark_dead", "bark_birch", "moss_bark"]

static var _cfg := {}
static var _tex := {}
static var _base := {}       # model name -> Mesh (merged), or null when it failed
static var _mesh := {}       # "model@leaves@tier" -> dressed Mesh
static var _mats := {}
static var _sets := {}
static var _noise: NoiseTexture2D


## data/land_art.json (empty dictionaries when it is missing)
static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var f := FileAccess.open(TABLE, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_cfg = d if d is Dictionary else {"lands": {}, "tree_sets": {}, "props": {}}
	return _cfg


## the quality's texture tier (low / medium / high), as for the walls (Art.tier)
static func tier() -> String:
	return Art.tier()


## a texture with mipmaps (made once from the imported image when the import has none); null if missing
static func tex(path: String) -> Texture2D:
	if _tex.has(path): return _tex[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	if t != null:
		var img := t.get_image()
		if img != null and not img.has_mipmaps() and not img.is_compressed():
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	_tex[path] = t
	return t


## one map of a pack set at the current tier (albedo, normal, orm, emission); low tier has only albedo
static func set_tex(set_path: String, map: String) -> Texture2D:
	var t := tier()
	return tex("res://assets/textures/%s/%s/%s.%s" % [set_path, t, map, "png" if t == "low" else "webp"])


static func set_info(set_path: String) -> Dictionary:
	if not _sets.has(set_path):
		var f := FileAccess.open("res://assets/textures/%s/set.json" % set_path, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_sets[set_path] = d if d is Dictionary else {}
	return _sets[set_path]


# ---------------------------------------------------------------- trees, bushes, rocks, grass

## bark or leaves with wind (foliage_wind.gdshader). set_name is a folder in assets/textures/nature.
static func foliage(set_name: String, leafy: bool) -> ShaderMaterial:
	var key := "fol|%s|%s" % [set_name, tier()]
	if _mats.has(key): return _mats[key]
	var alb := set_tex("nature/" + set_name, "albedo")
	if alb == null:
		_mats[key] = null; return null
	var m := ShaderMaterial.new(); m.shader = FOLIAGE
	var low := tier() == "low"
	m.set_shader_parameter("is_leaf", leafy)
	m.set_shader_parameter("low_quality", low)
	m.set_shader_parameter("albedo_tex", alb)
	if not low:
		m.set_shader_parameter("normal_tex", set_tex("nature/" + set_name, "normal"))
		m.set_shader_parameter("orm_tex", set_tex("nature/" + set_name, "orm"))
	m.set_shader_parameter("uv_scale", 1.0)
	m.set_shader_parameter("sway_amount", 0.16)   # the game's trees are under half the pack's real size
	m.set_shader_parameter("flutter_amount", 0.03)
	_mats[key] = m
	return m


## rocks and pebbles: the pack's cliff rock, world-triplanar, coloured by each land's rock tint (instance colour)
static func rock_mat() -> Material:
	return Art.surface_vc("rock", 0.7, 1.15)


static func cactus_mat() -> Material:
	var key := "cactus|" + tier()
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#4e7a3a"); m.roughness = 0.75
	var n := set_tex("lands/sandstone_cliff", "normal")   # the pack's notes: green with the sandstone normal until a cactus texture comes
	if n != null:
		m.normal_enabled = true; m.normal_texture = n; m.normal_scale = 0.6
		m.uv1_triplanar = true; m.uv1_world_triplanar = false; m.uv1_scale = Vector3(1.5, 1.5, 1.5)
	_mats[key] = m
	return m


static func crystal_mat() -> Material:
	var key := "crystal|" + tier()
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#a8e0ff"); m.roughness = 0.15; m.metallic = 0.1
	m.emission_enabled = true; m.emission = Color("#6ac8ff"); m.emission_energy_multiplier = 1.6 if tier() != "low" else 1.0
	m.rim_enabled = tier() != "low"; m.rim = 0.6
	_mats[key] = m
	return m


## a pack model as one mesh (several mesh nodes are merged, e.g. pebbles); null if it doesn't load
static func base_mesh(model: String) -> Mesh:
	if _base.has(model): return _base[model]
	var path := MODELS + model + ".glb"
	var ps: PackedScene = load(path) if ResourceLoader.exists(path) else null
	var out: Mesh = null
	if ps != null:
		var root := ps.instantiate()
		var mis: Array = []
		if root is MeshInstance3D: mis.append(root)
		mis.append_array(root.find_children("*", "MeshInstance3D", true, false))
		if mis.size() == 1:
			out = (mis[0] as MeshInstance3D).mesh   # keeps the LODs Godot made on import
		elif mis.size() > 1:
			var by := {}   # material name -> SurfaceTool
			for mi: MeshInstance3D in mis:
				var xf: Transform3D = root.global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else _rel(root, mi)
				for i in mi.mesh.get_surface_count():
					var mt := mi.mesh.surface_get_material(i)
					var nm: String = mt.resource_name if mt else "rock"
					if not by.has(nm):
						var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); by[nm] = [st, mt]
					by[nm][0].append_from(mi.mesh, i, xf)
			var am := ArrayMesh.new()
			for nm in by:
				by[nm][0].commit(am)
				var m2: Material = by[nm][1]
				if m2 == null: m2 = StandardMaterial3D.new(); m2.resource_name = nm
				am.surface_set_material(am.get_surface_count() - 1, m2)
			out = am
		root.free()
	_base[model] = out
	return out


static func _rel(root: Node, n: Node) -> Transform3D:
	var t := Transform3D()
	var c := n
	while c != null and c != root:
		if c is Node3D: t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


## a model dressed for the game: bark and leaves with wind and the land's leaf atlas, rock, cactus or crystal.
## null when the model or its textures are missing.
static func model(name: String, leaves := "summer") -> Mesh:
	var key := "%s@%s@%s" % [name, leaves, tier()]
	if _mesh.has(key): return _mesh[key]
	var b := base_mesh(name)
	var out: Mesh = null
	if b != null:
		var m: ArrayMesh = b.duplicate()
		var ok := true
		for i in m.get_surface_count():
			var mt := m.surface_get_material(i)
			var nm: String = (mt.resource_name if mt else "").get_slice(".", 0)
			var nmat: Material = null
			if nm == "leaves" or nm == "crop": nmat = foliage("leaves_" + leaves, true)
			elif nm in BARK: nmat = foliage(nm, false)
			elif nm == "rock": nmat = rock_mat()
			elif nm == "cactus": nmat = cactus_mat()
			elif nm == "crystal": nmat = crystal_mat()
			if nmat == null: ok = false; break
			m.surface_set_material(i, nmat)
		out = m if ok else null
	_mesh[key] = out
	return out


## models that take each land's colour per instance (rocks, pebbles: no wind data in their vertex colours)
static func coloured(name: String) -> bool:
	return name.begins_with("rock") or name.begins_with("boulder") or name == "pebbles"


## the land's settings in land_art.json ({} for an unknown land)
static func land(id: String) -> Dictionary:
	return cfg().get("lands", {}).get(id, {})


## the variants for a tree kind or prop: [[model, weight, scale], ...] whose models load, for a land's leaves
static func variants(kind: String, leaves: String, props := false) -> Array:
	var L: Array = cfg().get("props" if props else "tree_sets", {}).get(kind, [])
	var out: Array = []
	for v in L:
		if model(str(v[0]), leaves) != null: out.append([str(v[0]), float(v[1]), float(v[2])])
	return out


## pick a variant with a 0..1 hash (deterministic, so the same tile always grows the same tree)
static func pick(vs: Array, h: float) -> Array:
	var tot := 0.0
	for v in vs: tot += float(v[1])
	var a := h * tot
	for v in vs:
		a -= float(v[1])
		if a <= 0.0: return v
	return vs[vs.size() - 1]


# ---------------------------------------------------------------- land ground

## a land's ground (data/land_looks.json: ground, patches, paths, cliffs) on the pack's terrain shader, with the
## game's masks (see land_terrain.gdshader). base: the land's average old colour (linear). null if a set is missing.
static func terrain(land_id: String, base: Color) -> ShaderMaterial:
	var key := "ter|%s|%s" % [land_id, tier()]
	if _mats.has(key): return _mats[key]
	var look: String = str(land(land_id).get("look", land_id))
	var LL = Engine.get_main_loop().root.get_node_or_null("/root/LandLooks") if Engine.get_main_loop() else null
	var L: Dictionary = LL.data.get("lands", {}).get(look, {}) if LL != null and LL.data is Dictionary else {}
	if L.is_empty():
		_mats[key] = null; return null
	var low := tier() == "low"
	var m := ShaderMaterial.new(); m.shader = TERRAIN
	m.set_shader_parameter("low_quality", low)
	m.set_shader_parameter("use_vertex_masks", true)
	m.set_shader_parameter("top_only", low)
	m.set_shader_parameter("base_col", Vector3(base.r, base.g, base.b))
	m.set_shader_parameter("cliff_start", 0.6); m.set_shader_parameter("cliff_end", 0.78)
	var tn: Array = land(land_id).get("tint", [1.0, 1.0, 1.0])
	m.set_shader_parameter("tint", Color(float(tn[0]), float(tn[1]), float(tn[2])))
	for layer in ["ground", "ground2", "path", "cliff"]:
		var sp: String = str(L.get(layer, ""))
		var alb := set_tex(sp, "albedo")
		if alb == null:
			_mats[key] = null; return null
		m.set_shader_parameter(layer + "_albedo", alb)
		if not low:
			m.set_shader_parameter(layer + "_normal", set_tex(sp, "normal"))
			m.set_shader_parameter(layer + "_orm", set_tex(sp, "orm"))
		m.set_shader_parameter(layer + "_metres", float(set_info(sp).get("uv_metres", 3.0)) * 0.6)   # the game's half-size world
	if _noise == null:
		_noise = NoiseTexture2D.new(); _noise.seamless = true; _noise.width = 256; _noise.height = 256
		var fn := FastNoiseLite.new(); fn.frequency = 0.02; _noise.noise = fn
	m.set_shader_parameter("patch_noise", _noise)
	m.set_shader_parameter("patch_metres", 30.0)
	_mats[key] = m
	return m


# ---------------------------------------------------------------- water, sky, weather

## lakes, rivers and the sea: the pack's water shader, each land's colour from the vertex colour.
## Potato gets a cheap version (no screen read, no depth, no vertex waves) with the same wave normals.
static func water() -> ShaderMaterial:
	var key := "water|" + tier()
	if _mats.has(key): return _mats[key]
	var na := tex("res://assets/textures/water/normal_a.png"); var nb := tex("res://assets/textures/water/normal_b.png")
	var fo := tex("res://assets/textures/water/foam.png")
	if na == null or nb == null or fo == null:
		_mats[key] = null; return null
	var m := ShaderMaterial.new()
	var W: Dictionary = cfg().get("water", {})
	if tier() == "low":
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D normal_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_b : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float t = TIME * 0.6;
	NORMAL_MAP = mix(texture(normal_a, wp.xz * 0.25 + vec2(t * 0.02, t * 0.013)).rgb, texture(normal_b, wp.xz * 0.6 - vec2(t * 0.031, -t * 0.017)).rgb, 0.5);
	NORMAL_MAP_DEPTH = 0.8;
	ALBEDO = COLOR.rgb * 0.8; ROUGHNESS = 0.08; METALLIC = 0.0; SPECULAR = 0.6;
}"""
		m.shader = sh
	else:
		m.shader = WATER
		m.set_shader_parameter("foam_tex", fo)
		m.set_shader_parameter("vertex_tint", true)
		m.set_shader_parameter("deep_k", float(W.get("deep_k", 0.3)))
		m.set_shader_parameter("depth_fade", float(W.get("depth_fade", 0.5)))
		m.set_shader_parameter("foam_width", float(W.get("foam_width", 0.12)))
		m.set_shader_parameter("wave_height", 0.03 if tier() == "high" else 0.0)
		m.set_shader_parameter("normal_scale", 0.25)
		m.set_shader_parameter("refraction", true)
	m.set_shader_parameter("normal_a", na); m.set_shader_parameter("normal_b", nb)
	_mats[key] = m
	return m


## a small still pool (wells, fountains, places): the water shader with one colour
static func pool(col: Color) -> Material:
	var w := water()
	if w == null: return null
	var key := "pool|%s|%s" % [col.to_html(), tier()]
	if _mats.has(key): return _mats[key]
	var m: ShaderMaterial = w.duplicate()
	if m.shader == WATER:
		m.set_shader_parameter("vertex_tint", false)
		m.set_shader_parameter("shallow", col); m.set_shader_parameter("deep", col * 0.3)
		m.set_shader_parameter("wave_height", 0.0)
		_mats[key] = m
	else:
		var s := StandardMaterial3D.new(); s.albedo_color = col; s.roughness = 0.08
		s.normal_enabled = true; s.normal_texture = tex("res://assets/textures/water/normal_a.png"); s.uv1_scale = Vector3(2, 2, 2)
		_mats[key] = s
	return _mats[key]


## the pack's weather sprite (rain, snow, ash, ember, dust) as a camera-facing particle material
static func weather_mat(kind: String, col: Color, streak := false, glow := false) -> StandardMaterial3D:
	var key := "wx|%s|%s|%s" % [kind, col.to_html(), tier()]
	if _mats.has(key): return _mats[key]
	var t := tex("res://assets/textures/weather/%s.png" % kind)
	if t == null:
		_mats[key] = null; return null
	var m := StandardMaterial3D.new()
	m.albedo_texture = t; m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if streak else BaseMaterial3D.BILLBOARD_ENABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow:
		m.emission_enabled = true; m.emission = Color(col.r, col.g, col.b); m.emission_energy_multiplier = 3.0
	_mats[key] = m
	return m


## the pack's weathering decals (moss, wet, snow, scorch, rust, dirt, cracks): albedo + normal
static func decal_tex(kind: String) -> Array:
	return [tex("res://assets/textures/decals/%s/albedo.png" % kind), tex("res://assets/textures/decals/%s/normal.png" % kind)]


## after the quality setting changes: drop what was made for the old tier
static func clear() -> void:
	_mesh.clear(); _mats.clear()
