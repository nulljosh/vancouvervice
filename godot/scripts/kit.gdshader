shader_type spatial;
// Street furniture: one mesh holds every piece, each vertex tagged with its piece in UV.x, and each instance names the
// one it is (INSTANCE_CUSTOM.x). The others fold into a point, so a whole block of benches, bins, racks, meters and
// signs is a single draw call. Vertex colours, no textures.
#include "res://scripts/light.gdshaderinc"
void vertex() {
	if (abs(UV.x - INSTANCE_CUSTOM.x) > 0.5) VERTEX = vec3(0.0);
	COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * (0.7 + 0.6 * INSTANCE_CUSTOM.y), UV.y);   // UV.y: how much a part takes the instance's own shade
}
void fragment() {
	vec3 c = toned(COLOR.rgb); ALBEDO = c; EMISSION = bounced(c, 0.6);
	ROUGHNESS = 0.7; SPECULAR = 0.3;
}
