shader_type spatial;
render_mode cull_disabled;
// Street-tree crowns. Leaf clumps come from 3D noise in the crown's own space: lighter on top, dark
// inside, and ragged at the silhouette, where noise cuts holes so the edge reads as leaves (the shadow
// gets the same holes). The MultiMesh instance colour picks the tree: r over 0.85 is a cherry in
// blossom, g picks the kind: blue-green, fresh green, olive, a copper beech or a maple turning early. Crowns sway a little and dither out right next to the camera.
#include "res://scripts/light.gdshaderinc"
uniform vec3 leaf_dark : source_color = vec3(0.13, 0.23, 0.11);
uniform vec3 leaf_light : source_color = vec3(0.37, 0.47, 0.22);
uniform vec3 bloom_dark : source_color = vec3(0.70, 0.44, 0.54);
uniform vec3 bloom_light : source_color = vec3(0.93, 0.76, 0.81);
varying vec3 lp;
varying vec2 kind;

float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lp = VERTEX; kind = COLOR.rg;
	vec3 w = MODEL_MATRIX[3].xyz;
	float sway = sin(TIME * 1.1 + w.x * 0.21 + w.z * 0.17) * 0.05 * max(VERTEX.y + 0.5, 0.0);
	VERTEX.xz += vec2(sway, sway * 0.7);
}

void fragment() {
	float dist = length(VERTEX);
	// 4x4 ordered dither: an even fine screen. The old gradient noise needs TAA to blur it and showed as diagonal stripes.
	const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 px = ivec2(FRAGCOORD.xy) % 4;
	float dith = (bayer[px.y * 4 + px.x] + 0.5) / 16.0;
	if (dist < 5.5 && dith > smoothstep(2.0, 5.5, dist)) discard;  // the car camera passes through crowns: fade them early
	float n = noise(lp * 3.3) * 0.62 + noise(lp * 8.1) * 0.38;
	float facing = abs(dot(NORMAL, VIEW));
	if (n > 0.36 + facing * 0.95) discard;                     // leafy silhouette
	float bloom = step(0.85, kind.x);
	float clump = smoothstep(0.3, 0.75, noise(lp * 1.4 + 3.0));
	vec3 c = mix(mix(leaf_dark, leaf_light, n * 0.6 + clump * 0.4), mix(bloom_dark, bloom_light, n * 0.5 + clump * 0.5), bloom);
	vec3 hue = kind.y < 0.25 ? vec3(0.80, 1.0, 1.0) : (kind.y < 0.5 ? vec3(1.12, 1.08, 0.80) : (kind.y < 0.75 ? vec3(1.18, 0.98, 0.72) : (kind.y < 0.9 ? vec3(1.0) : (fract(kind.x * 9.0) < 0.5 ? vec3(1.55, 0.48, 0.62) : vec3(2.3, 0.92, 0.34)))));
	c *= mix(hue, vec3(1.0), bloom);
	c *= mix(0.5, 1.08, clamp(lp.y / 3.0 + 0.25, 0.0, 1.0));   // shade under the crown
	if (!FRONT_FACING) c *= 0.45;
	c *= LIT; ALBEDO = c; EMISSION = bounced(c, 0.5) * 0.7;
	ROUGHNESS = 0.85; SPECULAR = 0.2;
	BACKLIGHT = c * 0.45;
}
