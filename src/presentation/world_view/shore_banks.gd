extends RefCounted
## Low wind-packed snow collars. The worker bakes simple facets around the
## actual rotated footprints. Group them by area and secret-room owner, so
## revealing one room cannot expose any other room's banks.

const CELL_M := 32.0
const UP := Vector3.UP
const POWDER := Color("f7faff")
const BLUE := Color("aac0df")
const LIP := Color("84a4c9")

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()


func bake(walls: Array, placements: Array, hidden: Dictionary) -> Dictionary:
	var groups := {}
	for i in walls.size():
		var wall: Array = walls[i]
		var side: Vector2 = wall[1]
		var at := SimPlane.to_3d(wall[0])
		var half := Vector2(maxf(side.x, 0.1), maxf(side.y, 0.1))
		var yaw := float(wall[2])
		var cover := int(wall[3]) != 0
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3(at.x, yaw, at.z))
		_collar(at, half, yaw, rng, 0.59 if cover else 0.60)
		_store(groups, at, int(hidden.get(i, -1)))
	# Free-standing ice spires and lights have no collision of their own.
	for prop: Dictionary in placements:
		if prop.wall >= 0 or prop.kind == &"decor":
			continue
		var tr: Transform3D = prop.xform
		if tr.origin.y > 0.36:
			continue
		var center := Vector3(tr.origin.x, 0.0, tr.origin.z)
		var b := tr.basis
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(center)
		_collar(center, Vector2(b.x.length(), b.z.length()) * 0.47, atan2(-b.x.z, b.x.x), rng, 0.38)
		_store(groups, center, -1)
	return groups


func _store(groups: Dictionary, at: Vector3, room: int) -> void:
	var key := Vector3i(floori(at.x / CELL_M), room, floori(at.z / CELL_M))
	if not groups.has(key):
		groups[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	var group: Array = groups[key]
	group[0].append_array(_p)
	group[1].append_array(_n)
	group[2].append_array(_c)
	_p.clear()
	_n.clear()
	_c.clear()


## Each irregular rim has a high inner ridge, a broken shelf and a thin lip
## at the ice. All heights remain below the dresser's 0.4 m decor limit.
func _collar(
	at: Vector3, half: Vector2, yaw: float, rng: RandomNumberGenerator, width: float
) -> void:
	var turn := Basis(UP, yaw)
	var x := turn.x
	var z := turn.z
	var corners: Array[Vector3] = [
		-x * half.x - z * half.y,
		x * half.x - z * half.y,
		x * half.x + z * half.y,
		-x * half.x + z * half.y,
	]
	var inside := PackedVector3Array()
	var crest := PackedVector3Array()
	var outside := PackedVector3Array()
	for side in 4:
		var a := corners[side]
		var b := corners[(side + 1) % 4]
		var along := a.direction_to(b)
		var d := UP.cross(along)
		var steps := maxi(2, ceili(a.distance_to(b) * 2.32))
		for j in steps:
			var first := j == 0
			var edge := (d - along).normalized() if first else d
			var u := 0.0 if first else (float(j) + rng.randf_range(-0.2, 0.2)) / steps
			var p := at + a.lerp(b, u)
			if first:
				p -= edge * minf(0.32, minf(half.x, half.y) * 0.6)
			var spread := width * rng.randf_range(0.45, 1.48)
			if j % 4 == 2:
				spread *= 0.76
			var h := rng.randf_range(0.175, 0.34) * minf(width * 2.0, 1.0)
			inside.append(p - edge * minf(0.19, minf(half.x, half.y) * 0.6) + UP * h)
			crest.append(p + edge * spread * rng.randf_range(0.21, 0.61) + UP * h * 0.73)
			outside.append(p + edge * spread + UP * 0.006)
	for i in inside.size():
		var j := (i + 1) % inside.size()
		var shade := POWDER.lerp(BLUE, rng.randf_range(0.1, 0.45))
		_face(inside[i], crest[i], inside[j], shade)
		_face(inside[j], crest[i], crest[j], shade.lightened(0.08))
		_face(crest[i], outside[i], outside[j], shade.lerp(LIP, 0.26))
		_face(crest[i], outside[j], crest[j], shade.lerp(LIP, 0.12))
		if rng.randf() > 0.68:
			var drift := (outside[i] - crest[i]).slide(UP).normalized()
			var w := rng.randf_range(0.04, 0.16)
			var pos := outside[i] + drift * (w + 0.05)
			var side := drift.cross(UP)
			var top := pos + UP * w * 0.58
			for k in 5:
				var a := TAU * float(k) / 5.0
				var b := TAU * float(k + 1) / 5.0
				_face(
					pos + w * (side * cos(a) + drift * sin(a) * 0.73),
					pos + w * (side * cos(b) + drift * sin(b) * 0.73),
					top,
					shade
				)


func _face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	# Godot fronts are clockwise.
	var normal := (c - a).cross(b - a).normalized()
	if normal.y < 0:
		normal = -normal
		_p.append_array(PackedVector3Array([a, c, b]))
	else:
		_p.append_array(PackedVector3Array([a, b, c]))
	_n.append_array(PackedVector3Array([normal, normal, normal]))
	_c.append_array(PackedColorArray([color, color, color]))


static func material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.97
	return mat


static func make_node(group: Array, mat: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = group[0]
	arrays[Mesh.ARRAY_NORMAL] = group[1]
	arrays[Mesh.ARRAY_COLOR] = group[2]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var bank := MeshInstance3D.new()
	bank.name = "ShoreBank"
	bank.mesh = mesh
	bank.material_override = mat
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return bank
