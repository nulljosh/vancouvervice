shader_type spatial;
render_mode cull_disabled;
// Facades from world position, no textures. UV carries (per-building seed, roof height).
// Each building picks its own floor height, bay width and glass; towers (40 m+) get curtain walls.
// Ground floors are shopfronts, the top gets a cornice, the base a contact shadow, and the window
// grid fades to its average colour in the distance so it never shimmers.
varying vec3 wpos;
varying vec3 wn;
varying vec2 info;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; info = UV; }

float h1(float x) { return fract(sin(x * 127.1 + 311.7) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Anti-aliased box: 1 inside [a, b], 0 outside, edges softened by the pixel footprint.
float band(float x, float a, float b, float fw) {
	return smoothstep(a - fw, a + fw, x) * (1.0 - smoothstep(b - fw, b + fw, x));
}

void fragment() {
	float seed = info.x, top = info.y;
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float tower = step(40.0, top);
	if (abs(wn.y) > 0.5) {
		// Roofs: darker, slightly mottled tar and gravel; towers keep a hint of their glass colour.
		float n = h2(floor(wpos.xz * 0.5));
		ALBEDO = mix(vec3(0.16, 0.17, 0.18), base * 0.5, 0.35 + 0.25 * tower) * (0.9 + 0.12 * n);
		ROUGHNESS = 0.95; SPECULAR = 0.2;
	} else {
		vec2 tang = normalize(vec2(-wn.z, wn.x));
		float along = dot(wpos.xz, tang);
		float fh = mix(3.1, 3.9, h1(seed)) - tower * 0.2;
		float bw = mix(1.9, 3.8, h1(seed + 1.7));
		float wfrac = mix(0.45, 0.75, h1(seed + 3.1));   // share of the bay that is glass
		float hfrac = mix(0.45, 0.65, h1(seed + 5.3));   // share of the floor that is glass
		if (tower > 0.5) { bw = mix(1.4, 2.2, h1(seed + 1.7)); wfrac = 0.88; hfrac = mix(0.72, 0.86, h1(seed + 5.3)); }
		float shop = step(h1(seed + 7.9), 0.7) * step(9.0, top) * (1.0 - tower * 0.3);
		float y = wpos.y;
		float fy = y / fh, fx = along / bw;
		float fwy = fwidth(fy), fwx = fwidth(fx);
		float ly = fract(fy), lx = fract(fx);
		float win = band(ly, 0.5 - hfrac * 0.5 + 0.08, 0.5 + hfrac * 0.5 + 0.08, fwy) * band(lx, 0.5 - wfrac * 0.5, 0.5 + wfrac * 0.5, fwx);
		win *= step(fh, y);                                      // no upper-floor windows on the ground floor
		win *= 1.0 - smoothstep(top - 0.9, top - 0.6, y);        // keep the cornice solid
		// Shopfront: tall glass between thin mullions, under a dark sign band.
		float sx = fract(along / (bw * 2.0));
		float sf = shop * band(y, 0.35, 3.0, fwidth(y)) * band(sx, 0.04, 0.96, fwidth(along / (bw * 2.0)));
		float sign = shop * band(y, 3.15, 3.75, fwidth(y));
		// Distant facades blend to the average so the grid never moires.
		float far = smoothstep(0.25, 0.6, max(fwx, fwy));
		win = mix(win, wfrac * hfrac * step(fh, y), far);
		// Per-window variation: blinds, lights, tint.
		vec2 cell = vec2(floor(fx), floor(fy));
		float r = h2(cell + seed * 97.0);
		vec3 glass = tower > 0.5 ? mix(base * 0.55, vec3(0.06, 0.09, 0.12), 0.35) : mix(vec3(0.05, 0.07, 0.1), vec3(0.07, 0.1, 0.1), h1(seed + 9.2));
		glass *= mix(0.8, 1.25, r * (1.0 - far));
		glass = mix(glass, vec3(0.45, 0.43, 0.4), step(0.9, r) * (1.0 - far) * (1.0 - tower));  // drawn blinds
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		glass += fres * vec3(0.22, 0.27, 0.32);
		vec3 wall = tower > 0.5 ? mix(vec3(0.42, 0.45, 0.48), base, 0.4) : base;
		wall *= 0.94 + 0.1 * h2(vec2(floor(fy), seed));          // floor-to-floor weathering
		float cornice = smoothstep(top - 0.9, top - 0.6, y) * step(y, top - 0.15);
		wall = mix(wall, wall * 0.72, cornice);
		wall = mix(wall, vec3(0.06, 0.065, 0.07), sign);
		float g = max(win, sf);
		vec3 col = mix(wall, sf > 0.5 ? vec3(0.08, 0.1, 0.11) + fres * 0.25 : glass, g);
		col *= mix(0.62, 1.0, smoothstep(0.0, 2.2, y));          // contact shadow at the street
		ALBEDO = col;
		ROUGHNESS = mix(0.85, 0.12, g);
		METALLIC = g * 0.3;
		SPECULAR = mix(0.35, 0.6, g);
	}
}
