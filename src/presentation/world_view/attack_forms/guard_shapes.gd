extends "fusion_meshes.gd"
## Reuse the forge's bevels and metal shader for the physical parts. The front,
## jets, canopy and cuts have separate, translucent 3D profiles. Local +X faces
## the cast, Y is lift, Z is sideways. Each distinct surface is prepared once.

const Pressure := preload("../vent_pressure.gd")
const SECTOR := TAU * WorldReader.PRESSURE_HALF_TURN / 4096.0
const TILES := 12
const SHEETS := [&"front", &"jet", &"mist", &"canopy", &"splinter", &"edge", &"passage"]
const TEAL := Color("#58F5C2")
const COBALT := Color("#324AA4")
const PORCELAIN := Color("#F0EDFF")
const SAGE := Color("#28665F")

var _sheet: SurfaceTool


func create(layer: StringName) -> Mesh:
	if layer == &"glow":
		return feather()
	if layer == &"spark" or layer == &"chip":
		return mesh(layer)
	var key := StringName("guard_" + String(layer))
	if _cache.has(key):
		return _cache[key]
	if layer == &"front":
		_cache[key] = Pressure.crest(SECTOR)
	elif layer in SHEETS:
		_sheet = SurfaceTool.new()
		_sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
		match layer:
			&"canopy":
				_canopy()
			&"jet":
				_jet()
			&"mist":
				_mist()
			&"splinter":
				_splinter()
			&"edge":
				_ribbon(true)
			&"passage":
				_ribbon(false)
		_sheet.index()
		_cache[key] = _sheet.commit()
	else:
		match layer:
			&"vent":
				_valve()
			&"guard":
				_beacon()
			&"sabre":
				_sabre()
			_:
				assert(false, "Unknown guard power layer %s" % layer)
		return _bake(key)
	return _cache[key]


func _valve() -> void:
	# Two bevelled vanes, the hot ceramic core seen through three slots,
	# and a brass heel. Local +X points down the shot line.
	_slab(_bar(-0.49, 0.21, -0.33, 0.33), -0.29, 0.32, DARK, Vector2(0.0, 0.68))
	for side: float in [-1, 1]:
		var fin := PackedVector2Array(
			[
				Vector2(-0.38, side * 0.29),
				Vector2(-0.28, side * 0.52),
				Vector2(0.24, side * 0.44),
				Vector2(0.56, side * 0.22),
				Vector2(0.27, side * 0.14)
			]
		)
		_slab(fin, -0.12, 0.44, BRASS, Vector2(0.24, 0.63), 0.18, Vector2(-0.14, 0))
	for k in 3:
		var x := -0.3 + k * 0.235
		_slab(_bar(x, x + 0.15, -0.2, 0.2), 0.31, 0.38, SUN, Vector2(2.0, 0.01))
	_slab(_bar(-0.55, -0.36, -0.25, 0.25), 0.18, 0.4, FIRE, Vector2(0.9, 0.14))


func _beacon() -> void:
	var leaf := PackedVector2Array(
		[Vector2(-0.34, 0), Vector2(0.02, -0.41), Vector2(0.47, 0), Vector2(0.02, 0.41)]
	)
	var bevel := PackedVector2Array()
	var setting := PackedVector2Array()
	for p in leaf:
		bevel.append(p * 1.16)
		setting.append(p * 1.27)
	_slab(setting, -0.18, 0.035, DARK, Vector2(0.05, 0.28))
	_slab(bevel, 0.03, 0.11, BRASS, Vector2(0.67, 0.58), 0.09)
	_slab(leaf, 0.10, 0.18, SAGE, Vector2(0.1, 0.37), 0.12)
	_slab(_bar(-0.24, 0.32, -0.085, 0.085), 0.18, 0.27, TEAL, Vector2(1.7, 0.04))
	for s: float in [-1, 1]:
		_slab(_bar(-0.047, 0.108, s * 0.08, s * 0.27), 0.18, 0.27, PORCELAIN, Vector2(1.1, 0.04))


