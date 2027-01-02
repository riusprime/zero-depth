extends "region_craft.gd"
## Assemblies are authored about the wall's inner face. The room is on +Z,
## the parapet on -Z. Nothing is placed on top of a guessed wall height.
const IVY := ["#476a26", "#74943a", "#a0ae4f", "#597e36", "#366332"]
const PETAL := ["#be254e", "#eb4071", "#eb6176", "#9d1c40", "#f88b7b"]
const LINEN := ["#e6be83", "#aa2539", "#157a82", "#f5d6a4", "#d59735"]
const GOLD := Color("#ffc57a")
# Perimeter stories are baked into the same single surface as their plinth.
const ENERGY := 8
const FIREFLY := 9


## Keep one request per variant across the scenery and the guardian room.
## The worker only receives the shape keys, never the placement nodes.
static func request(book: Dictionary, key: StringName, variant: int, node: MeshInstance3D) -> void:
	var stamp := String(key) + str(variant)
	if not book.has(stamp):
		book[stamp] = {"key": key, "variant": variant, "targets": []}
	book[stamp].targets.append(node)


static func queue_meshes(q: ViewBuildQueue, book: Dictionary) -> void:
	var pieces: Array = []
	q.add_next_worker("trim_geometry", _prepare.bind(pieces))
	for request_data: Dictionary in book.values():
		var part := {"key": request_data.key, "variant": request_data.variant}
		pieces.append(part)
		q.add_next("trim_mesh", _attach.bind(part, request_data.targets))
	book.clear()


static func _prepare(parts: Array) -> void:
	for part: Dictionary in parts:
		part.surface = new(part.variant).pack(part.key, part.variant)


static func _attach(part: Dictionary, targets: Array) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.surface)
	for target: MeshInstance3D in targets:
		target.mesh = mesh
	part.erase("surface")


func make(key: StringName, variant: int) -> ArrayMesh:
	_draw(key, variant)
	return finish()


func pack(key: StringName, variant: int) -> Array:
	_draw(key, variant)
	_st.index()
	return _st.commit_to_arrays()


func _draw(key: StringName, variant: int) -> void:
	match key:
		&"ivy":
			_ivy(variant)
		&"inlay":
			_inlay()
		&"basin_step":
			block(Vector3(0, .35, 0), Vector3(1., .70, 1.), STONE, Color("#bd906f"))
			block(Vector3(0, .82, 0), Vector3(.98, .36, .98), TINT, Color("#deb48e"))
		&"seed":
			_seed()
		&"root":
			_braid(variant)
		&"bloom":
			_bloom(variant)
		&"bracket":
			_bracket(variant)
		&"canopy":
			_canopy(variant)
		&"tapestry":
			_banner(variant)
		&"rug":
			_rug()
		&"bell":
			_bell()
		&"terrace":
			_terrace()
		&"ruins", &"red_canyon", &"night_rocks", &"starfall":
			_outpost(key, variant)
		&"wispwood", &"belfry", &"hanging_market", &"frozen_shore", &"outpost":
			_outpost(key, variant)


## A corbelled ledge to tie an exterior wall landmark into the actual platform.
## The whole assembly is subsequently fitted to the depth of the landmark.
func _terrace() -> void:
	block(Vector3(0, -.52, 0), Vector3(3.8, .69, 2.1), STONE, Color("#d3c3b9"), .1)
	block(Vector3(0, -.22, 0), Vector3(4.08, .24, 2.18), STONE, Color("#dbcfc5"))
	for i in 4:
		block(Vector3(i - 1.5, -.06, 0), Vector3(.99, .16, 2.13), STONE)


