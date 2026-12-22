// AI for the three biome guardians. No state lives in the extension. All clocks are simulation
// ticks and every choice depends only on the current fight and its snapshot-backed counter row.
#include "zd_world.h"

#include <algorithm>
#include <cmath>

using namespace godot;

namespace zd {
namespace {

enum Guardian { GRAFTHEART, TOLLMASTER, LEVIATHAN };
// RegionalBoss.Counter in the simulation. No world-space position is packed into an int.
enum Counter {
	AX, AY, BX, BY, ACTIVE, SOLVED, WINDOW, WINDOW_TICKS, RADIUS, WIND_X, WIND_Y,
	PULSE_TICK, TRIGGER_TICK, NEXT_BEAT, VOLLEY, SIZE
};
enum Arg { KIND, PHASE, AGE, DURATION, LOCK, ANGLE, TICK, ARG_COUNT };

Vector2 unit(Vector2 v) {
	const float n = float(length(v.x, v.y));
	return n > 0.0001f ? v / n : Vector2(1.0f, 0.0f);
}

Vector2 inside(Rect2 room, Vector2 p) {
	if (room.size.x < 4.0f || room.size.y < 4.0f) {
		return p;
	}
	const Vector2 end = room.position + room.size;
	return Vector2(std::clamp(p.x, room.position.x + 1.65f, end.x - 1.65f),
			std::clamp(p.y, room.position.y + 1.65f, end.y - 1.65f));
}

// Keep both targets reachable on foot, including when a phase changes in an arena corner.
// Inward radial and tangent placement give a second choice if a target would overlap the boss.
void place(float *v, int kind, Vector2 boss, Vector2 hero, Rect2 room) {
	const Vector2 center = room.get_center();
	const Vector2 inward = unit(center - hero);
	const Vector2 side(-inward.y, inward.x);
	Vector2 a, b;
	if (kind == GRAFTHEART) {
		Vector2 axis = unit(hero - boss);
		if ((inside(room, boss + axis * 4.5f) - boss).length_squared() < 12.25f) {
			axis = unit(center - boss);
		}
		const float reach = std::clamp(float(length(hero.x - boss.x, hero.y - boss.y)), 3.8f, 7.0f);
		const Vector2 offset(-axis.y * 1.95f, axis.x * 1.95f);
		a = inside(room, boss + axis * reach - offset);
		b = inside(room, boss + axis * reach + offset);
		if ((a - boss).length_squared() < 9.0f || (b - boss).length_squared() < 9.0f ||
				(a - b).length_squared() < 6.25f) {
			const Vector2 home = unit(center - boss);
			const Vector2 across(-home.y * 2.0f, home.x * 2.0f);
			a = inside(room, boss + home * 4.0f - across);
			b = inside(room, boss + home * 4.0f + across);
		}
	} else {
		a = inside(room, hero + inward * 2.75f - side * 1.35f);
		if ((a - boss).length_squared() < 9.0f || (a - hero).length_squared() < 4.0f) {
			// A corner can clamp both simple sidesteps onto the guardian. Sample inward
			// diagonals too and retain the best clearance, always within one short run.
			float clearance = -1.0f;
			for (Vector2 dir : { side, -side, unit(inward + side), unit(inward - side), inward, -inward }) {
				const Vector2 candidate = inside(room, hero + dir * 5.3f);
				const float score = std::min((candidate - boss).length_squared(), (candidate - hero).length_squared());
				if (score > clearance) {
					clearance = score;
					a = candidate;
				}
			}
		}
		// Choose the best clear second mooring or chime within one normal sprint of the first.
		const float gap = kind == LEVIATHAN ? 7.2f : 5.2f;
		float best = -1.0f;
		for (Vector2 dir : { side, -side, inward, -inward, unit(inward + side), unit(inward - side) }) {
			const Vector2 candidate = inside(room, a + dir * gap);
			const float score = std::min((candidate - a).length_squared(), (candidate - boss).length_squared());
			if (score > best) {
				best = score;
				b = candidate;
			}
		}
	}
	v[AX] = a.x;
	v[AY] = a.y;
	v[BX] = b.x;
	v[BY] = b.y;
}

} // namespace

// Each phase opens with its own entry. Follow the authored sequence without rolling past
// the interaction attack, skipping a short-range mallet sweep when the player is distant.
int ZdWorld::regional_choice(const PackedInt32Array &rotation, int entry, int previous,
		int melee, float melee_range, float distance) const {
	if (entry >= 0) {
		return entry;
	}
	const int n = int(rotation.size());
	const int last = int(rotation.find(previous));
	for (int k = 1; k <= n; ++k) {
		const int attack = rotation[(last + k) % n];
		if (attack != melee || distance <= melee_range) {
			return attack;
		}
	}
	return -1;
}

// The flower creeps into rooting range, the automaton closes straight in, and the manta
// banks across the hero's aim. Keep room at the edge for the next windup.
Vector2 ZdWorld::regional_step(int kind, int clock, Vector2 boss, Vector2 hero,
		Rect2 arena, float keep, float speed) const {
	const Vector2 delta = hero - boss;
	const float d = float(length(delta.x, delta.y));
	const Vector2 facing = unit(delta);
	Vector2 step;
	if (kind == LEVIATHAN) {
		const float flank = ((clock / 210) & 1) == 0 ? 0.8f : -0.8f;
		step = unit(facing * std::clamp((d - keep) * 0.45f, -0.65f, 1.0f) +
				Vector2(-facing.y, facing.x) * flank);
	} else if (d > keep) {
		step = facing;
	} else if (kind == GRAFTHEART && d < keep - 0.75f) {
		step = -facing * 0.55f;
	}
	const Vector2 next = inside(arena, boss + step * speed);
	const Vector2 change = next - boss;
	return change.length_squared() > speed * speed ? unit(change) * speed : change;
}

PackedFloat32Array ZdWorld::regional_counter(const PackedInt32Array &args, Vector2 boss, Vector2 hero,
		Rect2 arena, float reach, const PackedFloat32Array &prior) const {
	if (args.size() != ARG_COUNT || !trig_.ready || args[KIND] < GRAFTHEART || args[KIND] > LEVIATHAN) {
		return {};
	}
	const int kind = args[KIND], age = args[AGE], total = args[DURATION];
	const bool last_phase = args[PHASE] >= 2;
	const int tick = args[TICK];
	const bool fresh = prior.size() != SIZE;
	PackedFloat32Array result = prior;
	result.resize(SIZE);
	float *v = result.ptrw();
	if (fresh) {
		std::fill(v, v + SIZE, 0.0f);
		v[PULSE_TICK] = v[TRIGGER_TICK] = -1;
		place(v, kind, boss, hero, arena);
	}
	v[NEXT_BEAT] = v[VOLLEY] = 0;
	const Vector2 a(v[AX], v[AY]), b(v[BX], v[BY]);
	bool solved = false;
	if (kind == GRAFTHEART) {
		// A lock crossing either seed snares the lunge at release. The last lock interval
		// is deliberately stationary, leaving the player time to get out of the danger lane.
		v[WINDOW_TICKS] = float(args[LOCK]);
		v[WINDOW] = age < total - args[LOCK] ? 1.0f : 0.0f;
		v[RADIUS] = 1.05f;
		v[ACTIVE] = -1;
		float dx, dy;
		trig_.dir(args[ANGLE], dx, dy);
		for (int j = 0; j < 2; ++j) {
			const Vector2 d = (j == 0 ? a : b) - boss;
			const float distance = d.x * dx + d.y * dy;
			if (distance > 0.0f && distance <= reach && std::fabs(d.x * dy - d.y * dx) <= v[RADIUS]) {
				v[ACTIVE] = float(j);
				break;
			}
		}
		solved = age >= total && v[ACTIVE] >= 0;
		if (solved) {
			v[SOLVED] = float(1 << int(v[ACTIVE]));
		}
		v[VOLLEY] = last_phase && age == total / 3 ? 1.0f : 0.0f;
	} else if (kind == TOLLMASTER) {
		const int plate = v[SOLVED] == 0 ? 0 : 1;
		v[ACTIVE] = float(plate);
		v[RADIUS] = 1.42f;
		v[WINDOW_TICKS] = 69;
		v[WINDOW] = age >= total - 69 ? 1.0f : 0.0f;
		if (v[WINDOW] && (hero - (plate == 0 ? a : b)).length_squared() <= v[RADIUS] * v[RADIUS]) {
			v[SOLVED] = float(int(v[SOLVED]) | (1 << plate));
			if (last_phase && plate == 0) {
				v[NEXT_BEAT] = 1;
				v[PULSE_TICK] = float(tick);
				v[ACTIVE] = 1;
				v[WINDOW] = 0;
			} else {
				solved = true;
			}
		}
	} else {
		const int next = v[SOLVED] == 0 ? 0 : 1;
		v[ACTIVE] = float(next);
		v[RADIUS] = 1.28f;
		v[WINDOW] = 1;
		v[WINDOW_TICKS] = float(total);
		const Vector2 wind = unit(a - b) * (last_phase ? 0.033f : 0.025f);
		v[WIND_X] = wind.x;
		v[WIND_Y] = wind.y;
		if ((hero - (next == 0 ? a : b)).length_squared() <= v[RADIUS] * v[RADIUS]) {
			if (next == 0) {
				v[PULSE_TICK] = float(tick);
				v[SOLVED] = 1;
				v[ACTIVE] = 1;
			} else {
				v[SOLVED] = 3;
				solved = true;
			}
		}
		v[VOLLEY] = last_phase && (age == 60 || age == 155 || age == 250) ? 1.0f : 0.0f;
	}
	if (solved) {
		v[TRIGGER_TICK] = float(tick);
		v[WIND_X] = v[WIND_Y] = v[WINDOW] = v[VOLLEY] = 0;
	}
	return result;
}

} // namespace zd
