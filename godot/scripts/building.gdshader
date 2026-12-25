shader_type spatial;
render_mode cull_disabled;
uniform float fine = 1.0;    // 0 on the low preset and phones: no brick, siding, streaks or goods in the shops
// Facades from world position, no textures. UV carries (per-building seed, roof height; -1 marks plant on a roof).
// Up close every window and shopfront is set back into the wall and shows a room traced behind the glass (interior
// mapping), with frames, mullions and sills; some low-rises are brick, houses are lapped siding with white trim and a
// front door. Glass mirrors a sky and the block across the street, each pane tilted a hair differently. All of it fades
// to flat colour with distance.
// Each building picks its own floor height, bay width and glass; towers (40 m+) get curtain walls.
// Ground floors are shopfronts, the top gets a cornice, the base a contact shadow, and the window
// grid fades to its average colour in the distance so it never shimmers.
#include "res://scripts/light.gdshaderinc"
varying vec3 wpos;
varying flat vec3 wn;     // flat: these feed hashes, and a hair of interpolation error turned whole panes to static
varying flat vec2 info;
varying vec2 edge;   // UV2: metres along the wall, wall length + 1000 per inside corner (see city.gd)
varying flat float span;   // UV2.y again, the same for the whole wall
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; info = UV; edge = UV2; span = UV2.y; }

float h1(float x) { float y = fract(x * 0.1031); y *= y + 33.33; y *= y + y; return fract(y); }
float h2(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }  // sin-free: sin() hash streaks 30+ km out (Langley)
// Anti-aliased box: 1 inside [a, b], 0 outside, edges softened by the pixel footprint.
float band(float x, float a, float b, float fw) {
	return smoothstep(a - fw, a + fw, x) * (1.0 - smoothstep(b - fw, b + fw, x));
}

// Interior mapping: trace the view ray into a box room behind the glass (no geometry). p is where the ray enters,
// in metres across and up the opening; size is the room's width and height; r is the ray in facade space (z < 0 goes in).
vec3 room(vec3 r, vec2 p, vec2 size, float depth, float rs, float lit, float office, float goods) {
	vec3 inv = 1.0 / max(abs(r), vec3(1e-4)) * sign(r + vec3(1e-6));
	float tx = ((r.x > 0.0 ? size.x : 0.0) - p.x) * inv.x;
	float ty = ((r.y > 0.0 ? size.y : 0.0) - p.y) * inv.y;
	float tz = -depth * inv.z;
	float t = min(tx, min(ty, tz));
	vec3 hit = vec3(p, 0.0) + r * t;
	vec3 wallc = mix(vec3(0.52, 0.55, 0.58), mix(vec3(0.36, 0.45, 0.5), vec3(0.45, 0.38, 0.42), h1(rs + 2.0)), step(0.6, h1(rs + 1.0)));
	vec3 floorc = mix(vec3(0.2, 0.13, 0.08), vec3(0.22, 0.23, 0.25), step(0.5, h1(rs + 3.0)) + office);
	vec3 ceilc = vec3(0.5, 0.52, 0.54);
	vec3 c;
	if (tz <= tx && tz <= ty) {
		c = wallc;
		vec2 uv = hit.xy / size;
		float furn = step(uv.y, mix(0.22, 0.38, h1(rs + 4.0))) * step(abs(uv.x - h1(rs + 5.0)), 0.3);  // a sofa, desk or shelf
		c = mix(c, mix(vec3(0.12, 0.13, 0.16), vec3(0.3, 0.16, 0.12), h1(rs + 6.0)), furn);
		float art = step(abs(uv.x - 0.5), 0.12) * step(abs(uv.y - 0.62), 0.1) * step(0.5, h1(rs + 7.0)) * (1.0 - office);
		c = mix(c, vec3(0.6, 0.3, 0.2) * h1(rs + 8.0) + 0.15, art);
		if (goods > 0.5) {  // a shop's back wall: shelves of stock, a counter in front
			vec2 g = vec2(hit.x / 0.42, hit.y / 0.45); float k = h2(floor(g) + rs);
			vec3 stock = mix(mix(vec3(0.34, 0.12, 0.09), vec3(0.08, 0.17, 0.26), step(0.33, k)), mix(vec3(0.42, 0.42, 0.40), vec3(0.12, 0.24, 0.15), step(0.8, k)), step(0.55, k));
			float on = step(0.12, fract(g.y)) * step(fract(g.y), 0.25 + 0.65 * h1(k * 91.0)) * step(0.06, fract(g.x)) * step(uv.y, 0.8);
			c = mix(c, mix(wallc * 0.45, stock, on), step(uv.y, 0.82));
		}
	} else if (ty <= tx) {
		c = r.y > 0.0 ? ceilc : floorc;
		if (r.y > 0.0 && office > 0.5) c += step(0.82, fract(hit.x * 0.5)) * step(0.7, fract(hit.z * 0.4)) * 0.5;  // ceiling light panels
	} else {
		c = wallc * 0.85;
	}
	float deep = clamp(-hit.z / depth, 0.0, 1.0);
	vec3 light = mix(vec3(1.0, 0.84, 0.62), vec3(0.92, 0.97, 1.0), max(office, goods * 0.6));
	return c * mix(1.0, 0.5, deep) * mix(0.62, 1.1, lit) * mix(vec3(1.0), light, lit);  // daylight reaches unlit rooms too
}

