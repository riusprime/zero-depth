extends RefCounted
## Low-poly effect geometry, built once in local space. X follows the attack, Y is height and
## Z is across it. Each face has its own normal, a tint and independent emissive / metal values.
## Vertex tint and pulse are multiplied by the per-instance colour of each MultiMesh.

const SHADER := preload("fusion_facet.gdshader")
const DARK := Color("#20233C")
const BLUE := Color("#567CB4")
const BRASS := Color("#DB9150")
const ICE := Color("#87E9FF")
const FIRE := Color("#FF6A16")
const SUN := Color("#FFECAF")

static var _cache := {}
static var _matter: ShaderMaterial
static var _shade: StandardMaterial3D
static var _feather: ArrayMesh
static var _wake_mesh: ArrayMesh

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _ink := PackedColorArray()


static func matter() -> ShaderMaterial:
	if _matter == null:
		_matter = ShaderMaterial.new()
		_matter.shader = SHADER
	return _matter


## Soft contact and spill. A zero-alpha edge avoids the chain of hard discs under conductor segments.
static func feather() -> ArrayMesh:
	if _feather != null:
		return _feather
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for i in 16:
		var v := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 16.0)
		var u := v.rotated(Vector3.UP, TAU / 16.0)
		for j in 3:
			var a := float(j) / 3.0
			var b := float(j + 1) / 3.0
			var ca := Color(1, 1, 1, (1.0 - a) * (1.0 - a))
			var cb := Color(1, 1, 1, (1.0 - b) * (1.0 - b))
			verts.append_array([u * a, v * b, u * b])
			colors.append_array([ca, cb, cb])
			if j > 0:
				verts.append_array([u * a, v * a, v * b])
				colors.append_array([ca, ca, cb])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	_feather = ArrayMesh.new()
	_feather.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _feather