func _outpost(key: StringName, variant: int) -> void:
	# Variants 2 and 3 stand on the separately shaded masonry cap.
	if variant < 2:
		_terrace()
	variant = variant & 1
	var side := 1. if variant == 0 else -1.
	var stone := Color("#d6c6af")
	var ice := Color("#b5e5f7")
	var blue := Color("#5ce3da")
	var silk := Color("#b94032")
	match key:
		&"ruins":
			# The sentinel's helm lies beside the headless figure.
			block(Vector3(0, .28, 0), Vector3(1.48, .56, 1.3), STONE, stone)
			rod(Vector3(0, .55, 0), Vector3(0, 1.72, 0), .69, .38, STONE, stone, 8)
			block(Vector3(0, 1.95, 0), Vector3(1.15, .66, .72), STONE, stone, .14)
			block(Vector3(0, 2.26, 0), Vector3(1.44, .24, .8), BRASS, GOLD)
			rod(Vector3(.61, 2.13, 0), Vector3(.94, 1.34, .27), .23, .14, STONE)
			bead(Vector3(-1.26, .4, .11), Vector3(.43, .46, .42), STONE, stone)
			block(Vector3(-1.26, .5, .47), Vector3(.72, .12, .17), BRASS, GOLD)
			_vine(Vector3(-.5, 2.35, .39), Vector3(-.22, .82, .6), .46, false)
		&"night_rocks", &"belfry":
			# An incomplete astrolabe, or the abandoned bell foundry.
			for s: float in [-1., 1.]:
				var foot := Vector3(s * 1.3, .04, 0)
				rod(foot, foot + Vector3.UP * 2.36, .34, .18, STONE)
				bead(foot + Vector3.UP * 2.41, Vector3(.16, .3, .16), BRASS, GOLD)
			if key == &"night_rocks":
				var eye := Vector3(0, 1.52, 0)
				hoop(eye, Vector3.RIGHT, Vector3.UP, .085, BRASS, GOLD, 16)
				hoop(eye, Vector3(.81, .45, 0), Vector3(0, .29, .45), .048, BRASS, GOLD)
				rod(eye - Vector3.UP * .52, eye, .01, .28, ENERGY, blue, 5)
				rod(eye, eye + Vector3.UP * .52, .28, .01, ENERGY, blue, 5)
			else:
				rod(Vector3(-1.7, 2.24, 0), Vector3(1.7, 2.24, 0), .13, .13, CEDAR)
				rod(Vector3(0, .75, 0), Vector3(0, 2.25, 0), .69, .22, BRASS, GOLD, 10)
				hoop(Vector3(0, .75, 0), Vector3.RIGHT * .7, Vector3.BACK * .7, .08, BRASS)
				bead(Vector3(0, .61, 0), Vector3.ONE * .2, BRASS, GOLD)
		&"frozen_shore", &"outpost", &"hanging_market":
			var frozen := key == &"frozen_shore"
			var canvas := (
				ice if frozen else (silk if key == &"hanging_market" else Color("#bc8956"))
			)
			for z: float in [-.81, .81]:
				for s: float in [-1., 1.]:
					rod(Vector3(-.46 + s, 0, z), Vector3(-.46, 2.04, z), .065, .053, CEDAR)
			for s: float in [-1., 1.]:
				quad(
					WEAVE,
					canvas,
					Vector3(-.46, 1.98, -.84),
					Vector3(-.46, 1.98, .84),
					Vector3(-.46 + s, .16, .84),
					Vector3(-.46 + s, .16, -.84),
					Vector2.ZERO,
					Vector2.ONE,
					0.,
					.26
				)
			block(Vector3(1.13, .37, -.34), Vector3(.96, .72, .83), CEDAR)
			for x: float in [.82, 1.43]:
				block(Vector3(x, .38, -.34), Vector3(.09, .76, .87), BRASS)
			if frozen:
				for i in 5:
					var root := Vector3(.51 + i * .29, 0, .47)
					rod(root, root + Vector3(.24, .57 + rng.randf(), -.14), .19, .01, TINT, ice, 5)
			else:
				_lantern(Vector3(-.46, 1.44, .81), .69)
		&"wispwood", &"starfall":
			for i in 3:
				var base := Vector3(float(i - 1) * 1.13, 0, .32 if i == 1 else -.25)
				var h := 1.74 if i == 1 else .78 + rng.randf() * .46
				block(base + Vector3.UP * h * .5, Vector3(.91, h, .91), STONE)
				rod(
					base + Vector3.UP * h,
					base + Vector3.UP * (h + .62),
					.82,
					.08,
					MOSS if key == &"wispwood" else BRASS,
					Color.WHITE,
					4
				)
				block(base + Vector3(0, h * .61, .46), Vector3(.18, .28, .05), ENERGY, blue)
				_vine(base + Vector3(.28, h, .46), base + Vector3(.42, .14, .46), .29, true)
				var tip := base + Vector3(0, h + .5, 0)
				rod(
					tip,
					tip + Vector3(.14, .81, 0),
					.24,
					.006,
					ENERGY,
					blue if key == &"wispwood" else Color("#a389ff"),
					5
				)
		&"red_canyon":
			for i in 6:
				var p := Vector3(i * .55 - 1.42, 0, -.32)
				var h := 2.06 if i < 2 else rng.randf_range(.43, 1.13)
				rod(p, p + Vector3(.17, h, 0), .26, .19, CEDAR)
				rod(p + Vector3(.17, h, 0), p + Vector3(.21, h + .37, 0), .19, .005, BARK)
			rod(Vector3(-1.65, 1.71, .04), Vector3(1.65, .18, .09), .14, .14, CEDAR)
			_banner(variant)
	# Small flecks share the landmark surface. They stay beyond the wall.
	for i in 6:
		var mote := Vector3(rng.randf_range(-1.65, 1.65), rng.randf_range(.85, 2.45), .52)
		var tint := (
			blue if key in [&"starfall", &"night_rocks", &"wispwood", &"frozen_shore"] else GOLD
		)
		var size := rng.randf_range(.014, .031)
		var phase := i * .29
		quad(
			FIREFLY,
			tint,
			mote + Vector3.UP * size,
			mote + Vector3.RIGHT * size,
			mote + Vector3.DOWN * size,
			mote + Vector3.LEFT * size,
			Vector2.ZERO,
			Vector2.ONE,
			phase,
			phase
		)
	# Discarded round shield with a raised boss and a snapped spear.
	var shield := Vector3(side * 1.35, .27, .68)
	rod(shield, shield + Vector3(0, .08, .09), .35, .35, CEDAR)
	hoop(
		shield + Vector3(0, .08, .09), Vector3.RIGHT * .35, Vector3(0, .26, -.23), .035, BRASS, GOLD
	)
	bead(shield + Vector3(0, .11, .13), Vector3.ONE * .11, BRASS, GOLD)
	rod(Vector3(-.9, .09, .92), Vector3(.66, .09, .83), .036, .036, BARK)
	rod(Vector3(.66, .09, .83), Vector3(.99, .09, .81), .092, .002, BRASS)


