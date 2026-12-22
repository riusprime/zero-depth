extends RefCounted
## Low-cost relief for the Hollow Crown. All points live outside the ring.
## One repeated finial mesh serves all twelve terrace piers.
const INK := Color("#27203D")
const SLATE := Color("#544468")
const BRONZE := Color("#9C593E")
const GOLD := Color("#F7BD76")
const RUBY := Color("#F52F58")
const EMBER := Color("#FFB68A")
const UP := Vector3.UP
const FORWARD := Vector3.LEFT
var _tool := SurfaceTool.new()


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_tool.set_color(tint.srgb_to_linear())
	_tool.set_normal((b - a).cross(c - a).normalized())
	for point: Vector3 in [a, c, b]:
		_tool.add_vertex(point)


## A bevelled kite, with its ridge facing the gate's local -X.
func _kite(
	center: Vector3, axis: Vector3, length: float, width: float, depth: float, col: Color
) -> void:
	var along := axis * length
	var cross := axis.cross(FORWARD) * width
	var corners := [center + along, center + cross, center - along, center - cross]
	for k in 4:
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[(k + 1) % 4]
		var tone := col if k < 2 else col.darkened(0.27)
		_tri(a, b, center + FORWARD * depth, tone)
		_tri(b, a, center - FORWARD * depth, tone.darkened(0.21))


func _finish() -> ArrayMesh:
	_tool.index()
	var mesh := _tool.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.62
	mat.metallic = 0.27
	# A little light from the metal itself keeps relief readable in shade.
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = 0.38
	mesh.surface_set_material(0, mat)
	return mesh


func finial() -> ArrayMesh:
	# Two swept wings cradle a red crystal. The heavy foot meets the coping.
	var p := UP * 0.75
	for side: int in [-1, 1]:
		var aim := Vector3(0, 1, side * 0.35).normalized()
		var base := p + Vector3.BACK * side * 0.34 - UP * 0.22
		_kite(base, aim, 1.14, 0.21, 0.24, SLATE)
		_kite(base + FORWARD * 0.13, aim, 1.04, 0.14, 0.17, GOLD)
		_kite(base + FORWARD * 0.20, aim, 0.82, 0.10, 0.13, INK)
	_kite(p, UP, 1.32, 0.37, 0.42, BRONZE)
	_kite(p + FORWARD * 0.13, UP, 1.12, 0.305, 0.39, INK)
	_kite(p + FORWARD * 0.32, UP, 0.74, 0.205, 0.35, RUBY)
	_kite(p + FORWARD * 0.56, UP, 0.42, 0.059, 0.14, EMBER)
	return _finish()
