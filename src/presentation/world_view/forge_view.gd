extends Node3D
## An immutable model and two animated inputs on a common clip. Reading a
## previously spent shrine goes directly to rest without replaying the reward.
const PropRig := preload("prop_vat.gd")
const Rig := preload("forge_relief.gd")
const FLOW := preload("forge_flow.gdshader")
const CLIP_S := 1.38
const SEGMENTS := 32
const FACETS := 5
const CHIPS := 36
static var _stream_mesh: ArrayMesh
var sculpture: MultiMeshInstance3D
var light := OmniLight3D.new()
var stream := MeshInstance3D.new()
var _current := ShaderMaterial.new()
var _hot := false
var _open := false
var _reach := 0.0
var _clock := 0.0
var _clip := 0.0
var _used := -1
var _rest := false


func setup(info: Dictionary, biome: StringName) -> void:
	name = "FusionShrine"
	position = SimPlane.to_3d(info.pos)
	rotation.y = PI * 0.25
	_used = info.used_tick
	_clip = 1.0 if _used >= 0 else 0.0
	sculpture = PropRig.draw_set(Rig.KEY, Rig.build, 1, Rig.BOUNDS)
	if ArtLayers.has(ArtLayers.ACTORS):
		VatLooks.Field.apply(sculpture.material_override, biome)
	add_child(sculpture)
	light.name = "Moonstone"
	light.light_color = Color("#99D5FF")
	light.omni_range = 2.6
	light.shadow_enabled = false
	light.light_specular = 0.3
	add_child(light)
	if _stream_mesh == null:
		_stream_mesh = _geometry()
	stream.name = "Tempering"
	stream.mesh = _stream_mesh
	_current.shader = FLOW
	stream.material_override = _current
	stream.custom_aabb = AABB(Vector3(-1.3, -0.25, -1.32), Vector3(2.6, 2.3, 2.6))
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.set_meta(&"shader_warm", true)
	add_child(stream)
	_pose()
	sculpture.multimesh.visible_instance_count = 1


func sync(reader: WorldReader) -> void:
	if _used >= 0:
		return
	var info := reader.fusion_shrine()
	if info.is_empty():
		return
	_open = info.open
	_hot = reader.player_pos().distance_squared_to(info.pos) <= 1.9 * 1.9
	if int(info.used_tick) >= 0:
		_used = info.used_tick
		_clip = clampf((reader.tick() - _used) / (CLIP_S * 60), 0.0, 1.0)


func _process(delta: float) -> void:
	if _rest or sculpture == null:
		return
	var dt := minf(0.06, delta)
	if _used >= 0:
		_clip = minf(1, _clip + dt / CLIP_S)
	_reach = move_toward(_reach, 1.0 if _hot or _open else 0.0, dt * 3.2)
	_clock += (0.0 if ViewPrefs.reduced_motion else dt)
	_pose()


func _pose() -> void:
	var calm := ViewPrefs.reduced_motion
	var close := smoothstep(0, 1, _reach)
	var flash: float = pow(sin(PI * smoothstep(0.27, 0.7, _clip)), 2.0)
	var spent := smoothstep(0.58, 0.96, _clip)
	var charge := maxf(close, 1.0 if _used >= 0 else 0.0)
	var opening := 0.112 + 0.185 * charge + 0.039 * sin(_clock * 2.1)
	var hinge := lerpf(opening * (1.0 - flash), 0.943, spent)
	var lift := (0.4 + 0.24 * sin(_clock * 2.1) + 0.32 * charge) * (1.0 - spent)
	var spin := fposmod(_clock * 0.18 + (0.0 if calm else _clip), 1.0)
	var power := (0.54 + 0.42 * charge + flash * (0.63 if calm else 2.75)) * (1 - 0.96 * spent)
	PropRig.set_pose(sculpture, 0, Transform3D.IDENTITY, Vector4(hinge, lift, spin, _clip), power)
	light.position.y = 1.07 + 0.09 * lift - spent * 0.49
	light.light_energy = power * 0.83
	light.light_color = Color("#A3DEFF").lerp(Color("#FFDF9F"), flash)
	_current.set_shader_parameter("charge", charge)
	_current.set_shader_parameter("clock", _clock)
	_current.set_shader_parameter("clip", _clip)
	_current.set_shader_parameter("calm", 1.0 if calm else 0.0)
	_current.set_shader_parameter("activity", 1.0 - spent)
	_current.set_shader_parameter("density", 0.35 if ViewPrefs.effects_density == "low" else 1.0)
	if _clip >= 1.0:
		_rest = true
		stream.hide()
		light.hide()
		set_process(false)


static func _geometry() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var ids := PackedInt32Array()
	var codes := PackedVector2Array()
	var uv := PackedVector2Array()
	for band in 2:
		for i in SEGMENTS + 1:
			for k in FACETS:
				var p := vertices.size()
				vertices.append(Vector3(float(i) / SEGMENTS, 0, 0))
				uv.append(Vector2(float(i) / SEGMENTS, float(k) / FACETS))
				codes.append(Vector2(band, 0))
				if i < SEGMENTS:
					var q := p + 1 if k + 1 < FACETS else p + 1 - FACETS
					ids.append_array(
						PackedInt32Array([p, q, q + FACETS, p, q + FACETS, p + FACETS])
					)
	for n in CHIPS:
		for k in 4:
			var a := Vector3.RIGHT.rotated(Vector3.UP, PI * k / 2)
			var b := Vector3.RIGHT.rotated(Vector3.UP, PI * (k + 1) / 2)
			for s: float in [-1, 1]:
				for p: Vector3 in [a, b, Vector3(0, 2.45 * s, 0)]:
					ids.append(vertices.size())
					vertices.append(p)
					codes.append(Vector2(2, (n + 0.5) / CHIPS))
					uv.append(Vector2(k * 0.23, s))
	var records := []
	records.resize(Mesh.ARRAY_MAX)
	records[Mesh.ARRAY_VERTEX] = vertices
	records[Mesh.ARRAY_TEX_UV] = uv
	records[Mesh.ARRAY_TEX_UV2] = codes
	records[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, records)
	return mesh