func _vine(start: Vector3, end: Vector3, size: float, flowers: bool) -> void:
	var last := start
	for j in 6:
		var f := float(j + 1) / 6.
		var at := (
			start.lerp(end, f) + Vector3(.09 * sin(8 * f), .03 * cos(7 * f), .128 * sin(3 * f))
		)
		rod(last, at, .026 * (1. - f * .8), .025 * (1. - f * .8), BARK, Color("#988861"), 4)
		var dx := 1. if j % 2 == 0 else -1.
		var len_m := size * rng.randf_range(.75, 1.12) * (1. - f * .34)
		var spread := Vector3(.45, .22 * dx, .09) * len_m
		leaf(last, last + len_m * Vector3(.51 * dx, -.72, .38), spread, Color(IVY[rng.randi() % 5]))
		if flowers and j % 2 == 0:
			_floret(last + Vector3(0, 0, .043), len_m * .604)
		last = at


func _floret(mid: Vector3, rad: float) -> void:
	var tint := Color(PETAL[rng.randi() % 5])
	for j in 5:
		var v := Vector3.RIGHT.rotated(Vector3.BACK, j * TAU / 5.)
		var stem := Vector3(v.x, v.y * .72, -v.y * .69) * rad
		var spread := Vector3(v.y, -v.x * .72, v.x * .69) * rad * .47
		quad(
			TINT,
			tint,
			mid,
			mid + stem * .7 + spread,
			mid + stem,
			mid + stem * .7 - spread,
			Vector2.ZERO,
			Vector2.ONE,
			.11,
			.17
		)
	var point := mid + Vector3(0, rad * .08, rad * .08)
	var d := Vector3.RIGHT * rad * .2
	var v := Vector3(0, .16, -.16) * rad
	quad(
		TINT, GOLD, point - d, point - v, point + d, point + v, Vector2.ZERO, Vector2.ONE, .11, .11
	)


