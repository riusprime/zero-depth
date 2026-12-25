#include "zd_nav.h"

#include <algorithm>
#include <cmath>
#include <cstring>

#include "zd_world.h"

using namespace godot;

namespace zd {
namespace nav {

FloodOut flood(NavGrid &g, Scratch &s, const int32_t *seeds, int64_t seed_count, int64_t max_steps,
		const int32_t *targets, int64_t target_count) {
	FloodOut out;
	const int32_t n = g.w * g.h;
	g.dist.assign(size_t(std::max(0, n)), UNREACHED);
	if (n <= 0) {
		return out;
	}
	if (s.ring.size() < size_t(RING) * size_t(n)) {
		s.ring.resize(size_t(RING) * size_t(n));
	}
	if (s.want.size() < size_t(n)) {
		s.want.assign(size_t(n), 0);
	}
	int32_t *d = g.dist.data();
	int32_t *ring = s.ring.data();
	uint8_t *want = s.want.data();
	const int32_t *adj_start = g.adj_start.data();
	const int32_t *adj = g.adj.data();
	const uint8_t *adj_w = g.adj_w.data();
	const bool open = g.extra.size() != size_t(n);
	const uint8_t *extra = open ? nullptr : g.extra.data();
	int32_t lens[RING] = { 0 };
	// mini(max_steps, UNREACHED / ORTHO - 1) * ORTHO
	const int64_t cap = UNREACHED / ORTHO - 1;
	const int32_t bound = int32_t(std::min<int64_t>(max_steps, cap) * ORTHO);
	int32_t last_seed = -1;
	for (int64_t k = 1; k < seed_count; k += 2) {
		last_seed = std::max(last_seed, seeds[k]);
	}
	int32_t left = 0;
	for (int64_t t = 0; t < target_count; t++) {
		const int32_t k = targets[t];
		if (k >= 0 && k < n && want[k] == 0) {
			want[k] = 1;
			left++;
		}
	}
	int32_t stop = UNREACHED;
	int32_t cur = 0;
	int64_t queued = 0;
	int64_t work = 0;
	while ((queued > 0 || cur <= last_seed) && cur <= bound && cur <= stop) {
		const int32_t b = cur % RING;
		int32_t *bucket = ring + size_t(b) * size_t(n);
		if (cur <= last_seed) {
			for (int64_t k = 0; k + 1 < seed_count; k += 2) {
				const int32_t sk = seeds[k];
				if (seeds[k + 1] == cur && sk >= 0 && sk < n && cur < d[sk]) {
					d[sk] = cur;
					bucket[lens[b]++] = sk;
					queued++;
				}
			}
		}
		const int32_t count = lens[b];
		work += count;
		for (int32_t q = 0; q < count; q++) {
			const int32_t k = bucket[q];
			if (d[k] != cur) {
				continue; // a stale entry: the cell was reached shorter after it was queued
			}
			if (left > 0 && want[k] == 1) {
				want[k] = 0;
				left--;
				if (left == 0) {
					stop = cur + TARGET_MARGIN;
				}
			}
			// The same steps in the same order as NavField._run (its plain branch takes them by offset in this
			// order too, and needs nd <= bound and no extra cells, which this test then always passes).
			const int32_t a1 = adj_start[k + 1];
			for (int32_t j = adj_start[k]; j < a1; j++) {
				const int32_t nk = adj[j];
				const int32_t nd = cur + int32_t(adj_w[j]);
				if (nd < d[nk] && nd <= bound && (open || extra[nk] == 0)) {
					d[nk] = nd;
					const int32_t nb = nd % RING;
					ring[size_t(nb) * size_t(n) + size_t(lens[nb]++)] = nk;
					queued++;
				}
			}
		}
		queued -= count;
		lens[b] = 0;
		cur++;
	}
	if (left > 0) {
		for (int64_t t = 0; t < target_count; t++) {
			const int32_t k = targets[t];
			if (k >= 0 && k < n) {
				want[k] = 0;
			}
		}
	} else if (stop < UNREACHED && queued > 0 && cur <= bound) {
		out.stopped = true;
	}
	out.work = int32_t(work);
	return out;
}

void direction(const NavGrid &g, float px, float py, float &dx, float &dy) {
	dx = 0.0f;
	dy = 0.0f;
	if (!g.ready || g.dist.size() != size_t(g.w) * size_t(g.h)) {
		return;
	}
	// cell_of: floor((p - origin) / CELL) in GDScript's doubles.
	const double fx = std::floor((double(px) - double(g.ox)) / 0.5);
	const double fy = std::floor((double(py) - double(g.oy)) / 0.5);
	if (fx < 0.0 || fy < 0.0 || fx >= double(g.w) || fy >= double(g.h)) {
		return;
	}
	const int32_t cx = int32_t(fx), cy = int32_t(fy);
	const int32_t sx = g.w;
	const int32_t k = cy * sx + cx;
	const int32_t *dist = g.dist.data();
	const int32_t here = dist[k];
	int32_t pick = -1;
	if (g.blocked[size_t(k)] == 0) {
		int32_t best = UNREACHED, best_d = UNREACHED;
		for (int32_t j = g.adj_start[size_t(k)]; j < g.adj_start[size_t(k) + 1]; j++) {
			const int32_t nk = g.adj[size_t(j)];
			const int32_t dn = dist[nk];
			if (dn >= here) {
				continue;
			}
			const int32_t via = dn + int32_t(g.adj_w[size_t(j)]);
			if (via < best || (via == best && dn < best_d)) {
				best = via;
				best_d = dn;
				pick = nk;
			}
		}
	} else {
		static const int32_t STEPS[8][2] = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 },
			{ -1, 1 }, { -1, -1 } };
		int32_t best = here;
		for (const auto &st : STEPS) {
			const int32_t nx = cx + st[0], ny = cy + st[1];
			if (nx < 0 || ny < 0 || nx >= g.w || ny >= g.h) {
				continue;
			}
			const int32_t dn = dist[ny * sx + nx];
			if (dn < best) {
				best = dn;
				pick = ny * sx + nx;
			}
		}
	}
	if (pick < 0) {
		return;
	}
	// center(): origin + (Vector2(c) + Vector2(0.5, 0.5)) * CELL, in single precision as Vector2 is.
	const float ccx = g.ox + (float(pick % sx) + 0.5f) * CELL;
	const float ccy = g.oy + (float(pick / sx) + 0.5f) * CELL;
	const float tx = ccx - px;
	const float ty = ccy - py;
	// Kin.length in doubles; Vector2 / float divides in single precision.
	const double l = std::sqrt(double(tx) * double(tx) + double(ty) * double(ty));
	if (l > 0.0001) {
		const float lf = float(l);
		dx = tx / lf;
		dy = ty / lf;
	}
}

} // namespace nav

