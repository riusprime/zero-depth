extends RefCounted
## Model-space light currents and falling debris, shared between both gates and the arrival.
## One indexed GPU batch per oval. The screen-space lens is only used on an open Void gate.

const CREST := preload("res://src/presentation/world_view/portal_crest.gdshader")
const LENS := preload("res://src/presentation/world_view/portal_refraction.gdshader")
const BENDS := 80
const SIDES := 5
const DUST := 65
const ROCKS := 19
const TAIL := 13

static var _mesh: ArrayMesh
var crest: MeshInstance3D
var lens: MeshInstance3D
var _crystal := ShaderMaterial.new()
var _warp := ShaderMaterial.new()
var _phase := 0.0
var _proximity := 0.0
var _active := false
var _clock := 0.0


func _init(parent: Node3D, y: float) -> void:
	if _mesh == null:
		_mesh = _geometry()
	_crystal.shader = CREST
	_crystal.set_shader_parameter("vapour", FxTextures.get_tex("fx_void_noise"))
	_crystal.render_priority = 1
	crest = _surface(parent, "Crest", y, _mesh, _crystal)
	var field := QuadMesh.new()
	field.size = Vector2(4.14, 6.32)
	_warp.shader = LENS
	_warp.render_priority = -6
	lens = _surface(parent, "Refraction", y, field, _warp)
	lens.rotation.y = PI * 0.5
	lens.visible = false


static func _surface(
	parent: Node3D, label: String, y: float, mesh: Mesh, mat: ShaderMaterial
) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position.y = y
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func configure(deep: bool, color: Color) -> void:
	_crystal.set_shader_parameter("tint", color)
	_crystal.set_shader_parameter("darkness", float(deep))


func apply(deep: bool, arrival: bool, extent: Vector2, openness: float, near: float) -> void:
	var calm := ViewPrefs.reduced_motion
	var low := ViewPrefs.effects_density == "low"
	var high := ViewPrefs.effects_density == "high"
	_proximity = near
	_active = openness > 0.0 and not calm
	crest.visible = openness > 0.0
	lens.visible = _active and deep and not low and not arrival
	_crystal.set_shader_parameter("density", 1.0 if high else (0.28 if low else 0.65))
	_crystal.set_shader_parameter("still", float(calm))
	for mat: ShaderMaterial in [_crystal, _warp]:
		mat.set_shader_parameter("formed", openness)
		mat.set_shader_parameter("span", extent)
		mat.set_shader_parameter("proximity", near)


func hero_at(offset: Vector3) -> void:
	_warp.set_shader_parameter("hero_offset", offset)
	_crystal.set_shader_parameter("hero_offset", offset)


func step(delta: float) -> float:
	if _active:
		_clock += minf(0.1, delta)
		_phase += minf(0.1, delta) * _proximity
		var time := _clock + _phase * 0.96
		_crystal.set_shader_parameter("step_time", time)
		if lens.visible:
			_warp.set_shader_parameter("step_time", time)
	return _clock + _phase * 0.42


static func _geometry() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var params := PackedVector2Array()
	var ids := PackedInt32Array()
	for band in 3:
		for i in BENDS + 1:
			for side in SIDES:
				var a := verts.size()
				verts.append(Vector3(float(i) / BENDS, float(side) / SIDES, 0.0))
				uv.append(Vector2(float(i) / BENDS, float(side) / SIDES))
				params.append(Vector2(band, 0.0))
				if i < BENDS:
					var b := a + 1 if side + 1 < SIDES else a + 1 - SIDES
					ids.append_array(PackedInt32Array([a, b, b + SIDES, a, b + SIDES, a + SIDES]))
	# Irregular rock fragments and glints. Each triangle has a different plane brightness.
	for family in 2:
		var count := ROCKS if family == 1 else DUST
		for i in count:
			var seed_value := (i + 0.5) / float(count)
			var n := 5 if family == 1 else 3
			for side in n:
				var a := TAU * float(side) / n
				var b := TAU * float(side + 1) / n
				var p := Vector3(cos(a), 0.23 * sin(3.0 * a + i), sin(a))
				var q := Vector3(cos(b), 0.23 * sin(3.0 * b + i), sin(b))
				for end: int in [-1, 1]:
					var tip := Vector3(0.27 * end, end * (0.86 + seed_value), -0.15)
					var face := fposmod((side + 1) * 0.66 + end * 0.263 + i * 0.091, 1.0)
					for v: Vector3 in [p, q, tip]:
						ids.append(verts.size())
						verts.append(v)
						uv.append(Vector2(face, 0.0))
						params.append(Vector2(3 + family, seed_value))
	# Thin, tapering volumes follow each stone's actual path back through
	# time. They bend inward on the same curves as the solid fragments.
	for i in ROCKS:
		var seed_value := (i + 0.5) / float(ROCKS)
		for j in TAIL + 1:
			for side in 3:
				var a := verts.size()
				verts.append(Vector3.ZERO)
				uv.append(Vector2(float(j) / TAIL, float(side) / 3.0))
				params.append(Vector2(5.0, seed_value))
				if j < TAIL:
					var b := a + 1 if side < 2 else a - 2
					ids.append_array(PackedInt32Array([a, b, b + 3, a, b + 3, a + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = params
	arrays[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-1.6, -2.0, -2.6), Vector3(3.2, 5.9, 5.2))
	return mesh
