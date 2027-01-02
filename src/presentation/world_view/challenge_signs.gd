extends Node3D
## Ground marks are attached to the group, not individual enemy models. The
## crown therefore works on batched enemies and ordinary actors alike. Meter
## changes only adjust visible_instance_count. Geometry is built once.

const SEGMENTS := 96
const GOLD := Color("#ffd079")
const AQUA := Color("#7ef6da")
const LILAC := Color("#d9adff")

var _inner: MultiMeshInstance3D
var _outer: MultiMeshInstance3D
var _crown: MeshInstance3D
var _last_actor := -1
var _mode := &""


func sync(reader: WorldReader, ground: Callable) -> void:
	var signs := reader.challenge_signs()
	visible = not signs.is_empty()
	if not visible:
		return
	if _mode != reader.challenge_id():
		_setup(reader.challenge_id())
	var at := reader.player_pos()
	var actor := int(signs.get("actor", -1))
	if _mode == &"kings_guard":
		var i := reader.actor_index(actor)
		if i <= 0:
			hide()
			return
		at = reader.actor_pos(i)
		var radius := float(signs.radius)
		_inner.scale = Vector3(radius, 1.0, radius)
		_amount(_inner, float(signs.fraction))
		_crown.position.y = maxf(1.05, 2.2 * reader.actor_radius(i))
	elif _mode == &"close_quarters":
		_inner.scale = Vector3(signs.inner, 1.0, signs.inner)
		_outer.scale = Vector3(signs.outer, 1.0, signs.outer)
	elif _mode == &"stillwater":
		_amount(_inner, float(signs.charge))
		_amount(_outer, float(signs.burst))
	position = ground.call(at)
	position.y += 0.04
	if actor != _last_actor:
		_last_actor = actor
		reset_physics_interpolation()


func _amount(band: MultiMeshInstance3D, fraction: float) -> void:
	band.multimesh.visible_instance_count = clampi(roundi(fraction * SEGMENTS), 0, SEGMENTS)


func _setup(id: StringName) -> void:
	for node in get_children():
		node.queue_free()
	_mode = id
	match id:
		&"kings_guard":
			_inner = _ring(1.0, 0.012, 0.70, Color(GOLD, 0.7))
			_crown = _crest()
		&"close_quarters":
			_inner = _ring(1.0, 0.014, 0.88, Color(AQUA, 0.58))
			_outer = _ring(1.0, 0.006, 0.48, Color(LILAC, 0.52))
		&"stillwater":
			_inner = _ring(0.75, 0.075, 1.01, AQUA)
			_outer = _ring(0.84, 0.085, 1.01, GOLD)


static func _material(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	if tint.a < 1:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _ring(radius: float, width: float, fill: float, tint: Color) -> MultiMeshInstance3D:
	var strip := BoxMesh.new()
	strip.size = Vector3(radius * TAU / SEGMENTS * fill, 0.014, width)
	strip.material = _material(tint)
	var segments := MultiMesh.new()
	segments.transform_format = MultiMesh.TRANSFORM_3D
	segments.mesh = strip
	segments.instance_count = SEGMENTS
	for i in SEGMENTS:
		var rot := Basis(Vector3.UP, -TAU * i / SEGMENTS)
		var point := rot * Vector3(0, 0, -radius)
		segments.set_instance_transform(i, Transform3D(rot, point))
	var band := MultiMeshInstance3D.new()
	band.multimesh = segments
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(band)
	return band


func _crest() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := [
		Vector3(-0.25, 0.0, 0),
		Vector3(-0.33, 0.33, 0),
		Vector3(-0.14, 0.18, 0),
		Vector3(0, 0.43, 0),
		Vector3(0.14, 0.18, 0),
		Vector3(0.33, 0.33, 0),
		Vector3(0.25, 0, 0),
		Vector3(0.0, 0.02, 0),
		Vector3(-0.24, -0.035, 0),
		Vector3(0.24, -0.035, 0),
		Vector3(-0.22, -0.085, 0),
		Vector3(0.22, -0.085, 0),
	]
	for i in range(6):
		for index in [7, i, i + 1]:
			st.add_vertex(points[index])
	for index in [8, 9, 10, 10, 9, 11]:
		st.add_vertex(points[index])
	var crest := MeshInstance3D.new()
	var material := _material(GOLD)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	crest.mesh = st.commit()
	crest.material_override = material
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crest)
	return crest
