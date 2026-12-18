shader_type spatial;
// Cloth, leather, metal, skin and hide for people and creatures (port of the JS fdTri/fdPerturb surface shader):
// one packed tile per surface (R height, G roughness, B shade around 0.5), laid on with triplanar mapping in the
// model's own space so it needs no UVs and moves with the body; the height bends the normal.
uniform sampler2D tile : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 base : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform float tile_size = 0.1;
uniform float bump = 0.001;
uniform float rk = 0.75;
uniform float ak = 0.85;
uniform float metal = 0.0;
varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(normalize(ln)), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = lp / tile_size;
	vec4 s = texture(tile, p.zy) * w.x + texture(tile, p.xz + 0.37) * w.y + texture(tile, p.xy + 0.71) * w.z;
	ALBEDO = base.rgb * mix(1.0, s.b * 2.0, ak);
	ROUGHNESS = mix(0.7, s.g, rk);
	METALLIC = metal;
	// bend the normal by the height's screen-space slope (fades out with distance)
	float far_k = 1.0 - smoothstep(tile_size * 16.0, tile_size * 45.0, length(VERTEX));
	if (far_k > 0.01) {
		vec3 sx = dFdx(VERTEX), sy = dFdy(VERTEX);
		vec3 r1 = cross(sy, NORMAL), r2 = cross(NORMAL, sx);
		float det = dot(sx, r1);
		vec2 dh = clamp(vec2(dFdx(s.r), dFdy(s.r)), -0.25, 0.25) * bump * far_k;
		vec3 gr = sign(det) * (dh.x * r1 + dh.y * r2);
		NORMAL = normalize(abs(det) * NORMAL - gr);
	}
}
