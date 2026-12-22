extends "res://src/presentation/world_view/tailored_avatar.gd"
## Pincer. Two folded tools with fixed-length links and rotating ratchet heads.
## The sockets are bolted to the pack, independent of the walking arms.

const ORANGE := Color("#D06A25")
const STEEL := Color("#39363C")
const HIDE := Color("#313035")
const LINK := 0.202
const FORE := 0.174
const EYE := 0.706

var pack: MeshInstance3D
var sockets: Array[Node3D] = []
var elbows: Array[Node3D] = []
var wrists: Array[Node3D] = []
var _sleeves: Array[Node3D] = []
var _extension := 0.0


func _tailor() -> void:
	# The low helmet sits a little lower than Crescent’s hood under the tools.
	scale = Vector3.ONE * 1.085
	hood.position = Vector3(0.016, EYE - HIP_Y, 0)
	_head(
		_helmet(false),
		_shield(0.194, Vector2(0.134, 0.102), Vector2(0.169, -0.064), -0.166),
		Vector3(0.2, 0, 0),
		Vector2(0.128, 0.068)
	)
	_body_piece(hood, _helmet(true), Vector3.ZERO, ORANGE, false, "Stripe")
	_body_piece(
		torso,
		_loft([_box(0.137, 0.632, 0.121), _box(0.181, 0.228, 0.181)]),
		Vector3.ZERO,
		HIDE,
		false,
		"Tunic"
	)
	_body_piece(
		torso,
		_loft([_box(0.181, 0.329, 0.184), _box(0.187, 0.318, 0.189), _box(0.188, 0.304, 0.19)]),
		Vector3.ZERO,
		INK,
		false,
		"Belt"
	)
	pack = _body_piece(
		torso,
		_loft([_box(0.092, 0.104, 0.102), _box(0.109, 0.079, 0.12), _box(0.109, -0.109, 0.12)]),
		Vector3(-0.259, 0.463, 0),
		cloak_color,
		false,
		"Toolbox"
	)
	# Brass vents sit proud of the pack's backplate.
	var vent := _loft([_box(0.016, 0.012, 0.079), _box(0.016, -0.012, 0.079)])
	for row in 3:
		_body_piece(
			pack, vent, Vector3(-0.109, 0.047 - 0.048 * row, 0), Color("#F6AD5C"), false, "Vent"
		)
	var tool := _wrench()
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_arm(i, side)
		_linkage(i, side, tool)


func _arm(i: int, side: float) -> void:
	var sleeve := _pivot(torso, Vector3(0, 0.559, side * 0.17), "Shoulder%d" % i)
	_sleeves.append(sleeve)
	var high := _box(0.075, 0.033, 0.059)
	var low := _box(0.124, -0.201, 0.089)
	var bell := _body_piece(sleeve, _loft([high, low]), Vector3.ZERO, ORANGE, false, "Sleeve")
	bell.rotation.x = -side * 0.438
	var hand := _pivot(bell, Vector3(0, -0.196, 0), "Glove")
	_body_piece(
		hand,
		_loft([_box(0.087, 0.013, 0.071), _box(0.088, -0.028, 0.073)]),
		Vector3.ZERO,
		INK,
		false,
		"Band"
	)
	_body_piece(
		hand,
		_loft([_box(0.079, -0.025, 0.064), _box(0.074, -0.093, 0.065), _box(0.052, -0.121, 0.043)]),
		Vector3.ZERO,
		STEEL,
		false,
		"Fist"
	)
	var thumb := _body_piece(
		hand,
		_loft([_box(0.028, 0.019, 0.022), _box(0.024, -0.035, 0.023)]),
		Vector3(0.067, -0.051, -0.037 * side),
		HIDE,
		false,
		"Thumb"
	)
	thumb.rotation.z = -0.19


