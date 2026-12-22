extends RefCounted
## Broad dressed stone treads and larger paving flags share one indexed surface per
## flight. The approach is flat in the simulation. Only the curbs rise above a boot.

const Inlay := preload("crown_inlay.gd")
const Clasps := preload("crown_clasps.gd")
# Keep the fabric and the tops of the gems below the team ring (y = 0.02).
const RISE := 0.006
const DATUM := 0.14
const RUNS := 3
const STEPS := 8
const APRON := 1.1
const LANDING := 2.45
const FOOT := 4.2
const BEHIND_SPAWN := 2.85
const CARPET_BED := Inlay.RUNNER_HALF - 0.13
const SHALE := Color("#534D65")
const FLAG := Color("#48435C")
const CURB := Color("#433B53")

var _inlay: Inlay
var _mesh := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var _edges := Vector2.ZERO
var _offset := Vector2.ZERO
var _crest := 0.0
var _base := 0.0
var _wing := false


func build(
	root: Node3D,
	start: Vector3,
	axis: Vector3,
	span: float,
	half_width: float,
	material: ShaderMaterial
) -> Array[Node3D]:
	# The cuts, nicks and texture offsets belong to this structure, independent
	# of the run's seed and the simulation's random streams.
	_rng.seed = 72613
	material.set_shader_parameter("half_width", half_width)
	_inlay = Inlay.new(material.get_shader_parameter("stone"), DATUM)
	var clasps := Clasps.new()
	var out: Array[Node3D] = []
	var run := (span - APRON - LANDING * (RUNS - 1) - FOOT) / RUNS
	var cursor := 0.0
	for k in RUNS:
		var high := APRON if k == 0 else 0.0
		var low := FOOT if k == RUNS - 1 else LANDING
		var length := high + run + low
		var end := length * 0.5
		_crest = end - high
		_base = _crest - run
		_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		_inlay.begin(_crest, run + low)
		if k == 0:
			# Carry the sill over the outer edge of the disc where the court's UVs end.
			var sill := high + 0.91
			_course(_crest + sill * 0.5, sill, half_width, 0.003, FLAG, 5, 0.001)
		for j in STEPS:
			var depth := run / STEPS
			var x := _crest - (j + 0.5) * depth
			var height := Inlay.FIRST_TREAD - RISE * j
			_inlay.tread(x, depth, height, RISE)
			# Omit the stone buried under the opaque velvet. The exposed
			# shoulders extend just beneath the hem, above the solid landing.
			var wing := (half_width - CARPET_BED) * 0.5
			_wing = true
			for side: int in [-1, 1]:
				var mid := (CARPET_BED + wing) * side
				_course(x, depth, wing, height, SHALE, 2, 0.008, mid)
			_wing = false
		var rows := 3 if k == RUNS - 1 else 2
		for j in rows:
			var depth := low / rows
			_course(_base - (j + 0.5) * depth, depth, half_width, -0.068, FLAG, 5 - j % 2)
		var landing := -end + (BEHIND_SPAWN if k == RUNS - 1 else low * 0.5)
		_inlay.landing(landing, _base, -end, STEPS * RISE, k)
		if k == 0:
			_inlay.threshold(_crest + high * 0.5, half_width)
		for side: int in [-1, 1]:
			_curb(end, half_width, side)
		_mesh.index()
		var flight := MeshInstance3D.new()
		flight.name = "Flight%d" % k
		flight.mesh = _mesh.commit()
		flight.material_override = material
		flight.position = start + axis * (cursor + end) - Vector3.UP * DATUM
		flight.rotation.y = atan2(axis.z, -axis.x)
		_inlay.finish(flight)
		clasps.mount(flight, landing, half_width)
		root.add_child(flight)
		out.append(flight)
		cursor += length
	return out


# A shared cut position between consecutive blocks keeps the bed closed even
# where the mason has staggered the joints and worn down the leading edges.
func _course(
	x: float,
	depth: float,
	half: float,
	y: float,
	color: Color,
	pieces: int,
	variation := 0.009,
	mid := 0.0
) -> void:
	var start := mid - half
	var jitter := minf(0.43, 0.58 * half / pieces)
	for i in pieces:
		var end := mid + half
		if i < pieces - 1:
			end = (
				mid + lerpf(-half, half, float(i + 1) / pieces) + _rng.randf_range(-jitter, jitter)
			)
		var at := Vector3(x, y + _rng.randf_range(-variation, variation), (end + start) * 0.5)
		var tint := color.lerp(Color("#83799B"), _rng.randf_range(-0.14, 0.16))
		_slab(at, Vector2(depth, end - start), tint, _rng.randf_range(0.035, 0.057))
		start = end