## A wake travels backwards in local X from the moving edge. The two outer
## folds curl up while the middle peels down. All three fade into open air.
static func wake() -> ArrayMesh:
	if _wake_mesh != null:
		return _wake_mesh
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for fold in range(-1, 2):
		var side := float(fold)
		var span := 1.0 if fold == 0 else 0.81
		for i in 13:
			var t := float(i) / 12.0
			var dx := -span * t - 0.13 * absf(side)
			var curl := sin(PI * t)
			var z := side * (0.32 + curl * 0.16 - t * 0.12)
			var y := (0.30 if fold != 0 else -0.18) * curl
			var width := (0.35 if fold == 0 else 0.14) * (1.0 - t * t)
			var alpha := (1.0 - t) * (1.0 - t) * smoothstep(0.0, 0.1, t)
			var k := verts.size()
			for j in range(-1, 2):
				var lip := float(j) * width
				verts.append(Vector3(dx - absf(lip) * 0.32, y + lip * side, z + lip))
				colors.append(Color(1.0, 1.0, 1.0, alpha if j == 0 else 0.0))
			if i > 0:
				for e in range(k, k + 2):
					indices.append_array([e - 3, e, e + 1, e - 3, e + 1, e - 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	_wake_mesh = ArrayMesh.new()
	_wake_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _wake_mesh


static func shadow() -> StandardMaterial3D:
	if _shade == null:
		_shade = StandardMaterial3D.new()
		_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shade.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shade.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_shade.vertex_color_use_as_albedo = true
		_shade.render_priority = -6
	return _shade


func mesh(id: StringName) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	match id:
		&"rail":
			_rail()
		&"stone":
			_stone()
		&"seam":
			_seam()
		&"spark":
			_shard(1.9)
		&"chip":
			_shard(0.04)
		&"arc":
			_bolt()
		&"mine":
			_mine()
		&"teeth":
			_teeth()
		&"spike":
			_spike()
		&"crest":
			_crest()
		&"plume":
			_plume()
		&"crystal":
			_prism(true)
		&"glass":
			_prism(false)
		&"seal":
			_seal()
		&"feather":
			_quill()
		&"heart":
			_heart()
		&"thorn":
			_thorn()
		&"cloud":
			_cloud()
		&"icicle":
			_icicle()
		&"leaf":
			_leaf()
	return _bake(id)


## Shared by the shaped passive attacks and the forge. Each builder creates one local mesh.
func _bake(id: StringName) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_COLOR] = _ink
	var mesh_out := ArrayMesh.new()
	mesh_out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cache[id] = mesh_out
	return mesh_out


func _tri(a: Vector3, b: Vector3, c: Vector3, center: Vector3, tint: Color, uv: Vector2) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(a - center) < 0:
		normal = -normal
		var tmp := c
		c = b
		b = tmp
	var color := tint.srgb_to_linear()
	for vertex: Vector3 in [a, b, c]:
		_v.append(vertex)
		_n.append(normal)
		_ink.append(color)
		_uv.append(uv)


## A bevelled solid with sloped lid. The footprint is a convex polygon in XZ.
func _slab(
	foot: PackedVector2Array,
	base: float,
	top: float,
	tint: Color,
	uv: Vector2,
	bevel := 0.16,
	slope := Vector2.ZERO
) -> void:
	var middle := Vector2.ZERO
	for p in foot:
		middle += p
	middle /= float(foot.size())
	var mid := Vector3(middle.x, (base + top) * 0.5, middle.y)
	var plus := (top - base) * 0.22
	var floor := PackedVector3Array()
	var ledge := PackedVector3Array()
	var cap := PackedVector3Array()
	for p in foot:
		var v := p.lerp(middle, bevel)
		var dy := (p - middle).dot(slope)
		floor.append(Vector3(p.x, base, p.y))
		ledge.append(Vector3(p.x, top - plus + dy, p.y))
		cap.append(Vector3(v.x, top + dy, v.y))
	for k in foot.size():
		var j := (k + 1) % foot.size()
		var tone := tint.darkened(0.25 if k % 2 == 0 else 0.14)
		var edge := tint.lightened(0.14) if uv.x < 0.2 else tint
		_tri(floor[k], ledge[k], ledge[j], mid, tone, uv)
		_tri(floor[k], ledge[j], floor[j], mid, tone, uv)
		_tri(ledge[k], cap[k], cap[j], mid, edge, uv)
		_tri(ledge[k], cap[j], ledge[j], mid, edge, uv)
		if k > 0 and k + 1 < foot.size():
			_tri(cap[0], cap[k], cap[j], mid, tint, uv)
			_tri(floor[0], floor[j], floor[k], mid, tone, uv)


func _bar(x0: float, x1: float, z0: float, z1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, z0), Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0)])


## A dark steel cradle, two folded armour leaves, inlaid brass terminals and an exposed
## plasma channel. Real depth lets enemy feet occlude the contact while the upper pins glow.
func _rail() -> void:
	_slab(_bar(-0.49, 0.49, -0.34, 0.34), 0.0, 0.24, DARK, Vector2(0, 0.66))
	_slab(_bar(-0.53, 0.53, -0.19, 0.19), 0.15, 0.58, BLUE, Vector2(0.50, 0.42))
	_slab(_bar(-0.52, 0.52, -0.075, 0.075), 0.54, 0.74, ICE, Vector2(2.4, 0.06))
	for side: float in [-1, 1]:
		var shield := PackedVector2Array(
			[
				Vector2(-0.36, side * 0.18),
				Vector2(-0.24, side * 0.5),
				Vector2(0.17, side * 0.5),
				Vector2(0.36, side * 0.18)
			]
		)
		_slab(shield, 0.02, 0.56, Color("#374568"), Vector2(0.02, 0.7), 0.29, Vector2(0.26, 0))
		var pin := _bar(-0.42, -0.29, side * 0.18, side * 0.4)
		_slab(pin, 0.05, 0.86, BRASS, Vector2(0.08, 0.56))
		_slab(_bar(-0.4, -0.33, side * 0.21, side * 0.36), 0.84, 0.96, ICE, Vector2(1.45, 0.12))