func _braid(v: int) -> void:
	var flip := -1. if v % 2 else 1.
	var path := [
		Vector3(-.84, .14, -.38),
		Vector3(-.59, .88, -.53),
		Vector3(-.34, 1.21, -.37),
		Vector3(-.04, 1.34, -.04),
		Vector3(.18, 1.14, .073),
		Vector3(.16, .76, .21),
		Vector3(.30, .39, .2),
		Vector3(.68, .16, .28),
		Vector3(1., .04, .23)
	]
	for j in 3:
		var last: Vector3 = path[0] * Vector3(flip, 1, 1)
		var width := .214 if j == 0 else .109
		for i in range(1, path.size()):
			var f := float(i) / (path.size() - 1)
			var theta := f * 8.6 + j * TAU / 3.
			var off := Vector3(.18 * sin(theta), .04 * cos(theta), .15 * cos(theta))
			var at: Vector3 = (path[i] + off) * Vector3(flip, 1, 1)
			var next := width * (.96 - .47 * pow(f, 6))
			rod(last, at, width, next, BARK, Color.WHITE, 8)
			if i in [3, 4, 5] and j == 0:
				bead(at + Vector3.UP * .11, Vector3(.26, .17, .24), MOSS, Color.WHITE)
			width = next
			last = at
	for i in 3:
		var start := Vector3((-0.41 + i * .24) * flip, 1.18, .053)
		_vine(
			start,
			start + Vector3((i - 1) * .34, -.81 - .166 * cos(i), .079),
			.33 if v == 0 else .273,
			false
		)
	if v == 2:
		# A flowering root with two amber seeds under the leafy crown.
		for i in 2:
			var end := Vector3(-0.26 + 0.317 * i, 0.82 - i * 0.18, 0.16)
			rod(end + Vector3.UP * (0.39 + i * 0.18), end, 0.017, 0.013, BARK)
			bead(end, Vector3(0.083, 0.135, 0.083), WICK, Color("#ffc96c"))
			var leaf_at := end + Vector3.UP * 0.109
			leaf(
				leaf_at,
				leaf_at + Vector3(-0.176, 0.12, 0.04),
				Vector3(0.017, 0.02, 0.16),
				Color("#8cb845")
			)
		return
	# Nest three shelf caps in a single sweep out of the parent root.
	for i in 3:
		var offset := Vector3((.15 + .09 * sin(i * 2)) * flip, .46 + i * .127, .306)
		var r := .15 + i * .027
		bead(offset, Vector3(r, .054, r * .79), TINT, Color("#e5ab60"))
		bead(offset + Vector3.UP * .034, Vector3(r * .94, .048, r * .75), TINT, Color("#af5b2b"))


## One heavy moss mantle breaking into uneven strands. The mat passes over the
## parapet and the tendrils hang down its inner face.
func _ivy(v: int) -> void:
	for i in 10:
		var x := -.955 + i * .214
		var thick := 1. - .27 * absf(x)
		var top := Vector3(x, 1.03 + .087 * cos(i + v * 3.2), -.14)
		if i % 2 == 0:
			bead(top, Vector3(.311, .169, .397) * thick, MOSS, Color("#cad798"))
		var spray := top + Vector3(.058, .097, .112)
		var sag := (.651 + .395 * cos(i * 1.67 + v)) * thick
		var low := Vector3(.17 * sin(i * 1.37), -sag, .219)
		_vine(spray, spray + low, .32 + .09 * cos(i * 2.77), false)
		leaf(
			spray, spray + Vector3(.29, .164, -.19), Vector3(.16, .09, .13), Color(IVY[(4 + i) % 5])
		)
		leaf(
			spray,
			spray + Vector3(-.311, .143, .223),
			Vector3(.13, -.061, .127),
			Color(IVY[(1 + i) % 5])
		)
		if i % 3 == v:
			bead(
				spray + low + Vector3.BACK * .042, Vector3(.032, .041, .032), WICK, Color("#e0bc66")
			)


