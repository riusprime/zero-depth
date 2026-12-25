#include "zd_visibility.h"

#include <algorithm>
#include <cmath>
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace zd {
namespace {
// Occlusion._segment_hits_box. Vector arithmetic is Godot float precision.
// The slab interval uses doubles, as in the script. Exclude an origin inside.
bool obscures(Vector2 point, Vector2 end, Vector2 center, Vector2 half, float angle) {
	const Vector2 a = (point - center).rotated(-angle);
	const Vector2 d = (end - center).rotated(-angle) - a;
	double start = 0.0, finish = 1.0;
	for (int axis = 0; axis < 2; ++axis) {
		const double p = a[axis], delta = d[axis], h = half[axis];
		if (std::abs(delta) < 1e-9) {
			if (p < -h || p > h) {
				return false;
			}
			continue;
		}
		const double ta = (-h - p) / delta;
		const double tb = (h - p) / delta;
		start = std::max(start, std::min(ta, tb));
		finish = std::min(finish, std::max(ta, tb));
		if (start > finish) {
			return false;
		}
	}
	return start > 0.0;
}
} // namespace

void ZdVisibility::_bind_methods() {
	ClassDB::bind_method(D_METHOD("prepare", "walls", "reach", "bounds"), &ZdVisibility::prepare);
	ClassDB::bind_method(D_METHOD("faded", "camera", "hero", "xs", "ys", "radius", "limit"),
			&ZdVisibility::faded);
}

bool ZdVisibility::prepare(const Array &specs, const PackedFloat32Array &reach, const PackedFloat32Array &bounds) {
	walls.clear();
	if (specs.size() != reach.size() || specs.size() != bounds.size()) {
		return false;
	}
	walls.reserve(specs.size());
	for (int i = 0; i < specs.size(); ++i) {
		const Array spec = specs[i];
		if (spec.size() < 3) {
			walls.clear();
			return false;
		}
		walls.push_back({Vector2(spec[0]), Vector2(spec[1]), float(spec[2]), reach[i], bounds[i]});
	}
	return true;
}

PackedInt32Array ZdVisibility::faded(Vector2 camera, Vector2 hero,
		const PackedFloat32Array &xs, const PackedFloat32Array &ys, double radius, int limit) {
	PackedInt32Array out;
	points.clear();
	const int n = int(std::min(xs.size(), ys.size()));
	const float *x = xs.ptr(), *y = ys.ptr();
	for (int i = 0; i < n; ++i) {
		const Vector2 p(x[i], y[i]);
		if (i == 0 || (p - hero).length() <= radius) {
			points.push_back(p);
			if (int(points.size()) > limit) {
				break;
			}
		}
	}
	if (points.empty()) {
		return out;
	}
	Vector2 lo = points.front(), hi = lo;
	for (const Vector2 &v : points) {
		lo = lo.min(v);
		hi = hi.max(v);
	}
	// Contiguous data is cheap to reject in wall order, and yields sorted indices.
	for (int i = 0; i < int(walls.size()); ++i) {
		const Wall &wall = walls[i];
		const Vector2 c = wall.center;
		const double margin = wall.reject;
		if (c.x < lo.x - margin || c.y < lo.y - margin || c.x > hi.x + margin || c.y > hi.y + margin) {
			continue;
		}
		const Vector2 ray = camera * wall.reach;
		for (const Vector2 &p : points) {
			if (std::abs(double(p.x) - c.x) > margin || std::abs(double(p.y) - c.y) > margin) {
				continue;
			}
			if (obscures(p, p + ray, c, wall.half, wall.angle)) {
				out.append(i);
				break;
			}
		}
	}
	return out;
}
} // namespace zd