// What a pane mirrors: the sky going up, and below it the uneven roof line of whatever stands across the street.
vec3 mirrored(vec3 r, float soft) {
	float a = atan(r.x, r.z) * 5.0; float i = floor(a); float f = fract(a);
	float roof = mix(h1(i), h1(i + 1.0), smoothstep(0.96 - soft, 1.0, f)) * 0.34 + 0.05;
	vec3 sky = mix(vec3(0.50, 0.58, 0.66), vec3(0.13, 0.25, 0.42), smoothstep(0.0, 0.75, r.y));
	vec3 block = mix(vec3(0.055, 0.065, 0.078), vec3(0.13, 0.14, 0.15), h1(i + 7.0));
	return mix(block, sky, smoothstep(roof - 0.01 - soft, roof + 0.01 + soft, r.y)) * mix(1.0, 0.07, night);
}

void fragment() {
	float seed = info.x, top = info.y;
	vec3 base = pow(COLOR.rgb, vec3(2.2)) * 0.62;  // paint and concrete are never as bright as their swatch
	float tower = step(40.0, top);
	if (abs(wn.y) > 0.5) {
		// Roofs: darker, slightly mottled tar and gravel; towers keep a hint of their glass colour.
		float n = h2(floor(wpos.xz * 0.5));
		vec3 deck = mix(vec3(0.075, 0.08, 0.085), vec3(0.23, 0.24, 0.25), step(0.55, h1(seed + 31.0)));   // tar and gravel, or a pale membrane
		float seam = 1.0 - smoothstep(0.02, 0.05 + fwidth(wpos.x), abs(fract(wpos.x / 2.0) - 0.5) * 2.0);
		ALBEDO = mix(deck, base * 0.5, 0.2) * (0.86 + 0.2 * n) * (1.0 - 0.2 * seam * (1.0 - smoothstep(0.1, 0.5, fwidth(wpos.x))));
		ROUGHNESS = 0.95; SPECULAR = 0.2;
		if (wn.y < 0.97) {  // a house's pitched roof: its own shingle colour in courses 25 cm apart
			float course = 0.8 + 0.2 * smoothstep(0.0, 0.12, fract(wpos.y * 4.0));
			ALBEDO = base * (0.85 + 0.15 * n) * course; ROUGHNESS = 0.9;
		}
		ALBEDO = toned(ALBEDO); EMISSION = bounced(ALBEDO, 1.0) * 0.5;
	} else if (top < 0.0) {  // lift housings, air handlers and a tower's crown: grey metal louvres
		float lv = fract(wpos.y / 0.3); float f = fwidth(wpos.y / 0.3);
		ALBEDO = mix(vec3(0.17, 0.18, 0.19), vec3(0.26, 0.27, 0.28), h1(seed + 3.0)) * mix(0.72 + 0.28 * smoothstep(0.1, 0.5, lv), 0.88, smoothstep(0.2, 0.6, f));
		ROUGHNESS = 0.8; SPECULAR = 0.3; ALBEDO = toned(ALBEDO); EMISSION = bounced(ALBEDO, 1.0);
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
		float house = step(top, 12.0) * (1.0 - shop) * (1.0 - brick);
		if (brick > 0.5) base = mix(mix(vec3(0.125, 0.058, 0.044), vec3(0.20, 0.105, 0.078), h1(seed + 12.0)), vec3(0.17, 0.165, 0.16), step(0.72, h1(seed + 14.0)));  // rust, plum, or old grey
		float y = wpos.y;
		float fy = y / fh, fx = along / bw;
		float fwy = fwidth(fy), fwx = fwidth(fx);
		float ly = fract(fy), lx = fract(fx);
		float win = band(ly, 0.5 - hfrac * 0.5 + 0.08, 0.5 + hfrac * 0.5 + 0.08, fwy) * band(lx, 0.5 - wfrac * 0.5, 0.5 + wfrac * 0.5, fwx);
		float wl0 = mod(span + 0.1, 1000.0) - 0.1;
		float door = house * step(5.0, wl0) * step(h1(floor(wl0 * 9.0) + seed * 50.0), 0.5) * (1.0 - step(0.62, abs(edge.x - wl0 * 0.38))) * step(y, 2.35);  // a front door, and clear wall around it
		float low = mix(step(1.05 - tower * 0.6, y), step(fh, y), shop);  // no windows behind a shopfront
		win *= low * (1.0 - house * step(5.0, wl0) * step(h1(floor(wl0 * 9.0) + seed * 50.0), 0.5) * step(abs(edge.x - wl0 * 0.38), 1.1) * step(y, 2.7));
		win *= 1.0 - smoothstep(top - 0.9, top - 0.6, y);        // keep the cornice solid
		// Corners: inside corners collect shadow, outside corners get a pier, and no window is cut in half by one.
		float fl = floor(span / 1000.0 + 0.0001); float wl = span - fl * 1000.0;
		float cs = mod(fl, 2.0), ce = step(1.5, fl);
		float d0 = edge.x, d1 = wl - edge.x, dc = min(d0, d1);
		float cfw = fwidth(edge.x);
		float margin = smoothstep(0.45 - cfw, 0.75 + cfw, dc);
		float pier = (1.0 - tower) * max((1.0 - cs) * (1.0 - smoothstep(0.3 - cfw, 0.3 + cfw, d0)), (1.0 - ce) * (1.0 - smoothstep(0.3 - cfw, 0.3 + cfw, d1)));
		float cao = 1.0 - 0.4 * max(cs * (1.0 - smoothstep(0.0, 1.6, d0)), ce * (1.0 - smoothstep(0.0, 1.6, d1)));
		// Shopfront: tall glass between thin mullions, under a dark sign band.
		float sx = fract(along / (bw * 2.0));
		float sf = shop * band(y, 0.35, 3.0, fwidth(y)) * band(sx, 0.04, 0.96, fwidth(along / (bw * 2.0)));
		// Distant facades blend to the average so the grid never moires.
		float far = smoothstep(0.1, 0.3, max(fwx, fwy));  // windows under ~5 px blend to their average early: lit/unlit per window read as static at night
		win = mix(win, wfrac * hfrac * low, far) * margin;
		// Per-window variation: blinds, lights, tint.
		vec2 cell = vec2(floor(fx), floor(fy));
		float r = h2(cell + seed * 97.0);
		vec3 glass = tower > 0.5 ? mix(base * 0.55, vec3(0.06, 0.09, 0.12), 0.35) : mix(vec3(0.05, 0.07, 0.1), vec3(0.07, 0.1, 0.1), h1(seed + 9.2));
		glass *= mix(0.8, 1.25, r * (1.0 - far));
		glass = mix(glass, vec3(0.27, 0.28, 0.29), step(0.9, r) * (1.0 - far) * (1.0 - tower));  // drawn blinds
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		// The view ray in facade space: x along the wall, y up, z out of it.
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 T = vec3(tang.x, 0.0, tang.y); vec3 Nw = normalize(vec3(wn.x, 0.0, wn.z));
		if (dot(Nw, vw) < 0.0) Nw = -Nw;  // some footprints wind inside out (cull is off): face the wall at the camera
		vec3 rd = vec3(dot(-vw, T), -vw.y, dot(-vw, Nw));
		float near = 1.0 - far;
		float x0 = 0.5 - wfrac * 0.5, y0 = 0.5 - hfrac * 0.5 + 0.08;
		float u = (lx - x0) / wfrac, v = (ly - y0) / hfrac;           // 0..1 across the window opening
		float lit = step(0.7 - 0.3 * night, h2(cell * 1.31 + seed * 13.0));  // more rooms on after dark
		// Set the glass back into the wall: follow the ray to the pane, and where it meets the side, head or sill first, show that.
		vec2 open = vec2(bw * wfrac, fh * hfrac); float reveal = 0.0; float shade = 1.0;
		float deep = mix(0.24, 0.05, tower) * near;
		float u0 = u, v0 = v;
		if (rd.z < -0.02 && win > 0.01 && deep > 0.01) {
			vec2 q = vec2(u, v) * open + rd.xy / -rd.z * deep;
			vec2 over = max(-q, q - open); reveal = step(0.0, max(over.x, over.y));
			shade = over.y > over.x ? (q.y > 0.0 ? 0.42 : 1.15) : 0.72;                 // head in shade, sill catching light, sides between
			u = clamp(q.x / open.x, 0.0, 1.0); v = clamp(q.y / open.y, 0.0, 1.0);
		}
		// Panes: each leans by up to a degree or so, which is what breaks a tower's reflection up.
		vec3 tilt = normalize(Nw + (T * (r - 0.5) + vec3(0.0, h1(r * 77.0) - 0.5, 0.0)) * mix(0.05, 0.11, tower) * (1.0 - far));
		vec3 sky = win + sf > 0.01 ? mirrored(reflect(-vw, tilt), 0.03 + 0.25 * far) : vec3(0.0);
		glass = mix(glass, sky, clamp(0.10 + 0.32 * tower + fres * 0.6, 0.0, 0.9));
		if (near > 0.01 && win > 0.01 && rd.z < 0.0) {
			vec3 inside = room(rd, vec2(u, v) * open, open, mix(3.5, 7.0, r), r * 31.0 + seed, lit, tower, 0.0);
			float F = 0.06 + 0.94 * pow(1.0 - clamp(dot(Nw, vw), 0.0, 1.0), 5.0) + tower * 0.30;
			vec3 tint = tower > 0.5 ? mix(vec3(1.0), base * 2.2, 0.5) : vec3(1.0);
			vec3 g2 = mix(inside * tint * 0.8, sky, clamp(F, 0.0, 1.0));
			g2 = mix(g2, vec3(0.30, 0.31, 0.33), step(0.9, r) * (1.0 - tower) * step(0.35, v));  // blinds half down
			g2 *= 1.0 - 0.45 * smoothstep(0.80, 1.0, v0) * (1.0 - tower);  // the head's shadow on the glass
			glass = mix(glass, g2, near);
			EMISSION = inside * lit * (0.10 + 1.2 * night) * win * near * (1.0 - reveal);
		}
		EMISSION += vec3(1.0, 0.8, 0.55) * 0.22 * night * win * far;  // far off, a lit window is a warm dot: the average of on and off
		// Frames, a centre mullion on wide bays, and a stone sill under each window.
		float fu = fwx / wfrac, fv = fwy / hfrac;
		float frame = (1.0 - band(u, 0.05, 0.95, fu) * band(v, 0.07, 0.93, fv)) + step(2.6, bw) * (1.0 - tower) * band(u, 0.485, 0.515, fu);
		float sill = band(v0, -0.09, 0.0, fv) * band(u0, -0.04, 1.04, fu) * (1.0 - tower) * low;
		float trim = house * band(v0, -0.10, 1.09, fv) * band(u0, -0.07, 1.07, fu) * low;  // painted boards round a house's windows
		vec3 wall = tower > 0.5 ? mix(vec3(0.21, 0.23, 0.25), base, 0.4) : base;
		if (brick > 0.5) {  // running bond, mortar lines fade out before they shimmer
			float by = y / 0.077; float bx = along / 0.23 + 0.5 * mod(floor(by), 2.0);
			float sharp = fine * (1.0 - smoothstep(0.15, 0.4, fwidth(by)));
			float mortar = (1.0 - band(fract(bx), 0.05, 0.95, fwidth(bx)) * band(fract(by), 0.1, 0.9, fwidth(by))) * sharp;
			wall *= 0.85 + 0.3 * h2(vec2(floor(bx), floor(by))) * sharp;
			wall = mix(wall, wall * 0.6 + 0.045, mortar * 0.8);
		} else if (house > 0.5) {  // lapped boards: each throws a thin shadow on the next
			float lap = y / 0.19; float lf = fwidth(lap);
			wall *= mix(0.92, 0.80 + 0.22 * smoothstep(0.0, 0.3, fract(lap)), fine * (1.0 - smoothstep(0.25, 0.7, lf)));
		} else if (tower < 0.5) {  // concrete and render: a joint at every floor
			wall *= 1.0 - 0.22 * (1.0 - smoothstep(0.012, 0.012 + fwy, min(ly, 1.0 - ly))) * step(fh * 0.6, y);
		}
		if (fine > 0.5 && near > 0.01 && tower < 0.5) {  // rain runs off the sills and down the wall
			float run = h2(vec2(floor(along / 0.07), seed + floor(fy))); float under = 1.0 - smoothstep(0.0, 0.15 + 0.7 * fract(run * 17.0), abs(ly - (y0 - 0.02)) * fh * step(ly, y0) + step(y0, ly) * 9.0);
			wall *= 1.0 - 0.16 * near * step(0.5, run) * under * band(u0, 0.0, 1.0, fu);
		}
		wall *= 0.94 + 0.1 * h2(vec2(floor(fy), seed));          // floor-to-floor weathering
		float cornice = smoothstep(top - 0.9, top - 0.6, y) * step(y, top - 0.15);
		wall = mix(wall, wall * 0.72, cornice);
		// Every shop has its own front: a painted fascia and base, some dark, some a colour, none of them loud.
		float unit = floor(along / (bw * 2.0)); float uh = h2(vec2(unit, seed * 41.0));
		vec3 paint = uh < 0.34 ? vec3(0.030, 0.033, 0.038) : (uh < 0.5 ? vec3(0.030, 0.075, 0.060) : (uh < 0.64 ? vec3(0.030, 0.055, 0.105) : (uh < 0.76 ? vec3(0.150, 0.034, 0.030) : (uh < 0.88 ? vec3(0.27, 0.28, 0.29) : vec3(0.055, 0.115, 0.135)))));
		float front = shop * step(y, 3.8);
		wall = mix(wall, mix(wall * 0.55, paint, 1.0 - far), front);
		wall *= 1.0 - 0.5 * front * band(y, 3.72, 3.80, fwidth(y)) * near;
		wall = mix(wall, wall * 1.3 + 0.035, sill * near);
		wall = mix(wall, vec3(0.36, 0.37, 0.38), trim * near);
		wall = mix(wall, wall * shade, reveal * win * near);
		wall = mix(wall, wall * 1.18 + 0.02, pier);
		sf *= margin;
		vec3 shopc = mix(vec3(0.07, 0.085, 0.095), sky, 0.12 + 0.6 * fres);
		if (shop > 0.5 && y < 3.2) {
			// The door: at one end of each front, recessed, down to the ground. Beside it glass over a painted base, a transom above.
			float W = bw * 2.0; float mx = sx * W; float side = step(0.5, fract(uh * 13.0)); float dx = side > 0.5 ? mx - 0.35 : W - 0.35 - mx;
			float fm = fwx * bw; float ym = fwidth(y);
			float dr = band(dx, 0.0, 1.05, fm) * band(y, 0.04, 2.35, ym) * step(3.4, W);
			float back = mix(0.16, 0.75, dr) * near;
			sf = max(sf, dr * margin);
			vec2 sp = vec2(mx, y);
			if (rd.z < -0.02) sp += rd.xy / -rd.z * back;
			float hidden = max(step(sp.x, 0.10), step(W - 0.10, sp.x)) * (1.0 - dr) + dr * step(2.35, sp.y);   // the ray met the jamb or the door's soffit
			float bars = max(1.0 - band(abs(sp.x - W * 0.5), 0.028, W, fm), 1.0 - band(abs(y - 2.42), 0.03, 9.0, ym)) * (1.0 - dr);
			float lx2 = side > 0.5 ? sp.x - 0.35 : W - 0.35 - sp.x;
			float leaf = dr * (1.0 - band(lx2, 0.11, 0.94, fm) * band(sp.y, 0.28, 2.24, ym) + band(lx2, 0.80, 0.86, fm) * band(sp.y, 0.85, 1.35, ym));
			if (sf > 0.01 && near > 0.01 && rd.z < 0.0) {  // shops: deep, bright and always lit
				vec3 si = room(rd, vec2(clamp(sp.x, 0.0, W), clamp(sp.y - 0.05, 0.0, 2.95)), vec2(W, 2.95), 6.0, unit + seed * 7.0, 1.0, 0.0, fine);
				float F = 0.07 + 0.93 * pow(1.0 - clamp(dot(Nw, vw), 0.0, 1.0), 5.0);
				shopc = mix(shopc, mix(si * 0.55, sky, clamp(F, 0.0, 1.0)), near);
				float clear = near * (1.0 - max(max(bars, leaf), hidden));
				EMISSION += si * (0.10 + 0.55 * night) * sf * clear;
				shopc = mix(shopc, paint * 0.9 + 0.012, near * max(bars, leaf)); shopc = mix(shopc, paint * 0.5, near * hidden);
			}
			shopc *= 1.0 - 0.4 * near * smoothstep(2.5, 3.0, y);
		}
		float g = max(win * (1.0 - reveal), sf);
		vec3 col = mix(wall, sf > 0.5 ? shopc : glass, g);
		col = mix(col, mix(vec3(0.045, 0.05, 0.055), vec3(0.34, 0.35, 0.36), house), frame * win * near * 0.9 * (1.0 - reveal));
		if (door > 0.5 && near > 0.01) {  // a painted panel door in a white frame
			float dd = abs(edge.x - wl0 * 0.38); vec3 dc = 0.5 * mix(mix(vec3(0.16, 0.03, 0.03), vec3(0.03, 0.09, 0.14), step(0.4, h1(seed + 17.0))), vec3(0.05, 0.12, 0.08), step(0.75, h1(seed + 17.0)));
			float panel = band(dd, 0.08, 0.34, cfw) * max(band(y, 0.35, 0.95, cfw), band(y, 1.15, 1.95, cfw));
			dc *= 1.0 - 0.3 * panel; dc = mix(dc, vec3(0.36, 0.37, 0.38), max(step(0.47, dd), step(2.18, y)));
			col = mix(col, dc, near); g *= 1.0 - near;
		}
		// Feet: the bottom of a wall is splashed and gets the least light; a street canyon sees less sky than a roof.
		col *= mix(0.55, 1.0, smoothstep(0.0, 0.5, y)) * mix(0.80, 1.0, smoothstep(0.0, 3.0, y)) * mix(0.84, 1.0, smoothstep(2.0, 24.0, y)) * cao;
		col = toned(col); ALBEDO = col;
		EMISSION += bounced(col, smoothstep(0.0, 18.0, y)) * (1.0 - 0.5 * g);
		ROUGHNESS = mix(0.85, 0.16, g);
		SPECULAR = mix(0.35, 0.6, g);
	}
}
