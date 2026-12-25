#include "zd_effects.h"
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/vector3.hpp>

using namespace godot;

namespace zd {
namespace {

// One MultiMesh row per visible layer. Scaling applies along the local axes,
// the same way FireballViews._scaled does it before _row writes the transform.
struct Rows {
	PackedFloat32Array data;
	float *tail = nullptr;
	int next = 0;

	explicit Rows(int count) {
		data.resize(int64_t(count) * 12);
		tail = data.ptrw();
	}
	void put(const Vector2 &at, float height, const Vector3 &x, const Vector3 &z, const Vector3 &s) {
		float *row = tail + next;
		row[0] = x.x * s.x;
		row[1] = 0;
		row[2] = z.x * s.z;
		row[3] = at.x;
		row[4] = 0;
		row[5] = s.y;
		row[6] = 0;
		row[7] = height;
		row[8] = x.z * s.x;
		row[9] = 0;
		row[10] = z.z * s.z;
		row[11] = -at.y;
		next += 12;
	}
	void close(Array &result) {
		data.resize(next);
		result.push_back(data);
	}
};
} // namespace

Array ZdEffects::projectile_rows(const Array &ids, const Dictionary &before, const Dictionary &now,
		const Dictionary &velocity, const Dictionary &radius, const Dictionary &packed,
		const Dictionary &needles, const PackedFloat64Array &params) const {
	Array result;
	if (params.size() < 9 || ids.is_empty()) return result;
	const int grouped = params.size() >= 10 ? int(params[9]) : 0;
	const double f = params[0], size = params[1], tip = params[2], thickness = params[3];
	const double length = params[4], width = params[5];
	const bool thin = params[6] != 0, any_needles = !needles.is_empty(), has_pack = !packed.is_empty();
	const float height = float(params[7]);
	const double default_radius = params[8];
	const int count = ids.size();
	Rows cores(count), edges(count), trails(count);
	for (int i = 0; i < count; ++i) {
		const Variant &id = ids[i];
		const Vector2 p = now.get(id, Vector2());
		const Vector2 prev = before.get(id, p);
		const Vector2 at = prev.lerp(p, float(f));
		const Vector2 v = velocity.get(id, Vector2(1, 0));
		const Vector2 dir = v.length() > 0.00001 ? v.normalized() : Vector2(1, 0);
		const Vector3 x = Vector3(dir.x, 0, -dir.y).normalized();
		const Vector3 z = Vector3(-x.z, 0, x.x).normalized();
		const double r = double(radius.get(id, default_radius)) * size;
		const Vector3 dimensions{ float(r * tip), float(r), float(r) };
		const bool effect = i < grouped || (has_pack && packed.has(id));
		if (!effect || (any_needles && needles.has(id))) {
			cores.put(at, height, x, z, dimensions);
		}
		edges.put(at, height, x, z, dimensions * float(thickness));
		if (effect || (thin && (i & 1))) continue;
		const Vector2 back = at - dir * float(length * 0.5 + r * 0.6);
		const float span = float(r * 1.7 * width);
		trails.put(back, height, x, z, Vector3(float(length), span, span));
	}
	cores.close(result);
	edges.close(result);
	trails.close(result);
	return result;
}

} // namespace zd
