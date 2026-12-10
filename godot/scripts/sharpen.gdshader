shader_type canvas_item;
// Contrast-adaptive sharpening over the 3D view (after a bilinear upscale the Mobile renderer can't FSR): a 5-tap
// unsharp mask whose strength backs off where the neighbourhood is already contrasty, so edges get crisp without halos.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap_anisotropic;
uniform float amount = 0.55;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 n = texture(screen, SCREEN_UV + vec2(0.0, -px.y)).rgb;
	vec3 s = texture(screen, SCREEN_UV + vec2(0.0, px.y)).rgb;
	vec3 e = texture(screen, SCREEN_UV + vec2(px.x, 0.0)).rgb;
	vec3 w = texture(screen, SCREEN_UV + vec2(-px.x, 0.0)).rgb;
	vec3 mn = min(c, min(min(n, s), min(e, w))); vec3 mx = max(c, max(max(n, s), max(e, w)));
	vec3 k = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(1e-4)), 0.0, 1.0)) * amount;  // AMD CAS-style adaptive weight
	vec3 sharp = (c * (1.0 + 4.0 * k) - (n + s + e + w) * k);
	COLOR = vec4(clamp(sharp, 0.0, 1.0), 1.0);
}
