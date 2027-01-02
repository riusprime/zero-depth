extends Node3D
## The two Wardens share one mesh of rising crescents. Its outside lip is the
## exact hit front, even for an expanded wave. Bite marks are cuts in the air.
## Each pool is rewritten once per sync, with no per-hit nodes.

const ICE := Color("#63DFFF")
const GILT := Color("#FFB04F")
const VIOLET := Color("#C696FF")
const MOON := Color("#A2FFE2")
const WAVE_LIMIT := 24
const CUT_LIMIT := 48

var waves: MultiMesh
var cuts: MultiMesh
var sparks: MultiMesh
var _tick := 0
var _detail := false
var _calm := false
var _spark_tick := -1


func _init() -> void:
	# A slot can be reused by an unrelated attack on the next tick.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	waves = _pool("Crescents", _crests(), WAVE_LIMIT)
	cuts = _pool("Fangs", _fangs(), CUT_LIMIT)
	sparks = _pool("Heartstones", _sparks(), WAVE_LIMIT)


func _pool(label: String, mesh: Mesh, limit: int) -> MultiMesh:
	var draw := MultiMeshInstance3D.new()
	draw.name = label
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = mesh
	m.instance_count = limit
	m.visible_instance_count = 0
	draw.multimesh = m
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw.material_override = mat
	add_child(draw)
	return m


static func _ribbon(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, edge: Color, inner: Color
) -> void:
	st.set_color(edge)
	st.add_vertex(a)
	st.add_vertex(b)
	st.set_color(inner)
	st.add_vertex(c)
	st.add_vertex(c)
	st.add_vertex(d)
	st.set_color(edge)
	st.add_vertex(a)


static func _crests() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 48.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 48.0)
		var h := sin(PI * (i % 8) / 8.0)
		var k := sin(PI * ((i + 1) % 8) / 8.0)
		var p := a * (0.984 - 0.072 * h) + Vector3.UP * h * h
		var q := b * (0.984 - 0.072 * k) + Vector3.UP * k * k
		# A full, fine edge under six rising fins, with a transparent inner falloff.
		_ribbon(st, a, b, b * 0.965, a * 0.965, Color.WHITE, Color.WHITE)
		_ribbon(
			st,
			a * 0.971,
			b * 0.971,
			b * 0.72,
			a * 0.72,
			Color(0.35, 0.74, 1.0, 0.45),
			Color(0.26, 0.39, 0.96, 0.0)
		)
		_ribbon(st, p, q, b, a, Color(1, 1, 1, 0.89), Color(0.7, 0.52, 1, 0.08))
		_ribbon(st, p, q, q.lerp(b, 0.19), p.lerp(a, 0.19), Color.WHITE, Color(1, 1, 1, 0.2))
	st.index()
	return st.commit()


# The pack's heartstones lift up behind the advancing edge. Each quartet of
# faces catches a different shade. Keep them inside the damage radius.
static func _sparks() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.18) / 12.0)
		var large := i % 2 == 0
		var point := ray * (0.84 if large else 0.66)
		point.y = (1.07 if large else 0.57) + 0.23 * sin(1.7 * i)
		var size := 1.0 if large else 0.57
		var tip := point + (Vector3.UP * 0.26 + ray * 0.042) * size
		var root := point - (Vector3.UP * 0.48 + ray * 0.058) * size
		for side in 4:
			var a := point + ray.rotated(Vector3.UP, PI * side / 2) * 0.029 * size
			var b := point + ray.rotated(Vector3.UP, PI * (side + 1) / 2) * 0.029 * size
			st.set_color(Color.WHITE)
			st.add_vertex(tip)
			st.set_color(Color(0.65, 0.76, 1) if side % 2 else Color.WHITE)
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(b)
			st.add_vertex(a)
			st.set_color(Color(0.46, 0.65, 1, 0.04))
			st.add_vertex(root)
	st.index()
	return st.commit()


static func _fangs() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1, 1]:
		var last := Vector3.ZERO
		var inside := Vector3.ZERO
		for i in 11:
			var u := i / 10.0
			var arch := sin(u * PI)
			var point := Vector3((u - 0.5) * 1.63, arch * 0.56, side * (0.35 - arch * 0.23))
			var back := point + Vector3(0, -0.216, 0.146 * side) * arch
			if i > 0:
				_ribbon(st, last, point, back, inside, Color.WHITE, Color(0.68, 0.9, 1, 0.06))
			last = point
			inside = back
	st.index()
	return st.commit()


func begin(tick: int) -> void:
	_tick = tick
	_calm = ViewPrefs.reduced_motion
	_detail = not _calm and ViewPrefs.effects_density == "high"
	waves.visible_instance_count = 0
	cuts.visible_instance_count = 0
	sparks.visible_instance_count = 0


func front(at: Vector3, radius: float, hue: Color, strength := 1.0) -> void:
	var i := waves.visible_instance_count
	if radius <= 0.0 or i >= WAVE_LIMIT:
		return
	var angle := 0.0 if _calm else _tick * 0.028
	var height := minf(0.42, radius * 0.21) * (0.18 if _calm else strength)
	var axes := Basis(Vector3.UP, angle).scaled(Vector3(radius, height, radius))
	waves.set_instance_transform(i, Transform3D(axes, at + Vector3.UP * 0.085))
	waves.set_instance_color(i, Color(hue, strength * 0.86))
	waves.visible_instance_count = i + 1
	if _detail and strength > 0.55:
		var j := sparks.visible_instance_count
		var tilt := Basis(Vector3.UP, -0.46 * angle).scaled(Vector3(radius, height, radius))
		sparks.set_instance_transform(j, Transform3D(tilt, at + Vector3.UP * 0.085))
		sparks.set_instance_color(j, Color(hue.lightened(0.52), smoothstep(0.55, 0.9, strength)))
		sparks.visible_instance_count = j + 1


func hit(fx: Dictionary, at: Vector3, t: float, pack: PackFx) -> void:
	var fade := 1.0 - t * t
	var radius: float = fx.r
	if fx.style == &"bite":
		var i := cuts.visible_instance_count
		if i >= CUT_LIMIT:
			return
		var angle := 0.72 + (0.0 if _calm else 0.92 * t)
		var size := radius * (1.0 if _calm else 0.68 + 0.74 * t)
		var basis := Basis(Vector3.UP, angle).scaled(Vector3.ONE * size)
		cuts.set_instance_transform(i, Transform3D(basis, at + Vector3.UP * 0.29))
		cuts.set_instance_color(i, Color(MOON, fade))
		cuts.visible_instance_count = i + 1
		return
	var gold: bool = fx.style == &"guardian"
	var hue := GILT if gold else (VIOLET if fx.style in [&"recall", &"echo"] else ICE)
	var size := radius if _calm else radius * (1.0 - pow(1.0 - t, 3.0))
	front(at, size, hue, fade)
	if _detail and fx.style in [&"guardian", &"recall"] and t < 0.58:
		front(at, size * 0.71, MOON, fade * 0.54)
		# A single short burst per cast, even when a preview redraws a tick.
		if pack and fx.at > _spark_tick and pack.has_room(&"hit"):
			_spark_tick = fx.at
			pack.spawn(&"vx7_wave_spark", at + Vector3.UP * 0.46, 0.22, PackLooks.violet_colors())
