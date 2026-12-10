shader_type spatial;
// Traffic signal lamps: green, amber or red from the same 24 s cycle the traffic obeys (traffic.gd sig_state).
// Per lamp INSTANCE_CUSTOM: x = the junction's offset into the cycle, y = which axis it shows. sig_clock is
// action.clock, set by main.gd every frame.
render_mode unshaded, shadows_disabled;
global uniform float sig_clock;
varying vec2 sig;
void vertex() { sig = INSTANCE_CUSTOM.xy; }
void fragment() {
	float k = mod(sig_clock + sig.x, 24.0);
	int st;
	if (sig.y < 0.5) { st = k < 10.0 ? 0 : (k < 12.0 ? 1 : 2); }
	else { st = k < 12.0 ? 2 : (k < 22.0 ? 0 : 1); }
	vec3 c = st == 0 ? vec3(0.2, 1.0, 0.45) : (st == 1 ? vec3(1.0, 0.72, 0.1) : vec3(1.0, 0.18, 0.12));
	ALBEDO = c * 1.6;
}
