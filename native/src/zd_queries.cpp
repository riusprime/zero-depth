#include "zd_world.h"

#include <algorithm>
#include <cmath>
#include <vector>

using namespace godot;

namespace zd {

// Conservative early out for the usual case where every drop is out of
// reach. Use the same float-vector subtraction as the exact script test.
// The script retains the circle check, last-wins ties and collection order.
bool ZdWorld::pickup_possible(const PackedFloat32Array &xs, const PackedFloat32Array &ys,
		Vector2 center, double radius) const {
	if (xs.size() != ys.size() || !(radius >= 0.0)) {
		return true;
	}
	const float *x = xs.ptr(), *y = ys.ptr();
	for (int64_t k = 0, n = xs.size(); k < n; ++k) {
		const Vector2 d = Vector2(x[k], y[k]) - center;
		if (!(std::abs(d.x) > radius || std::abs(d.y) > radius)) {
			return true;
		}
	}
	return false;
}

// DenseGrid.build_circles. Use the script's double arithmetic for scalar cell
// decisions even though positions are floats. Return both arrays together.
Array ZdWorld::circle_cells(const PackedFloat32Array &xs, const PackedFloat32Array &ys,
		const PackedFloat32Array &rs, double minimum, int max_side) const {
	Array data;
	const int64_t n = xs.size();
	if (!n || n > INT32_MAX || ys.size() != n || rs.size() != n ||
			!(minimum > 0) || max_side < 2 || max_side > 1024) {
		return data;
	}
	const float *x = xs.ptr(), *y = ys.ptr(), *rad = rs.ptr();
	double x0 = x[0], y0 = y[0], x1 = x0, y1 = y0, pad = 0.0;
	for (int i = 0; i < n; ++i) {
		if (!std::isfinite(x[i]) || !std::isfinite(y[i])) {
			return data;
		}
		x0 = std::min(x0, double(x[i]));
		y0 = std::min(y0, double(y[i]));
		x1 = std::max(x1, double(x[i]));
		y1 = std::max(y1, double(y[i]));
		pad = std::max(pad, double(rad[i]));
	}
	const double cell = std::max(minimum, std::max(x1 - x0, y1 - y0) / (max_side - 1));
	const double inv = 1.0 / cell;
	const int width = int((x1 - x0) / cell) + 1;
	const int height = int((y1 - y0) / cell) + 1;
	const int cells = width * height;
	PackedInt32Array start, items;
	start.resize(cells + 1);
	items.resize(n);
	int32_t *offset = start.ptrw(), *rows = items.ptrw();
	std::fill_n(offset, cells + 1, 0);
	std::vector<int> keys(static_cast<size_t>(n));
	for (int i = 0; i < n; ++i) {
		const int cx = std::min(int((x[i] - x0) * inv), width - 1);
		const int cy = std::min(int((y[i] - y0) * inv), height - 1);
		const int k = cy * width + cx;
		keys[i] = k;
		++offset[k + 1];
	}
	for (int k = 0; k < cells; ++k) {
		offset[k + 1] += offset[k];
	}
	// Count backwards into the ends. Restore the original starts by shifting.
	for (int i = int(n) - 1; i >= 0; --i) {
		rows[--offset[keys[i] + 1]] = i;
	}
	std::move(offset + 1, offset + cells + 1, offset);
	offset[cells] = int(n);
	data.append(Vector2(float(x0), float(y0)));
	data.append(Vector2i(width, height));
	data.append(cell);
	data.append(pad);
	data.append(start);
	data.append(items);
	return data;
}

// Wall cells cover every touched column and row, including a face exactly on
// the next cell boundary. Preserve the script's double-precision division and
// ascending insertion order. No navigation or collision decisions move here.
Array ZdWorld::box_cells(const PackedFloat32Array &left, const PackedFloat32Array &top,
		const PackedFloat32Array &right, const PackedFloat32Array &bottom, double minimum, int max_side) const {
	Array data;
	const int64_t n = left.size();
	if (!n || n > INT32_MAX || top.size() != n || right.size() != n || bottom.size() != n ||
			!std::isfinite(minimum) || minimum <= 0 || max_side < 2 || max_side > 1024) return data;
	const float *a = left.ptr(), *b = top.ptr(), *c = right.ptr(), *d = bottom.ptr();
	double x0 = a[0], y0 = b[0], x1 = c[0], y1 = d[0];
	for (int i = 0; i < n; ++i) {
		if (!(a[i] <= c[i] && b[i] <= d[i]) || !std::isfinite(a[i]) || !std::isfinite(b[i]) ||
				!std::isfinite(c[i]) || !std::isfinite(d[i])) return data;
		x0 = std::min(x0, double(a[i]));
		y0 = std::min(y0, double(b[i]));
		x1 = std::max(x1, double(c[i]));
		y1 = std::max(y1, double(d[i]));
	}
	const double cell = std::max(minimum, std::max(x1 - x0, y1 - y0) / (max_side - 1));
	const int width = int((x1 - x0) / cell) + 1;
	const int height = int((y1 - y0) / cell) + 1;
	const int cells = width * height;
	PackedInt32Array start, items;
	if (start.resize(cells + 1) != 0) return data;
	int32_t *offset = start.ptrw();
	std::fill_n(offset, cells + 1, 0);
	struct Span { int left, right, top, bottom; };
	std::vector<Span> spans(static_cast<size_t>(n));
	int64_t total = 0;
	for (int i = 0; i < n; ++i) {
		Span &r = spans[i];
		r.left = std::min(int((a[i] - x0) / cell), width - 1);
		r.right = std::min(int((c[i] - x0) / cell), width - 1);
		r.top = std::min(int((b[i] - y0) / cell), height - 1);
		r.bottom = std::min(int((d[i] - y0) / cell), height - 1);
		total += int64_t(r.bottom - r.top + 1) * (r.right - r.left + 1);
		if (total > INT32_MAX) return data;
		for (int y = r.top; y <= r.bottom; ++y) {
			for (int x = r.left; x <= r.right; ++x) ++offset[y * width + x + 1];
		}
	}
	for (int k = 0; k < cells; ++k) offset[k + 1] += offset[k];
	if (items.resize(total) != 0) return data;
	int32_t *rows = items.ptrw();
	for (int i = int(n) - 1; i >= 0; --i) {
		const Span &r = spans[i];
		for (int y = r.top; y <= r.bottom; ++y) {
			for (int x = r.left; x <= r.right; ++x) rows[--offset[y * width + x + 1]] = i;
		}
	}
	std::move(offset + 1, offset + cells + 1, offset);
	offset[cells] = int32_t(total);
	data.append(Vector2(float(x0), float(y0)));
	data.append(Vector2i(width, height));
	data.append(cell);
	data.append(start);
	data.append(items);
	return data;
}

// Exact column walk from DenseGrid.query_segment, using the active box grid.
// Sorting once restores stable wall order and de-duplicates multi-cell boxes.
// Collide.sweep_vs_obb remains the final test, including endpoint tangencies.
PackedInt32Array ZdWorld::segment_cells(Vector2 a, Vector2 b, double radius, Vector2 origin, double cell,
		Vector2i size, const PackedInt32Array &start, const PackedInt32Array &items) const {
	PackedInt32Array out;
	if (size.x <= 0 || size.y <= 0 || !(cell > 0.0) ||
			int64_t(size.x) * size.y + 1 != start.size() || items.is_empty()) {
		return out;
	}
	if (b.x < a.x) {
		std::swap(a, b);
	}
	const double ax = a.x, bx = b.x, ay = a.y, by = b.y;
	const double dx = bx - ax;
	const bool steep = dx < 0.000001;
	const double slope = steep ? 0.0 : (by - ay) / dx;
	const auto col = [&](double x) {
		return int(std::clamp(std::floor((x - origin.x) / cell), 0.0, double(size.x - 1)));
	};
	const auto row = [&](double y) {
		return int(std::clamp(std::floor((y - origin.y) / cell), 0.0, double(size.y - 1)));
	};
	const int32_t *offset = start.ptr(), *values = items.ptr();
	std::vector<int32_t> found;
	const int last = col(bx + radius);
	for (int cx = col(ax - radius); cx <= last; ++cx) {
		double ya = ay, yb = by;
		if (!steep) {
			const double left = origin.x + cx * cell;
			ya = ay + slope * (std::clamp(left - radius, ax, bx) - ax);
			yb = ay + slope * (std::clamp(left + cell + radius, ax, bx) - ax);
		}
		const int end = row(std::max(ya, yb) + radius);
		for (int cy = row(std::min(ya, yb) - radius); cy <= end; ++cy) {
			const int k = cy * size.x + cx;
			const int begin = offset[k], stop = offset[k + 1];
			if (begin < 0 || stop > items.size() || stop < begin) {
				return out;
			}
			found.insert(found.end(), values + begin, values + stop);
		}
	}
	if (!found.empty()) {
		std::sort(found.begin(), found.end());
		const auto end = std::unique(found.begin(), found.end());
		out.resize(end - found.begin());
		std::copy(found.begin(), end, out.ptrw());
	}
	return out;
}

PackedInt32Array ZdWorld::near_rows(const Object *actors, const PackedInt32Array &rows,
		Vector2 center, double radius, int player_team) const {
	PackedInt32Array out;
	if (!actors || rows.is_empty()) {
		return out;
	}
	const PackedFloat32Array xs = cols::f32(actors, names_.pos_x), ys = cols::f32(actors, names_.pos_y);
	const PackedFloat32Array rs = cols::f32(actors, names_.radius);
	const PackedInt32Array team = cols::i32(actors, names_.teams), dead = cols::i32(actors, names_.dead);
	const int64_t n = xs.size();
	if (ys.size() != n || rs.size() != n || team.size() != n || dead.size() != n) {
		return out;
	}
	const float *x = xs.ptr(), *y = ys.ptr(), *r = rs.ptr();
	const int32_t *indices = rows.ptr(), *teams = team.ptr(), *gone = dead.ptr();
	out.resize(rows.size());
	int32_t *write = out.ptrw();
	int count = 0;
	for (int j = 0; j < rows.size(); ++j) {
		const int i = indices[j];
		if (i < 0 || i >= n || teams[i] == player_team || gone[i] == 1) {
			continue;
		}
		const double dx = float(x[i] - center.x), dy = float(y[i] - center.y);
		if (std::sqrt(dx * dx + dy * dy) <= radius + r[i]) {
			write[count++] = i;
		}
	}
	out.resize(count);
	return out;
}

// Conservative box only. Keep the exact segment, sight, hit timing, random
// draws and reactions in Hunt. Re-check the live rows after the first strike.
PackedInt32Array ZdWorld::sweep_rows(const Object *actors, Vector2 a, Vector2 b, double radius) const {
	PackedInt32Array out;
	if (!actors) {
		return out;
	}
	const PackedFloat32Array xs = cols::f32(actors, names_.pos_x), ys = cols::f32(actors, names_.pos_y);
	const PackedFloat32Array rs = cols::f32(actors, names_.radius);
	const int64_t n = xs.size();
	if (ys.size() != n || rs.size() != n || n < 2) {
		return out;
	}
	const float *x = xs.ptr(), *y = ys.ptr(), *r = rs.ptr();
	const double x0 = std::min(a.x, b.x), x1 = std::max(a.x, b.x);
	const double y0 = std::min(a.y, b.y), y1 = std::max(a.y, b.y);
	const double margin = radius + 0.001 + 2e-6 * (std::abs(x0) + std::abs(y0) + std::abs(x1) + std::abs(y1));
	out.resize(n - 1);
	int32_t *write = out.ptrw();
	int count = 0;
	for (int i = 1; i < n; ++i) {
		const double pad = margin + r[i];
		if (x[i] >= x0 - pad && x[i] <= x1 + pad && y[i] >= y0 - pad && y[i] <= y1 + pad) {
			write[count++] = i;
		}
	}
	out.resize(count);
	return out;
}

// Collide.sweep_vs_obb: project the endpoints as Vector2s (float), then
// expand each slab and divide the entry times as doubles. Touching a wall
// counts, including both endpoints of a zero-length segment.
static double entry_time(Vector2 a, Vector2 b, double radius, const Box &wall) {
	const Vector2 center(wall.cx, wall.cy);
	const Vector2 u(wall.ux, wall.uy), v(wall.vx, wall.vy);
	const Vector2 da = a - center, db = b - center;
	const Vector2 la(da.dot(u), da.dot(v)), lb(db.dot(u), db.dot(v));
	const Vector2 dir = lb - la;
	double first = 0.0, last = 1.0;
	for (int axis = 0; axis < 2; ++axis) {
		const double p = la[axis], delta = dir[axis], h = (axis == 0 ? wall.hx : wall.hy) + radius;
		if (delta == 0) {
			if (p < -h || p > h) return -1.0;
			continue;
		}
		double lo = (-h - p) / delta, hi = (h - p) / delta;
		if (lo > hi) std::swap(lo, hi);
		first = std::max(first, lo);
		last = std::min(last, hi);
		if (first > last) return -1.0;
	}
	return first;
}

// Use the very same segment cells as World.walls_along. The actor phase may
// run before this tick's native movement, so World checks the wall revision
// before entering here. No query can change the order of subsequent strikes.
double ZdWorld::wall_entry(Vector2 a, Vector2 b, double radius, Vector2 origin, double cell,
		Vector2i size, const PackedInt32Array &start, const PackedInt32Array &items) const {
	const PackedInt32Array rows = segment_cells(a, b, radius * 1.5, origin, cell, size, start, items);
	double closest = -1.0;
	const int32_t *indices = rows.ptr();
	for (int64_t j = 0; j < rows.size(); ++j) {
		const int32_t k = indices[j];
		if (k < 0 || size_t(k) >= walls_.boxes.size()) continue;
		const double hit = entry_time(a, b, radius, walls_.boxes[k]);
		if (hit >= 0.0 && (closest < 0.0 || hit < closest)) {
			closest = hit;
			if (hit == 0.0) break;
		}
	}
	return closest;
}

// The danger overlay asks the same question about every hostile shot. Cull
// walls once around the observer, keeping the zero-radius test identical.
PackedInt32Array ZdWorld::visible_threats(Vector2 eye, const PackedInt32Array &team,
		const PackedFloat32Array &xs, const PackedFloat32Array &ys, int friendly, double reach) const {
	PackedInt32Array out;
	const int64_t n = xs.size();
	if (!n || n > INT32_MAX || ys.size() != n || team.size() != n || !(reach >= 0)) return out;
	std::vector<const Box *> nearby;
	nearby.reserve(24);
	const double margin = reach + 0.01;
	for (const Box &wall : walls_.boxes) {
		if (wall.x0 <= eye.x + margin && wall.x1 >= eye.x - margin &&
				wall.y0 <= eye.y + margin && wall.y1 >= eye.y - margin) {
			nearby.push_back(&wall);
		}
	}
	const float *x = xs.ptr(), *y = ys.ptr();
	const int32_t *teams = team.ptr();
	out.resize(n);
	int32_t *indices = out.ptrw();
	int count = 0;
	for (int i = 0; i < n; ++i) {
		if (teams[i] == friendly) continue;
		const Vector2 point(x[i], y[i]);
		if (point.distance_squared_to(eye) > reach * reach) continue;
		bool seen = true;
		for (const Box *wall : nearby) {
			if (entry_time(eye, point, 0.0, *wall) >= 0.0) {
				seen = false;
				break;
			}
		}
		if (seen) indices[count++] = i;
	}
	out.resize(count);
	return out;
}

} // namespace zd
