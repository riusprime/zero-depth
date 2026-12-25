#pragma once

// Presentation only. Emit each ability into the caller's open triangle surface.
// No retained scene objects, world access, or changes to targeting or combat.
#include <godot_cpp/classes/immediate_mesh.hpp>
#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_vector4_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <array>
#include <cstdint>
#include <unordered_map>

namespace zd {

class ZdEffects : public godot::RefCounted {
	GDCLASS(ZdEffects, godot::RefCounted)

	using Surface = godot::Ref<godot::ImmediateMesh>;

	// One emission history per live violet ember. The owning view owns this instance.
	struct Plume {
		godot::Vector3 last;
		std::array<godot::Vector3, 52> origins;
		double elapsed = 0.0;
		uint64_t stamp = 0;
	};
	std::unordered_map<int64_t, Plume> plumes;
	uint64_t emission_frame = 0;

protected:
	static void _bind_methods();

public:
	godot::Array ember_rows(const godot::Array &ids, const godot::PackedFloat32Array &edges,
			int count, double tip, double scale, double delta);
	godot::PackedVector4Array joint_rows(const godot::Array &parts, const godot::PackedInt32Array &parents) const;
	godot::Array projectile_rows(const godot::Array &ids, const godot::Dictionary &before,
			const godot::Dictionary &now, const godot::Dictionary &velocity, const godot::Dictionary &radius,
			const godot::Dictionary &packed, const godot::Dictionary &needles,
			const godot::PackedFloat64Array &params) const;
	bool prop_fire(const godot::Ref<godot::MultiMesh> &flames, int flame_start,
			const godot::Ref<godot::MultiMesh> &sparks, int spark_start, const godot::Basis &cam,
			const godot::PackedVector3Array &feet, const godot::PackedFloat64Array &numbers,
			godot::Vector3 origin, godot::Color tint, double age) const;
	void ring(const Surface &mesh, godot::Vector2 center, double radius, godot::Color color,
			double width, double height) const;
	void shadow(const Surface &mesh, godot::Vector2 center, double radius, double ground) const;
	void halo(const Surface &mesh, godot::Vector2 at, double radius, double phase,
			godot::Color first, godot::Color second, double height) const;
	void strip(const Surface &mesh, godot::Vector2 a, godot::Vector2 b, double width,
			godot::Color color, double height) const;
	void lane(const Surface &mesh, godot::Vector2 a, godot::Vector2 b, double width,
			godot::Color color, double height) const;
	void beam(const Surface &mesh, godot::Vector2 a, godot::Vector2 b, double width,
			godot::Color color, double height, godot::Color white, double glint) const;
};
} // namespace zd
