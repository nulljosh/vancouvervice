shader_type spatial;
render_mode cull_disabled;
global uniform float night;  // main._daylight: 0 day .. 1 night
// Facades from world position, no textures. UV carries (per-building seed, roof height).
// Up close every window and shopfront shows a room traced behind the glass (interior mapping), with frames,
// mullions and sills; some low-rises are brick. All of it fades to flat colour with distance.
// Each building picks its own floor height, bay width and glass; towers (40 m+) get curtain walls.
// Ground floors are shopfronts, the top gets a cornice, the base a contact shadow, and the window
// grid fades to its average colour in the distance so it never shimmers.
varying vec3 wpos;
varying vec3 wn;
varying vec2 info;
varying vec2 edge;   // UV2: metres along the wall, wall length + 1000 per inside corner (see city.gd)
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; info = UV; edge = UV2; }

float h1(float x) { float y = fract(x * 0.1031); y *= y + 33.33; y *= y + y; return fract(y); }
float h2(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }  // sin-free: sin() hash streaks 30+ km out (Langley)
// Anti-aliased box: 1 inside [a, b], 0 outside, edges softened by the pixel footprint.
float band(float x, float a, float b, float fw) {
	return smoothstep(a - fw, a + fw, x) * (1.0 - smoothstep(b - fw, b + fw, x));
}