## Broken slate plates. The pitched tops catch the directional light, hot strata face the rift.
func _stone() -> void:
	var strata := PackedVector2Array(
		[
			Vector2(-0.57, -0.1),
			Vector2(-0.34, -0.46),
			Vector2(0.18, -0.54),
			Vector2(0.52, -0.25),
			Vector2(0.42, 0.35),
			Vector2(0.12, 0.47),
			Vector2(-0.44, 0.32)
		]
	)
	_slab(strata, 0.0, 0.72, Color("#665264"), Vector2(0.01, 0.09), 0.25, Vector2(0.24, -0.5))
	var face := PackedVector2Array(
		[Vector2(-0.44, -0.32), Vector2(-0.21, -0.60), Vector2(0.27, -0.57), Vector2(0.44, -0.32)]
	)
	_slab(face, 0.12, 0.58, Color("#F65321"), Vector2(0.84, 0.16), 0.14, Vector2(-0.3, 0))


func _seam() -> void:
	_slab(_bar(-0.53, 0.53, -0.5, 0.5), 0.0, 0.36, Color("#93222B"), Vector2(0.51, 0.0))
	_slab(_bar(-0.52, 0.52, -0.3, 0.3), 0.21, 0.74, FIRE, Vector2(1.74, 0.0))
	_slab(_bar(-0.5, 0.5, -0.1, 0.1), 0.62, 1.0, SUN, Vector2(2.09, 0.0))


func _shard(power: float) -> void:
	var ridge := Vector3(0.07, 0.45, 0.05)
	var point := Vector3(0.5, 0.08, -0.06)
	var tail := Vector3(-0.5, -0.13, 0.1)
	var uv := Vector2(power, 0.24)
	for i in 5:
		var a := TAU * float(i) / 5.0
		var lateral := Vector3(0.0, cos(a), sin(a)) * 0.45
		var next := lateral.rotated(Vector3.RIGHT, TAU / 5.0)
		var p := ridge if i == 0 else lateral
		var q := ridge if i == 4 else next
		_tri(p, q, point, Vector3.ZERO, Color.WHITE, uv)
		_tri(p, q, tail, Vector3.ZERO, Color("#B5BAD0"), uv)


## A six-sided lightning stroke. Each bend overlaps the next with a pointed end.
func _bolt() -> void:
	for i in 6:
		var angle := TAU * float(i) / 6.0
		var v := Vector3(0, cos(angle), sin(angle)) * 0.5
		var n := v.rotated(Vector3.RIGHT, TAU / 6.0)
		var x := Vector3.RIGHT * 0.42
		var tint := Color("#E3FCFF") if i in [0, 2, 4] else Color("#4DBCFB")
		var uv := Vector2(2.6, 0)
		_tri(v - x, n - x, v + x, Vector3.ZERO, tint, uv)
		_tri(n + x, n - x, v + x, Vector3.ZERO, tint, uv)
		_tri(v + x, n + x, Vector3.RIGHT * 0.58, Vector3.ZERO, tint, uv)
		_tri(v - x, n - x, Vector3.LEFT * 0.58, Vector3.ZERO, tint, uv)


