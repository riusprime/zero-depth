class_name LaserPackTube
extends MeshInstance3D
## One indexed surface per lance. A pair of vertices per trace point, plus
## two flare quads. The shader expands them perpendicular to the camera.
## Only a change of path uploads a mesh, even during the initial draw.

const BEAM := preload("res://src/presentation/world_view/attack_forms/laser_pulse.gdshader")
const QUAD := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]

var rebuilds := 0
var material := ShaderMaterial.new()
var _path := PackedVector2Array()
var _radii := PackedFloat32Array()
var _points := PackedVector3Array()
var _lengths := PackedFloat32Array()
var _length := 0.0
var _crowd := -1.0


func _init() -> void:
	name = "LaserPackTube"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	extra_cull_margin = 1.5
	mesh = ArrayMesh.new()
	material.shader = BEAM
	material_override = material
	visible = false


func style(form: FormLook) -> void:
	material.set_shader_parameter(&"hot", form.core)
	material.set_shader_parameter(&"body", ElementLooks.core(form.element))
	material.set_shader_parameter(&"edge", form.edge)
	material.set_shader_parameter(&"speed", BeamLooks.scroll(form.look))


## Coordinates are in the same world plane as the trace. Keep the cumulative
## lengths so Homing and Ricochet advance at the same rate as a straight beam.
func trace(path: PackedVector2Array, radii := PackedFloat32Array()) -> void:
	if path == _path and radii == _radii:
		return
	_path = path.duplicate()
	_radii = radii.duplicate()
	_points.clear()
	_lengths.clear()
	_length = 0.0
	for i in path.size():
		var p := path[i]
		var q := SimPlane.to_3d(p, SimPlane.CORE_HEIGHT)
		if not _points.is_empty():
			var length_m := _points[-1].distance_to(q)
			if length_m < 0.00001:
				if not radii.is_empty():
					_radii.remove_at(_points.size() - 1)
				continue
			_length += length_m
		_points.append(q)
		_lengths.append(_length)
	if _length >= 0.01:
		_build()


## Update a small uniform when the loadout or visible lanes change. Path and hit width stay exact.
func converge(crowd: float) -> void:
	if _crowd == crowd:
		return
	_crowd = crowd
	material.set_shader_parameter(&"crowd", crowd)


func lay(
	drawn: float, fade: float, age: float, radius: float, width: float, muzzle: float, impact: float
) -> void:
	var reach := drawn * _length
	visible = reach >= 0.01 and fade > 0.0
	if not visible:
		return
	var tip := _points[-1]
	var axis := _points[-1] - _points[-2]
	if drawn < 1.0:
		var i := clampi(_lengths.bsearch(reach), 1, _points.size() - 1)
		axis = _points[i] - _points[i - 1]
		var mix_at := inverse_lerp(_lengths[i - 1], _lengths[i], reach)
		tip = _points[i - 1].lerp(_points[i], mix_at)
	var seconds := 0.0 if ViewPrefs.reduced_motion else age / 60.0
	var glow := LaserWeight.glow(ViewPrefs.effects_density)
	material.set_shader_parameter(&"heading", axis.normalized())
	material.set_shader_parameter(&"tip", Vector4(tip.x, tip.y, tip.z, reach))
	material.set_shader_parameter(&"shape", Vector4(radius, width, fade, glow))
	material.set_shader_parameter(&"flares", Vector4(muzzle, impact, seconds, drawn))


func _build() -> void:
	rebuilds += 1
	var verts := PackedVector3Array()
	var axes := PackedVector3Array()
	var uv := PackedVector2Array()
	var corners := PackedVector2Array()
	var indices := PackedInt32Array()
	var n := _points.size()
	for i in n:
		var axis := _points[mini(i + 1, n - 1)] - _points[maxi(i - 1, 0)]
		if axis.length_squared() < 0.000001:
			axis = _points[i] - _points[maxi(i - 1, 0)]
		axis = axis.normalized()
		# Adjacent legs share vertices except at a change in collision width.
		# In that case keep a separate pair on each side of the join.
		var incoming := 0.0 if _radii.is_empty() else _radii[maxi(0, i - 1)]
		var outgoing := 0.0 if _radii.is_empty() else _radii[mini(n - 2, i)]
		for j in 1 if incoming == outgoing else 2:
			for side in [-1.0, 1.0]:
				verts.append(_points[i])
				axes.append(axis)
				uv.append(Vector2(_lengths[i], side))
				corners.append(Vector2(incoming if j == 0 else outgoing, 0))
		if i + 1 < n:
			_quad(indices, verts.size() - 2)
	# UV.y = 2 at the muzzle, 3 at the tip. Their UV2 is the corner.
	var last_axis := axes[-1]
	for cap in 2:
		var idx := 0 if cap == 0 else n - 1
		var tangent := axes[0] if cap == 0 else last_axis
		_quad(indices, verts.size())
		for corner: Vector2 in QUAD:
			verts.append(_points[idx])
			axes.append(tangent)
			uv.append(Vector2(_lengths[idx], 2 + cap))
			corners.append(corner)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = axes
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = corners
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := mesh as ArrayMesh
	surface.clear_surfaces()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


static func _quad(indices: PackedInt32Array, i: int) -> void:
	indices.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
