extends "res://src/presentation/world_view/tailored_avatar.gd"
## Crescent. The open moon floats behind the pointed hood. Its stone and two
## smaller echoes have independent transforms. Nothing here spawns a game actor.

const INDIGO := Color("#3E3E60")
const LINING := Color("#292A46")
const CYAN := Color("#00CAFF")
const EYE := 0.905

var moon: MeshInstance3D
var stone: MeshInstance3D
var _echoes: Array[MeshInstance3D] = []
var _lift := 0.0
var _drift := Vector3.ZERO
var _drift_speed := Vector3.ZERO


func _tailor() -> void:
	hood.position = Vector3(0.015, EYE - HIP_Y, 0)
	_head(
		_peak(),
		_shield(0.195, Vector2(0.117, 0.135), Vector2(0.159, -0.056), -0.155),
		Vector3(0.2, 0, 0),
		Vector2(0.108, 0.076)
	)
	_body_piece(torso, _collar(), Vector3.ZERO, cloak_color, false, "Mantle")
	_body_piece(
		torso,
		_loft([_box(0.103, 0.826, 0.121), _box(0.116, 0.58, 0.121)]),
		Vector3(0.031, 0, 0),
		LINING,
		false,
		"Neck"
	)
	moon = _body_piece(torso, _crescent(), Vector3.ZERO, cloak_color, false, "Crescent")
	var gem := _diamond()
	stone = _jewel(gem, "Diamond")
	# Faceted brass clasps follow the floating crescent, clear of the cloak.
	for side: float in [-1, 1]:
		var clasp := _body_piece(
			moon, gem, Vector3(0, 0.038, 0.36 * side), Color("#EFA955"), false, "Setting"
		)
		clasp.scale = Vector3(1.69, 1.94, 1.78)
		var inset := _body_piece(clasp, gem, Vector3(0.026, 0, 0), CYAN, false, "Inlay")
		inset.scale = Vector3.ONE * 0.52
	for i in 2:
		_echoes.append(_jewel(gem, "Echo%d" % i))


func _jewel(gem: Mesh, label: String) -> MeshInstance3D:
	var jewel := _body_piece(torso, gem, Vector3.ZERO, CYAN, false, label)
	var mat := jewel.material_override as StandardMaterial3D
	mat.emission = CYAN
	mat.emission_energy_multiplier = 0.69
	mat.set_meta(&"rest", [CYAN, 0.69])
	jewel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return jewel


func _animate(dt: float) -> void:
	var calm := ViewPrefs.reduced_motion
	var strength := 0.35 if calm else 1.0
	var draw := _beat(gesture, 0, 0.4, 0.41, 0.72) * strength
	_lift = _beat(gesture, 0.37, 0.92, 1.42, 2.25) * strength
	var guiding := channel * strength
	_lift = maxf(_lift, 0.49 * guiding + 0.38 * recall * strength)
	var bob := 0.0 if calm else sin(_t * 2.45) * 0.011
	var v := torso.basis.inverse() * _vel_s
	var target := Vector3(-0.006 * v.x, bob, -0.004 * v.z).limit_length(0.145)
	if calm:
		_drift = Vector3.ZERO
		_drift_speed = Vector3.ZERO
	elif dt > 0.0:
		_drift_speed += ((target - _drift) * 105.0 - _drift_speed * 12.0) * dt
		_drift += _drift_speed * dt
	hood.rotation.z += -0.17 * draw + 0.105 * _lift
	moon.position = Vector3(-0.24, 0.972 + 0.087 * _lift - 0.028 * draw, 0) + _drift
	moon.rotation.z = 0.085 * _dash - 0.07 * _lift
	moon.rotation.x = 0.0 if calm else (0.029 + 0.095 * guiding) * sin(1.7 * _t)
	var pulse := _beat(gesture, 1.08, 1.28, 1.3, 1.76) * strength
	stone.position = moon.transform * Vector3(0, 0.352 + bob * 0.75 + 0.025 * pulse, 0)
	stone.rotation.y = 0.0 if calm else _t * 1.3 + TAU * smoothstep(0.39, 1.72, gesture)
	stone.scale = Vector3.ONE * (1.0 + 0.32 * _lift + 0.34 * pulse)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var gem := _echoes[i]
		if _in_combat and not calm:
			# Send two sparks ahead of the sleeves. Calling the pack home
			# draws them back into the crown, even during a held attack.
			var turn := _t * 4.3 + PI * i
			var orbit := Vector3(0.29 + 0.12 * cos(turn), 0.75 + 0.21 * sin(turn), 0.39 * side)
			var active := maxf(channel, _beat(gesture, 0, 0.48, 1.43, 2.1))
			gem.visible = active > 0.01 or recall > 0.01
			gem.position = Vector3(0.06, 0.41, 0.29 * side).lerp(orbit, active).lerp(
				stone.position, recall
			)
			gem.scale = Vector3.ONE * (0.01 + 0.94 * maxf(active, recall))
			gem.rotation.y = turn
			continue
		var p := smoothstep(0.39, 1.26, gesture)
		gem.visible = p > 0 and p < 1 and not calm
		if not gem.visible:
			continue
		# The two stones trace a bow from the open sleeves to the crown.
		var start := Vector3(0.08, 0.44, side * 0.36)
		gem.position = start.lerp(stone.position, p)
		gem.position += Vector3(0.14, 0.16, side * 0.39) * sin(PI * p)
		gem.scale = Vector3.ONE * (0.03 + 0.79 * sin(PI * p))
		gem.rotation.y = side * TAU * p


