shader_type spatial;
// Streets, sidewalks and paths, all from city.gd's strips and no textures. One material and one mesh a chunk: lane lines,
// stop bars and crosswalks are worked out per pixel from where the pixel sits on its road, so paint costs no triangles
// and never flickers against the asphalt.
// UV: metres across the road (+ is left of its direction) and along it.
// UV2.x: 0..1 asphalt, how much of the road's own wear shows (0 inside a junction, where two roads lie on each other and
// only the world-space part may show); 2 sidewalk; 3 path; 4 kerb stone. UV2.y: half width + 32 * lanes + 512 * marks.
uniform float fine = 1.0;   // 0 on the low preset and phones: no grain, cracks, joints or ironwork
#include "res://scripts/light.gdshaderinc"
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; NORMAL = vec3(0.0, 1.0, 0.0); }

float h2(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }  // sin-free, like building.gdshader
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float line(float d, float half_w, float fw) { return (1.0 - smoothstep(half_w - fw, half_w + fw, d)) * min(1.0, half_w * 2.0 / fw); }  // a painted line that thins out instead of breaking up
float dash(float s, float on, float len, float fw) {  // soft ends, a flat average once a dash is under a few pixels
	float x = abs(fract(s / len) - 0.5) * len;
	return mix(1.0 - smoothstep(on * 0.5 - fw, on * 0.5 + fw, x), on / len, smoothstep(0.25, 0.6, fw / len));
}