func _linkage(i: int, side: float, tool: Mesh) -> void:
	var hub := _pivot(pack, Vector3(0.021, 0.083, side * 0.184), "Socket%d" % i)
	_body_piece(hub, _nut(0.072, 0.061), Vector3.ZERO, STEEL, false, "Bearing")
	_body_piece(hub, _nut(0.027, 0.014), Vector3(-0.062, 0, 0), Color("#575155"), false, "Axle")
	var boom := _pivot(hub, Vector3.ZERO, "Boom")
	sockets.append(boom)
	var link := _loft([_box(0.04, 0.04, 0.045), _box(0.04, LINK, 0.04)])
	_body_piece(boom, link, Vector3.ZERO, cloak_color, false, "Link")
	var elbow := _pivot(boom, Vector3.UP * LINK, "Elbow")
	elbows.append(elbow)
	_body_piece(elbow, _nut(0.052, 0.042), Vector3.ZERO, Color("#D1BFAC"), false, "Knuckle")
	_body_piece(
		elbow,
		_loft([_box(0.041, 0, 0.041), _box(0.032, FORE - 0.008, 0.035)]),
		Vector3.ZERO,
		cloak_color,
		false,
		"Forearm"
	)
	for sign_x: float in [-1, 1]:
		_body_piece(elbow, _nut(0.031, 0.011), Vector3(0.046 * sign_x, 0, 0), ORANGE, false, "Cap")
	var wrist := _pivot(elbow, Vector3.UP * FORE, "Wrist")
	wrists.append(wrist)
	_body_piece(
		wrist,
		_loft([_box(0.041, -0.019, 0.045), _box(0.043, 0.022, 0.052)]),
		Vector3.ZERO,
		STEEL,
		false,
		"Ferrule"
	)
	_body_piece(wrist, tool, Vector3.ZERO, ORANGE, false, "Spanner")


func _animate(_dt: float) -> void:
	var calm := ViewPrefs.reduced_motion
	var strength := 0.35 if calm else 1.0
	var wind := _beat(gesture, 0, 0.28, 0.31, 0.56) * strength
	_extension = _beat(gesture, 0.25, 0.68, 1.52, 2.24) * strength
	_extension = maxf(_extension, 0.55 * strength * channel)
	hood.rotation.z += -0.135 * wind + 0.06 * _extension
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var swing := sin(_phase) * _walk * side
		var sway := 0.0 if calm else 0.036 * sin(_t * 2.7 + 0.9 * side) + 0.075 * swing
		_sleeves[i].rotation.z = 0.39 * swing - 0.54 * _dash + 0.16 * _extension
		_sleeves[i].rotation.x = -0.135 * side * _extension
		var t := gesture - i * 0.115
		var reach := _beat(t, 0.28, 0.71, 1.54, 2.14) * strength
		var click := _beat(t, 0.68, 0.91, 0.96, 1.13) + _beat(t, 1.11, 1.31, 1.4, 1.58)
		if _in_combat:
			var lead := i == 0 if cast_side > 0 else i == 1
			reach = maxf(
				reach * (1.0 if lead else 0.58), channel * strength * (0.65 if lead else 0.38)
			)
			click = _beat(t, 0.45, 0.69, 0.79, 1.25) * (1.0 if lead else 0.3)
			_sleeves[i].rotation.z += reach * 0.78
		var settle := 0.0 if calm else _beat(t, 2.01, 2.14, 2.15, 2.28)
		# Drive one hinge at a time. At rest the second link folds back in
		# and the mouth of each tool points slightly away from the head.
		var upper := 0.84 + sway + -0.09 * wind + 0.19 * reach + 0.06 * settle
		var lower := -0.29 + 0.435 * reach + sway + 0.04 * wind
		var angle := 0.18 + 0.39 * reach - 0.37 * wind + 0.16 * _dash + sway
		sockets[i].rotation = Vector3(upper * side, 0, 0.19 * _dash - 0.51 * reach)
		elbows[i].rotation.x = side * (lower - upper)
		var wrist := wrists[i]
		wrist.rotation = Vector3(
			(angle - lower) * side,
			side * (0.1 + 1.15 * click * strength),
			0.28 * _dash - 0.53 * reach + 0.14 * settle
		)


func _build_cloak_rest() -> void:
	_cut(
		[
			Vector3(0.185, 0.63, 0),
			Vector3(0.161, 0.595, 0.145),
			Vector3(0, 0.58, 0.19),
			Vector3(-0.15, 0.603, 0.142),
			Vector3(-0.158, 0.596, 0)
		],
		[
			Vector3(0.217, 0.289, 0),
			Vector3(0.197, 0.286, 0.203),
			Vector3(0, 0.282, 0.23),
			Vector3(-0.202, 0.278, 0.205),
			Vector3(-0.216, 0.286, 0)
		]
	)


func _sew(top: Array[Vector3], hem: Array[Vector3]) -> void:
	for s in [-1, 1]:
		# Open jacket with a narrow turned facing on each side.
		var neck := Vector3(0.182, 0.602, 0.055 * s)
		var inner := Vector3(0.202, 0.486, 0.061 * s)
		var fold := Vector3(0.188, 0.486, 0.153 * s)
		var corner := hem[0].lerp(hem[s], 0.46)
		corner.x = maxf(corner.x, 0.201)
		var outer := hem[s]
		outer.x = maxf(outer.x, 0.197)
		_panel(neck, top[s], fold, inner, ORANGE.darkened(0.14))
		_panel(inner, fold, outer, corner, ORANGE)
		_panel(fold, top[s], top[2 * s], outer, ORANGE)
		_facet(outer, hem[2 * s], top[2 * s])
		hem[4 - s].x = minf(hem[4 - s].x, -0.202)
		_panel(top[2 * s], top[4 - s], hem[4 - s], hem[2 * s], ORANGE)
		_panel(top[4 - s], top[4], hem[4], hem[4 - s], ORANGE)