func _round(n: int, radius: float, phase := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		pts.append(Vector2.from_angle(phase + TAU * float(k) / n) * radius)
	return pts


func _foot(shape: PackedVector2Array, angle: float) -> PackedVector2Array:
	var verts := PackedVector2Array()
	for p in shape:
		verts.append(p.rotated(angle))
	return verts


func _mine() -> void:
	_slab(_round(8, 0.47), -0.07, 0.27, DARK, Vector2(0.0, 0.72))
	_slab(_round(8, 0.4), 0.25, 0.51, BRASS, Vector2(0.13, 0.68))
	_slab(_round(8, 0.31), 0.46, 0.64, DARK, Vector2(0.08, 0.44))
	_slab(_round(5, 0.18), 0.5, 0.95, SUN, Vector2(2.0, 0.22), 0.39)
	for k in 4:
		var shape := _foot(_bar(0.23, 0.38, -0.048, 0.048), TAU * k / 4.0)
		_slab(shape, 0.47, 0.72, FIRE, Vector2(1.86, 0.1))


## One mesh per rotating crown. The swept point is longer than its heel.
func _teeth() -> void:
	var blade := PackedVector2Array(
		[
			Vector2(0.19, -0.055),
			Vector2(0.21, 0.07),
			Vector2(0.41, 0.068),
			Vector2(0.47, -0.21),
		]
	)
	var edge := PackedVector2Array([Vector2(0.41, 0.07), Vector2(0.44, 0.04), Vector2(0.47, -0.21)])
	for k in 6:
		var angle := TAU * k / 6.0
		_slab(_foot(blade, angle), 0.0, 0.51, Color("#B7B8CF"), Vector2(0.075, 0.72))
		_slab(_foot(edge, angle), 0.42, 0.68, Color.WHITE, Vector2(1.22, 0.13))


func _spike() -> void:
	_slab(_round(6, 0.5), 0.0, 0.11, DARK, Vector2(0.06, 0.72))
	_slab(_round(6, 0.33), 0.025, 0.26, BRASS, Vector2(0.12, 0.47), 0.25)
	_slab(_round(4, 0.19), 0.23, 0.97, ICE, Vector2(2.34, 0.27), 0.78)
	for k in 3:
		var angle := TAU * k / 3.0
		var fin := _foot(_bar(0.15, 0.3, -0.075, 0.075), angle)
		var dy := Vector2.from_angle(angle) * -0.95
		_slab(fin, 0.22, 0.66, Color("#435888"), Vector2(0.15, 0.64), 0.19, dy)
		_slab(fin, 0.65, 0.73, SUN, Vector2(1.43, 0.17), 0.19, dy)


## Sweep a folded blade along an arc. The point curls over the foot and turns back into
## the blue heel. Shared edge positions keep the lip continuous across all ten facets.
func _crest() -> void:
	var ink := [
		DARK, BLUE, Color("#209FFF"), ICE, Color("#F2FFFF"), ICE, Color("#3284E3"), BLUE, DARK
	]
	var power := [0.09, 0.27, 0.88, 1.45, 2.2, 1.3, 0.68, 0.32, 0.07]
	var a := _lip(-0.5)
	for k in 10:
		var b := _lip(float(k + 1) * 0.1 - 0.5)
		var center := (a[1] + a[6] + b[1] + b[6]) * 0.25
		for i in a.size():
			var j := (i + 1) % a.size()
			var uv := Vector2(power[i], 0.31)
			_tri(a[i], a[j], b[i], center, ink[i], uv)
			_tri(a[j], b[j], b[i], center, ink[i], uv * 0.88)
			if k == 0:
				_tri(a[i], a[j], (a[1] + a[6]) * 0.5, center, ink[i], uv)
			if k == 9:
				_tri(b[i], b[j], (b[1] + b[6]) * 0.5, center, ink[i], uv)
		a = b


func _lip(z: float) -> PackedVector3Array:
	var bend := 0.08 - 2.39 * z * z
	var height := 1.02 - 3.36 * z * z
	var size := 1.0 - 2.67 * z * z
	var shape := PackedVector3Array()
	for p: Vector2 in [
		Vector2(-0.42, 0.02),
		Vector2(0.13, 0.02),
		Vector2(0.12, 0.4),
		Vector2(0.19, 0.64),
		Vector2(0.43, 0.85),
		Vector2(0.18, 1),
		Vector2(-0.02, 0.92),
		Vector2(-0.21, 0.54),
		Vector2(-0.29, 0.21),
	]:
		shape.append(Vector3(bend + p.x * size, 0.022 + p.y * height, z))
	return shape


func _plume() -> void:
	var p := Vector3(0.16, 1, -0.06)
	for k in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0) * 0.5
		var b := a.rotated(Vector3.UP, TAU / 6.0)
		_tri(a, b, p, Vector3.UP * 0.25, Color.WHITE, Vector2(0.7 + k % 2, 0.08))
		_tri(a, b, Vector3.DOWN * 0.16, Vector3.UP * 0.25, Color("#F7BEA8"), Vector2(0.29, 0.01))


