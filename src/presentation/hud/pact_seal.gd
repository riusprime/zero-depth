extends RefCounted
## The two wings of the pact meet at the same stone seal as the boss arena.

const RELIEF := preload("res://assets/textures/kit/altar_crown_relief.png")
const VIOLET := Color("bd89ff")
const BRASS := Color("ca925c")
const LIGHT := Color("ffdfa3")
const WINE := Color("54162f")
const INK := Color("0d0718")


static func paint(ui: Control) -> void:
	var center := ui.size * 0.5
	ui.draw_set_transform(center)
	var w := center.x
	var h := center.y
	# Broad satin folds, with a warmer cast on the price side.
	for s: float in [-1, 1]:
		var jewel := Color("ff495a") if s > 0 else LIGHT
		var field := Color("290e25") if s > 0 else Color("20102e")
		var points := PackedVector2Array(
			[
				Vector2(0, -h + 18),
				Vector2(63 * s, -h + 18),
				Vector2(89 * s, -h),
				Vector2((w - 43) * s, -h),
				Vector2((w - 30) * s, -h + 13),
				Vector2(w * s, -h + 13),
				Vector2((w - 12) * s, -h + 48),
				Vector2((w - 12) * s, h - 55),
				Vector2(w * s, h - 34),
				Vector2((w - 30) * s, h - 34),
				Vector2((w - 52) * s, h - 10),
				Vector2(82 * s, h - 10),
				Vector2(51 * s, h - 24),
				Vector2(0, h - 24)
			]
		)
		ui.draw_colored_polygon(points, field)
		# Grain from the same amethyst as the Crown's altar. Keep the text clear.
		var uv := PackedVector2Array()
		for p in points:
			uv.append(Vector2(0.06 + absf(p.x) / w * 0.34, 0.24 + 0.1 * p.y / h))
		ui.draw_polygon(points, PackedColorArray([Color(0.69, 0.52, 0.85, 0.19)]), uv, RELIEF)
		ui.draw_polyline(points, BRASS, 2.2, true)
		var inset := PackedVector2Array()
		var mid := Vector2(s * 212, -5)
		for p in points:
			inset.append(p.lerp(mid, 0.053))
		ui.draw_polyline(inset, Color(jewel, 0.34), 1.0, true)
		for sign_y: float in [-1, 1]:
			var p := Vector2(s * (w - 32), (h - 35) * sign_y - 10)
			_gem(ui, p, 7.0, jewel)
			var line := PackedVector2Array(
				[
					p + Vector2(-s * 56, 0),
					p + Vector2(-s * 17, 0),
					p + Vector2(0, -sign_y * 17),
					p + Vector2(0, -sign_y * 58)
				]
			)
			ui.draw_polyline(line, Color(BRASS, 0.65), 1.2, true)
		var seat := Vector2(s * 212, -h + 116)
		_halo(ui, seat, 116.0, jewel, 0.012)
		for i in 2:
			var start := -PI * 0.42 + i * PI
			ui.draw_arc(seat, 56, start, start + 0.84 * PI, 42, Color(jewel, 0.37), 1.25, true)
		for sx: float in [-1, 1]:
			_gem(ui, seat + Vector2(sx * 57, 0), 4.4, jewel)
	_spine(ui, h)
	ui.draw_set_transform(Vector2.ZERO)


static func _spine(ui: Control, h: float) -> void:
	# The bronze bevel alternates light and dark facets down a black-violet spear.
	var top := Vector2(0, -h - 5)
	var foot := Vector2(0, h + 4)
	for s: float in [-1, 1]:
		var border := PackedVector2Array(
			[
				top,
				Vector2(26 * s, -h + 26),
				Vector2(15 * s, -h + 51),
				Vector2(57 * s, -18),
				Vector2(50 * s, 22),
				Vector2(17 * s, h - 64),
				Vector2(24 * s, h - 39),
				foot
			]
		)
		ui.draw_colored_polygon(border, Color("170d26") if s < 0 else INK)
		ui.draw_polyline(border, BRASS, 1.7, true)
		ui.draw_polyline(
			PackedVector2Array([Vector2(0, -h + 6), Vector2(17 * s, -h + 27), Vector2(0, -h + 60)]),
			LIGHT if s < 0 else BRASS,
			1.4,
			true
		)
		ui.draw_polyline(
			PackedVector2Array([Vector2(0, h - 9), Vector2(14 * s, h - 38), Vector2(0, h - 70)]),
			BRASS,
			1.3,
			true
		)
	_halo(ui, Vector2.ZERO, 94.0, VIOLET, 0.032)
	_gem(ui, Vector2(0, -h + 26), 11.5, VIOLET)
	_gem(ui, Vector2(0, h - 38), 12.0, Color("ff425c"))
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 72:
		var dir := Vector2.from_angle(TAU * i / 72.0)
		points.append(dir * 52)
		uv.append(Vector2.ONE * 0.5 + dir * 0.435)
	ui.draw_circle(Vector2.ZERO, 59, INK)
	ui.draw_polygon(points, PackedColorArray([Color(1.43, 1.28, 1.26)]), uv, RELIEF)
	ui.draw_arc(Vector2.ZERO, 57, 0, TAU, 72, BRASS, 1.4, true)
	ui.draw_arc(Vector2.ZERO, 52, 0, TAU, 72, LIGHT, 1.0, true)
	for j in 4:
		var start := j * PI * 0.5 + 0.12
		ui.draw_arc(Vector2.ZERO, 61, start, start + 1.33, 30, Color(VIOLET, 0.54), 1.0, true)
	_halo(ui, Vector2(0, 2), 15.0, Color("ff2154"), 0.064)
	_gem(ui, Vector2(0, 2), 4, Color("ff4762"))


static func _halo(ui: Control, p: Vector2, width: float, tint: Color, alpha: float) -> void:
	for i in 14:
		ui.draw_circle(p, width * (1.0 - i / 15.0), Color(tint, alpha))


static func _gem(ui: Control, p: Vector2, r: float, color: Color) -> void:
	var ring := [Vector2.UP, Vector2.RIGHT * 0.62, Vector2.DOWN, Vector2.LEFT * 0.62]
	for j in 4:
		var pts := PackedVector2Array([p, p + ring[j] * r, p + ring[(j + 1) % 4] * r])
		var shades := PackedColorArray(
			[color.lightened(0.44), color.darkened(0.13), color.darkened(0.54), color]
		)
		ui.draw_colored_polygon(pts, shades[j])
