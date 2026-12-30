class_name EndingReveal
extends Node3D
## A short shot, sampled from the paused world's saved reveal tick. The two
## devices share a single transient crown because their entrances never overlap.
const FORM := preload("ending_form.gdshader")
const PETALS := 14
const LIP := 26
const SPARKS := 46
const ENTRANCE := 56
const Y := Vector3.UP
static var _mesh: ArrayMesh
var portal: AscensionPortal
var device: LoopDevice
var _flow := ShaderMaterial.new()
var _crown := MeshInstance3D.new()
var _origin := Vector3.ZERO
var _camera_owned := false
var _dais := Vector3.ZERO


func setup(p_portal: AscensionPortal, p_device: LoopDevice) -> void:
	name = "EndingReveal"
	portal = p_portal
	device = p_device
	_dais = portal.position + portal.basis.x * AscensionPortal.COLUMN_X
	if _mesh == null:
		_mesh = _carve()
	_crown.name = "Crown"
	_crown.mesh = _mesh
	_flow.shader = FORM
	_crown.material_override = _flow
	_crown.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 6, 10))
	_crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crown.set_meta(ShaderWarmup.WARM_META, true)
	_crown.visible = false
	add_child(_crown)


func sync(r: WorldReader, rig: IsoRig) -> void:
	var age := r.reveal_tick()
	var showing := age >= 0 and not ViewPrefs.reduced_motion
	var settled := 999 if not showing else age
	var lit := r.portal_active()
	portal.visible = lit
	if portal.is_sealed() == lit:
		portal.set_sealed(not lit)
	if lit:
		var frame := settled - WorldReader.REVEAL_PORTAL
		portal.position.y = _emerge(frame, 3.5)
		portal.form_at(frame)
	var green := r.loop_device_active()
	if device != null:
		device.visible = green
		if device.is_sealed() == green:
			device.set_sealed(not green)
		if green:
			device.position.y = _emerge(settled - WorldReader.REVEAL_LOOP, 1.85)
	_crown.visible = false
	if showing and lit:
		var t := age - (WorldReader.REVEAL_LOOP if green else WorldReader.REVEAL_PORTAL)
		if t < ENTRANCE:
			_crown.visible = true
			_crown.position = Vector3(device.position.x, 0, device.position.z) if green else _dais
			_flow.set_shader_parameter("phase", float(t) / ENTRANCE)
			_flow.set_shader_parameter("span", 0.86 if green else 1.36)
			_flow.set_shader_parameter(
				"hue", LoopDevice.GREEN if green else AscensionPortal.LAVENDER
			)
			_flow.set_shader_parameter(
				"density", 0.36 if ViewPrefs.effects_density == "low" else 1.0
			)
	if showing and age >= WorldReader.REVEAL_REWARD:
		_track(rig, age, r.reveal_length())
	elif _camera_owned:
		_camera_owned = false
		rig.reveal_zoom = 1.0
		rig.snap_to(_origin)
		rig.target = SimPlane.to_3d(r.player_pos())


static func _emerge(frame: int, depth: float) -> float:
	var u := clampf(float(frame) / 37.0, 0.0, 1.0)
	var up := smoothstep(0.0, 0.82, u)
	var settle := smoothstep(0.82, 1.0, u)
	return -depth * (1.0 - up) + 0.067 * (up - settle)


func _track(rig: IsoRig, age: int, finish: int) -> void:
	if not _camera_owned:
		_camera_owned = true
		_origin = rig.position
	var into := smoothstep(WorldReader.REVEAL_REWARD, WorldReader.REVEAL_PORTAL + 5.0, age)
	var back := smoothstep(finish - WorldReader.REVEAL_RETURN, finish, age)
	var weight := into * (1.0 - back)
	var center := _dais + Y * 1.55
	var zoom := minf(1.49, rig.view_size / 10.0)
	if device != null:
		# Start close on the column. Ease out to fit both choices, including
		# opposing walls and the narrower camera of a 4:3 window.
		var pair := smoothstep(WorldReader.REVEAL_LOOP - 57.0, WorldReader.REVEAL_LOOP + 2.0, age)
		var other := Vector3(device.position.x, 0.75, device.position.z)
		var offset := rig.camera.global_basis.inverse() * (other - center)
		var rect := (
			rig.get_viewport().get_visible_rect().size if rig.is_inside_tree() else Vector2(16, 9)
		)
		var aspect := rect.x / maxf(rect.y, 1.0)
		var size := maxf((absf(offset.x) + 8.0) / aspect, absf(offset.y) + 8.8)
		center = center.lerp((center + other) * 0.5, pair)
		zoom = lerpf(zoom, minf(1.37, rig.view_size / size), pair)
	rig.snap_to(_origin.lerp(center, weight))
	rig.reveal_zoom = lerpf(1.0, zoom, weight)


static func _carve() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedVector2Array()
	var codes := PackedVector2Array()
	var groups := [PETALS, LIP, SPARKS]
	for group in groups.size():
		var count: int = groups[group]
		for n in count:
			for k in 4:
				var a := Vector3.RIGHT.rotated(Y, PI * k / 2.0)
				var b := Vector3.RIGHT.rotated(Y, PI * (k + 1) / 2.0)
				for tip: float in [-0.41, 0.63]:
					for p: Vector3 in [a, b, Y * tip]:
						vertices.append(p)
						colors.append(Vector2(absf(p.y), (k % 3) * 0.39 + absf(p.y) * 0.4))
						codes.append(Vector2((n + 0.5) / count, group))
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = vertices
	parts[Mesh.ARRAY_TEX_UV] = colors
	parts[Mesh.ARRAY_TEX_UV2] = codes
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh
