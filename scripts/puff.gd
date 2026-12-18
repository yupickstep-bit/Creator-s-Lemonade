class_name Puff
## Port of fdPuffGeo: turns a monster's pixel picture into a rounded 3D body, thick in the middle and
## thin at the rim. Each solid cell's height comes from its distance to the outline (a two-pass chamfer),
## the back is a darker mirror of the front, and side walls close the outline. One mesh per monster kind,
## built once and shared by every monster of that kind.

static var _meshes := {}
static var _mats := {}
static var _shader: Shader
static var _shadow_mesh: Mesh
static var _shadow_mat: Material


## the picture grows 4x first (like the JS game's HD pass), so the body has smooth curves, not stair steps
static func mesh_for(key: String, img: Image) -> ArrayMesh:
	if _meshes.has(key): return _meshes[key]
	var big := img.duplicate()
	big.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	var m := build(big, img.get_width() * 4, img.get_height() * 4)
	_meshes[key] = m
	return m


static func build(img: Image, G: int, GY: int) -> ArrayMesh:
	var W := img.get_width(); var H := img.get_height()
	var cw := float(W) / G; var ch := float(H) / GY
	var IN := func(i: int, j: int) -> bool:
		return i >= 0 and j >= 0 and i < G and j < GY and img.get_pixel(int(i * cw + cw * 0.5), int(j * ch + ch * 0.5)).a > 0.43
	# distance of every cell from the outline (two-pass chamfer)
	var D := PackedFloat32Array(); D.resize(G * GY)
	var solid := PackedByteArray(); solid.resize(G * GY)
	for k in G * GY:
		solid[k] = 1 if IN.call(k % G, k / G) else 0
		D[k] = 1e6 if solid[k] else 0.0
	var at := func(i: int, j: int) -> float:
		return 0.0 if i < 0 or j < 0 or i >= G or j >= GY else D[j * G + i]
	for j in GY:
		for i in G:
			var k := j * G + i
			if D[k] > 0.0: D[k] = min(D[k], at.call(i - 1, j) + 1.0, at.call(i, j - 1) + 1.0, at.call(i - 1, j - 1) + 1.414, at.call(i + 1, j - 1) + 1.414)
	for j in range(GY - 1, -1, -1):
		for i in range(G - 1, -1, -1):
			var k := j * G + i
			if D[k] > 0.0: D[k] = min(D[k], at.call(i + 1, j) + 1.0, at.call(i, j + 1) + 1.0, at.call(i + 1, j + 1) + 1.414, at.call(i - 1, j + 1) + 1.414)
	var mx := 1.0
	for v in D: mx = max(mx, v)
	var cs := 1.0 / G
	var hc := func(k: int) -> float:
		var v: float = min(D[k], mx)
		return cs * (0.85 + 0.62 * sqrt(max(0.0, v * (2.0 * mx - v))))
	# corner heights: the average of the solid cells around each corner, so the outline keeps a thin solid rim
	var hv := PackedFloat32Array(); hv.resize((G + 1) * (GY + 1))
	for j in GY + 1:
		for i in G + 1:
			var t := 0.0; var n := 0
			for c in [[i - 1, j - 1], [i, j - 1], [i - 1, j], [i, j]]:
				if c[0] >= 0 and c[1] >= 0 and c[0] < G and c[1] < GY and solid[c[1] * G + c[0]]:
					t += hc.call(c[1] * G + c[0]); n += 1
			hv[j * (G + 1) + i] = t / n if n > 0 else 0.0
	var P := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var I := PackedInt32Array()
	var F := {}; var B := {}
	var vtx := func(x: float, y: float, z: float, u: float, v: float, c: float) -> int:
		P.append(Vector3(x, y, z)); U.append(Vector2(u, v)); C.append(Color(c, c, c)); return P.size() - 1
	var cx := func(i: int) -> float: return float(i) / G - 0.5
	var cy := func(j: int) -> float: return 0.5 - float(j) / GY
	var fv := func(i: int, j: int) -> int:
		var q := j * (G + 1) + i
		if not F.has(q): F[q] = vtx.call(cx.call(i), cy.call(j), hv[q], float(i) / G, float(j) / GY, 1.0)
		return F[q]
	var bv := func(i: int, j: int) -> int:
		var q := j * (G + 1) + i
		if not B.has(q): B[q] = vtx.call(cx.call(i), cy.call(j), -hv[q], float(i) / G, float(j) / GY, 0.62)
		return B[q]
	for j in GY:
		for i in G:
			if not solid[j * G + i]: continue
			var a1: int = fv.call(i, j); var b1: int = fv.call(i + 1, j); var c1: int = fv.call(i, j + 1); var d1: int = fv.call(i + 1, j + 1)
			I.append_array([a1, b1, c1, b1, d1, c1])
			var a3: int = bv.call(i, j); var b3: int = bv.call(i + 1, j); var c3: int = bv.call(i, j + 1); var d3: int = bv.call(i + 1, j + 1)
			I.append_array([a3, c3, b3, b3, c3, d3])
	# side walls along the outline, coloured with the nearest solid pixel of the picture
	for j in GY:
		for i in G:
			if not solid[j * G + i]: continue
			for e in [[0, -1, [i, j], [i + 1, j]], [0, 1, [i + 1, j + 1], [i, j + 1]], [-1, 0, [i, j + 1], [i, j]], [1, 0, [i + 1, j], [i + 1, j + 1]]]:
				if IN.call(i + e[0], j + e[1]): continue
				var c0: Array = e[2]; var c1b: Array = e[3]
				var q0: int = c0[1] * (G + 1) + c0[0]; var q1: int = c1b[1] * (G + 1) + c1b[0]
				var uv := Vector2((i + 0.5) / G, (j + 0.5) / GY)
				var p0: int = vtx.call(cx.call(c0[0]), cy.call(c0[1]), hv[q0], uv.x, uv.y, 0.82)
				var p1: int = vtx.call(cx.call(c1b[0]), cy.call(c1b[1]), hv[q1], uv.x, uv.y, 0.82)
				var p2: int = vtx.call(cx.call(c1b[0]), cy.call(c1b[1]), -hv[q1], uv.x, uv.y, 0.82)
				var p3: int = vtx.call(cx.call(c0[0]), cy.call(c0[1]), -hv[q0], uv.x, uv.y, 0.82)
				I.append_array([p0, p2, p1, p0, p3, p2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_INDEX] = I
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	return st.commit()


## one material per monster picture; per-monster tint and hit flash are instance parameters, so it stays shared
static func material_for(key: String, tex: Texture2D) -> ShaderMaterial:
	if _mats.has(key): return _mats[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_nearest;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float flash = 0.0;
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) { discard; }
	vec3 col = c.rgb * COLOR.rgb * tint.rgb;
	ALBEDO = mix(col, vec3(1.0), flash);
	EMISSION = col * 0.3 + vec3(flash * 0.8);
	ROUGHNESS = 0.9;
}
"""
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tex", tex)
	_mats[key] = m
	return m


## a soft dark blob under every monster
static func shadow() -> Array:
	if _shadow_mesh == null:
		var q := QuadMesh.new(); q.size = Vector2(1, 1); q.orientation = PlaneMesh.FACE_Y
		_shadow_mesh = q
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
				img.set_pixel(x, y, Color(0, 0, 0, clamp(1.0 - d, 0.0, 1.0) * 0.55))
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = ImageTexture.create_from_image(img)
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_shadow_mat = sm
	return [_shadow_mesh, _shadow_mat]