func _build_cloak_rest() -> void:
	_cut(
		[
			Vector3(0.16, 0.678, 0),
			Vector3(0.112, 0.72, 0.122),
			Vector3(0, 0.726, 0.171),
			Vector3(-0.112, 0.72, 0.122),
			Vector3(-0.16, 0.695, 0)
		],
		[
			Vector3(0.228, 0.182, 0),
			Vector3(0.172, 0.18, 0.196),
			Vector3(0, 0.174, 0.286),
			Vector3(-0.172, 0.18, 0.196),
			Vector3(-0.228, 0.182, 0)
		]
	)


func _sew(top: Array[Vector3], hem: Array[Vector3]) -> void:
	for i in CLOAK_SIDES:
		hem[i] += Vector3(hem[i].x, 0.23, hem[i].z) * _lift * 0.18
		# Leave the centre seam flat under the ivory stoles.
		if i % 2 == 1:
			hem[i].x *= 1.23
	for i in CLOAK_SIDES:
		var k := (i + 1) % CLOAK_SIDES
		_panel(top[i], top[k], hem[k], hem[i], INDIGO if i % 4 in [0, 3] else LINING)
	for s in [-1, 1]:
		var tip := hem[2 * s] + Vector3(0, 0.134 + 0.24 * _lift, s * (0.105 + 0.08 * _lift))
		for front in [true, false]:
			var j: int = s if front else 4 - s
			var f := 1.0 if front else -1.0
			var corner := hem[j] + Vector3(0.012 * f, 0.064, 0.09 * s)
			corner += Vector3(0, 0.15, 0.055 * s) * _lift
			var shoulder := top[j] + Vector3(0.03 * f, -0.064, 0.016 * s)
			_panel(shoulder, top[2 * s], tip, corner, INDIGO)
			_panel(shoulder, corner, hem[j], top[j], LINING)
			# Each free end hangs a little lower at its inside corner.
			var inner := hem[0 if front else 4].lerp(hem[j], 0.7)
			inner += Vector3(0.023 * f, -0.016, 0)
			var outer := corner + Vector3(0.04 * f, -0.002, -0.006 * s)
			var seam := top[0 if front else 4] + Vector3(0.02 * f, -0.065, s * 0.076)
			_panel(seam, shoulder, outer, inner, cloak_color)