## Hung from the top of the hollow, with an emissive amber drop and a calyx.
func _seed() -> void:
	var knots := [
		Vector3(-.058, 1.364, -.252),
		Vector3(-.123, 1.17, -.135),
		Vector3(.064, .977, -.101),
		Vector3(.014, .841, -.065),
		Vector3(-.093, .736, -.025),
		Vector3(.044, .586, .018),
		Vector3(0, .224, 0)
	]
	for i in range(1, knots.size()):
		rod(knots[i - 1], knots[i], .04 if i < 4 else .024, .027, BARK, Color("#ffde90"))
		rod(knots[i - 1] + Vector3.RIGHT * .026, knots[i] + Vector3.RIGHT * .026, .012, .012, BRASS)
	var tip := Vector3.UP * .312
	rod(tip, Vector3.ZERO, .019, .145, WICK, Color("#ffb640"), 10)
	bead(Vector3.ZERO, Vector3(.144, .18, .144), WICK, Color("#ffe98f"), 10)
	for i in 5:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 5.)
		var out := dir * .095 + Vector3.UP * .14
		rod(tip, out, .028, .012, BRASS, GOLD)
		leaf(
			Vector3.UP * .393,
			Vector3.UP * .201 + dir * .17,
			dir.cross(Vector3.UP) * .061,
			Color("#dfad50"),
			.025
		)


func _bloom(v: int) -> void:
	var base := Vector3(0, 1.022, -.091)
	block(Vector3(0, .63, -.261), Vector3(1.13, 1.09, .52), STONE)
	block(base, Vector3(1.25, .214, .52), STONE)
	for i in 7:
		var root := base + Vector3(-.54 + .176 * i, .062, rng.randf_range(-.04, .132))
		var off := Vector3((i - 3) * .109, -.47 - .32 * cos(v * 3 + i * 1.41), .24)
		_vine(root, root + off, .25, true)
		var to := root + Vector3(rng.randf_range(-.26, .26), .245 + .17 * sin(i * 3.53), -.012)
		leaf(root, to, Vector3(.12, .06, 0.), Color(IVY[i % 5]))
		_floret(to, .164 if v == 0 else .19)


func _pier(x: float, h: float, depth: float, z := 0.) -> void:
	block(Vector3(x, .5 * h, z - depth * .41), Vector3(.53, h, depth), STONE)
	block(Vector3(x, .18, z - depth * .41), Vector3(.68, .32, depth * 1.2), STONE)
	block(Vector3(x, h - .16, z - depth * .41), Vector3(.62, .096, depth * 1.15), BRASS)
	block(Vector3(x, h, z - depth * .41), Vector3(.69, .2, depth * 1.24), STONE)
	for side: int in [-1, 1]:
		block(Vector3(x + side * .21, h * .49, z + .107), Vector3(.052, h * .84, .102), BRASS)


## A catenary with alternating oval links and a real eye at its anchor.
func _chain(a: Vector3, b: Vector3, slack: float, gauge := 1.) -> void:
	var n := maxi(5, roundi((a.distance_to(b) + slack * .88) / (.188 * gauge)))
	for j in n:
		var t := float(j + .5) / n
		var p := a.lerp(b, t) + Vector3.DOWN * sin(t * PI) * slack
		var dir := (b - a + Vector3.DOWN * PI * cos(t * PI) * slack).normalized()
		var wing := dir.cross(Vector3.BACK).normalized().rotated(dir, .73 if j % 2 else -.56)
		hoop(p, dir * .137 * gauge, wing * .079 * gauge, .026 * gauge, BRASS, Color("#fcebc8"), 8)