func _sabre() -> void:
	# The one-second riposte cue has a hilt, a blue fuller and a white
	# cutting edge. Its long axis can be foreshortened without losing the tip.
	var spine := PackedVector2Array(
		[
			Vector2(-0.19, -0.12),
			Vector2(0.52, -0.12),
			Vector2(0.85, 0.06),
			Vector2(0.39, 0.13),
			Vector2(-0.19, 0.11)
		]
	)
	_slab(spine, -0.12, 0.13, COBALT, Vector2(0.4, 0.38))
	_slab(
		PackedVector2Array(
			[Vector2(-0.19, 0.05), Vector2(0.85, 0.06), Vector2(0.42, 0.17), Vector2(-0.19, 0.14)]
		),
		0.09,
		0.16,
		ICE,
		Vector2(1.6, 0.1)
	)
	_slab(_bar(-0.58, -0.21, -0.087, 0.087), -0.07, 0.08, DARK, Vector2(0.12, 0.42))
	_slab(_bar(-0.29, -0.14, -0.31, 0.31), -0.10, 0.15, BRASS, Vector2(0.34, 0.72))
	_slab(_bar(-0.65, -0.53, -0.11, 0.11), -0.08, 0.09, ICE, Vector2(1.26, 0.1))


## UV spans a curved surface. UV2 selects its finish and weights the ridge.
func _vtx(
	at: Vector3, norm: Vector3, ink: Color, uv: Vector2, pane: float, intensity: float
) -> void:
	_sheet.set_normal(norm)
	_sheet.set_color(ink.srgb_to_linear())
	_sheet.set_uv(uv)
	_sheet.set_uv2(Vector2(pane, intensity))
	_sheet.add_vertex(at)


func _join(
	a: PackedVector3Array,
	b: PackedVector3Array,
	u0: float,
	u1: float,
	tints: Array,
	rows: Array,
	heat: Array,
	pane: float,
	fade0 := 1.0,
	fade1 := 1.0
) -> void:
	for i in a.size() - 1:
		var n := (a[i + 1] - a[i]).cross(b[i] - a[i]).normalized()
		if n.length_squared() < 0.01:
			n = Vector3.UP
		for k in [0, 1, 2, 2, 1, 3]:
			var right := int(k) >= 2
			var row := i + int(k) % 2
			var uv := Vector2(u1 if right else u0, rows[row])
			var ink: Color = tints[row]
			ink.a *= fade1 if right else fade0
			_vtx(b[row] if right else a[row], n, ink, uv, pane, heat[row])


## The jets corkscrew around the cone's pressure axis. Two differently cut
## faces meet along each crest, with open bands of air between the streams.
func _jet() -> void:
	var inks := [
		Color("#5380A9", 0.0),
		Color("#97BFDB", 0.65),
		Color("#FFFBE3", 0.97),
		Color("#A8DDF0", 0.52),
		Color("#8C81A0", 0.0)
	]
	for face in 2:
		var last := PackedVector3Array()
		var fade := 0.0
		for i in 17:
			var u := float(i) / 16.0
			var curl := 2.45 * u + 2.11 * face
			var axis := Vector3(0, sin(curl), cos(curl))
			var radial := Vector3(0, cos(curl), -sin(curl))
			var breath := sin(PI * (u * 0.95 + 0.025))
			var spread := (0.055 + 0.43 * u) * (0.48 + 0.65 * breath)
			var p := Vector3(0.03 + u * 0.97, 0.12 + 0.39 * u + 0.16 * breath, 0.0)
			p += radial * (0.21 * breath * u) + axis * (0.12 * u)
			var row := PackedVector3Array()
			for along: float in [-1.0, -0.6, 0.0, 0.63, 1.0]:
				var bow := spread * (0.62 - along * along)
				row.append(p + axis * along * spread + radial * bow)
			var alpha := smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.64, 1.0, u))
			if i > 0:
				_join(
					last,
					row,
					u - 0.0625,
					u,
					inks,
					[0, 0.2, 0.5, 0.82, 1],
					[0, 0, 0.62, 0, 0],
					1,
					fade,
					alpha
				)
			last = row
			fade = alpha


## A torn, rolling pocket of steam. The surface turns over the leading
## pressure lip, curled underneath itself with an open, vanishing trail.
func _mist() -> void:
	var colours := [
		Color("#486581", 0.0),
		Color("#5D80A2", 0.35),
		Color("#B5CEDA", 0.79),
		Color("#FFF9F2", 0.88),
		Color("#CEE2E8", 0.59),
		Color("#6D849F", 0.0)
	]
	var heat := [0, 0.13, 0.15, 0.34, 0.04, 0]
	var rows := [0.0, 0.18, 0.39, 0.61, 0.84, 1.0]
	var fade := 0.0
	var last := PackedVector3Array()
	for j in 17:
		var u := float(j) / 16.0
		var t := u * 2.0 - 1
		var alpha := smoothstep(0.0, 0.26, u) * (1.0 - smoothstep(0.64, 1.0, u))
		var row := PackedVector3Array()
		for q: float in rows:
			var a := lerpf(-2.31, 2.82, q) + t * 0.76 + 0.21 * sin(t * 8.3)
			var r := (0.32 + q * 0.14) * (0.81 + 0.23 * cos(t * 5.32) + 0.07 * sin(t * 13.11))
			var x := cos(a) * r - 0.28 * t * t
			var y := 0.44 + sin(a) * r + 0.15 * cos(t * 4.12)
			row.append(Vector3(x, y, t * 0.58))
		if j > 0:
			_join(last, row, u - 0.0625, u, colours, rows, heat, 5, fade, alpha)
		last = row
		fade = alpha


