extends "crown_clasps.gd"
## The underside of the last landing is visible against the sky at spawn.
## Build the dressed courses, corbels and studs into one opaque surface,
## using the same quarried stone and bronze as the stair clasps.


func place(parent: Node3D, at: Vector3, yaw: float, half: float) -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# +X faces out of the landing. The backing stones extend into the stair
	# bed so the small gaps between blocks only show the dark recessed joint.
	_course(half + 0.36, -0.10, -0.77, 0.29, 9, Color("#817594"))
	_course(half + 0.33, -0.76, -1.02, 0.24, 6, Color("#5b506c"))
	_course(half * 0.93, -1.00, -1.60, -0.03, 7, Color("#746384"))
	_course(half * 0.90, -1.58, -2.22, -0.18, 8, Color("#4c4263"))
	# The shoulders carry the two rows of lanterns. A longer keystone
	# beneath the carpet repeats the diamonds woven into the runner.
	for side: int in [-1, 0, 1]:
		var z := side * (half - 0.40)
		var y := -3.30 if side == 0 else -2.65
		var width := 0.69 if side == 0 else 0.48
		var start := _octagon(Vector3(-0.54, y, z), 0.24, 0.18, 0.32)
		for level: Array in [
			[y + 0.34, -0.47, 0.33, 0.48, STONE],
			[-1.88, -0.38, 0.53, 0.77, Color("#695a79")],
			[-1.63, -0.29, 0.59, 0.93, Color("#857698")],
			[-1.46, -0.19, 0.64, 1.0, STONE],
			[-0.41, -0.13, 0.63, 1.0, Color("#655775")],
			[-0.21, -0.13, 0.68, 0.92, Color("#9887a6")],
		]:
			var end := _octagon(Vector3(level[1], level[0], z), level[2], width * level[3], 0.23)
			_join(start, end, level[4], ROCK)
			start = end
		_lid(start, STONE, ROCK)
		_band(-0.13, -0.47, z, 0.69, width, BRASS)
		_band(-0.24, -1.49, z, 0.72, width, OXIDE)
		_stud(Vector3(0.52, -0.95, z), 0.32 if side == 0 else 0.21)
	_tool.index()
	var face := MeshInstance3D.new()
	face.name = "CarvedApron"
	face.mesh = _tool.commit()
	var skin := ShaderMaterial.new()
	skin.shader = FxTextures.shader(MATERIAL)
	skin.set_shader_parameter(&"stone", GRAIN)
	face.material_override = skin
	face.position = at
	face.rotation.y = yaw
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(face)


func _course(half: float, top: float, base: float, front: float, n: int, dye: Color) -> void:
	var width := half / n
	for i in n:
		var z := -half + width * (2 * i + 1)
		var center := Vector3(front - 0.52, base, z)
		var tone := dye.lerp(INK, 0.04 * ((i * 3 + n) % 5))
		var foot := _octagon(center, 0.47, width - 0.05, 0.13)
		var bottom := _octagon(center + Vector3.UP * 0.065, 0.52, width - 0.009, 0.13)
		center.y = top
		var upper := _octagon(center - Vector3.UP * 0.06, 0.52, width - 0.009, 0.13)
		var cap := _octagon(center, 0.47, width - 0.05, 0.13)
		_join(foot, bottom, tone.darkened(0.24), ROCK)
		_join(bottom, upper, tone, ROCK)
		_join(upper, cap, tone.lightened(0.15), ROCK)
		_lid(cap, tone, ROCK)


func _band(x: float, y: float, z: float, depth: float, half: float, tone: Color) -> void:
	var mid := Vector3(x, y, z)
	var low := _octagon(mid, depth, half + 0.044, 0.26)
	var rim := _octagon(mid + Vector3.UP * 0.066, depth, half + 0.044, 0.26)
	var high := _octagon(mid + Vector3.UP * 0.11, depth - 0.05, half, 0.26)
	_join(low, rim, tone, ALLOY)
	_join(rim, high, GLINT, ALLOY)
	_lid(high, tone, ALLOY)


func _stud(p: Vector3, radius: float) -> void:
	var loop := [Vector3.UP * 1.28, Vector3.BACK, Vector3.DOWN * 1.28, Vector3.FORWARD]
	for i in 4:
		var a: Vector3 = loop[i] * radius
		var b: Vector3 = loop[(i + 1) % 4] * radius
		var inner := p + Vector3.RIGHT * 0.08
		var u := inner + a * 0.67
		var v := inner + b * 0.67
		_face(p + a, p + b, u, GLINT if i == 0 or i == 3 else BRASS, ALLOY)
		_face(u, p + b, v, BRASS, ALLOY)
		_face(u, v, inner + Vector3.RIGHT * 0.10, Color("#f2434d"), JEWEL)
