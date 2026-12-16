class_name AttackFormPool
extends MultiMeshInstance3D
## One MultiMesh pool of an attack form's layer (or a particle kind): a fixed number of instances,
## refilled every drawn frame (begin → add → finish) and shown up to the count added. One draw call per pool however
## many attacks are on screen; a pool never grows, with one upload for a busy layer (PRESENTATION §7).

static var _writer: Object
static var _checked := false

var capacity := 0
var used := 0
## Choose once per frame from the last occupancy. Small or unchanged pools avoid full uploads.
var bulk_min := 64
var queued := false
var _written := 0
var _bulk := false
var _dirty := false
## What was added this frame, kept on the CPU side too (the headless renderer keeps no instance buffer to read back).
var _xfs: Array[Transform3D] = []
var _colors := PackedColorArray()


func _init(p_name: StringName, p_mesh: Mesh, material: Material, p_capacity: int) -> void:
	name = String(p_name)
	capacity = p_capacity
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = p_mesh
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	multimesh = mm
	visible = false
	_xfs.resize(capacity)
	_colors.resize(capacity)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# The instances are in world space and spread over the room: never cull the pool by its first instance's box.
	custom_aabb = AABB(Vector3(-512, -8, -512), Vector3(1024, 32, 1024))


func begin() -> void:
	if used >= bulk_min and not _checked:
		_checked = true
		if ClassDB.class_exists(EnemyBatch.NATIVE_CLASS):
			var writer: Object = ClassDB.instantiate(EnemyBatch.NATIVE_CLASS)
			if writer.has_method(&"form_buffer"):
				_writer = writer
	_bulk = used >= bulk_min and _writer != null
	_dirty = false
	used = 0


## Adds one instance; false (and nothing drawn) once the pool is full.
func add(xf: Transform3D, c: Color) -> bool:
	if used >= capacity:
		return false
	if used >= _written or _xfs[used] != xf:
		if _bulk:
			_dirty = true
		else:
			multimesh.set_instance_transform(used, xf)
		_xfs[used] = xf
	if used >= _written or _colors[used] != c:
		if _bulk:
			_dirty = true
		else:
			multimesh.set_instance_color(used, c)
		_colors[used] = c
	used += 1
	return true


## Each write is a RenderingServer call, so a pool that shows the same as last frame writes nothing.
func finish() -> void:
	if _dirty:
		var buffer: PackedFloat32Array = _writer.call(&"form_buffer", _xfs, _colors, used)
		if buffer.size() == capacity * 16:
			multimesh.buffer = buffer
		else:
			for i in used:
				multimesh.set_instance_transform(i, _xfs[i])
				multimesh.set_instance_color(i, _colors[i])
		_written = used  # A full upload replaces the hidden tail too.
	else:
		_written = maxi(_written, used)
	if multimesh.visible_instance_count != used:
		multimesh.visible_instance_count = used
	if visible != (used > 0):
		visible = used > 0


## The instance's transform and colour as last added (tests).
func instance_transform(i: int) -> Transform3D:
	return _xfs[i]


func instance_color(i: int) -> Color:
	return _colors[i]
