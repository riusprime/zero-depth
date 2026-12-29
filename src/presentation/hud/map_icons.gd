class_name MapIcons
extends RefCounted
## The map's icon set, one silhouette per kind of place: a chest with its lid, a shop's striped awning, a boss skull,
## a portal ring, an altar's crystal on its plinth, a die for the gamble shrine, a lantern for an event, an eye for the
## curse room, crossed blades for an arena. The corner map, the full map and the door runes in the world all
## take their shapes from here (fill_polys), so a doorway shows the very icon the map will. Every icon is `s` px from
## its centre to its edge, over the map's dark halo.

const CURSE := Color("#C44DFF")
const SKULL_EYES := Color("#120A0C")

## The icon kinds that are plain filled silhouettes (the door runes wear these).
const SILHOUETTES: Array[StringName] = [
	&"chest",
	&"shop",
	&"altar",
	&"shrine",
	&"event",
	&"curse",
	&"shrine_fusion",
]


## The kind's base colour.
static func color_of(kind: StringName) -> Color:
	match kind:
		&"chest":
			return MinimapStyle.CHEST
		&"shop":
			return MinimapStyle.SHOP
		&"altar":
			return MinimapStyle.ALTAR
		&"shrine":
			return MinimapStyle.SHRINE
		&"shrine_fusion":
			return Color("#EDB779")
		&"curse":
			return CURSE
		_:
			return MinimapStyle.EVENT


