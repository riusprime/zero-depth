#include "zd_crowd.h"
#include "zd_avatar.h"

#include <algorithm>
#include <vector>
#include <godot_cpp/variant/dictionary.hpp>

using namespace godot;

namespace zd {

// These avatars read only the common sync inputs when not winding up.
// Special cues and the classes with held attachments stay in BatchAvatars.note_sync.
static bool simple_pose(int cls) {
	switch (cls) {
		case av::SWARMER:
		case av::SPLITTER:
		case av::SPLITLING:
		case av::SHIELD_BEARER:
		case av::MINE_LAYER:
		case av::CHARGER:
		case av::HATCHLING:
		case av::NEEDLE:
		case av::SNIPER_MODEL:
		case av::ARC_CASTER:
		case av::KILN_BEETLE:
		case av::FROST_SPITTER:
		case av::WIRE_WEAVER:
			return true;
		default:
			return false;
	}
}

// View-owned inputs only. The output maps actor row -> slot, or -1 for the
// regular script path. Slots can move after a death, so resolve by ID every time.
Array ZdCrowd::sync_rows(const Array &actors, const Array &slots, const Array &pose,
		int windup, int spawn, int recover) const {
	if (actors.size() != 7 || slots.size() != 10 || pose.size() != 8) {
		return {};
	}
	const PackedInt32Array ids = actors[0], state = actors[3], hp = actors[4], max_hp = actors[5];
	const PackedFloat32Array xs = actors[1], ys = actors[2];
	const Dictionary struck = actors[6];
	const Dictionary slot_of = slots[0], anchors = slots[1];
	const PackedInt32Array cls = slots[2];
	const PackedFloat32Array dazed_y = slots[3];
	PackedFloat32Array x0 = slots[4], z0 = slots[5], x1 = slots[6], z1 = slots[7];
	PackedByteArray bars = slots[8], dazed = slots[9];
	PackedByteArray pending = pose[0], heal = pose[1];
	PackedInt32Array states = pose[2];
	PackedFloat64Array progress = pose[3], more = pose[4];
	PackedFloat32Array px = pose[5], py = pose[6];
	const PackedByteArray leaned = pose[7];
	const int n = ids.size(), m = cls.size();
	if (xs.size() != n || ys.size() != n || state.size() != n || hp.size() != n || max_hp.size() != n ||
			x0.size() != m || z0.size() != m || x1.size() != m || z1.size() != m ||
			dazed_y.size() != m || bars.size() != m || dazed.size() != m || pending.size() != m ||
			heal.size() != m || states.size() != m || progress.size() != m || more.size() != m * av::MORE ||
			px.size() != m || py.size() != m || leaned.size() != m) {
		return {};
	}
	PackedInt32Array rows;
	rows.resize(n);
	rows.fill(-1);
	auto *p_rows = rows.ptrw();
	auto *p_x0 = x0.ptrw();
	auto *p_z0 = z0.ptrw();
	auto *p_x1 = x1.ptrw();
	auto *p_z1 = z1.ptrw();
	auto *p_bars = bars.ptrw();
	auto *p_dazed = dazed.ptrw();
	auto *p_pending = pending.ptrw();
	auto *p_heal = heal.ptrw();
	auto *p_states = states.ptrw();
	auto *p_progress = progress.ptrw();
	auto *p_more = more.ptrw();
	auto *p_px = px.ptrw();
	auto *p_py = py.ptrw();
	auto *p_ids = ids.ptr();
	auto *p_state = state.ptr();
	auto *p_hp = hp.ptr();
	auto *p_max_hp = max_hp.ptr();
	auto *p_xs = xs.ptr();
	auto *p_ys = ys.ptr();
	auto *p_cls = cls.ptr();
	auto *p_leaned = leaned.ptr();
	auto *p_dazed_y = dazed_y.ptr();
	bool any = false;
	for (int i = 0; i < n; ++i) {
		const int id = p_ids[i];
		const int k = slot_of.get(id, -1);
		if (k < 0 || k >= m || !simple_pose(p_cls[k]) || p_state[i] == windup ||
				p_leaned[k] || anchors.has(id) || struck.has(id)) {
			continue;
		}
		any = true;
		p_rows[i] = k;
		p_x0[k] = p_x1[k];
		p_z0[k] = p_z1[k];
		p_x1[k] = p_xs[i];
		p_z1[k] = -p_ys[i];
		p_bars[k] = p_state[i] != spawn && p_hp[i] < p_max_hp[i];
		p_dazed[k] = p_state[i] == recover && p_dazed_y[k] >= 0.0f;
		p_pending[k] = 1;
		p_states[k] = p_state[i];
		p_progress[k] = 0.0;
		if (p_cls[k] >= av::CHARGER) {
			p_px[k] = p_xs[i];
			p_py[k] = p_ys[i];
		} else {
			p_heal[k] = 0;
		}
		switch (p_cls[k]) {
			case av::KILN_BEETLE:
				p_more[k * av::MORE + 1] = p_max_hp[i];
				[[fallthrough]];
			case av::NEEDLE:
			case av::SNIPER_MODEL:
			case av::FROST_SPITTER:
			case av::WIRE_WEAVER:
				p_more[k * av::MORE] = p_hp[i];
				break;
		}
	}
	if (!any) {
		return {};
	}
	return Array::make(rows, x0, z0, x1, z1, bars, dazed, pending, heal, states, progress, more, px, py);
}

// Preserve request order and first-match semantics. Only the drawer phase
// is queued. Light requests already made by the canvas stay at the front.
Array ZdCrowd::merge_lights(const Array &initial, const Array &requests, double boost, double ceiling) const {
	struct Light {
		Vector3 pos;
		Color color;
		double energy, range, peak;
	};
	std::vector<Light> lights;
	lights.reserve(initial.size() + requests.size());
	for (int i = 0; i < initial.size(); ++i) {
		const Array w = initial[i];
		if (w.size() != 5) {
			return {};
		}
		lights.push_back({w[0], w[1], w[2], w[3], w[4]});
	}
	for (int i = 0; i < requests.size(); ++i) {
		const Array w = requests[i];
		if (w.size() != 5) {
			return {};
		}
		const Vector3 p = w[0];
		const Color c = w[1];
		const double energy = w[2], range = w[3], radius = w[4];
		bool found = false;
		for (Light &l : lights) {
			if (!l.color.is_equal_approx(c) || l.pos.distance_to(p) >= radius) {
				continue;
			}
			l.peak = std::max(l.peak, energy);
			l.energy = std::min(std::max(l.energy, energy) * boost, l.peak * ceiling);
			l.range = std::max(l.range, range);
			found = true;
			break;
		}
		if (!found) {
			lights.push_back({p, c, energy, range, energy});
		}
	}
	Array out;
	for (const Light &l : lights) {
		out.append(Array::make(l.pos, l.color, l.energy, l.range, l.peak));
	}
	return out;
}

} // namespace zd