func _bracket(v: int) -> void:
	for side: int in [-1, 1]:
		_pier(side * 1.24, 1.56, .602)
		var at := Vector3(side * 1.24, 1.32, .16)
		rod(at + Vector3.FORWARD * .16, at + Vector3.BACK * .034, .14, .08, BRASS)
		bead(at, Vector3(.111, .111, .085), BRASS, GOLD)
	if v == 2:
		# A small set of hanging bronze chimes in the span between piers.
		block(Vector3(0, 1.435, -0.089), Vector3(2.84, 0.112, 0.315), CEDAR)
		for j in 5:
			var top := Vector3((j - 2) * 0.396, 1.448, 0.098)
			var neck := top - Vector3.UP * (0.157 + 0.043 * absf(j - 2.0))
			var foot := neck - Vector3.UP * (0.399 - 0.09 * absf(j - 2.0))
			rod(top, neck, 0.026, 0.021, CEDAR)
			rod(neck, foot, 0.072, 0.125, BRASS, GOLD)
			rod(foot, foot - Vector3.UP * 0.049, 0.146, 0.167, BRASS)
			bead(foot - Vector3.UP * 0.079, Vector3.ONE * 0.046, BRASS, GOLD)
	elif v == 1:
		block(Vector3(0, 1.18, -.16), Vector3(3.33, .23, .33), CEDAR)
		for x: int in [-1, 0, 1]:
			block(Vector3(x, 1.18, -.16), Vector3(.105, .32, .396), BRASS)
	else:
		_chain(Vector3(-1.24, 1.32, .22), Vector3(1.24, 1.32, .22), .619)


func _bell() -> void:
	for s: int in [-1, 1]:
		var anchor := Vector3(s * .827, 4.13, .52)
		var joint := Vector3(s * 2.26, 3.98, .65)
		var end := Vector3(s * 3.71, 1.57, -1.148)
		_pier(3.71 * s, 1.85, .813, -1.376)
		block(Vector3(s * 3.71, 1.55, -1.38), Vector3(.27, .29, .554), BRASS)
		bead(anchor, Vector3(.16, .19, .16), BRASS, GOLD)
		rod(joint + Vector3.FORWARD * .52, joint, .106, .12, BRASS)
		bead(joint, Vector3(.126, .15, .126), BRASS, GOLD)
		_chain(anchor, joint, 1.11, 1.56)
		_chain(joint, end, .596, 1.4)


func _post(x: float, y: float, z: float) -> void:
	var pos := Vector3(x, y, z)
	block(Vector3(x, .58, z), Vector3(.51, 1.22, .54), STONE)
	block(Vector3(x, 1.23, z), Vector3(.57, .14, .67), STONE)
	block(Vector3(x, y * .5, z), Vector3(.135, y, .135), CEDAR)
	for step: float in [0., .162]:
		block(pos - Vector3.UP * step, Vector3(.201, .086, .2), BRASS)
	bead(pos + Vector3.UP * .086, Vector3(.079, .118, .079), BRASS, GOLD)


func _swag(a: Vector3, b: Vector3, sag: float, u: float) -> Vector3:
	return a.lerp(b, u) + Vector3.DOWN * sag * sin(u * PI)


func _cloth(a: Vector3, b: Vector3, shade: Color, drop: float, pattern: bool) -> void:
	for i in 5:
		var t := float(i) / 5.
		var e := t + .2
		var left := a.lerp(b, t)
		var right := a.lerp(b, e)
		var edge1 := left + Vector3(.048, -drop + .03 * sin(t * 5.), .113 + .062 * cos(t * 7.))
		var edge2 := right + Vector3(.048, -drop + .03 * sin(e * 5.), .113 + .062 * cos(e * 7.))
		quad(
			WEAVE if pattern else TINT,
			shade,
			left,
			right,
			edge2,
			edge1,
			Vector2(t, 0.),
			Vector2(e, 1.),
			0.,
			1.
		)
		quad(
			TINT,
			GOLD,
			edge1,
			edge2,
			edge2 - Vector3.UP * .025,
			edge1 - Vector3.UP * .025,
			Vector2.ZERO,
			Vector2.ONE,
			1.,
			1.
		)


func _canopy(v: int) -> void:
	var a := Vector3(-2.51, 2.973, -.41)
	var b := Vector3(2.51, 2.62 + v * .19, -.41)
	_post(a.x, a.y + .07, a.z)
	_post(b.x, b.y + .07, b.z)
	var last := a
	for i in range(1, 33):
		var point := _swag(a, b, .568, i / 32.)
		rod(last, point, .025, .025, CEDAR, Color.WHITE, 4)
		last = point
	for i in 7:
		var t := .074 + i * .131
		var width := .072 + .029 * cos(i * 4.2)
		var first := _swag(a, b, .568, t)
		var next := _swag(a, b, .568, t + width)
		if v == 2 and i in [1, 4]:
			_lantern(first, 0.21 if i == 1 else 0.35)
			continue
		var woven := i == 1 or i == 6
		var tint := Color.WHITE if woven else Color(LINEN[(i + v) % 5])
		_cloth(first, next, tint, .48 + .16 * cos(i * 3.1), woven)


