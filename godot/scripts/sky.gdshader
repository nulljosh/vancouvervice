shader_type sky;
// Vancouver sky: a horizon-to-zenith gradient, the sun with its glow, and a deck of cumulus drawn
// from layered noise on a flat cloud plane. No TIME, so the radiance map (ambient and reflections)
// only rebuilds when main.gd changes a uniform (dusk, drift).
uniform vec3 top_color : source_color = vec3(0.31, 0.5, 0.71);
uniform vec3 horizon_color : source_color = vec3(0.77, 0.83, 0.89);
uniform vec3 ground_color : source_color = vec3(0.33, 0.35, 0.36);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.99, 0.97);
uniform vec3 cloud_shade : source_color = vec3(0.6, 0.65, 0.72);
uniform float cover = 0.55;       // 0 clear .. 1 overcast
uniform vec2 drift = vec2(0.0);   // cloud offset, nudged now and then
uniform float energy = 1.0;
uniform float stars = 0.0;      // 0 day .. 1 a clear night

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + vec2(17.1, 9.2); a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float up = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.4));
	col = mix(col, ground_color, smoothstep(0.0, -0.08, up));
	vec3 L = LIGHT0_DIRECTION;
	float s = max(dot(d, L), 0.0);
	vec3 sunc = LIGHT0_COLOR;
	if (stars > 0.0 && up > 0.05) {  // a few stars, faint toward the city glow on the horizon
		vec2 g = floor(d.xz / (up + 0.25) * 220.0);
		col += vec3(0.9, 0.93, 1.0) * step(0.9975, hash(g)) * stars * smoothstep(0.05, 0.45, up) * 0.9;
	}
	col += sunc * (pow(s, 600.0) * 1.2 + pow(s, 24.0) * 0.18 + pow(s, 4.0) * 0.05) * step(-0.02, up);
	if (up > 0.0) {
		vec2 uv = d.xz / (up + 0.12) * 1.3 + drift;
		float n = fbm(uv);
		float th = 1.0 - cover;
		float dens = smoothstep(th, th + 0.28, n);
		float lit = clamp(0.55 + (n - fbm(uv + L.xz * 0.25)) * 3.0, 0.0, 1.0);   // lighter where the cloud thins toward the sun
		vec3 cc = mix(cloud_shade, cloud_light, lit);
		cc += sunc * pow(s, 10.0) * (1.0 - dens) * 0.6;                     // silver edges near the sun
		dens *= smoothstep(0.0, 0.18, up);                                  // thin out into the haze
		col = mix(col, cc, dens * 0.95);
		col = mix(col, horizon_color, (1.0 - smoothstep(0.0, 0.1, up)) * 0.5);
	}
	COLOR = col * energy;
}
