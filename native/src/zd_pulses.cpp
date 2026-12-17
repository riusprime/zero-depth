#include "zd_crowd.h"

#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/transform3d.hpp>

using namespace godot;

namespace zd {

namespace {
// MultiMesh TRANSFORM_3D uses three rows of four floats, translation in the last column.
void put(float *out, Vector2 d, double along, double side, Vector2 pos, double height) {
	out[0] = d.x * along;
	out[1] = 0;
	out[2] = d.y * side;
	out[3] = pos.x;
	out[4] = 0;
	out[5] = side;
	out[6] = 0;
	out[7] = height;
	out[8] = -d.y * along;
	out[9] = 0;
	out[10] = d.x * side;
	out[11] = -pos.y;
}
} // namespace

// PackLooks.facing on the game plane. Admission, lifetime and the fallback stay with FormPackHold.
Array ZdCrowd::dart_transforms(const PackedVector2Array &positions, const PackedVector2Array &velocities,
		double height, double scale) const {
	Array out;
	const auto n = positions.size();
	if (n != velocities.size()) {
		return out;
	}
	out.resize(n);
	const auto *p = positions.ptr();
	const auto *v = velocities.ptr();
	const Vector3 up(0, 1, 0);
	for (int64_t i = 0; i < n; ++i) {
		const Vector2 d = v[i].length_squared() > 1e-8 ? v[i].normalized() : Vector2(1, 0);
		// Match both normalization steps in SeekersView and PackLooks for held effects.
		const Vector3 direction = Vector3(d.x, 0, -d.y).normalized();
		const Vector3 x = direction.normalized();
		out[i] = Transform3D(Basis(x * scale, up * scale, x.cross(up) * scale), Vector3(p[i].x, height, -p[i].y));
	}
	return out;
}

// TRANSFORM_3D followed by RGBA. The MultiMesh requires a full-capacity buffer even for a partial draw.
PackedFloat32Array ZdCrowd::form_buffer(const Array &transforms, const PackedColorArray &colors, int used) const {
	PackedFloat32Array out;
	const auto capacity = transforms.size();
	if (used <= 0 || used > capacity || colors.size() != capacity || capacity > 1000000) {
		return out;
	}
	out.resize(capacity * 16);
	auto *row = out.ptrw();
	const auto *c = colors.ptr();
	for (int i = 0; i < used; ++i, row += 16) {
		if (transforms[i].get_type() != Variant::TRANSFORM3D) {
			return {};
		}
		const Transform3D xf = transforms[i];
		for (int j = 0; j < 3; ++j) {
			for (int k = 0; k < 3; ++k) {
				row[4 * j + k] = xf.basis[j][k];
			}
			row[4 * j + 3] = xf.origin[j];
		}
		row[12] = c[i].r;
		row[13] = c[i].g;
		row[14] = c[i].b;
		row[15] = c[i].a;
	}
	return out;
}

Array ZdCrowd::write_pulses(const PackedFloat32Array &shots, int capacity, double fraction, double height,
		double tip, double core_scale, double glow_scale, double length, double width, bool thin) {
	Array result;
	constexpr int fields = 7;
	const auto count = shots.size() / fields;
	if (count <= 0 || count > capacity || shots.size() % fields || capacity > 1000000) {
		return result;
	}
	PackedFloat32Array cores, glows, trails;
	cores.resize(capacity * STRIDE);
	glows.resize(capacity * STRIDE);
	trails.resize(capacity * STRIDE);
	float *core = cores.ptrw(), *glow = glows.ptrw(), *trail = trails.ptrw();
	const float *in = shots.ptr();
	int used = 0;
	for (int k = 0; k < count; ++k, in += fields) {
		const Vector2 p = Vector2(in[0], in[1]).lerp(Vector2(in[2], in[3]), fraction);
		const Vector2 v(in[4], in[5]);
		const Vector2 d = v.length() > 0.00001 ? v.normalized() : Vector2(1, 0);
		const double r = in[6] * core_scale;
		const double g = r * glow_scale / core_scale;
		put(core + k * STRIDE, d, r * tip, r, p, height);
		put(glow + k * STRIDE, d, g * tip, g, p, height);
		if (!thin || k % 2 == 0) {
			put(trail + used * STRIDE, d, length, r * width, p - d * ((length + r) * 0.5), height);
			++used;
		}
	}
	result.append(cores);
	result.append(glows);
	result.append(trails);
	result.append(used);
	return result;
}

} // namespace zd