void fragment() {
	vec2 p = wp.xz; float x = UV.x, s = UV.y, kind = UV2.x;
	float fx = fwidth(x) * 0.7 + 1e-4, fs = fwidth(s) * 0.7 + 1e-4;
	float px = max(fwidth(p.x), fwidth(p.y));                 // metres a pixel covers, the long way
	float close = fine * (1.0 - smoothstep(0.03, 0.16, px));    // things a few centimetres across
	float big = vnoise(p * 0.043) * 0.6 + vnoise(p * 0.21) * 0.4;
	vec3 c; float rough = 0.93;
	if (kind < 1.5) {
		float t = clamp(kind, 0.0, 1.0);
		float code = UV2.y + 0.002; float marks = floor(code / 512.0); code -= marks * 512.0;
		float lanes = floor(code / 32.0); float hw = code - lanes * 32.0;
		c = mix(vec3(0.062, 0.066, 0.071), vec3(0.094, 0.098, 0.102), big);
		float e = hw - abs(x);                                  // metres to the kerb
		if (t > 0.01) {
			float part = h2(vec2(floor(s / 37.0), floor(hw * 7.0)));       // resurfaced a block at a time
			c *= mix(1.0, 0.82 + 0.34 * part, t);
			if (lanes > 0.5) {
				float lw = (2.0 * hw - 0.8) / lanes; float l = fract((x + hw - 0.4) / lw);
				float tyre = 1.0 - smoothstep(0.05, 0.16, abs(abs(l - 0.5) - 0.25));
				float oil = (1.0 - smoothstep(0.03, 0.17, abs(l - 0.5))) * (0.4 + 0.6 * vnoise(vec2(s * 0.09, floor((x + hw) / lw))));
				c *= 1.0 + t * (0.10 * tyre - 0.20 * oil);
				// where somebody dug: a darker rectangle with a sealed seam
				vec2 cell = vec2(floor((x + hw) / hw), floor(s / 15.0)); float r = h2(cell + floor(hw * 3.0));
				if (r > 0.62) {
					vec2 sz = vec2(mix(0.5, 1.1, h2(cell + 3.1)), mix(0.8, 3.2, h2(cell + 7.7)));
					vec2 d2 = abs(vec2(fract((x + hw) / hw) * hw, fract(s / 15.0) * 15.0) - vec2(hw * 0.5, mix(4.0, 11.0, h2(cell + 5.3)))) - sz;
					float d = max(d2.x, d2.y); float w = max(fx, fs);
					c *= 1.0 - t * (0.24 * (1.0 - smoothstep(-w, w, d)) + 0.30 * line(abs(d), 0.035, w));
				}
				// the gutter: a concrete pan against the kerb, a wet dirty line in it, and a drain every 42 m
				float pan = 1.0 - smoothstep(0.38 - fx, 0.38 + fx, e);
				vec3 conc = vec3(0.165, 0.168, 0.170) * (0.75 + 0.4 * vnoise(vec2(s * 0.35, sign(x) * 9.0)));
				c = mix(c, conc, pan * t * 0.85);
				c *= 1.0 - t * 0.55 * (1.0 - smoothstep(0.0, 0.16 + fx, e));
				if (fine > 0.5 && px < 0.12) {
					vec2 g = vec2(e - 0.27, abs(fract(s / 42.0 + 0.3) - 0.5) * 42.0);
					float drain = (1.0 - smoothstep(0.19, 0.21 + fx, abs(g.x))) * (1.0 - smoothstep(0.34, 0.36 + fs, g.y));
					c = mix(c, vec3(0.018) + 0.05 * step(0.45, fract(s * 11.0)), drain * t);
					vec2 mc = vec2(floor((x + hw - 0.4) / lw), floor(s / 33.0)); float mr = h2(mc + floor(hw * 5.0));
					if (mr > 0.45) {  // a manhole in the middle of the lane
						float md = length(vec2((l - 0.5) * lw, (fract(s / 33.0) - 0.2 - 0.6 * h2(mc + 1.9)) * 33.0)); float w = max(fx, fs);
						vec3 iron = vec3(0.052, 0.047, 0.044) * (0.7 + 0.6 * step(0.5, fract(x * 9.0)) * step(0.5, fract(s * 9.0)));
						c = mix(c, iron, (1.0 - smoothstep(0.33 - w, 0.33 + w, md)) * t);
						c = mix(c, c * 0.45, line(abs(md - 0.36), 0.022, w) * t);
					}
				}
			}
		}
		if (close > 0.01) {
			c *= 1.0 + close * 0.26 * (h2(floor(p * 34.0)) - 0.5);
			float a = abs(vnoise(p * 0.38 + 2.2 * vec2(vnoise(p * 0.9), vnoise(p * 0.9 + 40.0))) - 0.5);
			c *= 1.0 - 0.3 * close * (1.0 - smoothstep(0.002, 0.007, a)) * smoothstep(0.56, 0.7, vnoise(p * 0.07 + 11.0)) * smoothstep(0.4, 0.6, vnoise(p * 0.8 + 3.0));   // cracks, broken up so they never close into rings
		}
		if (marks > 0.5) {
			float white = 0.0, yellow = 0.0;
			if (marks > 3.5 && marks < 4.5) white = mix(1.0 - smoothstep(0.3 - fx, 0.3 + fx, abs(fract(x / 1.2) - 0.5) * 1.2), 0.5, smoothstep(0.3, 0.8, fx)) * step(0.55, e);  // crosswalk
			else if (marks > 4.5 && marks < 5.5) white = step(0.45, e);                                                // stop bars
			else if (marks > 8.5) white = step(0.45, e) * step(marks > 9.5 ? 0.12 : -100.0, x) * step(marks > 9.5 ? -100.0 : 0.12, -x);
			else if (marks > 2.5 && marks < 3.5) {  // a freeway carriageway: yellow by the median, white by the shoulder
				float ed = hw - 0.5; float lw = (2.0 * hw - 1.6) / lanes; float q = (hw - 0.8 - x) / lw; float j = floor(q + 0.5);
				yellow = line(abs(x - ed), 0.07, fx);
				white = max(line(abs(x + ed), 0.07, fx), step(0.5, j) * step(j, lanes - 0.5) * line(abs(q - j) * lw, 0.06, fx) * dash(s, 3.0, 12.0, fs));
			} else {
				float lw = (2.0 * hw - 0.8) / lanes; float q = (x + hw - 0.4) / lw; float j = floor(q + 0.5); float d = abs(q - j) * lw;
				float inner = step(0.5, j) * step(j, lanes - 0.5);
				float skip_line = dash(s, 3.0, 9.0, fs);
				bool oneway = (marks > 1.5 && marks < 2.5) || marks > 7.5;
				float held = marks > 7.5 ? 1.0 : (marks > 6.5 ? step(x, 0.0) : (marks > 5.5 ? step(0.0, x) : 0.0));   // no changing lanes just before the stop bar
				if (oneway) white = inner * line(d, 0.06, fx) * max(skip_line, held);
				else {
					float mid = lanes * 0.5; float even = step(fract(mid), 0.1);
					float centre = even > 0.5 ? step(abs(j - mid), 0.1) : step(abs(abs(j - mid) - 0.5), 0.1);   // an odd lane is the turning lane, yellow both sides
					float solid = lanes > 2.5 ? 1.0 : max(skip_line, held);
					float pair = lanes > 2.5 ? max(line(abs(d - 0.12), 0.05, fx), line(d, 0.17, fx) * smoothstep(0.1, 0.3, fx)) : line(d, 0.06, fx);
					yellow = inner * centre * pair * solid;
					white = inner * (1.0 - centre) * line(d, 0.06, fx) * max(skip_line, held);
				}
			}
			float worn = 0.92 - 0.55 * smoothstep(0.45, 0.8, vnoise(p * 1.7) * 0.55 + vnoise(p * 7.0) * 0.45);  // tyres scrub it off in places
			c = mix(c, vec3(0.50, 0.33, 0.05), yellow * worn);
			c = mix(c, vec3(0.46, 0.475, 0.48), white * worn);
			rough = mix(rough, 0.7, max(white, yellow));
		}
	} else if (kind < 3.5) {
		float hw = mod(UV2.y, 32.0); float walk = 1.0 - step(2.5, kind);
		float e = walk > 0.5 ? abs(x) - hw : hw - abs(x);          // metres in from the kerb, or from a path's edge
		c = mix(vec3(0.150, 0.155, 0.160), vec3(0.205, 0.210, 0.215), big);
		float a = walk > 0.5 ? (e - 0.17) / 1.115 : x / max(hw, 0.6); float b = s / 1.2;
		float slab = h2(vec2(floor(a) + sign(x) * 7.0, floor(b)));
		c *= mix(1.0, 0.90 + 0.18 * slab, 1.0 - smoothstep(0.3, 0.9, fs));
		if (fine > 0.5) {
			float jw = max(line(abs(fract(b + 0.5) - 0.5) * 1.2, 0.009, fs), line(abs(fract(a + 0.5) - 0.5) * 1.1, 0.009, fx));
			c *= 1.0 - 0.5 * jw;
			c *= 1.0 - 0.25 * close * step(0.93, h2(floor(p * 7.0))) * step(length(fract(p * 7.0) - 0.5), 0.22);   // gum
			c *= 1.0 + close * 0.14 * (h2(floor(p * 40.0)) - 0.5);
		}
		c *= 1.0 - 0.20 * smoothstep(0.5, 0.85, vnoise(p * 0.9));   // damp and dirt
		if (walk > 0.5) {
			float kerb = 1.0 - smoothstep(0.16 - fx, 0.16 + fx, e);
			c = mix(c, vec3(0.25, 0.255, 0.26) * (0.9 + 0.15 * vnoise(vec2(s * 0.5, 3.0))), kerb);
			c *= 1.0 - 0.45 * line(abs(e - 0.17), 0.012, fx) * fine;
			c *= 1.0 - 0.6 * (1.0 - smoothstep(0.0, 0.03 + fx, e));   // the kerb's face, in shade
		}
	} else c = vec3(0.25, 0.255, 0.26) * (0.85 + 0.2 * big);
	if (wet > 0.01) {  // rain: darker, and shining where water stands
		float pool = smoothstep(0.35, 0.7, vnoise(p * 0.13 + 5.0) * 0.7 + vnoise(p * 0.7) * 0.3);
		c *= mix(1.0, 0.62, wet); rough = mix(rough, mix(0.55, 0.12, pool), wet);
	}
	c = toned(c); ALBEDO = c; EMISSION = bounced(c, 1.0) * 0.6; ROUGHNESS = rough; SPECULAR = mix(0.25, 0.5, wet);
}
