#include "zd_effects.h"

#include <algorithm>
#include <cmath>

using namespace godot;

namespace zd {
namespace {
constexpr int FLAMES = 32;
constexpr int SPARKS = 20;
constexpr int SAMPLES = 1024;
constexpr int MAX_BALLS = 128;
constexpr float EPS = 0.00001f;

// Only presentation uses these samples. No game random streams, clocks, particles
// or renderer calls here. Origins follow the emitter until the instant of birth.
struct Sample {
	Vector3 direction, x, z;
	float speed, damping, width, tint;
};

const std::array<Sample, SAMPLES> &samples() {
	static const auto table = [] {
		std::array<Sample, SAMPLES> list;
		uint32_t sequence = 8353;
		auto unit = [&sequence]() {
			sequence = sequence * 1664525u + 1013904223u;
			return float(sequence >> 8u) * (1.0f / 16777216.0f);
		};
		for (auto &s : list) {
			const float y = unit() * 2 - 1;
			const float a = unit() * 6.28318530718f;
			const float r = std::sqrt(std::max(0.0f, 1 - y * y));
			s.direction = Vector3(std::cos(a) * r, y, std::sin(a) * r);
			s.x = Vector3(-std::sin(a), 0, std::cos(a));
			s.z = s.x.cross(s.direction);
			s.speed = unit();
			s.damping = 1.0f + unit() * 9;
			s.width = 0.1f + 0.9f * unit();
			s.tint = unit();
		}
		return list;
	}();
	return table;
}

inline void put(float *out, const Vector3 &at, const Vector3 &x, const Vector3 &y, const Vector3 &z) {
	out[0] = x.x; out[1] = y.x; out[2] = z.x; out[3] = at.x;
	out[4] = x.y; out[5] = y.y; out[6] = z.y; out[7] = at.y;
	out[8] = x.z; out[9] = y.z; out[10] = z.z; out[11] = at.z;
}

inline float distance_at(float t, float speed, float damping) {
	t = std::min(t, speed / damping);
	return t * (speed - 0.5f * damping * t);
}
} // namespace

// Draw the owner's violet fireball as three shared buffers. The outline rows are
// already interpolated. Recover their center and axes so the body never drifts.
// A plume has 32 billboards and 20 tapered sparks, matching the original counts.
// Particle drift and damping are analytic approximations of the decorative emitters.
Array ZdEffects::ember_rows(const Array &ids, const PackedFloat32Array &edges, int count,
		double tip, double scale, double delta) {
	Array result;
	if (count < 0 || count > MAX_BALLS || ids.size() < count || edges.size() < count * 12 ||
			!(tip > EPS && scale > EPS) || !std::isfinite(delta)) return result;
	PackedFloat32Array heads, flames, sparks;
	heads.resize(12 * count);
	flames.resize(16 * FLAMES * count);
	sparks.resize(12 * SPARKS * count);
	float *body = heads.ptrw(), *fire = flames.ptrw(), *spark = sparks.ptrw();
	const auto &source = samples();
	const float dt = float(std::clamp(delta, 0.0, 0.1));
	const float fx = float(scale / tip);
	const float fz = float(scale);
	int nf = 0, ns = 0;
	++emission_frame;
	for (int i = 0; i < count; ++i) {
		const int64_t key = ids[i];
		const float *edge = edges.ptr() + i * 12;
		const Vector3 center(edge[3], edge[7], edge[11]);
		const float k = edge[5] * fz;
		put(body + i * 12, center, Vector3(edge[0] * fx, 0, edge[8] * fx),
				Vector3(0, k, 0), Vector3(edge[2] * fz, 0, edge[10] * fz));
		auto &p = plumes[key];
		const bool fresh = !p.stamp || p.last.distance_squared_to(center) > 4.0f;
		if (fresh) {
			p.last = center;
			p.elapsed = 0;
			p.origins.fill(center);
		} else {
			p.elapsed += dt;
		}
		p.stamp = emission_frame;
		const float life = 0.8f * std::clamp(k * 1.6f, 0.4f, 1.0f);
		const double cycle = p.elapsed / life;
		for (int j = 0; j < FLAMES + SPARKS; ++j) {
			const bool flame = j < FLAMES;
			const double phase = cycle - (flame ? double(j) / FLAMES : double(j - FLAMES) / SPARKS);
			if (phase < 0) continue;
			const auto loop = uint32_t(phase);
			const float age = float(phase - loop);
			const float t = age * life;
			if (t <= dt && dt > EPS) p.origins[j] = center.lerp(p.last, t / dt);
			const Sample &s = source[(uint32_t(key) * 313u + j * 31u + loop * 131u) % SAMPLES];
			if (flame) {
				// The source scale curve has endpoint slopes 0 and -3.08716.
				const float f = std::max(EPS, k * (1 + age * age * (0.08716f - 1.08716f * age)));
				float *dst = fire + 16 * nf++;
				put(dst, p.origins[j] + s.direction * (s.speed * t), Vector3(f, 0, 0),
						Vector3(0, f, 0), Vector3(0, 0, f));
				dst[12] = s.tint; dst[13] = 0; dst[14] = 0; dst[15] = 1;
			} else {
				const float speed = 1 + 2 * s.speed;
				const float front = distance_at(t, speed, s.damping);
				const float back = distance_at(std::max(0.0f, t - 0.1f), speed, s.damping);
				const float width = k * s.width * (4 * age * (1 - age));
				if (front - back < EPS || width < EPS) continue;
				const Vector3 at = p.origins[j] + s.direction * (k * 0.1f + 0.5f * (front + back));
				put(spark + 12 * ns++, at, s.x * width, s.direction * (front - back), s.z * width);
			}
		}
		p.last = center;
	}
	for (auto it = plumes.begin(); it != plumes.end();) {
		if (it->second.stamp != emission_frame) it = plumes.erase(it);
		else ++it;
	}
	flames.resize(16 * nf);
	sparks.resize(12 * ns);
	result.push_back(heads);
	result.push_back(flames);
	result.push_back(sparks);
	return result;
}

} // namespace zd
