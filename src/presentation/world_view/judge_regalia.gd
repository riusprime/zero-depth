extends RefCounted
## Local-space clockwork relief and light. Meshes are shared by all slots, including
## the echo trail. Only transforms and light colours change during an encounter.

const BRONZE := Color(0.36, 0.095, 0.025)
const GOLD := Color(1.0, 0.54, 0.12)
const IVORY := Color(1.0, 0.94, 0.65)
const BLACK := Color(0.043, 0.015, 0.028)
const CLEAR := Color(1, 1, 1, 0)
const WHITE := Color.WHITE
static var _meshes: Dictionary[StringName, ArrayMesh] = {}
var _st := SurfaceTool.new()


static func mount(parent: Node3D, kind: StringName, additive := true) -> MeshInstance3D:
	if not _meshes.has(kind):
		var builder = new()
		_meshes[kind] = builder._build(kind)
	var part := MeshInstance3D.new()
	part.name = String(kind).capitalize().replace(" ", "")
	part.mesh = _meshes[kind]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.render_priority = 3 if additive else 2
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


static func tint(part: MeshInstance3D, color: Color, strength: float) -> void:
	var mat := part.material_override as StandardMaterial3D
	mat.albedo_color = Color(color, clampf(strength, 0.0, 1.0))


func _build(kind: StringName) -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		&"chapter":
			_chapter_ring()
		&"passage":
			_passage()
		&"bezel":
			_bezel()
		&"tide":
			_tide()
		&"corona":
			_corona()
		&"blade":
			_blade()
		&"plume":
			_plume()
		&"track":
			_track()
		&"meteor":
			_meteor()
		&"burst":
			_burst()
		&"orbit":
			_orbit()
		_:
			assert(false, "Unknown clockwork part")
	return _st.commit()


func _v(p: Vector3, c: Color) -> void:
	_st.set_color(c)
	_st.add_vertex(p)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, lo: Color, hi: Color) -> void:
	_v(a, lo)
	_v(b, lo)
	_v(c, hi)
	_v(a, lo)
	_v(c, hi)
	_v(d, hi)


static func _ray(a: float) -> Vector3:
	return Vector3(cos(a), 0, -sin(a))


## The edges can be at different heights, from a chamfer to a curtain of light.
func _band(
	r: float,
	y: float,
	outer: float,
	top: float,
	lo: Color,
	hi: Color,
	start := 0.0,
	span := TAU,
	steps := 64
) -> void:
	var last := _ray(start)
	for k in range(1, steps + 1):
		var next := _ray(start + span * k / steps)
		_quad(
			last * r + Vector3.UP * y,
			next * r + Vector3.UP * y,
			next * outer + Vector3.UP * top,
			last * outer + Vector3.UP * top,
			lo,
			hi
		)
		last = next


## Four ground facets and a raised ridge, with one facet in shadow.
func _cut(
	at: Vector3, along: Vector3, across: Vector3, height: float, edge: Color, peak: Color
) -> void:
	var tip := at + Vector3.UP * height
	var points := [at - along, at - across, at + along, at + across]
	for i in 4:
		_v(points[i], edge)
		_v(points[(i + 1) % 4], edge)
		_v(tip, peak.darkened(0.33) if i == 0 else peak)


func _bezel() -> void:
	_band(0.72, 0, 1.0, 0.015, Color(BLACK, 0.28), BLACK)
	_band(1, 0, 0.97, 0.082, BRONZE, IVORY)
	_band(0.97, 0.082, 0.936, 0.065, GOLD, BRONZE)
	_band(0.86, 0.048, 0.88, 0.065, GOLD, IVORY)
	for k in 12:
		var a := TAU * k / 12.0
		var d := _ray(a)
		var side := d.cross(Vector3.UP)
		var major := k % 3 == 0
		_cut(
			d * 0.84 + Vector3.UP * 0.075,
			d * (0.154 if major else 0.09),
			side * (0.073 if major else 0.04),
			0.115,
			BRONZE,
			IVORY
		)
		_band(0.70, 0.035, 0.74, 0.082, BRONZE, GOLD, a + 0.08, 0.36, 5)
		for j in range(1, 4):
			_band(0.89, 0.067, 0.935, 0.068, BRONZE, IVORY, a + 0.131 * j, 0.017, 1)


