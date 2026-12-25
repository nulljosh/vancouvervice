shader_type spatial;
// Anything of one plain colour: awnings, balcony slabs, trunks, firs, fields. Godot's standard material reads vertex
// and instance colours as sRGB in the apps but as linear light in the browser, where every one of them came out washed
// pale; doing the conversion here makes both renderers agree.
#include "res://scripts/light.gdshaderinc"
uniform vec3 tone = vec3(1.0);   // a colour for the whole mesh, sRGB like the vertices'
uniform float shy = 0.0;         // trunks: gone when the camera is this close, so one never fills the screen
void vertex() {
	if (shy > 0.0 && distance(CAMERA_POSITION_WORLD.xz, MODEL_MATRIX[3].xz) < shy) VERTEX = vec3(0.0);
}
void fragment() {
	vec3 c = toned(lin(COLOR.rgb * tone));
	ALBEDO = c; EMISSION = bounced(c, 0.6) * 0.8;
	ROUGHNESS = 0.9; SPECULAR = 0.2;
}