## Asymmetric quartz. Cold and void prisms use the same readable outline, each with a
## cut shoulder, deep base and a hot sliver that continues to the broken tip.
func _prism(cold: bool) -> void:
	var core := Color("#163F70") if cold else Color("#211538")
	var edge := Color("#4BC4FB") if cold else Color("#A06BFD")
	var tip := Color("#DDFDFF") if cold else Color("#F7DDFF")
	var top := Vector3(0.28, 1, -0.035)
	var foot := Vector3(-0.2, -0.07, 0)
	var middle := Vector3(0, 0.41, 0)
	for k in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0)
		var b := a.rotated(Vector3.UP, TAU / 6.0)
		var lo := a * 0.49
		var hi := b * 0.49
		var va := a * 0.38 + Vector3.UP * (0.32 - 0.19 * a.x)
		var vb := b * 0.38 + Vector3.UP * (0.32 - 0.19 * b.x)
		var bright := k in [1, 4]
		var side := edge if bright else core
		_tri(lo, hi, foot, middle, core, Vector2(0.02, 0.36))
		_tri(lo, hi, va, middle, side, Vector2(0.24, 0.32))
		_tri(hi, va, vb, middle, side.lightened(0.15), Vector2(0.14, 0.28))
		var apex := tip if k in [1, 5] else edge
		_tri(va, vb, top, middle, apex, Vector2(1.37 if bright else 0.39, 0.28))


## Raised obsidian, a split brass bezel, hot inner lozenge and an inward-facing tell.
func _seal() -> void:
	_slab(_round(8, 0.5), 0.0, 0.38, DARK, Vector2(0.01, 0.46))
	_slab(_round(8, 0.415), 0.36, 0.5, Color("#83292E"), Vector2(0.24, 0.35))
	for k in 4:
		var foot := PackedVector2Array(
			[Vector2(0.3, -0.18), Vector2(0.44, -0.11), Vector2(0.45, 0.12), Vector2(0.3, 0.2)]
		)
		var angle := TAU * k / 4.0
		_slab(_foot(foot, angle), 0.31, 0.77, BRASS, Vector2(0.24, 0.65))
		var rune := _bar(0.27, 0.44, -0.029, 0.029)
		_slab(_foot(rune, angle), 0.74, 0.85, FIRE, Vector2(1.47, 0.09))
	_slab(_round(4, 0.22), 0.49, 0.7, FIRE, Vector2(1.68, 0.2))
	_slab(_round(4, 0.1), 0.68, 0.79, SUN, Vector2(1.97, 0.08))
	var tell := PackedVector2Array([Vector2(0.39, -0.16), Vector2(0.73, 0), Vector2(0.39, 0.16)])
	_slab(tell, 0.47, 0.89, SUN, Vector2(1.26, 0.2))


func _quill() -> void:
	var shaft := _bar(-0.035, 0.035, -0.035, 0.035)
	_slab(shaft, 0.0, 0.84, SUN, Vector2(1.34, 0.25))
	for side: float in [-1, 1]:
		for k in 3:
			var width := (0.27 - 0.037 * k) * side
			var foot := PackedVector2Array(
				[
					Vector2(0, -0.021),
					Vector2(width * 0.53, -0.11),
					Vector2(width, 0.08),
					Vector2(width * 0.5, 0.12),
					Vector2(0, 0.035),
				]
			)
			var y := 0.085 + k * 0.219
			var slope := Vector2(0.64 * side, 0)
			_slab(
				foot,
				y,
				y + 0.197,
				BLUE if k == 0 else ICE,
				Vector2(0.32 + k * 0.24, 0.43),
				0.24,
				slope
			)
	var tip := _round(4, 0.083)
	_slab(tip, 0.72, 1.04, Color.WHITE, Vector2(1.89, 0.2), 0.73)


