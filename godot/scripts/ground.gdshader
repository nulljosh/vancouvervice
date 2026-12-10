shader_type spatial;
// The land between everything else: grass, mown or rough, with worn dirt patches and darker clumps, all from
// world-space value noise (no textures). Fades to its average colour with distance so it never shimmers.
render_mode specular_schlick_ggx;
uniform vec3 lush : source_color = vec3(0.30, 0.43, 0.20);
uniform vec3 dry : source_color = vec3(0.50, 0.50, 0.30);
uniform vec3 dirt : source_color = vec3(0.42, 0.36, 0.27);
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float hash(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }  // sin-free: sin() hash streaks 30+ km out (Langley)
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = wp.xz;
	float field = vnoise(p * 0.004) * 0.6 + vnoise(p * 0.017) * 0.4;   // big fields: lush or dry
	float clump = vnoise(p * 0.21) * 0.6 + vnoise(p * 0.9) * 0.4;       // tufts up close
	float worn = smoothstep(0.72, 0.86, vnoise(p * 0.031 + 7.0));        // dirt patches
	vec3 col = mix(lush, dry, smoothstep(0.35, 0.8, field));
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(60.0, 260.0, dist);                   // detail only where it can be resolved
	col *= mix(1.0, 0.78 + clump * 0.38, near);
	col = mix(col, dirt, worn * 0.8);
	ALBEDO = col;
	ROUGHNESS = 0.96;
	SPECULAR = 0.25;
}