// Use the precision of Collide.circle_vs_obb. Vector operations round to
// real_t, then the scalar distance and the clearance compare as doubles.
// Reusing the movement solver's float radius would change near-tangent cells.
static bool covers_cell(Vector2 p, double radius, const Box &b) {
	const Vector2 d = p - Vector2(b.cx, b.cy);
	const Vector2 u(b.ux, b.uy), v(b.vx, b.vy);
	const double lx = d.dot(u), ly = d.dot(v);
	const double cx = std::clamp(lx, -double(b.hx), double(b.hx));
	const double cy = std::clamp(ly, -double(b.hy), double(b.hy));
	if (cx == lx && cy == ly) {
		const double px = double(b.hx) - std::abs(lx) + radius;
		const double py = double(b.hy) - std::abs(ly) + radius;
		const Vector2 push = px < py ? u * real_t(lx >= 0.0 ? px : -px) : v * real_t(ly >= 0.0 ? py : -py);
		return push != Vector2();
	}
	const double ox = lx - cx, oy = ly - cy;
	const double dist2 = ox * ox + oy * oy;
	if (dist2 >= radius * radius) {
		return false;
	}
	const double dist = std::sqrt(dist2);
	const double k = (radius - dist) / dist;
	return u * real_t(ox * k) + v * real_t(oy * k) != Vector2();
}

// NavField computes the exact inclusive cell bounds. Only the repeated
// per-cell work crosses the extension boundary, once for the entire field.
PackedByteArray ZdWorld::nav_blocked(Vector2 origin, Vector2i size, double cell,
		double clearance, const PackedFloat32Array &walls, const PackedInt32Array &bounds) const {
	PackedByteArray result;
	const int64_t n = int64_t(size.x) * size.y;
	if (size.x <= 0 || size.y <= 0 || n > INT32_MAX / 8 || cell <= 0.0 || clearance <= 0.0 ||
			walls.size() % 8 != 0 || bounds.size() != walls.size() / 2 || result.resize(n) != OK) {
		return {};
	}
	result.fill(0);
	uint8_t *grid = result.ptrw();
	std::vector<Box> boxes;
	read_boxes(walls, boxes);
	const int32_t *rect = bounds.ptr();
	for (const Box &b : boxes) {
		if (b.hx < 0.0f || b.hy < 0.0f) {
			return {};
		}
		const int32_t x0 = std::max(0, rect[0]), y0 = std::max(0, rect[1]);
		const int32_t x1 = std::min(size.x - 1, rect[2]), y1 = std::min(size.y - 1, rect[3]);
		rect += 4;
		for (int32_t y = y0; y <= y1; ++y) {
			for (int32_t x = x0; x <= x1; ++x) {
				const int32_t i = y * size.x + x;
				if (grid[i] == 0) {
					const Vector2 at = origin + (Vector2(x, y) + Vector2(0.5f, 0.5f)) * real_t(cell);
					grid[i] = uint8_t(covers_cell(at, clearance, b));
				}
			}
		}
	}
	return result;
}

