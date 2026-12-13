#include "vv_city.h"
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void VVCity::_bind_methods() {
	ClassDB::bind_static_method("VVCity", D_METHOD("version"), &VVCity::version);
	ClassDB::bind_static_method("VVCity", D_METHOD("ribbon", "pts", "half", "y"), &VVCity::ribbon);
}

String VVCity::version() { return "vvcore 0.1"; }

PackedVector3Array VVCity::ribbon(const PackedVector2Array &pts, double half, double y) {
	PackedVector3Array out;
	const int64_t n = pts.size();
	if (n < 2) return out;
	out.resize((n - 1) * 6);
	Vector3 *w = out.ptrw();
	int64_t k = 0;
	for (int64_t i = 0; i < n - 1; i++) {
		const Vector2 a = pts[i], b = pts[i + 1];
		const Vector2 d = b - a;
		const real_t len = d.length();
		if (len < 0.001) continue;
		const Vector2 nrm = Vector2(-d.y, d.x) / len * half;  // matches Vector2.orthogonal() in GDScript
		const Vector3 a0(a.x + nrm.x, y, a.y + nrm.y), a1(a.x - nrm.x, y, a.y - nrm.y);
		const Vector3 b0(b.x + nrm.x, y, b.y + nrm.y), b1(b.x - nrm.x, y, b.y - nrm.y);
		w[k++] = a0; w[k++] = b0; w[k++] = a1;
		w[k++] = a1; w[k++] = b0; w[k++] = b1;
	}
	out.resize(k);
	return out;
}
