#include "zd_effects.h"

#include <algorithm>
#include <cmath>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/node3d.hpp>

using namespace godot;

namespace zd {
namespace {
constexpr double TURN = 6.283185307179586476925286766559;
constexpr int MAX_EDGES = 96;

inline Vector3 plane(const Vector2 &at, double height = 0.0) {
	return Vector3(at.x, float(height), -at.y);
}

// Same radii, subdivisions and shared edges as Machines._ring. Store only unit
// directions here, so the mesh can move or change size on every simulation step.
struct Radial {
	Vector3 rays[MAX_EDGES + 1][MAX_EDGES + 1];
	Radial() {
		for (int n = 14; n <= MAX_EDGES; ++n) {
			for (int i = 0; i <= n; ++i) {
				rays[n][i] = plane(Vector2::from_angle(float(i * TURN / n)));
			}
		}
	}
};

const Vector3 *directions(int edges) {
	static const Radial radial;
	return radial.rays[edges];
}

// Inner two vertices are opaque, the outer edge fades out. Preserve the order
// within the single transparent surface, including faces viewed from behind.
void falloff(ImmediateMesh *m, Vector3 a, Vector3 b, Vector3 c, Vector3 d, Color face, Color edge) {
	m->surface_set_color(face);
	m->surface_add_vertex(a);
	m->surface_add_vertex(b);
	m->surface_set_color(edge);
	m->surface_add_vertex(c);
	m->surface_add_vertex(c);
	m->surface_add_vertex(d);
	m->surface_set_color(face);
	m->surface_add_vertex(a);
}
} // namespace

// The original Node3D hierarchy is still the animation source. Samples are
// local to one spirit. Its world placement stays on the instance, including
// elevations, teleport resets and size changes. Do not retain node pointers.
PackedVector4Array ZdEffects::joint_rows(const Array &parts, const PackedInt32Array &parents) const {
	constexpr int MAX_JOINTS = 24;
	const int64_t n = parts.size();
	PackedVector4Array rows;
	if (n < 1 || n > MAX_JOINTS || parents.size() != n) return rows;
	Transform3D poses[MAX_JOINTS];
	rows.resize(MAX_JOINTS * 3);
	Vector4 *data = rows.ptrw();
	const int32_t *parent = parents.ptr();
	for (int i = 0; i < n; ++i) {
		const int up = parent[i];
		const Node3D *part = Object::cast_to<Node3D>(static_cast<Object *>(parts[i]));
		if (!part || up >= i || up < -1) return PackedVector4Array();
		const Transform3D local = part->get_transform();
		const Transform3D &t = poses[i] = up < 0 ? local : poses[up] * local;
		for (int j = 0; j < 3; ++j) {
			const Vector3 axis = t.basis[j];
			data[3 * i + j] = Vector4(axis.x, axis.y, axis.z, t.origin[j]);
		}
	}
	for (int i = int(n) * 3; i < MAX_JOINTS * 3; ++i) data[i] = Vector4();
	return rows;
}

void ZdEffects::_bind_methods() {
	ClassDB::bind_method(D_METHOD("ember_rows", "ids", "edges", "count", "tip", "scale", "delta"),
			&ZdEffects::ember_rows);
	ClassDB::bind_method(D_METHOD("joint_rows", "parts", "parents"), &ZdEffects::joint_rows);
	ClassDB::bind_method(D_METHOD("projectile_rows", "ids", "before", "now", "velocity", "radius",
			"packed", "needles", "params"), &ZdEffects::projectile_rows);
	ClassDB::bind_method(D_METHOD("prop_fire", "flames", "flame_start", "sparks", "spark_start",
			"cam", "feet", "numbers", "origin", "tint", "age"), &ZdEffects::prop_fire);
	ClassDB::bind_method(D_METHOD("ring", "mesh", "center", "radius", "color", "width", "height"),
			&ZdEffects::ring);
	ClassDB::bind_method(D_METHOD("shadow", "mesh", "center", "radius", "ground"), &ZdEffects::shadow);
	ClassDB::bind_method(D_METHOD("halo", "mesh", "at", "radius", "phase", "first", "second", "height"),
			&ZdEffects::halo);
	ClassDB::bind_method(D_METHOD("strip", "mesh", "a", "b", "width", "color", "height"), &ZdEffects::strip);
	ClassDB::bind_method(D_METHOD("lane", "mesh", "a", "b", "width", "color", "height"), &ZdEffects::lane);
	ClassDB::bind_method(D_METHOD("beam", "mesh", "a", "b", "width", "color", "height", "white", "glint"),
			&ZdEffects::beam);
}

// The script checks pressure and reserves room for a full prop. Partial or
// budget-limited requests still go through the ordinary per-sprite path.
bool ZdEffects::prop_fire(const Ref<MultiMesh> &flames, int flame_start, const Ref<MultiMesh> &sparks,
		int spark_start, const Basis &cam, const PackedVector3Array &feet,
		const PackedFloat64Array &numbers, Vector3 origin, Color tint, double age) const {
	if (flames.is_null() || sparks.is_null() || feet.size() != 3 || numbers.size() != 23 ||
			flame_start < 0 || spark_start < 0 || flame_start > flames->get_instance_count() - 3 ||
			spark_start > sparks->get_instance_count() - 2 || !std::isfinite(age)) {
		return false;
	}
	const double *n = numbers.ptr();
	const Vector3 right = cam.get_column(0), up = cam.get_column(1), back = cam.get_column(2);
	for (int k = 0; k < 3; ++k, n += 5) {
		const double height = n[2] * (0.85 + 0.15 * std::sin(age * n[0] + n[1]));
		const double cell = std::fmod(k + std::trunc(age / n[3]), 4.0);
		const Basis axes(right * float(height * 0.7), up * float(height), back);
		const Vector3 center = feet[k] + up * float(height * 0.5);
		const int slot = flame_start + k;
		flames->set_instance_transform(slot, Transform3D(axes, center));
		flames->set_instance_color(slot, tint);
		flames->set_instance_custom_data(slot, Color(float(cell), 0.0f, float(n[4]), 0.0f));
	}
	for (int j = 0; j < 2; ++j, n += 4) {
		double t = std::fmod(age + n[1], n[0]) / n[0];
		if (t < 0.0) {
			t += 1.0;
		}
		const Vector3 center = origin + Vector3(float(n[2] * t), float(0.2 + 1.4 * t), float(n[3] * t));
		const float size = float(0.07 * (1.0 - t * 0.6));
		const Basis axes(right * size, up * size, back);
		const int slot = spark_start + j;
		sparks->set_instance_transform(slot, Transform3D(axes, center));
		sparks->set_instance_color(slot, Color(2.2f, 1.1f, 0.35f, float(1.0 - t)));
		sparks->set_instance_custom_data(slot, Color(3.0f, 0.0f, 0.0f, 0.0f));
	}
	return true;
}

void ZdEffects::ring(const Surface &mesh, Vector2 center, double radius, Color color,
		double width, double height) const {
	if (mesh.is_null() || radius <= 0.0 || width <= 0.0 || !std::isfinite(radius)) {
		return;
	}
	const int n = int(std::clamp(std::ceil(32.0 * std::sqrt(radius)), 16.0, double(MAX_EDGES)));
	const Vector3 *rays = directions(n);
	const float inner = float(std::max(0.0, radius - width * 0.5));
	const float outer = float(radius + width * 0.5);
	const Vector3 at = plane(center, height);
	Vector3 a = at + rays[0] * inner;
	Vector3 b = at + rays[0] * outer;
	ImmediateMesh *m = mesh.ptr();
	m->surface_set_color(color);
	for (int i = 1; i <= n; ++i) {
		const Vector3 p = at + rays[i] * inner;
		const Vector3 q = at + rays[i] * outer;
		m->surface_add_vertex(a);
		m->surface_add_vertex(b);
		m->surface_add_vertex(q);
		if (inner > 0.0f) {
			m->surface_add_vertex(a);
			m->surface_add_vertex(q);
			m->surface_add_vertex(p);
		}
		a = p;
		b = q;
	}
}

void ZdEffects::shadow(const Surface &mesh, Vector2 center, double radius, double ground) const {
	if (mesh.is_null()) {
		return;
	}
	const Color shade(0.015f, 0.019f, 0.057f, 0.51f);
	const Color clear(shade, 0.0f);
	const Vector3 c = plane(center, ground + 0.042);
	const Vector3 *rays = directions(14);
	Vector3 prev = c + rays[0] * float(radius);
	ImmediateMesh *m = mesh.ptr();
	for (int i = 1; i <= 14; ++i) {
		const Vector3 next = c + rays[i] * float(radius);
		m->surface_set_color(shade);
		m->surface_add_vertex(c);
		m->surface_set_color(clear);
		m->surface_add_vertex(prev);
		m->surface_add_vertex(next);
		prev = next;
	}
}

// The two ten-strip colour spans move together. Keep the 20 individual
// strip edges and the script's rounding without a call per segment.
void ZdEffects::halo(const Surface &mesh, Vector2 at, double radius, double phase,
		Color first, Color second, double height) const {
	if (mesh.is_null()) {
		return;
	}
	Vector2 a = at + Vector2::from_angle(float(phase)) * float(radius);
	for (int i = 1; i <= 20; ++i) {
		const double angle = phase + i * TURN / 20.0;
		const Vector2 b = at + Vector2::from_angle(float(angle)) * float(radius);
		strip(mesh, a, b, 0.095, i <= 10 ? first : second, height);
		a = b;
	}
}

void ZdEffects::strip(const Surface &mesh, Vector2 a, Vector2 b, double width, Color color, double height) const {
	if (mesh.is_null()) {
		return;
	}
	const Vector2 n = (b - a).orthogonal().normalized() * float(width) * 0.5f;
	ImmediateMesh *m = mesh.ptr();
	m->surface_set_color(color);
	for (const Vector2 &v : {a + n, a - n, b + n, b + n, a - n, b - n}) {
		m->surface_add_vertex(plane(v, height));
	}
}

void ZdEffects::lane(const Surface &mesh, Vector2 a, Vector2 b, double width, Color color, double height) const {
	const Vector2 dir = (b - a).normalized();
	if (mesh.is_null() || dir.is_zero_approx()) {
		return;
	}
	const Vector2 edge = dir.orthogonal() * float(width) * 0.5f;
	const Vector3 ca = plane(a, height);
	const Vector3 cb = plane(b, height);
	const Color clear(color, 0.0f);
	ImmediateMesh *m = mesh.ptr();
	for (float sign : {-1.0f, 1.0f}) {
		const Vector3 start = sign < 0.0f ? ca : cb;
		const Vector3 cross = plane(edge * sign);
		falloff(m, ca, cb, cb + cross, ca + cross, color, clear);
		Vector3 prev = start + cross;
		for (int i = 1; i <= 12; ++i) {
			const Vector3 next = start + cross.rotated(Vector3(0, 1, 0), float(i * TURN / 24.0));
			m->surface_set_color(color);
			m->surface_add_vertex(start);
			m->surface_set_color(clear);
			m->surface_add_vertex(prev);
			m->surface_add_vertex(next);
			prev = next;
		}
	}
}

void ZdEffects::beam(const Surface &mesh, Vector2 a, Vector2 b, double width, Color color,
		double height, Color white, double glint) const {
	if (mesh.is_null()) {
		return;
	}
	const Vector2 side = (b - a).orthogonal().normalized() * float(width);
	ImmediateMesh *m = mesh.ptr();
	for (float sign : {-1.0f, 1.0f}) {
		const Vector2 edge = side * sign * 1.48f;
		const Vector2 inner = side * sign * 0.36f;
		falloff(m, plane(a + inner, height), plane(b + inner, height), plane(b + edge, height),
				plane(a + edge, height), Color(color, float(color.a * 0.78)), Color(color, 0.0f));
	}
	strip(mesh, a, b, width * 0.72, Color(color.lerp(white, 0.65f), color.a), height);
	if (glint < 0.0) {
		return;
	}
	const Vector2 center = a.lerp(b, float(glint));
	const Vector2 flare = side * float(std::sin(TURN * 0.5 * glint));
	const Vector2 start = a.lerp(b, float(std::max(0.0, glint - 0.18)));
	const Vector2 end = a.lerp(b, float(std::min(1.0, glint + 0.07)));
	m->surface_set_color(Color(white, color.a));
	for (const Vector2 &v : {start, center + flare, center - flare, center - flare, center + flare, end}) {
		m->surface_add_vertex(plane(v, height + 0.01));
	}
}

} // namespace zd
