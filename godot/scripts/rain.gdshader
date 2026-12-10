shader_type spatial;
// Rain: streaks scrolling down a pair of open cylinders that follow the camera (main._weather). No particles,
// one draw call each, same on phones and the web. `amount` 0 dry .. 1 a West Coast downpour.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform float amount = 0.0;
uniform float speed = 9.0;
uniform float cols = 220.0;
float h(float x) { return fract(sin(x * 91.17) * 43758.5); }
void fragment() {
	float c = floor(UV.x * cols);
	float r = h(c);
	float y = fract(UV.y * (3.0 + r * 2.0) + TIME * speed * (0.8 + r * 0.4) / 30.0 + r * 7.0);
	float streak = smoothstep(0.0, 0.02, y) * (1.0 - smoothstep(0.02, 0.09, y));      // a short bright head, then nothing
	float thin = 1.0 - smoothstep(0.08, 0.32, abs(fract(UV.x * cols) - 0.5));
	float on = step(1.0 - amount * 0.85, h(c + 31.7));                                   // more columns rain as it gets heavier
	ALBEDO = vec3(0.78, 0.82, 0.88);
	ALPHA = streak * thin * on * 0.45 * smoothstep(0.0, 0.15, UV.y) * smoothstep(1.0, 0.85, UV.y);
}
