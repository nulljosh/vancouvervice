shader_type spatial;
// Water: four travelling sine swells summed into a normal (no textures, no extra passes, cheap on Mobile),
// a deep-to-sky blend by Fresnel so it mirrors the sky at a glance and goes dark looking down, a sun glint,
// and slow cloud-shadow mottling so a big bay doesn't read as one flat colour.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://scripts/light.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.09, 0.19, 0.25);
uniform vec3 mid : source_color = vec3(0.15, 0.28, 0.34);
uniform vec3 sky : source_color = vec3(0.56, 0.66, 0.75);
uniform float chop = 0.45;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float swell(vec2 p) {
	float t = TIME;
	return sin(dot(p, vec2(0.21, 0.07)) + t * 1.1) * 0.50
		+ sin(dot(p, vec2(-0.09, 0.19)) - t * 0.9) * 0.40
		+ sin(dot(p, vec2(0.37, 0.31)) + t * 1.7) * 0.20
		+ sin(dot(p, vec2(0.83, -0.61)) + t * 2.6) * 0.09;
}

float hash(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }  // sin-free: sin() hash streaks 30+ km out (Langley)
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = wp.xz; float e = 0.6;
	float dx = swell(p + vec2(e, 0.0)) - swell(p - vec2(e, 0.0));
	float dz = swell(p + vec2(0.0, e)) - swell(p - vec2(0.0, e));
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float calm = 1.0 / (1.0 + dist * 0.006);   // far swells average out: at full height they drew white stripes across False Creek
	vec2 cat = (vec2(vnoise(p * 1.3 + TIME * 0.7), vnoise(p * 1.3 + 31.0 - TIME * 0.6)) - 0.5) * 0.35 * (1.0 - smoothstep(30.0, 160.0, dist));  // cat's paws up close
	vec3 n = normalize(vec3(-dx * chop * calm + cat.x, 1.0, -dz * chop * calm + cat.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	float mott = vnoise(p * 0.012 + TIME * 0.01) * 0.5 + vnoise(p * 0.05 - TIME * 0.03) * 0.5;
	vec3 body = mix(deep, mid, mott);
	ALBEDO = mix(body, sky, clamp(fres * 0.7, 0.0, 0.7)) * LIT;
	ROUGHNESS = mix(0.22, 0.10, calm);   // rougher far off, for the ripples too small to draw
	SPECULAR = 0.7;
	METALLIC = 0.0;
}