static func _peak() -> ArrayMesh:
	var peak := Vector3(-0.106, 0.324, 0)
	var back := Vector3(-0.185, -0.032, 0)
	var nape := Vector3(-0.145, -0.175, 0)
	var tris := []
	for side in [-1, 1]:
		var brow := Vector3(0.216, 0.127, 0.117 * side)
		var fold := Vector3(0.155, 0.167, 0.115 * side)
		var cheek := Vector3(0.189, -0.06, side * 0.174)
		var ear := Vector3(-0.038, -0.028, side * 0.214)
		var ridge := Vector3(-0.093, 0.193, side * 0.1)
		var jaw := Vector3(0.018, -0.146, side * 0.094)
		var fold_back := Vector3(-0.121, -0.139, side * 0.124)
		tris.append_array(
			[
				[peak, fold, ridge],
				[fold, ridge, ear],
				[fold, ear, cheek],
				[brow, fold, cheek],
				[ear, back, peak],
				[peak, ridge, ear],
				[ear, fold_back, back],
				[fold_back, nape, back],
				[ear, jaw, fold_back],
				[fold_back, jaw, nape],
				[ear, cheek, jaw],
				[cheek, Vector3(0.155, -0.073, 0.117 * side), jaw]
			]
		)
	var a := Vector3(0.215, 0.127, 0.117)
	var b := Vector3(0.155, 0.167, 0.115)
	var flip := Vector3(1, 1, -1)
	tris.append_array([[a, b, a * flip], [a * flip, b, b * flip], [b, peak, b * flip]])
	return AvatarBase.flat_mesh(tris, Vector3.ZERO)


static func _collar() -> ArrayMesh:
	var inside := [
		Vector3(0.203, 0.664, 0),
		Vector3(0.151, 0.743, 0.139),
		Vector3(0, 0.778, 0.157),
		Vector3(-0.151, 0.745, 0.139),
		Vector3(-0.19, 0.716, 0)
	]
	var edge := [
		Vector3(0.268, 0.522, 0),
		Vector3(0.195, 0.607, 0.17),
		Vector3(0, 0.642, 0.265),
		Vector3(-0.195, 0.602, 0.17),
		Vector3(-0.268, 0.503, 0)
	]
	for i in [3, 2, 1]:
		inside.append(inside[i] * Vector3(1, 1, -1))
		edge.append(edge[i] * Vector3(1, 1, -1))
	var tris := []
	for i in 8:
		var j := (i + 1) % 8
		tris.append_array(
			[
				[inside[i], inside[j], edge[i]],
				[inside[j], edge[j], edge[i]],
				[edge[i], edge[j], Vector3(0, 0.535, 0)],
				[inside[i], inside[j], Vector3(0, 0.639, 0)]
			]
		)
	return AvatarBase.flat_mesh(tris, Vector3(0, 0.622, 0))


## Sections from the bottom point to one tip. Taper both the width and depth
## of the horn. The shared centre section closes the join without a seam.
static func _crescent() -> ArrayMesh:
	var outside := [
		Vector2(0, -0.354),
		Vector2(0.201, -0.276),
		Vector2(0.356, -0.167),
		Vector2(0.431, 0.035),
		Vector2(0.332, 0.254),
		Vector2(0.208, 0.333),
		Vector2(0.119, 0.362)
	]
	var inside := [
		Vector2(0, -0.213),
		Vector2(0.157, -0.169),
		Vector2(0.246, -0.071),
		Vector2(0.29, 0.044),
		Vector2(0.26, 0.19),
		Vector2(0.188, 0.294),
		Vector2(0.119, 0.362)
	]
	var depth := [0.063, 0.061, 0.057, 0.052, 0.041, 0.021, 0.001]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for side in [-1, 1]:
		var prev := []
		for i in outside.size():
			var a: Vector2 = outside[i]
			var b: Vector2 = inside[i]
			var x: float = depth[i]
			var ring := [
				Vector3(x, a.y, a.x * side),
				Vector3(x, b.y, b.x * side),
				Vector3(-x, b.y, b.x * side),
				Vector3(-x, a.y, a.x * side)
			]
			if i > 0:
				for j in 4:
					var k := (j + 1) % 4
					var centre: Vector3 = (prev[0] + prev[2] + ring[0] + ring[2]) * 0.25
					# Face the walls away from the segment centre, even on the concave edge.
					AvatarBase._tri(verts, normals, prev[j], prev[k], ring[j], centre)
					if i < outside.size() - 1 or j % 2 != 0:
						AvatarBase._tri(verts, normals, ring[j], ring[k], prev[k], centre)
			prev = ring
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return shape


static func _diamond() -> ArrayMesh:
	var tris := []
	for i in 4:
		var a := Vector3(0.042, 0, 0).rotated(Vector3.UP, i * PI / 2)
		var b := a.rotated(Vector3.UP, PI / 2)
		tris.append_array([[a, b, Vector3.UP * 0.049], [a, b, Vector3.DOWN * 0.049]])
	return AvatarBase.flat_mesh(tris, Vector3.ZERO)
