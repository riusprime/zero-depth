#pragma once

// Camera occlusion in presentation space. One index per floor, rebuilt only
// when the pitch or walls change. There is no state shared with the simulation.
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <vector>

namespace zd {

class ZdVisibility : public godot::RefCounted {
	GDCLASS(ZdVisibility, godot::RefCounted)

	struct Wall {
		godot::Vector2 center, half;
		float angle, reach, reject;
	};
	std::vector<Wall> walls;
	std::vector<godot::Vector2> points;

protected:
	static void _bind_methods();

public:
	bool prepare(const godot::Array &specs, const godot::PackedFloat32Array &reach,
			const godot::PackedFloat32Array &bounds);
	godot::PackedInt32Array faded(godot::Vector2 camera, godot::Vector2 hero,
			const godot::PackedFloat32Array &xs, const godot::PackedFloat32Array &ys,
			double radius, int limit);
};
} // namespace zd
