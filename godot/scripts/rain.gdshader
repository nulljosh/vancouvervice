shader_type spatial;
// Rain: streaks falling down a pair of open cylinders that follow the camera (main._weather). No particles,
// one draw call each, same on phones and the web. `amount` 0 dry .. 1 a West Coast downpour.
// Works in the mesh's own space (not UVs): angle round the ring picks a column, height in metres drives the fall.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform float amount = 0.0;
uniform float speed = 9.0;        // metres per second
uniform float cols = 220.0;       // columns round the ring
uniform float height = 22.0;      // the mesh's height, for the fade at its ends
varying vec3 lp;
float h(float x) { return fract(sin(x * 91.17) * 43758.5); }
void vertex() { lp = VERTEX; }
void fragment() {
	float a = atan(lp.x, lp.z) / 6.2831853 + 0.5;
	float c = floor(a * cols);
	float r = h(c);
	float period = mix(4.0, 7.0, r);                                                 // metres between drops in a column
	float y = fract((lp.y + TIME * speed * (0.85 + r * 0.3)) / period + r * 7.0);     // y grows upward, so + time falls
	float streak = smoothstep(0.0, 0.015, y) * (1.0 - smoothstep(0.015, 0.16, y));    // bright head at the bottom, a tail above
	float thin = 1.0 - smoothstep(0.03, 0.12, abs(fract(a * cols) - 0.5));  // hairlines: wider read as sticks on film
	float on = step(1.0 - amount * 0.85, h(c + 31.7));                                 // more columns rain as it gets heavier
	float ends = smoothstep(0.0, 0.15, lp.y / height + 0.5) * smoothstep(1.0, 0.85, lp.y / height + 0.5);
	ALBEDO = vec3(0.78, 0.82, 0.88);
	ALPHA = streak * thin * on * 0.38 * ends;
}