// Static topology of a flow field. Region membership intentionally allows
// touching corners. Actual movement may only cross a diagonal when both
// orthogonal exits are free. The order below is the NavField oracle's order.
Array ZdWorld::nav_links(Vector2i size, const PackedByteArray &blocked) const {
	Array result;
	const int32_t w = size.x, h = size.y;
	const int64_t cells = int64_t(w) * h;
	if (w <= 0 || h <= 0 || cells != blocked.size() || cells > INT32_MAX / 8) {
		return result;
	}
	const int32_t n = int32_t(cells);
	const uint8_t *mask = blocked.ptr();
	PackedInt32Array region, starts, links;
	PackedByteArray costs;
	if (region.resize(n) != OK || starts.resize(n + 1) != OK || links.resize(n * 8) != OK ||
			costs.resize(n * 8) != OK) {
		return result;
	}

	int32_t *component = region.ptrw();
	std::fill_n(component, n, -1);
	std::vector<int32_t> todo;
	todo.reserve(n);
	int32_t label = 0;
	for (int32_t start = 0; start < n; ++start) {
		if (mask[start] || component[start] != -1) continue;
		todo.clear();
		component[start] = label;
		todo.push_back(start);
		for (size_t head = 0; head < todo.size(); ++head) {
			const int32_t k = todo[head], x = k % w, y = k / w;
			for (int32_t yy = std::max(y - 1, 0); yy <= std::min(y + 1, h - 1); ++yy) {
				for (int32_t xx = std::max(x - 1, 0); xx <= std::min(x + 1, w - 1); ++xx) {
					const int32_t v = yy * w + xx;
					if (!mask[v] && component[v] == -1) {
						component[v] = label;
						todo.push_back(v);
					}
				}
			}
		}
		++label;
	}

	int32_t *first = starts.ptrw(), *target = links.ptrw();
	uint8_t *weight = costs.ptrw();
	int32_t j = 0;
	const auto add = [&](int32_t index, uint8_t cost) {
		target[j] = index;
		weight[j++] = cost;
	};
	for (int32_t k = 0; k < n; ++k) {
		first[k] = j;
		if (mask[k]) continue;
		const int32_t x = k % w;
		const bool left = x > 0 && !mask[k - 1];
		const bool right = x + 1 < w && !mask[k + 1];
		const bool up = k >= w && !mask[k - w];
		const bool down = k < n - w && !mask[k + w];
		if (left) add(k - 1, nav::ORTHO);
		if (right) add(k + 1, nav::ORTHO);
		if (up) add(k - w, nav::ORTHO);
		if (down) add(k + w, nav::ORTHO);
		if (up && left && !mask[k - w - 1]) add(k - w - 1, nav::DIAG);
		if (up && right && !mask[k - w + 1]) add(k - w + 1, nav::DIAG);
		if (down && left && !mask[k + w - 1]) add(k + w - 1, nav::DIAG);
		if (down && right && !mask[k + w + 1]) add(k + w + 1, nav::DIAG);
	}
	first[n] = j;
	links.resize(j);
	costs.resize(j);
	result.push_back(region);
	result.push_back(starts);
	result.push_back(links);
	result.push_back(costs);
	return result;
}

void ZdWorld::set_nav_extra(const PackedByteArray &extra) {
	nav_.extra.assign(extra.ptr(), extra.ptr() + extra.size());
}

int64_t ZdWorld::nav_flood(const PackedInt32Array &seeds, int64_t max_steps, const PackedInt32Array &targets) {
	if (!nav_.ready || nav_.adj_start.size() != size_t(nav_.w) * size_t(nav_.h) + 1) {
		return 0;
	}
	const nav::FloodOut r =
			nav::flood(nav_, nav_scratch_, seeds.ptr(), seeds.size(), max_steps, targets.ptr(), targets.size());
	return r.stopped ? -1 - int64_t(r.work) : int64_t(r.work);
}

PackedInt32Array ZdWorld::nav_dist() const {
	PackedInt32Array out;
	out.resize(int64_t(nav_.dist.size()));
	if (!nav_.dist.empty()) {
		std::memcpy(out.ptrw(), nav_.dist.data(), nav_.dist.size() * sizeof(int32_t));
	}
	return out;
}

PackedFloat32Array ZdWorld::nav_directions(const PackedFloat32Array &xy) const {
	PackedFloat32Array out;
	out.resize(xy.size() / 2 * 2);
	float *w = out.ptrw();
	for (int64_t i = 0; i < xy.size() / 2; i++) {
		nav::direction(nav_, xy[i * 2], xy[i * 2 + 1], w[i * 2], w[i * 2 + 1]);
	}
	return out;
}

} // namespace zd
