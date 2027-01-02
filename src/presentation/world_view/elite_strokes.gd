extends RefCounted
## Low, tapered strokes in the palette of the attack. No extra light,
## clock or texture. The mesh is shared by the slots in each effect pool.
var v := PackedVector3Array()
var c := PackedColorArray()
var ix := PackedInt32Array()


func build(use: StringName) -> ArrayMesh:
	match use:
		&"dust":
			_broken_ring(3.0, 17, Color("#C7AF8C"), false)
		&"arrive":
			_broken_ring(1.25, 9, Color("#FFDB83"), true)
		&"rift":
			_fissure()
		&"cut":
			_sweep(-1.0)
			_sweep(1.0)
		&"shaft":
			_beam()
		&"sword":
			_edge_trail(SimPlane.yaw_of(WorldReader.DUEL_SWEEP_HALF), Color("#FF8751"))
		&"staff":
			_edge_trail(PI, Color("#50EAC7"))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _edge(p: Vector3, q: Vector3, a: Color, b: Color, start: bool) -> void:
	var n := v.size()
	v.append(p)
	v.append(q)
	c.append(a)
	c.append(b)
	if not start:
		ix.append_array(PackedInt32Array([n - 2, n - 1, n, n, n - 1, n + 1]))


func _broken_ring(radius: float, count: int, color: Color, gold: bool) -> void:
	for i in count:
		var spacing := TAU / count
		var strength := .82 + .18 * cos(13.71 * i)
		var r := radius * (.954 + .046 * sin(i * 16.8))
		for k in 8:
			var u := float(k) / 7
			var w := sin(u * PI)
			var theta := spacing * (i + u * (.80 + .17 * sin(i * 26.3)))
			var outward := Vector3(cos(theta), 0, sin(theta))
			var at := outward * r
			var thickness := (.12 if gold else .29) * w
			var rim := color.lightened(.31 * w)
			_edge(at, at - outward * thickness, Color(rim, strength * w), Color(color, 0), k == 0)
			if not gold:
				v[-1].y += .078 * strength * w


func _fissure() -> void:
	# Two riven facets at the Hunter's destination. These sit wholly
	# inside the actual moving/locked footprint owned by TelegraphViews.
	for side: int in [-1, 1]:
		for k in 13:
			var u := k / 12.0
			var w := sin(PI * u)
			var x := lerpf(-.92, .92, u)
			var z := (.12 * sin(k * 1.7) + .049 * sin(k * 4.11)) * w
			var at := Vector3(x, 0, z)
			_edge(
				at,
				at + Vector3.BACK * (.21 * w * side),
				Color("#241830"),
				Color("#9552FF", 0),
				k == 0
			)
		for k in 13:
			var u := k / 12.0
			var w := sin(PI * u)
			var z := (.12 * sin(k * 1.7) + .049 * sin(k * 4.11)) * w
			var at := Vector3(lerpf(-.92, .92, u), .004, z)
			_edge(
				at,
				at + Vector3.BACK * (.06 * w * side),
				Color("#ECD3FF"),
				Color("#B370FF", .1),
				k == 0
			)


func _sweep(side: float) -> void:
	# Each curved incision has a small white-hot front lip and a wider
	# translucent violet wake. The two blades finish at different heights.
	for layer in 2:
		for i in 17:
			var t := i / 16.0
			var a := lerpf(-1.18, .99, t)
			var w := pow(maxf(0, sin(t * PI)), .76)
			var dir := Vector3(cos(a), 0, side * sin(a))
			var at := dir * (.85 + .09 * w) + Vector3.UP * (.89 + side * (.62 - 1.06 * t))
			var span := .061 if layer == 1 else .185
			var tip := Color("#F7E5FF") if layer == 1 else Color("#BC74FF")
			_edge(
				at,
				at + (Vector3.UP * side - dir) * span * w,
				Color(tip, w),
				Color("#8542F8", 0),
				i == 0
			)


## The bright outer lip follows the exact arc or disc. Split a full
## rotation into two tapering strokes for the crossbar and foot of the pole.
func _edge_trail(half: float, color: Color) -> void:
	var staff := half == PI
	var span := PI if staff else half * 2.0
	for side in 2 if staff else 1:
		for layer in 2:
			for k in 33:
				var u := float(k) / 32.0
				var angle := span * (u - .5) + side * PI
				var dir := Vector3(cos(angle), 0.0, -sin(angle))
				var f := pow(maxf(0, sin(PI * u)), .54)
				var h := .96 + (.12 if staff else .28) * (1.0 - 2.0 * u)
				var at := dir + Vector3.UP * h
				var tail := .026 if layer else .24
				var lip := color.lightened(.82) if layer else color
				_edge(
					at,
					at - (dir + Vector3.UP * .47) * tail * f,
					Color(lip, f),
					Color(color, 0.0),
					k == 0
				)


func _beam() -> void:
	for side: int in [-1, 1]:
		for k in 10:
			var u := float(k) / 9
			var w := .52 + .48 * sin(u * PI)
			var at := Vector3(u * 2 - 1, 0, 0)
			_edge(at, at + Vector3.BACK * w * side, Color("#E6FFFB"), Color("#37DDDA", 0), k == 0)