## Brass cage and dyed silk on the same batched awning. Unlit surface
## accents only. No new lights or additional moving objects.
func _lantern(anchor: Vector3, drop: float) -> void:
	var at := anchor - Vector3.UP * drop
	rod(anchor, at, 0.016, 0.013, CEDAR)
	rod(at, at - Vector3.UP * 0.075, 0.059, 0.141, BRASS)
	rod(at - Vector3.UP * 0.071, at - Vector3.UP * 0.313, 0.139, 0.131, WICK, Color("#ea7830"), 8)
	rod(at - Vector3.UP * 0.309, at - Vector3.UP * 0.369, 0.133, 0.041, BRASS)
	for i in 4:
		var side := Vector3.RIGHT.rotated(Vector3.UP, i * TAU * 0.25)
		rod(
			at + 0.139 * side - Vector3.UP * 0.072,
			at + 0.132 * side - Vector3.UP * 0.31,
			0.013,
			0.012,
			BRASS,
			GOLD,
			4
		)


## Dry market fonts have an octagonal opening. Ceramic tesserae form a star
## around the old drain, and a glazed coping follows each bevelled face.
func _inlay() -> void:
	var colours := [Color("#1a888a"), Color("#28797f"), Color("#e5c181"), Color("#954b3b")]
	for j in 8:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, j * PI * .25)
		var across := ray.cross(Vector3.UP)
		var centre := ray * .237 + Vector3.UP * .351
		var span := across * .082
		var edge := ray * .102
		quad(TINT, colours[j % 2], centre - span, centre - edge, centre + span, centre + edge)
		centre += Vector3.UP * .009
		quad(
			BRASS,
			GOLD,
			centre - span * .5,
			centre - edge * .5,
			centre + span * .5,
			centre + edge * .5
		)
		var rim := ray * .438 + Vector3.UP * .931
		var half := across * .023
		var thick := ray * .016
		for i in 7:
			var at := rim + across * ((i - 3) * .049)
			var col: Color = colours[3 if i == 3 else (2 if i % 2 else j % 2)]
			quad(
				TINT,
				col,
				at - half - thick,
				at + half - thick,
				at + half + thick,
				at - half + thick
			)


func _rug() -> void:
	var p := Vector3(1.34, .023, 1.08)
	quad(
		WEAVE,
		Color.WHITE,
		Vector3(-p.x, p.y, -p.z),
		Vector3(p.x, p.y, -p.z),
		p,
		Vector3(-p.x, p.y, p.z)
	)
	for side: int in [-1, 1]:
		for i in 35:
			var start := Vector3(-p.x + .035 + i * .076, p.y, side * p.z)
			var end := (
				start
				+ Vector3(rng.randf_range(-.034, .034), 0., side * rng.randf_range(.075, .145))
			)
			var d := Vector3.RIGHT * .026
			quad(TINT, GOLD, start - d, start + d, end + d * .55, end - d * .55)


func _banner(v: int) -> void:
	var x := -.42 if v == 0 else .42
	var mast := Vector3(x, 2.88, -.29)
	_post(x, 3.02, -.29)
	if v == 2:
		_lantern(mast + Vector3(0, 0.01, 0.107), 0.73)
	var last := mast
	for j in 17:
		var t := float(j) / 17.
		var u := t + 1. / 17
		var s := -signf(x) * 1.95
		var right := Vector3(
			x + s * u, mast.y + .085 * sin(u * 8.6), -.29 - .56 * u + .11 * sin(u * PI * 3.42)
		)
		var lower_l := last - Vector3.UP * (.79 - .665 * t)
		var lower_r := right - Vector3.UP * (.79 - .665 * u)
		quad(
			WEAVE,
			Color("#faad74") if v == 2 else Color.WHITE,
			last,
			lower_l,
			lower_r,
			right,
			Vector2(0., t),
			Vector2(1., u),
			t * 1.95,
			u * 1.95
		)
		last = right
