extends "fusion_meshes.gd"
## Shared steel and brass pieces. A bevelled spine, bright cutting edge and dark
## heel make the silhouettes legible from the camera's high angle.

const PARTS := [&"sabre", &"weight", &"barb", &"clasp", &"breaker", &"needle"]
const STEEL := Color("#8296B0")
const EDGE := Color("#E0F5FF")
const RIDGE := Vector2(0.13, 0.85)
const HONED := Vector2(1.34, 0.52)


func build(part: StringName) -> ArrayMesh:
	if _cache.has(part):
		return _cache[part]
	match part:
		&"sabre":
			_sabre()
		&"weight":
			_weight()
		&"barb":
			_barb()
		&"clasp":
			_clasp()
		&"breaker":
			_breaker()
		&"needle":
			_needle()
	return _bake(part)


## Sweep a folded blade along an arc. Four sloped facets meet at each ridge.
func _sabre() -> void:
	var left := _rib(-0.5)
	for k in 12:
		var right := _rib((k + 1) / 12.0 - 0.5)
		var center := (left[0] + left[2] + right[0] + right[2]) * 0.25
		for j in 4:
			var next := (j + 1) % 4
			var hue := EDGE if j == 1 or j == 2 else STEEL
			var uv := HONED if j == 1 or j == 2 else RIDGE
			_tri(left[j], right[j], right[next], center, hue, uv)
			_tri(left[j], right[next], left[next], center, hue, uv)
		left = right
	_slab(_round(6, 0.09), -0.09, 0.17, BRASS, RIDGE)
	_slab(_round(4, 0.055), 0.17, 0.23, SUN, HONED)


static func _rib(t: float) -> PackedVector3Array:
	var amount := 1.0 - 3.92 * t * t
	var x := 0.18 - 2.0 * t * t
	var y := 0.06 + t * 0.22
	return PackedVector3Array(
		[
			Vector3(x - amount * 0.32, y, t),
			Vector3(x - amount * 0.10, y + amount * 0.10, t),
			Vector3(x + amount * 0.15, y, t),
			Vector3(x - amount * 0.10, y - amount * 0.10, t),
		]
	)


func _weight() -> void:
	_slab(_round(8, 0.49), -0.37, 0.26, DARK, RIDGE, 0.22)
	_slab(_round(8, 0.54), -0.27, -0.15, STEEL, RIDGE)
	_slab(_round(8, 0.51), 0.07, 0.16, BRASS, RIDGE)
	_slab(_round(4, 0.38, PI / 4.0), 0.23, 0.37, STEEL, RIDGE)
	_slab(_bar(-0.18, 0.18, -0.03, 0.03), 0.36, 0.39, SUN, HONED)
	_slab(_bar(-0.03, 0.03, -0.18, 0.18), 0.36, 0.39, SUN, HONED)


func _barb() -> void:
	_slab(_bar(-0.50, 0.18, -0.06, 0.06), -0.08, 0.08, DARK, RIDGE)
	_slab(_bar(-0.25, -0.10, -0.13, 0.13), -0.10, 0.10, BRASS, RIDGE)
	for s: int in [-1, 1]:
		var wing := PackedVector2Array(
			[
				Vector2(0.52, 0.0),
				Vector2(0.06, 0.0),
				Vector2(-0.16, s * 0.34),
				Vector2(0.17, s * 0.23),
			]
		)
		_slab(wing, -0.055, 0.08, STEEL, RIDGE, 0.16, Vector2(-0.13, 0))
		var edge := PackedVector2Array([wing[0], wing[2], wing[3]])
		_slab(edge, 0.08, 0.10, EDGE, HONED, 0.14, Vector2(-0.06, 0))


func _clasp() -> void:
	# Four bars enclosing open air read as a chain link even during rotation.
	for s: int in [-1, 1]:
		_slab(_bar(-0.38, 0.38, 0.16 * s - 0.08, 0.16 * s + 0.08), -0.09, 0.09, STEEL, RIDGE)
		_slab(_bar(0.36 * s - 0.10, 0.36 * s + 0.10, -0.22, 0.22), -0.08, 0.08, BRASS, RIDGE)


func _breaker() -> void:
	# Split keels of a travelling fissure. The tips lean out, exposing the hot
	# seam beneath the metal, with a higher central tooth and uneven shoulders.
	for j in 5:
		var side := float(j - 2)
		var z := 0.189 * side
		var x := 0.04 - 0.18 * absf(side) + 0.045 * (j % 2)
		var h := 0.98 - 0.23 * absf(side) + 0.05 * sin(j * 2.8)
		var heel := Vector3(x - 0.34, -0.04, z)
		var tip := Vector3(x + 0.47, h, z + side * 0.052)
		var axis := heel.lerp(tip, 0.42)
		var foot := PackedVector3Array()
		var lip := PackedVector3Array()
		var collar := PackedVector3Array()
		for k in 6:
			var a := TAU * float(k) / 6.0
			var offset := Vector3(0.33 * cos(a), -0.11 * cos(a), 0.128 * sin(a))
			foot.append(heel + Vector3(offset.x, 0.0, offset.z) * 0.81)
			lip.append(axis + offset)
			collar.append(axis.lerp(tip, 0.15) + offset * 0.92)
		for k in 6:
			var n := (k + 1) % 6
			var tint := STEEL if k % 2 else DARK
			_tri(heel, foot[n], foot[k], axis, DARK, RIDGE)
			_tri(foot[k], foot[n], lip[n], axis, DARK, RIDGE)
			_tri(foot[k], lip[n], lip[k], axis, tint, RIDGE)
			_tri(lip[k], lip[n], collar[n], axis, FIRE, HONED)
			_tri(lip[k], collar[n], collar[k], axis, SUN, HONED)
			var edge := k == 0 or k == 5
			_tri(collar[k], collar[n], tip, axis, SUN if edge else tint, HONED if edge else RIDGE)


func _needle() -> void:
	var point := Vector3(0.56, 0, 0)
	var heel := Vector3(-0.46, 0, 0)
	for i in 6:
		var a := Vector3(-0.22, 0.14, 0).rotated(Vector3.RIGHT, TAU * i / 6.0)
		var b := Vector3(-0.22, 0.14, 0).rotated(Vector3.RIGHT, TAU * (i + 1) / 6.0)
		_tri(
			a, b, point, Vector3.ZERO, EDGE if i % 2 == 0 else STEEL, HONED if i % 2 == 0 else RIDGE
		)
		_tri(a, b, heel, Vector3(-0.29, 0, 0), DARK, RIDGE)
	_slab(_bar(-0.33, -0.22, -0.21, 0.21), -0.11, 0.13, BRASS, RIDGE)
