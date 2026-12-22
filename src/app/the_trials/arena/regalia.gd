extends MeshInstance3D
## A broken diadem frames the Crown's first body. Its inlaid rim and the
## clasp on each stone bay are one surface, entirely outside the floor.
const PARAPET_OFFSET := 0.625
const BAYS := 32  # Crown masonry mitres each angular segment to 1/32 turn.
const IRON := Color("#28223b")
const BRASS := Color("#b17a44")
const LIGHT := Color("#f2c289")
const EDGE := Color("#734846")
const RUBY := Color("#cf3656")
const GEM := Color("#9287fb")
const BLAZE := Color("#d3c4ff")

var _tool := SurfaceTool.new()


static func bay_height(azimuth: float) -> float:
	return -0.77 + 0.26 * smoothstep(0.0, 0.75, -sin(azimuth))


func build(radius: float) -> void:
	name = "Regalia"
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_diadem(radius)
	for k in BAYS:
		_bezel(TAU * k / BAYS, radius + PARAPET_OFFSET, PI / BAYS, k % 2 == 0)
	_tool.index()
	mesh = _tool.commit()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.55
	material.metallic = 0.24
	material.emission_enabled = true
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission_energy_multiplier = 0.43
	material.emission = Color.WHITE
	material_override = material


func _diadem(radius: float) -> void:
	var base := Vector3(0, -0.29, -radius - 2.0)
	var up := Vector3.BACK
	# Half an astrolabe, framed by a return at each end.
	for k in 64:
		var t := PI * k / 64
		var p := Vector3(cos(t), sin(t), 0.0)
		var q := p.rotated(up, PI / 64)
		_band(base, p, q, 2.39, 3.04, IRON)
		_band(base + up * 0.025, p, q, 2.51, 2.56, BRASS)
		_band(base + up * 0.03, p, q, 2.88, 2.98, EDGE)
		_band(base + up * 0.04, p, q, 2.98, 3.04, LIGHT)
	for k in 17:
		var angle := PI * k / 16
		var aim := Vector3(cos(angle), sin(angle), 0.0)
		var across := aim.cross(up)
		var at := base + aim * 2.74 + up * 0.09
		if k % 2 == 1:
			_kite(at, aim * 0.175, across * 0.055, up * 0.14, LIGHT)
		else:
			var size := 1.41 if k % 4 == 0 else 0.96
			_kite(at, aim * 0.41 * size, across * 0.19, up * 0.13, BRASS)
			_kite(at + up * 0.09, aim * 0.29 * size, across * 0.13, up * 0.1, IRON)
			_kite(at + up * 0.17, aim * 0.18 * size, across * 0.08, up * 0.08, RUBY)
			if k == 4 or k == 12:
				_kite(at + aim * 0.37, aim * 0.93, across * 0.105, up * 0.08, LIGHT)


func _band(origin: Vector3, a: Vector3, b: Vector3, r0: float, r1: float, tone: Color) -> void:
	var l := origin + a * r0
	var r := origin + b * r0
	_face(l, r, origin + a * r1, tone)
	_face(origin + a * r1, r, origin + b * r1, tone)


func _bezel(azimuth: float, reach: float, sweep: float, large: bool) -> void:
	var out := Vector3(cos(azimuth), 0, sin(azimuth))
	var across := out.cross(Vector3.UP)
	var p := out * reach
	p.y = 0.814 + bay_height(azimuth)
	var half := reach * tan(sweep)
	for side: int in [-1, 1]:
		var a := p + side * across * 0.05
		var b := p + side * across * (half - 0.054)
		_face(a - out * 0.023, a + out * 0.023, b - out * 0.023, EDGE)
		_face(a + out * 0.023, b + out * 0.023, b - out * 0.023, BRASS)
	var size := 1.0 if large else 0.57
	_kite(p, across * 0.69 * size, out * 0.26 * size, Vector3.UP * 0.07, BRASS)
	_kite(p + Vector3.UP * 0.045, across * 0.49 * size, out * 0.17 * size, Vector3.UP * 0.075, IRON)
	if large:
		_kite(p + Vector3.UP * 0.095, across * 0.31, out * 0.109, Vector3.UP * 0.087, GEM)
		_kite(p + Vector3.UP * 0.163, across * 0.097, out * 0.04, Vector3.UP * 0.03, BLAZE)


func _kite(at: Vector3, axis: Vector3, across: Vector3, tip: Vector3, color: Color) -> void:
	var corners := [at + axis, at + across, at - axis, at - across]
	for i in 4:
		var tone := color if i == 0 else color.darkened([0.0, 0.2, 0.46, 0.09][i])
		_face(corners[i], corners[(i + 1) % 4], at + tip, tone)


func _face(a: Vector3, b: Vector3, c: Vector3, tone: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var back := normal.y < 0 or (is_zero_approx(normal.y) and normal.z < 0)
	_tool.set_color(tone)
	_tool.set_normal(-normal if back else normal)
	_tool.add_vertex(a)
	_tool.add_vertex(b if back else c)
	_tool.add_vertex(c if back else b)