## A shallow open crown. Most of the centre is air, so a player standing
## beside the orb can still see the orange warning beneath their feet.
func _canopy() -> void:
	var inks := [
		Color("#126865", 0.12),
		Color("#A6FFF2", 0.56),
		Color("#52EBC1", 0.24),
		Color("#3CA1AD", 0.19),
		Color("#96FFD6", 0.33),
		Color("#D9FFF5", 0.04)
	]
	var rows := [0, 0.055, 0.27, 0.64, 0.91, 1]
	var radii := [1.0, 0.995, 0.966, 0.849, 0.72, 0.59]
	for k in TILES:
		var heat := [k, k, k, k, k, k]
		var last := PackedVector3Array()
		for j in 3:
			var u := float(j) * 0.5
			var angle := TAU * (float(k) + (u - 0.5) * 0.965) / TILES
			var out := Vector3(cos(angle), 0.0, sin(angle))
			var facet := PackedVector3Array()
			for h in rows.size():
				var point := out * float(radii[h]) + Vector3.UP * float(rows[h])
				if j == 1 and h > 1:
					point.y += 0.105 * rows[h]
					point += out * 0.023
				facet.append(point)
			if j > 0:
				_join(last, facet, u - 0.5, u, inks, rows, heat, 2)
			last = facet


## A broad curved blade with a dark back, two bevels and an ice-white edge.
## The dash uses the same cross-section stretched along the hero's travel.
func _ribbon(curved: bool) -> void:
	var inks := [
		Color("#291450", 0),
		Color("#331B69", 0.47),
		Color("#696EFF", 0.87),
		Color("#DEFFFF", 1.0),
		Color("#69FFFF", 0.72),
		Color("#9FEAFF", 0.0)
	]
	var ys := [-0.31, -0.18, 0.0, 0.119, 0.156, 0.21]
	var rise := [0.0, 0.01, 0.088, 0.036, 0.0, -0.018]
	var last := PackedVector3Array()
	var alpha := 0.0
	for k in 25:
		var u := float(k) / 24.0
		var t := (u - 0.5) * 2.0
		var v := sin(PI * u)
		var taper := 0.005 + pow(maxf(0.0, v), 0.83)
		var side := Vector3(cos(t), 0, sin(t)) if curved else Vector3.BACK
		var spine := (
			Vector3(cos(t) - 0.92, t * 0.20, sin(t) * 1.14) if curved else Vector3(u, 0.12 * v, 0)
		)
		var row := PackedVector3Array()
		for n in ys.size():
			var d: Vector3 = side * float(ys[n]) + Vector3.UP * float(rise[n])
			row.append(spine + d * taper)
		var fade := smoothstep(0.0, 0.23, v)
		if k > 0:
			_join(
				last,
				row,
				u - 1.0 / 24.0,
				u,
				inks,
				[0, 0.32, 0.56, 0.8, 0.86, 1],
				[0.0, 0.0, 0.12, 1.1, 0.9, 0.0],
				3,
				alpha,
				fade
			)
		alpha = fade
		last = row


## A broken tile is an eight-faced kite. Facets are oriented in the shell's tangent plane.
func _splinter() -> void:
	var tips := PackedVector3Array(
		[
			Vector3(0, 0.58, 0),
			Vector3(0, 0.12, 0.51),
			Vector3(0, -0.54, 0.12),
			Vector3(0, -0.10, -0.46)
		]
	)
	for i in 4:
		var j := (i + 1) % 4
		for side: float in [-1.0, 1.0]:
			var apex := Vector3(0.21 * side, 0.03, 0.04)
			var n := (tips[j] - apex).cross(tips[i] - apex).normalized()
			if n.x * side < 0.0:
				n *= -1.0
			_vtx(tips[i], n, Color("#6ADAB2", 0.18), Vector2.ZERO, 4, 0.25)
			_vtx(tips[j], n, Color("#A2FFF3", 0.91), Vector2.ONE, 4, 1.05)
			_vtx(apex, n, Color("#196B77", 0.83), Vector2(0.5, 0.5), 4, 0.45)