// Interior mapping: trace the view ray into a box room behind the glass (no geometry). p is where the ray enters,
// in metres across and up the opening; size is the room's width and height; r is the ray in facade space (z < 0 goes in).
vec3 room(vec3 r, vec2 p, vec2 size, float depth, float rs, float lit, float office) {
	vec3 inv = 1.0 / max(abs(r), vec3(1e-4)) * sign(r + vec3(1e-6));
	float tx = ((r.x > 0.0 ? size.x : 0.0) - p.x) * inv.x;
	float ty = ((r.y > 0.0 ? size.y : 0.0) - p.y) * inv.y;
	float tz = -depth * inv.z;
	float t = min(tx, min(ty, tz));
	vec3 hit = vec3(p, 0.0) + r * t;
	vec3 wallc = mix(vec3(0.52, 0.55, 0.58), mix(vec3(0.36, 0.45, 0.5), vec3(0.45, 0.38, 0.42), h1(rs + 2.0)), step(0.6, h1(rs + 1.0)));
	vec3 floorc = mix(vec3(0.2, 0.13, 0.08), vec3(0.22, 0.23, 0.25), step(0.5, h1(rs + 3.0)) + office);
	vec3 ceilc = vec3(0.66, 0.68, 0.7);
	vec3 c;
	if (t == tz) {
		c = wallc;
		vec2 uv = hit.xy / size;
		float furn = step(uv.y, mix(0.22, 0.38, h1(rs + 4.0))) * step(abs(uv.x - h1(rs + 5.0)), 0.3);  // a sofa, desk or shelf
		c = mix(c, mix(vec3(0.12, 0.13, 0.16), vec3(0.3, 0.16, 0.12), h1(rs + 6.0)), furn);
		float art = step(abs(uv.x - 0.5), 0.12) * step(abs(uv.y - 0.62), 0.1) * step(0.5, h1(rs + 7.0)) * (1.0 - office);
		c = mix(c, vec3(0.6, 0.3, 0.2) * h1(rs + 8.0) + 0.15, art);
	} else if (t == ty) {
		c = r.y > 0.0 ? ceilc : floorc;
		if (r.y > 0.0 && office > 0.5) c += step(0.82, fract(hit.x * 0.5)) * step(0.7, fract(hit.z * 0.4)) * 0.5;  // ceiling light panels
	} else {
		c = wallc * 0.85;
	}
	float deep = clamp(-hit.z / depth, 0.0, 1.0);
	vec3 light = mix(vec3(1.0, 0.84, 0.62), vec3(0.92, 0.97, 1.0), office);
	return c * mix(1.0, 0.5, deep) * mix(0.62, 1.1, lit) * mix(vec3(1.0), light, lit);  // daylight reaches unlit rooms too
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
		if (wn.y < 0.97) {  // a house's pitched roof: its own shingle colour in courses 25 cm apart
			float course = 0.8 + 0.2 * smoothstep(0.0, 0.12, fract(wpos.y * 4.0));
			ALBEDO = base * (0.85 + 0.15 * n) * course; ROUGHNESS = 0.9;
		}
	} else {
		vec2 tang = normalize(vec2(-wn.z, wn.x));
		float along = dot(wpos.xz, tang);
		float fh = mix(3.1, 3.9, h1(seed)) - tower * 0.2;
		float bw = mix(1.9, 3.8, h1(seed + 1.7));
		float wfrac = mix(0.45, 0.75, h1(seed + 3.1));   // share of the bay that is glass
		float hfrac = mix(0.45, 0.65, h1(seed + 5.3));   // share of the floor that is glass
		if (tower > 0.5) { bw = mix(1.4, 2.2, h1(seed + 1.7)); wfrac = 0.88; hfrac = mix(0.72, 0.86, h1(seed + 5.3)); }
		float shop = step(h1(seed + 7.9), 0.7) * step(9.0, top) * (1.0 - tower * 0.3);
		float brick = (1.0 - tower) * step(top, 28.0) * step(h1(seed + 11.0), 0.38);
		if (brick > 0.5) base = mix(vec3(0.2, 0.06, 0.04), vec3(0.3, 0.12, 0.07), h1(seed + 12.0));
		float y = wpos.y;
		float fy = y / fh, fx = along / bw;
		float fwy = fwidth(fy), fwx = fwidth(fx);
		float ly = fract(fy), lx = fract(fx);
		float win = band(ly, 0.5 - hfrac * 0.5 + 0.08, 0.5 + hfrac * 0.5 + 0.08, fwy) * band(lx, 0.5 - wfrac * 0.5, 0.5 + wfrac * 0.5, fwx);
		win *= step(fh, y);                                      // no upper-floor windows on the ground floor
		win *= 1.0 - smoothstep(top - 0.9, top - 0.6, y);        // keep the cornice solid
		// Corners: inside corners collect shadow, outside corners get a pier, and no window is cut in half by one.
		float fl = floor(edge.y / 1000.0 + 0.0001); float wl = edge.y - fl * 1000.0;
		float cs = mod(fl, 2.0), ce = step(1.5, fl);
		float d0 = edge.x, d1 = wl - edge.x, dc = min(d0, d1);
		float cfw = fwidth(edge.x);
		float margin = smoothstep(0.45 - cfw, 0.75 + cfw, dc);
		float pier = (1.0 - tower) * max((1.0 - cs) * (1.0 - smoothstep(0.3 - cfw, 0.3 + cfw, d0)), (1.0 - ce) * (1.0 - smoothstep(0.3 - cfw, 0.3 + cfw, d1)));
		float cao = 1.0 - 0.4 * max(cs * (1.0 - smoothstep(0.0, 1.6, d0)), ce * (1.0 - smoothstep(0.0, 1.6, d1)));
		// Shopfront: tall glass between thin mullions, under a dark sign band.
		float sx = fract(along / (bw * 2.0));
		float sf = shop * band(y, 0.35, 3.0, fwidth(y)) * band(sx, 0.04, 0.96, fwidth(along / (bw * 2.0)));
		float sign = shop * band(y, 3.15, 3.75, fwidth(y));
		// Distant facades blend to the average so the grid never moires.
		float far = smoothstep(0.1, 0.3, max(fwx, fwy));  // windows under ~5 px blend to their average early: lit/unlit per window read as static at night
		win = mix(win, wfrac * hfrac * step(fh, y), far) * margin;
		// Per-window variation: blinds, lights, tint.
		vec2 cell = vec2(floor(fx), floor(fy));
		float r = h2(cell + seed * 97.0);
		vec3 glass = tower > 0.5 ? mix(base * 0.55, vec3(0.06, 0.09, 0.12), 0.35) : mix(vec3(0.05, 0.07, 0.1), vec3(0.07, 0.1, 0.1), h1(seed + 9.2));
		glass *= mix(0.8, 1.25, r * (1.0 - far));
		glass = mix(glass, vec3(0.45, 0.43, 0.4), step(0.9, r) * (1.0 - far) * (1.0 - tower));  // drawn blinds
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		glass += fres * vec3(0.22, 0.27, 0.32) * mix(1.0, 0.15, night);
		// The view ray in facade space: x along the wall, y up, z out of it.
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 T = vec3(tang.x, 0.0, tang.y); vec3 Nw = normalize(vec3(wn.x, 0.0, wn.z));
		if (dot(Nw, vw) < 0.0) Nw = -Nw;  // some footprints wind inside out (cull is off): face the wall at the camera
		vec3 rd = vec3(dot(-vw, T), -vw.y, dot(-vw, Nw));
		float near = 1.0 - far;
		float x0 = 0.5 - wfrac * 0.5, y0 = 0.5 - hfrac * 0.5 + 0.08;
		float u = (lx - x0) / wfrac, v = (ly - y0) / hfrac;           // 0..1 across the window opening
		float lit = step(0.7 - 0.3 * night, h2(cell * 1.31 + seed * 13.0));  // more rooms on after dark
		if (near > 0.01 && win > 0.01 && rd.z < 0.0) {
			vec3 inside = room(rd, vec2(u * bw * wfrac, v * fh * hfrac), vec2(bw * wfrac, fh * hfrac), mix(3.5, 7.0, r), r * 31.0 + seed, lit, tower);
			vec3 sky = mix(vec3(0.5, 0.6, 0.72), vec3(0.2, 0.24, 0.3), clamp(-vw.y * 2.0 + 0.3, 0.0, 1.0)) * mix(1.0, 0.12, night);
			float F = 0.06 + 0.94 * pow(1.0 - clamp(dot(Nw, vw), 0.0, 1.0), 5.0) + tower * 0.18;
			vec3 tint = tower > 0.5 ? mix(vec3(1.0), base * 2.2, 0.5) : vec3(1.0);
			vec3 g2 = mix(inside * tint, sky * tint, clamp(F, 0.0, 1.0));
			g2 = mix(g2, vec3(0.45, 0.47, 0.5), step(0.9, r) * (1.0 - tower) * step(0.35, v));  // blinds half down
			glass = mix(glass, g2, near);
			EMISSION = inside * lit * (0.18 + 1.5 * night) * win * near;
		}
		EMISSION += vec3(1.0, 0.8, 0.55) * 0.22 * night * win * far;  // far off, a lit window is a warm dot: the average of on and off
		// Frames, a centre mullion on wide bays, and a stone sill under each window.
		float fu = fwidth(u), fv = fwidth(v);
		float frame = (1.0 - band(u, 0.05, 0.95, fu) * band(v, 0.07, 0.93, fv)) + step(2.6, bw) * (1.0 - tower) * band(u, 0.485, 0.515, fu);
		float sill = band(v, -0.09, 0.0, fv) * band(u, -0.04, 1.04, fu) * (1.0 - tower) * step(fh, y);
		vec3 wall = tower > 0.5 ? mix(vec3(0.42, 0.45, 0.48), base, 0.4) : base;
		if (brick > 0.5) {  // running bond, mortar lines fade out before they shimmer
			float by = y / 0.077; float bx = along / 0.23 + 0.5 * mod(floor(by), 2.0);
			float fine = 1.0 - smoothstep(0.15, 0.4, fwidth(by));
			float mortar = (1.0 - band(fract(bx), 0.05, 0.95, fwidth(bx)) * band(fract(by), 0.1, 0.9, fwidth(by))) * fine;
			wall *= 0.85 + 0.3 * h2(vec2(floor(bx), floor(by))) * fine;
			wall = mix(wall, vec3(0.32, 0.31, 0.3), mortar * 0.8);
		}
		wall *= 0.94 + 0.1 * h2(vec2(floor(fy), seed));          // floor-to-floor weathering
		float cornice = smoothstep(top - 0.9, top - 0.6, y) * step(y, top - 0.15);
		wall = mix(wall, wall * 0.72, cornice);
		wall = mix(wall, vec3(0.06, 0.065, 0.07), sign);
		wall = mix(wall, wall * 1.35 + 0.04, sill * near);
		wall = mix(wall, wall * 1.18 + 0.02, pier);
		sf *= margin;
		float g = max(win, sf);
		vec3 shopc = vec3(0.08, 0.1, 0.11) + fres * 0.25;
		if (sf > 0.01 && near > 0.01 && rd.z < 0.0) {  // shops: deep, bright and always lit
			vec3 si = room(rd, vec2(sx * bw * 2.0, y - 0.35), vec2(bw * 2.0, 2.65), 7.0, floor(along / (bw * 2.0)) + seed * 7.0, 1.0, 0.0);
			shopc = mix(shopc, mix(si * 0.8, vec3(0.45, 0.52, 0.6), 0.1 + 0.9 * pow(1.0 - clamp(dot(Nw, vw), 0.0, 1.0), 5.0)), near);
			EMISSION += si * (0.1 + 0.6 * night) * sf * near;
		}
		vec3 col = mix(wall, sf > 0.5 ? shopc : glass, g);
		col = mix(col, vec3(0.1, 0.11, 0.12), frame * win * near * 0.9);
		col *= mix(0.62, 1.0, smoothstep(0.0, 2.2, y));          // contact shadow at the street
		col *= cao * mix(0.86, 1.0, smoothstep(2.0, 24.0, y));   // street canyons get less sky than rooftops
		ALBEDO = col;
		ROUGHNESS = mix(0.85, 0.12, g);
		METALLIC = g * 0.3;
		SPECULAR = mix(0.35, 0.6, g);
	}
}
