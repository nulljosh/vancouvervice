shader_type spatial;
render_mode cull_disabled;  // the walker models are thin shells (no body under the jacket): back faces must draw or the torso vanishes
// Pedestrian clothes. The two walker models share their textures (ped_f: yellow jacket, ped_m: grey hoodie);
// this turns the top to the walker's own colour (hue), or a dark one for some, and leaves skin, hair and jeans alone.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float hue = 0.0;
uniform bool dark = false;
uniform bool grey_top = false;  // ped_m: recolour the unsaturated mid greys instead of the yellow
uniform bool olive_top = false;  // ped_b: recolour the olive bomber jacket
uniform bool plain = false;  // a walker in its own clothes: no recolour, just the matte finish

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1.0e-10)), d / (q.x + 1.0e-10), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec4 c = texture(tex, UV);
	vec3 h = rgb2hsv(c.rgb);
	float top; vec3 n;
	if (olive_top) {
		top = smoothstep(0.15, 0.17, h.x) * (1.0 - smoothstep(0.30, 0.33, h.x)) * smoothstep(0.18, 0.28, h.y) * smoothstep(0.12, 0.2, h.z);
		n = vec3(hue, 0.55, h.z * 1.05);
	} else if (grey_top) {
		top = (1.0 - smoothstep(0.08, 0.16, h.y)) * smoothstep(0.3, 0.4, h.z) * (1.0 - smoothstep(0.78, 0.86, h.z));
		n = vec3(hue, 0.5, h.z * 0.95);
	} else {
		top = smoothstep(0.11, 0.125, h.x) * (1.0 - smoothstep(0.18, 0.2, h.x)) * smoothstep(0.5, 0.6, h.y);
		n = vec3(fract(h.x + hue), h.y * 0.9, h.z * 0.92);
	}
	if (dark) { n.y *= 0.3; n.z *= 0.4; }
	if (plain) top = 0.0;
	ALBEDO = mix(c.rgb, hsv2rgb(n), top);
	ROUGHNESS = 0.85;
}