func _heart() -> void:
	var mid := Vector3.ZERO
	for k in 9:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(k) / 9.0)
		var b := a.rotated(Vector3.UP, TAU / 9.0)
		for j in 5:
			var u := PI * (float(j) / 5.0 - 0.5)
			var v := PI * (float(j + 1) / 5.0 - 0.5)
			var ll := (a * cos(u) + Vector3.UP * sin(u)) * 0.5
			var lr := (b * cos(u) + Vector3.UP * sin(u)) * 0.5
			var ul := (a * cos(v) + Vector3.UP * sin(v)) * 0.5
			var ur := (b * cos(v) + Vector3.UP * sin(v)) * 0.5
			var heat := 0.34 + 0.19 * j + 0.22 * float(k % 2)
			var tint := Color("#DC370F").lerp(FIRE, minf(1.0, float(j) * 0.42))
			if j > 2:
				tint = FIRE.lerp(SUN, 0.25 if j == 3 else 0.78)
			if k % 3 == 0 and j < 3:
				tint = Color("#94200C")
				heat *= 0.68
			if j > 0:
				_tri(ll, lr, ul, mid, tint, Vector2(heat, 0.22))
			if j < 4:
				_tri(ul, ur, lr, mid, tint.lightened(0.11), Vector2(heat + 0.42, 0.13))


## Folded copper leaves orbiting a white-hot heart. Each added charge locks another leaf.
func _leaf() -> void:
	var foot := PackedVector2Array(
		[
			Vector2(-0.45, -0.28),
			Vector2(-0.16, -0.49),
			Vector2(0.35, -0.26),
			Vector2(0.5, 0.02),
			Vector2(0.14, 0.44),
			Vector2(-0.36, 0.3),
		]
	)
	_slab(foot, -0.37, 0.32, Color("#6F3328"), Vector2(0.09, 0.68), 0.21, Vector2(0.17, 0.03))
	for side: float in [-1, 1]:
		var ridge := _bar(-0.29, 0.27, 0.08 * side, 0.195 * side)
		_slab(ridge, 0.17, 0.44, BRASS, Vector2(0.19, 0.67), 0.19, Vector2(0.28, 0.0))
	_slab(_round(4, 0.14), 0.3, 0.59, SUN, Vector2(1.41, 0.08))


## Two folded leaves guarding a curved central thorn. The ridge runs from
## a deep green root through the luminous outer edge to the swept tip.
func _thorn() -> void:
	for side: int in [-1, 0, 1]:
		var root := Vector3(0, -0.02, side * 0.08)
		var tip := Vector3(0.35, 1.0, 0.03) if side == 0 else Vector3(-0.2, 0.64, side * 0.48)
		var mid := root.lerp(tip, 0.42) - Vector3.RIGHT * 0.22
		var radius := 0.28 if side == 0 else 0.16
		for k in 5:
			var a := mid + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 5) * radius
			var b := mid + Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / 5) * radius
			var vein := k in [1, 4]
			var edge := Color("#DBFF7A") if vein else Color("#4AD58A")
			var core := Color("#266C59") if vein else Color("#113746")
			_tri(a, b, root, mid, core, Vector2(0.12, 0.44))
			_tri(a, b, tip, mid, edge, Vector2(1.76 if vein else 0.36, 0.25))


func _cloud() -> void:
	_slab(_round(6, 0.44), -0.36, 0.17, Color("#243467"), Vector2(0.14, 0.32))
	_slab(_round(6, 0.47), 0.08, 0.21, Color("#78D6FF"), Vector2(1.78, 0.18))
	_slab(_round(6, 0.42), 0.17, 0.59, Color("#4869AE"), Vector2(0.28, 0.13), 0.47)


## A triangular white spine, long point and asymmetrical shoulder facets.
func _icicle() -> void:
	var guard := Vector3(-0.26, 0, 0)
	for k in 6:
		var a := Vector3.UP.rotated(Vector3.RIGHT, TAU * k / 6) * 0.49
		var b := a.rotated(Vector3.RIGHT, TAU / 6)
		var edge := Color("#E6FFFF") if k % 2 else Color("#42B3FE")
		var shine := Vector2(1.76 if k % 2 else 0.34, 0.24)
		_tri(a + guard, b + guard, Vector3(0.52, 0, 0), guard, edge, shine)
		_tri(a + guard, b + guard, Vector3(-0.55, 0, 0), guard, BLUE, Vector2(0.13, 0.5))