## The filled shapes of a silhouette kind centred on the origin, `s` from centre to edge, back to front. Their colours
## are tone_of(kind, i).
static func fill_polys(kind: StringName, s: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match kind:
		&"chest":  # a domed lid over the box
			var lid := PackedVector2Array()
			for j in 9:
				var a := PI + PI * j / 8.0
				lid.append(Vector2(cos(a) * s * 0.95, -s * 0.15 + sin(a) * s * 0.55))
			out.append(lid)
			out.append(_rect(Vector2(-s * 0.95, -s * 0.05), Vector2(s * 0.95, s * 0.75)))
		&"shop":  # a counter under a scalloped awning
			out.append(_rect(Vector2(-s * 0.75, -s * 0.1), Vector2(s * 0.75, s * 0.85)))
			var awn := PackedVector2Array(
				[Vector2(-s * 0.7, -s * 0.95), Vector2(s * 0.7, -s * 0.95), Vector2(s, -s * 0.2)]
			)
			for j in 5:  # the scallops, right to left
				var x := s - (j + 0.5) * s * 0.4
				awn.append(Vector2(x, -s * 0.02))
				awn.append(Vector2(x - s * 0.2, -s * 0.2))
			awn.append(Vector2(-s, -s * 0.2))
			out.append(awn)
		&"altar":  # a crystal floating over its plinth
			out.append(
				PackedVector2Array(
					[
						Vector2(-s * 0.8, s * 0.95),
						Vector2(s * 0.8, s * 0.95),
						Vector2(s * 0.5, s * 0.5),
						Vector2(-s * 0.5, s * 0.5)
					]
				)
			)
			out.append(
				PackedVector2Array(
					[
						Vector2(0, -s),
						Vector2(s * 0.5, -s * 0.25),
						Vector2(0, s * 0.3),
						Vector2(-s * 0.5, -s * 0.25)
					]
				)
			)
		&"shrine":  # a die, seen on its corner
			out.append(
				PackedVector2Array([Vector2(0, -s), Vector2(s, 0), Vector2(0, s), Vector2(-s, 0)])
			)
		&"event":  # a lantern: its lit body and its foot
			out.append(
				PackedVector2Array(
					[
						Vector2(-s * 0.35, -s * 0.65),
						Vector2(s * 0.35, -s * 0.65),
						Vector2(s * 0.65, -s * 0.1),
						Vector2(s * 0.5, s * 0.65),
						Vector2(-s * 0.5, s * 0.65),
						Vector2(-s * 0.65, -s * 0.1)
					]
				)
			)
			out.append(_rect(Vector2(-s * 0.6, s * 0.7), Vector2(s * 0.6, s * 0.95)))
		&"shrine_fusion":  # Two opposing sockets under a single moon-white crystal.
			for side: float in [-1.0, 1.0]:
				(
					out
					. append(
						PackedVector2Array(
							[
								Vector2(s * side, -s * 0.6),
								Vector2(s * side * 0.55, -s * 0.12),
								Vector2(s * side * 0.55, s * 0.23),
								Vector2(s * side * 0.05, s * 0.6),
								Vector2(s * side * 0.05, s * 0.99),
								Vector2(s * side, s * 0.46),
							]
						)
					)
				)
			(
				out
				. append(
					PackedVector2Array(
						[
							Vector2(0, -s),
							Vector2(s * 0.4, -s * 0.38),
							Vector2(0, s * 0.24),
							Vector2(-s * 0.4, -s * 0.38),
						]
					)
				)
			)
		&"curse":  # an almond eye
			var eye := PackedVector2Array()
			for j in 10:
				var t := float(j) / 9.0
				eye.append(Vector2(lerpf(-s, s, t), -sin(t * PI) * s * 0.6))
			for j in range(1, 9):
				var t := 1.0 - float(j) / 9.0
				eye.append(Vector2(lerpf(-s, s, t), sin(t * PI) * s * 0.6))
			out.append(eye)
	return out


## The colour of shape `i` of a silhouette kind: the plinth and the shop's counter are a shade darker.
static func tone_of(kind: StringName, i: int) -> Color:
	var c := color_of(kind)
	if kind == &"shrine_fusion" and i == 2:
		return Color("#F2F4FF")
	if kind == &"altar" and i == 0:
		return c.darkened(0.15)
	if kind == &"shop" and i == 0:
		return c.darkened(0.2)
	return c


## Whether `draw` knows the kind (the map view draws the others itself: the hero's arrow, a room, a stub).
static func has(kind: StringName) -> bool:
	return (
		kind
		in [
			&"chest",
			&"chest_poor",
			&"shop",
			&"boss",
			&"ascension",
			&"loop",
			&"portal",
			&"portal_deep",
			&"portal_sealed",
			&"altar",
			&"shrine",
			&"shrine_fusion",
			&"event",
			&"event_spent",
			&"curse",
			&"arena",
			&"arena_cleared",
			&"overrun",
			&"overrun_cleared"
		]
	)


## Draws `kind` centred on `p`, `s` px from centre to edge.
static func draw(ci: CanvasItem, kind: StringName, p: Vector2, s: float) -> void:
	match kind:
		&"chest", &"chest_poor":
			var poor := kind == &"chest_poor"
			var c := MinimapStyle.CHEST_POOR if poor else MinimapStyle.CHEST
			if not poor:
				_glow(ci, p, s, c)
			_fill(ci, &"chest", p, s, c)
			ci.draw_line(
				p + Vector2(-s * 0.95, -s * 0.1),
				p + Vector2(s * 0.95, -s * 0.1),
				Color(0, 0, 0, 0.75),
				maxf(1.5, s * 0.14)
			)
			ci.draw_rect(
				Rect2(p + Vector2(-s * 0.16, -s * 0.28), Vector2(s * 0.32, s * 0.4)),
				Color(0.1, 0.08, 0.05)
			)
		&"shop":
			_glow(ci, p, s, MinimapStyle.SHOP)
			_fill(ci, kind, p, s)
			for j in 2:  # the awning's stripes
				var x := -s * 0.25 + j * s * 0.5
				ci.draw_line(
					p + Vector2(x * 0.75, -s * 0.9),
					p + Vector2(x, -s * 0.25),
					Color(1, 1, 1, 0.55),
					maxf(1.5, s * 0.16)
				)
			ci.draw_rect(
				Rect2(p + Vector2(-s * 0.22, s * 0.2), Vector2(s * 0.44, s * 0.65)),
				Color(0.08, 0.05, 0.14)
			)
		&"shrine_fusion":
			_glow(ci, p, s, color_of(kind))
			_fill(ci, kind, p, s)
		&"boss":  # a skull: the cranium, the jaw, two dark eyes
			var c := MinimapStyle.BOSS
			_glow(ci, p, s * 1.1, c)
			_shape(ci, _circle(p + Vector2(0, -s * 0.2), s * 0.85, 18), c)
			_shape(ci, _rect(p + Vector2(-s * 0.48, s * 0.35), p + Vector2(s * 0.48, s * 0.95)), c)
			ci.draw_circle(p + Vector2(-s * 0.33, -s * 0.15), s * 0.24, SKULL_EYES)
			ci.draw_circle(p + Vector2(s * 0.33, -s * 0.15), s * 0.24, SKULL_EYES)
			for j in 2:
				var x := -s * 0.16 + j * s * 0.32
				ci.draw_line(
					p + Vector2(x, s * 0.5),
					p + Vector2(x, s * 0.95),
					SKULL_EYES,
					maxf(1.2, s * 0.1)
				)
		&"loop":
			var c := Color("#6BF2BC")
			_glow(ci, p, s, c)
			var steps := PackedVector2Array()
			for i in 41:
				var a := TAU * float(i) / 40.0
				steps.append(p + s * Vector2(1.38 * sin(a), 0.58 * sin(a * 2.0)))
			ci.draw_polyline(steps, MinimapStyle.SHADOW, s * 0.4 + 2.0, true)
			ci.draw_polyline(steps, c, maxf(1.2, s * 0.37), true)
		&"ascension":
			var c := Color("#FFDB91")
			_glow(ci, p, s, c)
			_shape(
				ci,
				PackedVector2Array(
					[
						p + Vector2.UP * s * 1.5,
						p + Vector2(s, s * 0.9),
						p + Vector2(0, s * 0.52),
						p + Vector2(-s, s * 0.9)
					]
				),
				c
			)
		&"portal", &"portal_deep", &"portal_sealed":  # a standing ring, its core lit while open
			var c := MinimapStyle.PORTAL_OPEN
			var rim := MinimapStyle.PORTAL_OPEN
			if kind == &"portal_deep":
				c = MinimapStyle.PORTAL_DEEP
				rim = MinimapStyle.PORTAL_DEEP_RIM
			elif kind == &"portal_sealed":
				c = MinimapStyle.PORTAL_SEALED
				rim = MinimapStyle.PORTAL_SEALED
			if kind != &"portal_sealed":
				ci.draw_circle(p, s * 1.5, Color(c, 0.22))
				ci.draw_circle(p, s * 0.5, c)
			ci.draw_arc(p, s * 0.92, 0.0, TAU, 24, MinimapStyle.SHADOW, s * 0.32 + 3.0, true)
			ci.draw_arc(p, s * 0.92, 0.0, TAU, 24, rim, s * 0.32, true)
		&"altar":
			_glow(ci, p, s, MinimapStyle.ALTAR)
			_fill(ci, kind, p, s)
			ci.draw_colored_polygon(
				PackedVector2Array(
					[p + Vector2(0, -s), p + Vector2(s * 0.5, -s * 0.25), p + Vector2(0, -s * 0.1)]
				),
				MinimapStyle.ALTAR.lightened(0.5)
			)
		&"shrine":  # the die shows three
			_glow(ci, p, s, MinimapStyle.SHRINE)
			_fill(ci, kind, p, s)
			for j in 3:
				ci.draw_circle(
					p + Vector2(-s * 0.36 + j * s * 0.36, 0), s * 0.15, Color(0.12, 0.03, 0.16)
				)
		&"event", &"event_spent":
			var spent := kind == &"event_spent"
			var c := Color(MinimapStyle.EVENT, 0.35) if spent else MinimapStyle.EVENT
			if not spent:
				_glow(ci, p, s, c)
			ci.draw_arc(p + Vector2(0, -s * 0.7), s * 0.3, PI, TAU, 8, c, maxf(1.5, s * 0.14), true)
			_fill(ci, &"event", p, s, c)
			ci.draw_circle(p, s * 0.22, Color(0, 0, 0, 0.6) if spent else Color(1, 1, 0.9, 0.9))
		&"curse":  # the eye's slit pupil
			_glow(ci, p, s, CURSE)
			_fill(ci, kind, p, s)
			ci.draw_colored_polygon(
				PackedVector2Array(
					[
						p + Vector2(0, -s * 0.5),
						p + Vector2(s * 0.18, 0),
						p + Vector2(0, s * 0.5),
						p + Vector2(-s * 0.18, 0)
					]
				),
				Color(0.08, 0.02, 0.1)
			)
		&"arena", &"arena_cleared", &"overrun", &"overrun_cleared":  # two crossed blades
			var c := MinimapStyle.ARENA
			if kind == &"overrun":
				c = MinimapStyle.OVERRUN
			elif kind.ends_with("cleared"):
				c = MinimapStyle.PORTAL_SEALED
			if not kind.ends_with("cleared"):
				_glow(ci, p, s, c)
			for sx: float in [-1.0, 1.0]:
				var a := p + Vector2(-s * 0.85 * sx, s * 0.85)
				var b := p + Vector2(s * 0.8 * sx, -s * 0.8)
				ci.draw_line(a, b, MinimapStyle.SHADOW, s * 0.3 + 3.0, true)
				ci.draw_line(a, b, c, s * 0.3, true)
				var g := p + Vector2(-s * 0.45 * sx, s * 0.45)
				var n := Vector2(s * 0.3, s * 0.3 * sx)
				ci.draw_line(g - n, g + n, c, s * 0.22, true)


## A silhouette kind's shapes at `p`, each over its halo; `tint` (alpha above 0) replaces the kind's colours.
static func _fill(
	ci: CanvasItem, kind: StringName, p: Vector2, s: float, tint: Color = Color(0, 0, 0, 0)
) -> void:
	var polys := fill_polys(kind, s)
	for i in polys.size():
		var poly := PackedVector2Array()
		for v in polys[i]:
			poly.append(p + v)
		_shape(ci, poly, tone_of(kind, i) if tint.a == 0.0 else tint)


static func _shape(ci: CanvasItem, poly: PackedVector2Array, c: Color) -> void:
	var ring := poly.duplicate()
	ring.append(poly[0])
	ci.draw_polyline(ring, MinimapStyle.SHADOW, 4.0, true)
	ci.draw_colored_polygon(poly, c)


static func _rect(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


static func _circle(p: Vector2, r: float, n: int = 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for j in n:
		out.append(p + Vector2(cos(TAU * j / n), sin(TAU * j / n)) * r)
	return out


static func _glow(ci: CanvasItem, p: Vector2, s: float, c: Color) -> void:
	ci.draw_circle(p, s * 1.45, Color(c, 0.13))