func _curb(end: float, half: float, s: int) -> void:
	var z := (half - 0.115) * s
	var pieces := ceili(end * 2.0 / 1.45)
	var start := -end
	for i in pieces:
		var finish := end
		if i < pieces - 1:
			finish = lerpf(-end, end, float(i + 1) / pieces) + _rng.randf_range(-0.17, 0.17)
		var at := Vector3((start + finish) * 0.5, _rng.randf_range(0.17, 0.22), z)
		_slab(at, Vector2(finish - start, 0.50), CURB, 0.059)
		_inlay.curb(at, finish - start)
		start = finish


# Inset each top with irregular corners, chipped noses and a hand-cut bevel.
# The buried skirt reaches below the solid landing and needs no underside.
func _slab(p: Vector3, size: Vector2, color: Color, bevel: float) -> void:
	_edges = Vector2(p.x + size.x * 0.5, p.x - size.x * 0.5)
	_offset = Vector2(_rng.randf(), _rng.randf())
	var half := size * 0.5
	var cut := Vector4(
		_rng.randf_range(0.022, 0.127),
		_rng.randf_range(0.024, 0.131),
		_rng.randf_range(0.028, 0.105),
		_rng.randf_range(0.029, 0.116)
	)
	var high := _loop(p, half - Vector2.ONE * bevel, cut * 0.75)
	var low := _loop(p - Vector3.UP * bevel, half, cut)
	var center := p
	if size.y > 1.0 and _rng.randf() < 0.51:
		var pit := _rng.randf_range(-0.52, 0.52) * half.y
		# Keep the triangle fan inside the stone even at a concave notch.
		center.z += pit
		var radius := _rng.randf_range(0.055, 0.14)
		var bite := _rng.randf_range(0.025, 0.10)
		var a := Vector3(p.x - half.x, p.y, p.z + pit)
		for d: int in [-1, 0, 1]:
			var chip := bite if d == 0 else 0.0
			high.insert(d + 3, a + Vector3(bevel + chip, 0.0, d * radius))
			low.insert(d + 3, a + Vector3(chip * 0.13, -bevel - chip * 0.62, d * radius))
	_mesh.set_uv2(_offset)
	var top := color.srgb_to_linear()
	var rim := color.lightened(0.088).srgb_to_linear()
	var side := color.darkened(0.37).srgb_to_linear()
	var drop := Vector3.DOWN * 0.39
	for i in high.size():
		var j := (i + 1) % high.size()
		_face(center, high[i], high[j], top)
		_quad(high[j], high[i], low[i], low[j], rim)
		# The fixed camera faces along +X. Keep the nose and the taller
		# curb returns, omit the buried skirts facing away from the player.
		if p.y > 0.1 or low[j].z > low[i].z:
			_quad(low[j], low[i], low[i] + drop, low[j] + drop, side)


func _loop(p: Vector3, half: Vector2, c: Vector4) -> PackedVector3Array:
	var x := half.x
	var z := half.y
	return PackedVector3Array(
		[
			p + Vector3(-x + c.x, 0, -z),
			p + Vector3(-x, 0, -z + c.x),
			p + Vector3(-x, 0, z - c.y),
			p + Vector3(-x + c.y, 0, z),
			p + Vector3(x - c.z, 0, z),
			p + Vector3(x, 0, z - c.z),
			p + Vector3(x, 0, -z + c.w),
			p + Vector3(x - c.w, 0, -z),
		]
	)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_face(a, b, c, color)
	_face(a, c, d, color)


## Sweep the shoulders of the steps up toward the court. At the two
## landings the cut runs straight again. UVs stay on the original stone.
func _sweep(p: Vector3) -> Vector3:
	var depth := minf(_crest - p.x, p.x - _base)
	var wing := maxf(0.0, absf(p.z) - CARPET_BED)
	p.x += 0.135 * wing * smoothstep(0.0, 1.45, depth)
	return p


func _face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_mesh.set_color(color)
	_mesh.set_normal((b - a).cross(c - a).normalized())
	for point: Vector3 in [a, c, b]:
		_mesh.set_uv(Vector2(_edges.x - point.x, point.x - _edges.y))
		_mesh.add_vertex((_sweep(point) if _wing else point) + Vector3.UP * DATUM)