## Waves break into two irregular offset crests. Stay inside the actual radius.
func _tide() -> void:
	_band(0.64, 0, 0.955, 0.12, CLEAR, Color(WHITE, 0.27))
	_band(0.93, 0.065, 0.986, 0.16, CLEAR, WHITE)
	_band(0.986, 0.16, 1.0, 0.04, WHITE, CLEAR)
	for layer in 2:
		var r := 0.966 - 0.09 * layer
		for i in 144:
			var a := TAU * i / 144.0
			var b := TAU * (i + 1) / 144.0
			var va := _ray(a) * r
			var vb := _ray(b) * r
			var ha := _crest(a, layer)
			var hb := _crest(b, layer)
			var offset := 0.16 + layer * 0.085
			var ta := _ray(a + offset) * (r - ha * 0.104) + Vector3.UP * ha
			var tb := _ray(b + offset) * (r - hb * 0.104) + Vector3.UP * hb
			_quad(va, vb, tb, ta, Color(WHITE, 0.31), CLEAR)
			_quad(
				ta, tb, tb + Vector3.UP * 0.065, ta + Vector3.UP * 0.065, Color(WHITE, 0.38), CLEAR
			)
	for i in 60:
		var d := _ray(TAU * i / 60.0)
		var long := i % 5 == 0
		_cut(
			d * 0.864 + Vector3.UP * 0.14,
			d * (0.095 if long else 0.04),
			d.cross(Vector3.UP) * 0.012,
			0.24 if long else 0.11,
			Color(WHITE, 0.25),
			WHITE
		)


static func _crest(a: float, layer: int) -> float:
	var t := a + layer * 1.35
	return (
		0.22
		+ 0.65 * pow(0.5 + 0.5 * sin(7 * t + sin(t * 3)), 2)
		+ 0.105 * sin(t * 19)
		+ 0.075 * cos(t * 31)
	)


func _corona() -> void:
	_band(0.49, 0.02, 0.85, 0.11, CLEAR, Color(WHITE, 0.28))
	_band(0.85, 0.11, 0.89, 0.025, Color(WHITE, 0.58), CLEAR)
	for i in 12:
		var a := TAU * i / 12.0
		var d := _ray(a)
		var h := 0.32 + 0.63 * (0.5 + 0.5 * sin(7.0 * i))
		var p := d * 0.83
		var edge := d.cross(Vector3.UP)
		_quad(
			p - edge * 0.08,
			p + edge * 0.08,
			p * 0.92 + edge * 0.32 + Vector3.UP * h,
			p * 0.92 + edge * 0.31 + Vector3.UP * h,
			Color(WHITE, 0.6),
			CLEAR
		)
		_cut(
			p * 0.92 + edge * 0.27 + Vector3.UP * (h + 0.05),
			edge * 0.035,
			d * 0.036,
			0.107,
			Color(WHITE, 0.32),
			WHITE
		)
		_band(0.875, 0.09, 0.92, 0.155, WHITE, Color(WHITE, 0.12), a, 0.38, 6)


## Swept hour hand. X spans [0,1], Z spans the half-width on either side.
func _blade() -> void:
	for sign_z in [-1.0, 1.0]:
		var z: float = sign_z
		_quad(
			Vector3(0, 0, z),
			Vector3(1, 0, z),
			Vector3(1, 0.14, 0.82 * z),
			Vector3(0, 0.14, 0.82 * z),
			BLACK,
			GOLD
		)
		_quad(
			Vector3(0, 0.14, 0.82 * z),
			Vector3(1, 0.14, 0.82 * z),
			Vector3(1, 0.18, 0),
			Vector3(0, 0.18, 0),
			IVORY,
			BRONZE
		)
		_quad(
			Vector3(0, 0.14, 0.7 * z),
			Vector3(1, 0.14, 0.7 * z),
			Vector3(1, 0.24, 0),
			Vector3(0, 0.24, 0),
			BLACK,
			BRONZE
		)
	for i in 5:
		var at := Vector3((i + 0.5) / 5, 0.17, 0)
		_cut(at, Vector3.RIGHT * 0.098, Vector3.BACK * 0.66, 0.22, BRONZE, IVORY)
		_cut(at + Vector3.UP * 0.12, Vector3.RIGHT * 0.055, Vector3.BACK * 0.37, 0.13, GOLD, WHITE)
	for x in [0.05, 0.95]:
		_cut(Vector3(x, 0.15, 0), Vector3.RIGHT * 0.05, Vector3.BACK, 0.35, BLACK, GOLD)


func _plume() -> void:
	_quad(
		Vector3(0, 0, 0),
		Vector3(1, 0, 0),
		Vector3(1, 0.05, 1),
		Vector3(0, 0.05, 0.1),
		Color(WHITE, 0.42),
		CLEAR
	)
	for k in 18:
		var x := (k + 0.5) / 18
		var h := 0.19 + 0.2 * sin(12 * x)
		var t := x * (0.55 + 0.4 * cos(k * 8.15))
		_quad(
			Vector3(x - 0.014, h, 0),
			Vector3(x + 0.014, h, 0),
			Vector3(x + 0.009, h + 0.21, t),
			Vector3(x, h + 0.21, t),
			WHITE,
			CLEAR
		)
		_cut(
			Vector3(x, h + 0.27, t), Vector3.RIGHT * 0.005, Vector3.BACK * 0.026, 0.09, CLEAR, WHITE
		)


