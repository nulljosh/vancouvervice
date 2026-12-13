#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>

namespace godot {

// City meshing hot paths, called from city.gd when the extension is loaded (ClassDB.class_exists("VVCity")).
// Every function has a GDScript twin in city.gd: the web build and any platform without this library use that.
class VVCity : public RefCounted {
	GDCLASS(VVCity, RefCounted)

protected:
	static void _bind_methods();

public:
	static String version();
	// A flat ribbon along a polyline at height y: two triangles per segment, `half` metres either side.
	static PackedVector3Array ribbon(const PackedVector2Array &pts, double half, double y);
};

} // namespace godot