## Keep the stripe flush all the way from the front brow over the crown to the
## pack. The flat top is narrower than the bottom rim, like a folded hard hat.
static func _helmet(stripe: bool) -> ArrayMesh:
	var tris := []
	var edge := [
		Vector3(0.214, 0.099, 0.133),
		Vector3(0.145, 0.236, 0.13),
		Vector3(-0.139, 0.236, 0.13),
		Vector3(-0.188, -0.062, 0.201)
	]
	var seam := [
		Vector3(0.214, 0.099, 0.057),
		Vector3(0.145, 0.236, 0.054),
		Vector3(-0.139, 0.236, 0.054),
		Vector3(-0.188, -0.062, 0.06)
	]
	for s in [-1, 1]:
		var flip := Vector3(1, 1, s)
		for i in 3:
			var a: Vector3 = seam[i] * flip
			var b: Vector3 = seam[i + 1] * flip
			var c: Vector3 = edge[i + 1] * flip
			var d: Vector3 = edge[i] * flip
			if stripe:
				tris.append_array(
					[[a, b, b * Vector3(1, 1, 0)], [a, b * Vector3(1, 1, 0), a * Vector3(1, 1, 0)]]
				)
			else:
				tris.append_array([[a, b, c], [a, c, d]])
		if stripe:
			continue
		var temple: Vector3 = edge[0] * flip
		var top: Vector3 = edge[1] * flip
		var back: Vector3 = edge[2] * flip
		var rear: Vector3 = edge[3] * flip
		var side := Vector3(0.119, -0.066, 0.215 * s)
		var cheek := Vector3(0.19, -0.076, 0.179 * s)
		var jaw := Vector3(-0.085, -0.119, 0.127 * s)
		var rim := Vector3(0.200, 0.098, 0.172 * s)
		tris.append_array(
			[
				[temple, top, rim],
				[temple, rim, cheek],
				[rim, cheek, side],
				[top, rim, side],
				[top, back, side],
				[back, rear, side],
				[side, cheek, jaw],
				[rear, jaw, side],
				[rear, jaw, Vector3(-0.188, -0.062, 0)],
				[jaw, Vector3(-0.188, -0.062, 0), Vector3(-0.085, -0.119, 0)]
			]
		)
	return AvatarBase.flat_mesh(tris, Vector3.ZERO)


static func _nut(r: float, depth: float) -> ArrayMesh:
	var rim := []
	var back := []
	for i in 6:
		var v := Vector3(0, r, 0).rotated(Vector3.RIGHT, TAU * i / 6.0 + PI / 6)
		rim.append(v + Vector3.RIGHT * depth)
		back.append(v - Vector3.RIGHT * depth)
	return _loft([rim, back])


## Concave extruded profile with flat jaws, a hexagonal throat, and a bevel
## on the outside of each tip. Triangulate the two cheeks around the open slot.
static func _wrench() -> ArrayMesh:
	var outline := PackedVector2Array(
		[
			Vector2(0, 0.002),
			Vector2(0.084, 0.028),
			Vector2(0.12, 0.102),
			Vector2(0.107, 0.175),
			Vector2(0.069, 0.222),
			Vector2(0.049, 0.222),
			Vector2(0.042, 0.123),
			Vector2(0, 0.094)
		]
	)
	for i in range(6, 0, -1):
		outline.append(outline[i] * Vector2(-1, 1))
	var indices := Geometry2D.triangulate_polygon(outline)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-0.036, 0.036]:
		st.set_normal(Vector3.RIGHT * signf(x))
		for i in indices.size():
			var p := outline[indices[i if x > 0 else indices.size() - 1 - i]]
			st.add_vertex(Vector3(x, p.y, p.x))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var normal := Vector3(0, a.x - b.x, b.y - a.y).normalized()
		st.set_normal(normal)
		var u := Vector3(0.036, a.y, a.x)
		var v := Vector3(0.036, b.y, b.x)
		var back := Vector3.LEFT * 0.072
		for p: Vector3 in [u, u + back, v, v, u + back, v + back]:
			st.add_vertex(p)
	return st.commit()