func _track() -> void:
	for z in [-0.5, 0.5]:
		_quad(
			Vector3(-0.5, 0, 0),
			Vector3(0.5, 0, 0),
			Vector3(0.5, 0, z),
			Vector3(-0.5, 0, z),
			Color(WHITE, 0.39),
			CLEAR
		)
		_quad(
			Vector3(-0.5, 0, z),
			Vector3(0.5, 0, z),
			Vector3(0.5, 0, z * 0.83),
			Vector3(-0.5, 0, z * 0.83),
			Color(WHITE, 0.44),
			CLEAR
		)
	for i in 8:
		var p := Vector3((i - 3.5) / 8, 0.02, 0)
		_cut(p, Vector3.RIGHT * 0.022, Vector3.BACK * 0.12, 0.064, Color(WHITE, 0.25), WHITE)


func _meteor() -> void:
	for k in 6:
		var angle := k * TAU / 6
		var v := Vector3(0, cos(angle), sin(angle))
		var w := v.cross(Vector3.RIGHT)
		var tip := v * 0.68
		_quad(
			tip - w * 0.33,
			tip + w * 0.33,
			Vector3(-5.6 + cos(k * 3.1), 0, 0) + w * 0.08,
			Vector3(-5.6 + cos(k * 3.1), 0, 0),
			Color(WHITE, 0.8),
			CLEAR
		)
		_cut(tip, Vector3.RIGHT * 0.93, w * 0.22, 0.26, Color(WHITE, 0.4), WHITE)
	_band(0.25, 0.05, 1.2, 0.05, WHITE, CLEAR, 0, TAU, 24)


func _burst() -> void:
	_band(0.08, 0.06, 1.0, 0.08, WHITE, CLEAR)
	for k in 20:
		var d := _ray(TAU * k / 20)
		var e := d.cross(Vector3.UP)
		var h := 0.4 + 1.25 * pow(sin(k * 4.74), 2.0)
		var at := d * (0.46 + 0.32 * cos(k * 2))
		var tip := at * 1.25 + Vector3.UP * h
		_quad(at - e * 0.12, at + e * 0.12, tip + e * 0.015, tip, Color(WHITE, 0.82), CLEAR)
		_cut(tip, e * 0.032, d * 0.036, 0.135, Color(WHITE, 0.35), WHITE)


func _orbit() -> void:
	for i in 3:
		var a := TAU * i / 3
		_band(0.89, 0.0, 0.94, 0.04, WHITE, CLEAR, a, 1.54, 24)
		_band(0.82, 0.0, 0.9, 0.0, CLEAR, Color(WHITE, 0.52), a, 1.54, 24)
		var d := _ray(a)
		_cut(d * 0.91, d * 0.086, d.cross(Vector3.UP) * 0.125, 0.12, Color(WHITE, 0.5), WHITE)


## Chapter ring along the outside of the Judge's 135-degree sector.
func _chapter_ring() -> void:
	var start := -PI * 0.375
	var span := PI * 0.75
	_band(0.94, 0.015, 0.999, 0.035, Color(BLACK, 0.2), BLACK, start, span)
	_band(0.986, 0.045, 1.0, 0.105, BRONZE, IVORY, start, span)
	_band(0.945, 0.045, 0.95, 0.074, BRONZE, GOLD, start, span)
	for i in 25:
		var a := start + span * i / 24
		var d := _ray(a)
		var side := d.cross(Vector3.UP)
		if i % 4 == 0:
			_cut(d * 0.94 + Vector3.UP * 0.064, d * 0.058, side * 0.023, 0.25, BRONZE, IVORY)
			_cut(d * 0.94 + Vector3.UP * 0.22, d * 0.024, side * 0.01, 0.135, GOLD, WHITE)
		else:
			_cut(d * 0.965 + Vector3.UP * 0.06, d * 0.022, side * 0.006, 0.09, GOLD, IVORY)
		if i < 24:
			_band(0.952, 0.054, 0.976, 0.078, Color(BRONZE, 0.6), GOLD, a + 0.023, 0.05, 3)


func _passage() -> void:
	var start := -PI * 0.375
	var span := PI * 0.75
	_band(0.99, 0.09, 1.0, 0.44, Color(WHITE, 0.45), CLEAR, start, span)
	for i in 12:
		var a := start + span * (i + 0.5) / 12
		var d := _ray(a)
		_band(0.98, 0.09, 1.0, 0.14, Color(WHITE, 0.12), WHITE, a - 0.06, 0.12, 4)
		_cut(
			d + Vector3.UP * 0.17,
			d * 0.012,
			d.cross(Vector3.UP) * 0.017,
			0.18,
			Color(WHITE, 0.15),
			WHITE
		)
