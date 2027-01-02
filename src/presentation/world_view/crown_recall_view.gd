extends Node3D
## The same locked endpoints that the collision sweeps use. Always keep
## directional marks and solid teeth, including at the lowest effects level.

const Teeth := preload("crown_teeth.gd")
const OUT := Color(1.0, 0.63, 0.18)
const BACK := Color(0.88, 0.38, 1.0)
const PALE := Color(1.0, 0.92, 0.71)
const FLOOR := 0.073

## Pose of the aimed tooth, also available in a headless rehearsal.
var lead := Transform3D.IDENTITY
var _teeth := MultiMesh.new()
var _tracks := ImmediateMesh.new()


func _init() -> void:
	name = "BrokenCrown"
	var mesh := MultiMeshInstance3D.new()
	_teeth.transform_format = MultiMesh.TRANSFORM_3D
	_teeth.use_custom_data = true
	_teeth.mesh = Teeth.make()
	_teeth.instance_count = 13
	_teeth.visible_instance_count = 0
	mesh.multimesh = _teeth
	mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh.extra_cull_margin = 64.0
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	var floor_mark := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	floor_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mark.mesh = _tracks
	floor_mark.material_override = mat
	add_child(floor_mark)
	visible = false


func sync(tg: Dictionary) -> void:
	visible = tg.get("shape", &"") == &"crown_recall"
	if not visible:
		return
	var lanes: PackedVector2Array = tg.lanes
	_tracks.clear_surfaces()
	_teeth.visible_instance_count = lanes.size() / 2
	if lanes.is_empty():
		return
	var back := bool(tg.returning)
	var tint := BACK if back else OUT
	var power := float(tg.turn) if back else float(tg.progress) / 1000.0
	var heat := 0.4 + power * 0.6
	var radius := float(tg.radius)
	_tracks.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0, lanes.size(), 2):
		var start := lanes[k]
		var end := lanes[k + 1]
		var at := start.lerp(end, float(tg.fraction))
		var from := end if back else start
		var to := start if back else end
		var d := (to - from).normalized()
		# Floor behind a passing tooth is safe until the next warning.
		_strip(at, to, radius, Color(tint, 0.03 + 0.072 * heat))
		_strip(at, to, 0.035, Color(tint, 0.27 + 0.37 * heat))
		_arrows(from, to, at, d, heat, tint)
		# A bright, short tail joins each solid tooth to its exact floor position.
		_strip(at - d * 0.37, at + d * 0.25, radius * 0.77, Color(tint, 0.74))
		_tooth(k / 2, at, d, heat, radius)
	_tracks.surface_end()


func _tooth(k: int, at: Vector2, d: Vector2, heat: float, radius: float) -> void:
	var ahead := SimPlane.to_3d(d)
	var right := Vector3.UP.cross(ahead)
	var width := radius * 2.0
	var b := Basis(right * width, ahead * width, Vector3.UP * 0.97)
	var p := SimPlane.to_3d(at, 0.42) - ahead * radius
	var pose := Transform3D(b, p)
	if k == 0:
		lead = pose
	_teeth.set_instance_transform(k, pose)
	_teeth.set_instance_custom_data(k, Color(heat, 0.0, 0.0))


func _arrows(from: Vector2, to: Vector2, at: Vector2, d: Vector2, heat: float, tint: Color) -> void:
	var n := d.orthogonal() * 0.24
	var count := maxi(1, floori(from.distance_to(to) / 3.0))
	for k in count:
		var tip := from.lerp(to, (k + 0.54) / count)
		if (tip - at).dot(d) <= 0.32:
			continue
		var rear := tip - d * 0.32
		var color := Color(tint.lerp(PALE, 0.38), 0.62 + heat * 0.38)
		_strip(rear + n, tip, 0.052, color)
		_strip(rear - n, tip, 0.052, color)


func _strip(a: Vector2, b: Vector2, half: float, tint: Color) -> void:
	if a.is_equal_approx(b):
		return
	var n := (b - a).normalized().orthogonal() * half
	_tracks.surface_set_color(tint)
	for p: Vector2 in [a + n, a - n, b + n, a - n, b + n, b - n]:
		_tracks.surface_add_vertex(SimPlane.to_3d(p, FLOOR))
