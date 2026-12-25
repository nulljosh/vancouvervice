shader_type spatial;
// The land between everything else: grass, mown or rough, with worn dirt patches and darker clumps, all from
// world-space value noise (no textures). Fades to its average colour with distance so it never shimmers.
// Along shopping streets and round towers the land is paved instead: `paved` is a small mask city.gd draws at load
// (one byte per 10 m or so), so the ground between a sidewalk and a shop is concrete and not lawn.
render_mode specular_schlick_ggx;
#include "res://scripts/light.gdshaderinc"
uniform vec3 lush = vec3(0.25, 0.33, 0.18);
uniform vec3 dry = vec3(0.37, 0.39, 0.25);
uniform vec3 dirt = vec3(0.33, 0.30, 0.25);
uniform sampler2D paved : filter_linear, repeat_disable, hint_default_black;
uniform vec4 paved_box = vec4(0.0, 0.0, 1.0, 1.0);   // x, z of the mask's corner, and 1 / its size in metres
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float hash(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }  // sin-free: sin() hash streaks 30+ km out (Langley)
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = wp.xz;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float slabs = smoothstep(0.42, 0.5, texture(paved, (p - paved_box.xy) * paved_box.zw).r);
	vec3 col = vec3(0.0);
	if (slabs < 1.0) {
		float field = vnoise(p * 0.004) * 0.6 + vnoise(p * 0.017) * 0.4;   // big fields: lush or dry
		float clump = vnoise(p * 0.21) * 0.6 + vnoise(p * 0.9) * 0.4;       // tufts up close
		float worn = smoothstep(0.72, 0.86, vnoise(p * 0.031 + 7.0));        // dirt patches
		col = mix(lin(lush), lin(dry), smoothstep(0.35, 0.8, field));
		float near = 1.0 - smoothstep(60.0, 260.0, dist);                   // detail only where it can be resolved
		col *= mix(1.0, 0.78 + clump * 0.38, near);
		col *= 1.0 + 0.5 * (vnoise(p * vec2(13.0, 11.0)) - 0.5) * (1.0 - smoothstep(6.0, 28.0, dist));   // blades
		col = mix(col, lin(dirt), worn * 0.8);
	}
	if (slabs > 0.0) {
		// poured concrete, no joints: a second grid of slabs at another angle fought with the sidewalk's own
		vec3 c = mix(vec3(0.138, 0.143, 0.148), vec3(0.185, 0.190, 0.195), vnoise(p * 0.05) * 0.6 + vnoise(p * 0.3) * 0.4);
		c *= 1.0 + 0.12 * (vnoise(p * 9.0) - 0.5) * (1.0 - smoothstep(10.0, 40.0, dist));
		c *= 1.0 - 0.18 * smoothstep(0.5, 0.85, vnoise(p * 0.8));
		col = mix(col, c * (1.0 - 0.35 * wet), slabs);
	}
	col = toned(col);
	ALBEDO = col; EMISSION = bounced(col, 1.0) * 0.6;
	ROUGHNESS = mix(0.96, 0.4, wet * slabs);
	SPECULAR = 0.25;
}
